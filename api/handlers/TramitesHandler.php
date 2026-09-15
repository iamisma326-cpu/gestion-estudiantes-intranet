<?php
/* TramitesHandler.php — trámites + requisitos + carnés (tramites.js + requisitoDocs.js)
   3NF: tipos en catálogo tipos_tramite; requisitos de instancia referencian
   el catálogo (requisito_cat + orden_cat); el nombre ya NO se duplica por instancia.
   Contrato UI intacto: 'tipo' como nombre legible, índices de requisito 0-based.
   Rutas:
   GET    /tramites[?estudiante=&estado=&tipo=]
   GET    /tramites/{cod}                  → con requisitos
   POST   /tramites                        → registrar (reglas por tipo)
   POST   /tramites/{cod}/estado           → transición FLUJO + efectos (carné/cambio turno)
   DELETE /tramites/{cod}                  → eliminar (no aprobados)
   POST   /tramites/{cod}/requisitos/{i}/subir | /validar
   GET    /tramites/carne/{estudiante}[/{semestre}] */

final class TramitesHandler
{
    /* ---------- catálogos (3NF) ---------- */

    /** código TTxx del tipo legible ('Carné de Medio Pasaje' → TT01) */
    public static function ttCodigo(string $tipoNombre): ?string
    {
        return Database::escalar('SELECT codigo FROM tipos_tramite WHERE tipo = ?', [$tipoNombre]);
    }

    /** nombre legible del código TTxx */
    public static function ttNombre(?string $ttCodigo): string
    {
        if (!$ttCodigo) return '';
        return (string)Database::escalar('SELECT tipo FROM tipos_tramite WHERE codigo = ?', [$ttCodigo]);
    }

    /** REQUISITOS_TRAMITE — ahora desde el catálogo (requisitos_tipos_tramite) */
    public static function requisitosDe(string $tipoNombre): array
    {
        $tt = self::ttCodigo($tipoNombre);
        if (!$tt) return [];
        return array_map('current', Database::filas(
            'SELECT requisito FROM requisitos_tipos_tramite WHERE tipo_tramite = ? ORDER BY orden', [$tt]
        ) ?: []);
    }

    /** ficha TUPA embebida en cada trámite: precio, plazo, autoridad y estado
     *  de vencimiento calculado contra fecha_limite (días hábiles). */
    private static function conFichaTupa(array $reg, array $t): array
    {
        $reg['categoria'] = $t['categoria'] ?? 'Otros';
        $reg['codigoTupa'] = $t['codigo_tupa'] ?? null;
        $reg['plazoDias'] = $t['plazo_dias'] !== null ? (int)$t['plazo_dias'] : null;
        $reg['autoridad'] = $t['autoridad'] ?? null;
        $reg['precio'] = $t['concepto_monto'] !== null ? (float)$t['concepto_monto'] : null;
        $reg['precioNombre'] = $t['concepto_nombre'] ?? null;
        if (!empty($reg['fechaLimite'])) {
            $hoy = date('Y-m-d');
            $reg['vencido'] = $reg['fechaLimite'] < $hoy;
            $reg['diasRestantes'] = $reg['fechaLimite'] >= $hoy
                ? MatriculasHandler::diasHabiles($hoy, $reg['fechaLimite'])
                : -MatriculasHandler::diasHabiles($reg['fechaLimite'], $hoy);
        } else {
            $reg['vencido'] = false;
            $reg['diasRestantes'] = null;
        }
        return $reg;
    }

    /** requisitos de una instancia (con nombre desde el catálogo, orden 0-based para la UI) */
    private static function requisitosDeTramite(string $cod): array
    {
        $filas = Database::filas(
            'SELECT tr.*, rtt.requisito AS nombre
             FROM tramite_requisitos tr
             JOIN requisitos_tipos_tramite rtt ON rtt.tipo_tramite = tr.requisito_cat AND rtt.orden = tr.orden_cat
             WHERE tr.tramite = ? ORDER BY tr.orden_cat', [$cod]
        );
        $out = [];
        foreach ($filas as $i => $r) {
            $out[] = [
                'nombre' => $r['nombre'], 'archivo' => '', 'tipoArchivo' => '',
                'nombreArchivo' => $r['nombre_archivo'], 'entregado' => (bool)$r['entregado'],
                'validado' => (bool)$r['validado'], 'observacion' => $r['observacion'],
            ];
        }
        return $out;
    }

    public static function manejar(string $metodo, array $resto)
    {
        $id = $resto[0] ?? null;
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET' && $id === 'carne') return self::carneDe($resto[1] ?? '', $resto[2] ?? '');

        if ($metodo === 'POST' && $accion === 'estado')    return self::actualizarEstado((string)$id);
        if ($metodo === 'POST' && $accion === 'requisitos') return self::requisitoAccion((string)$id, (int)($resto[2] ?? 0), (string)($resto[3] ?? ''));

        if ($metodo === 'GET' && $id) return self::obtener((string)$id);
        if ($metodo === 'GET')        return self::listar();
        if ($metodo === 'POST')       return self::registrar();
        if ($metodo === 'DELETE' && $id) return self::eliminar((string)$id);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- lecturas ---------- */

    private static function listar(): void
    {
        Auth::requiere();
        $u = Auth::usuarioActual();
        $where = [];
        $params = [];
        if ($u && $u['rol'] === 'Estudiante') {
            $estCod = Auth::estudianteDeUsuario($u);
            if ($estCod) { $where[] = 't.estudiante = ?'; $params[] = $estCod; }
        } else {
            foreach (['estudiante', 'estado', 'semestre'] as $f) {
                if (isset($_GET[$f]) && $_GET[$f] !== '') {
                    $where[] = 't.' . Tablas::campo($f) . ' = ?';
                    $params[] = $_GET[$f];
                }
            }
            if (isset($_GET['tipo']) && $_GET['tipo'] !== '') {
                $tt = self::ttCodigo((string)$_GET['tipo']);
                if (!$tt) { Responder::lista([]); return; }
                $where[] = 't.tipo_tramite = ?';
                $params[] = $tt;
            }
        }
        $sql = 'SELECT t.*, tt.tipo AS tipo_nombre, tt.categoria, tt.plazo_dias, tt.autoridad,
                       tt.codigo_tupa, cp.nombre AS concepto_nombre, cp.monto AS concepto_monto
                  FROM tramites t
                  JOIN tipos_tramite tt ON tt.codigo = t.tipo_tramite
                  LEFT JOIN conceptos_pago cp ON cp.codigo = tt.concepto_pago'
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . ' ORDER BY t.fecha_solicitud DESC, t.codigo';
        $filas = Database::filas($sql, $params);
        /* embeber requisitos en cada trámite (evita N+1 desde la UI) */
        $salida = [];
        foreach ($filas as $t) {
            $reg = Tablas::filaAJs($t, 'tramites');
            $reg['tipo'] = $t['tipo_nombre'];
            $reg['datos'] = json_decode((string)$t['datos'], true) ?? [];
            $reg['requisitos'] = self::requisitosDeTramite($t['codigo']);
            $reg = self::conFichaTupa($reg, $t);
            $salida[] = $reg;
        }
        Responder::lista($salida);
    }

    private static function obtener(string $cod): void
    {
        Auth::requiere();
        $t = Database::fila(
            'SELECT t.*, tt.tipo AS tipo_nombre, tt.categoria, tt.plazo_dias, tt.autoridad,
                    tt.codigo_tupa, cp.nombre AS concepto_nombre, cp.monto AS concepto_monto
               FROM tramites t
               JOIN tipos_tramite tt ON tt.codigo = t.tipo_tramite
               LEFT JOIN conceptos_pago cp ON cp.codigo = tt.concepto_pago
              WHERE t.codigo = ?',
            [$cod]
        );
        if (!$t) Responder::error(['Trámite no encontrado'], 404);
        $reg = Tablas::filaAJs($t, 'tramites');
        $reg['tipo'] = $t['tipo_nombre'];
        $reg['datos'] = json_decode((string)$t['datos'], true) ?? new stdClass();
        $reg['requisitos'] = self::requisitosDeTramite($cod);
        $reg = self::conFichaTupa($reg, $t);
        /* archivos de cada requisito (para mostrar dataURL) */
        foreach ($reg['requisitos'] as $i => &$req) {
            $f = Database::fila(
                "SELECT mime, datos FROM archivos WHERE entidad='tramite_requisitos' AND registro=? AND tipo_documento='requisito' ORDER BY id DESC LIMIT 1",
                [$cod . '#' . $i]
            );
            $req['archivo'] = $f ? 'data:' . $f['mime'] . ';base64,' . base64_encode($f['datos']) : '';
        }
        Responder::ok(['registro' => $reg]);
    }

    private static function carneDe(string $est, string $sem): void
    {
        Auth::requiere();
        if ($sem === '') $sem = Semestre::activo() ?? '';
        $c = Database::fila('SELECT * FROM carnes WHERE estudiante = ? AND semestre = ? LIMIT 1', [$est, $sem]);
        Responder::ok(['registro' => $c ? Tablas::filaAJs($c, 'carnes') : null]);
    }

    /* ---------- escrituras ---------- */

    /** Tramites.registrar (tramites.js:7-40) */
    private static function registrar(): void
    {
        $u = Auth::requiere();
        $cuerpo = Responder::cuerpo();
        $tipo = (string)($cuerpo['tipo'] ?? '');
        $tt = self::ttCodigo($tipo);
        if (!$tt) Responder::error(['Tipo de trámite no válido']);
        $codEst = $cuerpo['estudiante'] ?? null;
        if ($codEst === null && $u['rol'] === 'Estudiante') $codEst = Auth::estudianteDeUsuario($u);
        if (!$codEst) Responder::error(['No se pudo determinar el estudiante']);
        if ($u['rol'] === 'Estudiante' && Auth::estudianteDeUsuario($u) !== $codEst) Responder::prohibido();

        $sem = $cuerpo['semestre'] ?? (Semestre::activo() ?? '');
        $datos = (array)($cuerpo['datos'] ?? []);

        /* reglas por tipo (tramites.js:10-33) */
        if ($tipo === 'Cambio de Turno') {
            $actual = (string)($datos['turnoActual'] ?? '');
            $deseado = (string)($datos['turnoDeseado'] ?? '');
            if ($actual === '' || $deseado === '') {
                Responder::error(['Indique el turno actual y el turno deseado']);
            }
            if ($actual === $deseado) {
                Responder::error(['El turno deseado debe ser distinto del actual']);
            }
            $m = MatriculasHandler::vigente((string)$codEst, $sem);
            $carrera = $m['carrera'] ?? null;
            if ($carrera && MatriculasHandler::restantesDe($carrera, $deseado, $sem) <= 0) {
                Responder::error(['No hay vacantes en el turno deseado (' .
                    MatriculasHandler::ocupadas($carrera, $deseado, $sem) . '/' .
                    MatriculasHandler::vacanteTotal($carrera, $deseado, $sem) . ')']);
            }
            if ($m) { $datos['carrera'] = $m['carrera']; $datos['ciclo'] = $m['ciclo']; }
        }
        if ($tipo === 'Carné de Medio Pasaje') {
            $m = MatriculasHandler::vigente((string)$codEst, $sem);
            if (!$m) {
                Responder::error(['El estudiante no tiene matrícula vigente en ' . $sem . '. Requisito obligatorio para el carné de medio pasaje.']);
            }
            $yaTiene = Database::escalar('SELECT COUNT(*) FROM carnes WHERE estudiante = ?', [$codEst]);
            $datos['tipoEmision'] = ((int)$yaTiene > 0) ? 'Renovación' : 'Nueva';
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('tramites');
            /* fecha límite TUPA: fecha_solicitud + plazo_dias hábiles (feriados
               registrados en la tabla feriados) */
            $plazo = (int)(Database::escalar(
                'SELECT plazo_dias FROM tipos_tramite WHERE codigo = ?', [$tt]
            ) ?? 0);
            $limite = null;
            if ($plazo > 0) {
                $d = strtotime(date('Y-m-d'));
                $n = 0;
                $feriados = [];
                foreach (Database::filas('SELECT fecha FROM feriados') as $f) {
                    $feriados[date('Y-m-d', strtotime((string)$f['fecha']))] = true;
                }
                while ($n < $plazo) {
                    $d = strtotime('+1 day', $d);
                    if ((int)date('N', $d) < 6 && !isset($feriados[date('Y-m-d', $d)])) $n++;
                }
                $limite = date('Y-m-d', $d);
            }
            $pdo->prepare(
                'INSERT INTO tramites (codigo, tipo_tramite, estudiante, semestre, fecha_solicitud, estado, datos, fecha_limite) VALUES (?,?,?,?,?,?,?,?)'
            )->execute([$codigo, $tt, $codEst, $sem, date('Y-m-d'), 'Pendiente', json_encode($datos, JSON_UNESCAPED_UNICODE), $limite]);
            /* requisitos inicializados desde el catálogo (RequisitoDocs.inicializar) */
            foreach (self::requisitosDe($tipo) as $i => $nombre) {
                $pdo->prepare('INSERT INTO tramite_requisitos (tramite, requisito_cat, orden_cat, entregado, validado) VALUES (?,?,?,0,0)')
                    ->execute([$codigo, $tt, $i + 1]);
            }
            Bitacora::registrar('Solicitar trámite', $codigo . ' — ' . $tipo . ' (' . $codEst . ')');
            $pdo->commit();
            /* ALERTA WHATSAPP: trámite nuevo → toda Tesorería (no bloquea el flujo) */
            WahaNotificador::encolarRol('WP-TRAM-NUEVO', 'Tesorería', $codigo,
                ['codigo' => $codigo, 'tipo' => $tipo]);
            $t = Database::fila('SELECT * FROM tramites WHERE codigo = ?', [$codigo]);
            $reg = Tablas::filaAJs($t ?? [], 'tramites');
            $reg['tipo'] = $tipo;
            /* ficha TUPA del tipo (precio/plazo/autoridad) en la respuesta */
            $ficha = Database::fila(
                'SELECT tt.categoria, tt.plazo_dias, tt.autoridad, tt.codigo_tupa,
                        cp.nombre AS concepto_nombre, cp.monto AS concepto_monto
                   FROM tipos_tramite tt
                   LEFT JOIN conceptos_pago cp ON cp.codigo = tt.concepto_pago
                  WHERE tt.codigo = ?', [$tt]
            );
            if ($ficha) $reg = self::conFichaTupa($reg, array_merge($t ?? [], $ficha));
            Responder::ok(['registro' => $reg]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /** Tramites.actualizarEstado (tramites.js:42-83) — matriz FLUJO + efectos */
    private static function actualizarEstado(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarTramites($u)) {
            Responder::error(['Su rol no permite gestionar trámites (solo Secretaría)'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $nuevo = (string)($cuerpo['estado'] ?? '');
        $resolucion = ($cuerpo['resolucion'] ?? null);

        $t = Database::fila('SELECT * FROM tramites WHERE codigo = ?', [$cod]);
        if (!$t) Responder::error(['Trámite no encontrado'], 404);
        $tipo = self::ttNombre($t['tipo_tramite']);

        /* matriz FLUJO exacta (tramites.js:48) */
        $FLUJO = [
            'Pendiente' => ['En proceso', 'Aprobado', 'Rechazado'],
            'En proceso' => ['Aprobado', 'Rechazado'],
            'Aprobado' => ['Listo para recojo'],
            'Rechazado' => [],
            'Listo para recojo' => [],
        ];
        $permitidos = $FLUJO[$t['estado']] ?? [];
        if (!in_array($nuevo, $permitidos, true)) {
            Responder::error(['No se puede pasar de ' . $t['estado'] . ' a ' . $nuevo]);
        }

        $datos = json_decode((string)$t['datos'], true) ?? [];

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* efectos de lado al aprobar (tramites.js:57-78) */
            if ($nuevo === 'Aprobado') {
                if ($tipo === 'Cambio de Turno') {
                    $m = MatriculasHandler::vigente($t['estudiante'], $t['semestre']);
                    if (!$m) {
                        $pdo->rollBack();
                        Responder::error(['El estudiante ya no tiene matrícula vigente; no se puede aplicar el cambio de turno']);
                    }
                    /* TRANSACCIÓN: validar vacantes destino con FOR UPDATE + actualizar turno */
                    $st = $pdo->prepare("SELECT total FROM vacantes WHERE semestre=? AND carrera=? AND turno=? FOR UPDATE");
                    $st->execute([$m['semestre'], $m['carrera'], $datos['turnoDeseado'] ?? '']);
                    $vac = $st->fetch(PDO::FETCH_ASSOC);
                    $ocupadas = MatriculasHandler::ocupadas($m['carrera'], $datos['turnoDeseado'] ?? '', $m['semestre']);
                    if ($vac && $ocupadas >= (int)$vac['total']) {
                        $pdo->rollBack();
                        Responder::error(['No hay vacantes en el turno deseado (' . $ocupadas . '/' . $vac['total'] . ')']);
                    }
                    $pdo->prepare('UPDATE matriculas SET turno = ?, turno_origen = ? WHERE codigo = ?')
                        ->execute([$datos['turnoDeseado'] ?? '', $m['turno'], $m['codigo']]);
                    Bitacora::registrar('Cambio de turno aplicado', $m['codigo'] . ': ' . ($datos['turnoActual'] ?? '?') . ' → ' . ($datos['turnoDeseado'] ?? '?'));
                }
                if ($tipo === 'Carné de Medio Pasaje') {
                    $existente = Database::escalar('SELECT COUNT(*) FROM carnes WHERE tramite = ?', [$cod]);
                    if ((int)$existente === 0) {
                        $semFila = Database::fila('SELECT * FROM semestres WHERE codigo = ?', [$t['semestre']]);
                        $codigo = Codigos::siguiente('carnes');
                        $pdo->prepare(
                            'INSERT INTO carnes (codigo, tramite, estudiante, semestre, tipo_emision, fecha_emision, vigencia_hasta, estado)
                             VALUES (?,?,?,?,?,?,?,?)'
                        )->execute([
                            $codigo, $cod, $t['estudiante'], $t['semestre'],
                            $datos['tipoEmision'] ?? 'Nueva', date('Y-m-d'),
                            $semFila ? $semFila['fecha_fin'] : date('Y-m-d'), 'Emitido',
                        ]);
                        Bitacora::registrar('Emitir carné de medio pasaje', $codigo . ' — ' . $t['estudiante'] . ' (' . ($datos['tipoEmision'] ?? 'Nueva') . ')');
                    }
                }
            }

            $sets = 'estado = ?';
            $vals = [$nuevo];
            if ($resolucion !== null) { $sets .= ', resolucion = ?'; $vals[] = (string)$resolucion; }
            if (in_array($nuevo, ['Aprobado', 'Rechazado'], true)) { $sets .= ', fecha_resolucion = ?'; $vals[] = date('Y-m-d'); }
            $vals[] = $cod;
            $pdo->prepare("UPDATE tramites SET $sets WHERE codigo = ?")->execute($vals);
            Bitacora::registrar('Actualizar trámite', $cod . ' → ' . $nuevo);
            $pdo->commit();
            /* ALERTA WHATSAPP según estado nuevo (no bloquea el flujo) */
            if ($nuevo === 'Listo para recojo') {
                WahaNotificador::encolarRol('WP-TRAM-LISTO', 'Tesorería', $cod, ['codigo' => $cod, 'tipo' => $tipo]);
            }
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    /** RequisitoDocs.subir / validar (requisitoDocs.js:33-70) — índice UI 0-based */
    private static function requisitoAccion(string $cod, int $indice, string $op): void
    {
        $u = Auth::requiere();
        $t = Database::fila('SELECT * FROM tramites WHERE codigo = ?', [$cod]);
        if (!$t) Responder::error(['Trámite no encontrado'], 404);
        $orden = $indice + 1;   /* UI 0-based → catálogo 1-based */
        $req = Database::fila(
            'SELECT tr.*, rtt.requisito AS nombre FROM tramite_requisitos tr
             JOIN requisitos_tipos_tramite rtt ON rtt.tipo_tramite = tr.requisito_cat AND rtt.orden = tr.orden_cat
             WHERE tr.tramite = ? AND tr.orden_cat = ?',
            [$cod, $orden]
        );
        if (!$req) Responder::error(['Requisito no encontrado'], 404);

        if ($op === 'subir') {
            $cuerpo = Responder::cuerpo();
            $dataURL = (string)($cuerpo['dataURL'] ?? '');
            $tipoArchivo = (string)($cuerpo['tipoArchivo'] ?? '');
            $nombreArchivo = (string)($cuerpo['nombreArchivo'] ?? '');
            if (!in_array($t['estado'], ['Pendiente', 'En proceso'], true)) {
                Responder::error(['Solo puede entregar requisitos en trámites Pendientes o En proceso']);
            }
            /* "Copia de DNI" solo PDF (requisitoDocs.js:26-29) */
            if ($req['nombre'] === 'Copia de DNI' && $tipoArchivo !== 'application/pdf') {
                Responder::error(['«Copia de DNI» debe ser un archivo PDF (obligatorio).']);
            }
            $bin = EstudiantesHandler::decodificarDataUrl($dataURL, $mime);
            if ($bin === null) Responder::error(['Archivo inválido']);
            if (strlen($bin) > 2000000) Responder::error(['El archivo excede 2 MB']);

            $esDueño = Auth::estudianteDeUsuario($u) === $t['estudiante'];
            if (!$esDueño && !Auth::esRol($u, 'Administrador', 'Secretaría')) Responder::prohibido();

            $pdo = Database::pdo();
            $pdo->beginTransaction();
            try {
                $pdo->prepare("DELETE FROM archivos WHERE entidad='tramite_requisitos' AND registro=? AND tipo_documento='requisito'")
                    ->execute([$cod . '#' . $indice]);
                $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod) VALUES ('tramite_requisitos', ?, 'requisito', ?, ?, ?, ?)")
                    ->execute([$cod . '#' . $indice, $mime ?: $tipoArchivo, strlen($bin), $bin, $u['codigo']]);
                $pdo->prepare('UPDATE tramite_requisitos SET entregado=1, validado=0, nombre_archivo=? WHERE tramite=? AND orden_cat=?')
                    ->execute([$nombreArchivo, $cod, $orden]);
                Notificaciones::crear($t['estudiante'], 'Requisito recibido',
                    'Su «' . $req['nombre'] . '» fue recibido y está pendiente de validación.');
                $pdo->commit();
            } catch (Throwable $e) {
                if ($pdo->inTransaction()) $pdo->rollBack();
                throw $e;
            }
            Responder::ok();
        }

        if ($op === 'validar') {
            if (!Auth::puedeGestionarTramites($u)) {
                Responder::error(['Su rol no permite validar requisitos (solo Secretaría)'], 403);
            }
            $cuerpo = Responder::cuerpo();
            $ok = !empty($cuerpo['ok']);
            $observacion = Validador::limpiar($cuerpo['observacion'] ?? '');
            if (!(int)$req['entregado']) {
                Responder::error(['El requisito aún no fue entregado']);
            }
            Database::ejecutar(
                'UPDATE tramite_requisitos SET validado=?, observacion=? WHERE tramite=? AND orden_cat=?',
                [(int)$ok, $ok ? '' : ($observacion ?: 'Documento no conforme'), $cod, $orden]
            );
            Bitacora::registrar($ok ? 'Validar requisito' : 'Observar requisito', $cod . ' — ' . $req['nombre']);
            Notificaciones::crear($t['estudiante'], $ok ? 'Requisito validado' : 'Requisito observado',
                $ok ? 'Su «' . $req['nombre'] . '» fue validado.' : 'Su «' . $req['nombre'] . '» fue observado: ' . ($observacion ?: 'Documento no conforme'));
            Responder::ok();
        }

        Responder::error(['Operación de requisito no válida'], 404);
    }

    /** Tramites.eliminar (tramites.js:85-99) */
    private static function eliminar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarTramites($u)) {
            Responder::error(['Su rol no permite eliminar trámites (solo Secretaría)'], 403);
        }
        $t = Database::fila('SELECT * FROM tramites WHERE codigo = ?', [$cod]);
        if (!$t) Responder::error(['Trámite no encontrado'], 404);
        if (in_array($t['estado'], ['Aprobado', 'Listo para recojo'], true)) {
            Responder::error(['No se puede eliminar un trámite aprobado']);
        }
        $tipo = self::ttNombre($t['tipo_tramite']);
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            if ($tipo === 'Carné de Medio Pasaje') {
                $pdo->prepare('DELETE FROM carnes WHERE tramite = ?')->execute([$cod]);
            }
            $pdo->prepare('DELETE FROM tramites WHERE codigo = ?')->execute([$cod]);
            Bitacora::registrar('Eliminar trámite', $cod . ' (' . $tipo . ')');
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }
}
