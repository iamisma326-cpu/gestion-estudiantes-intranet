<?php
/* MatriculasHandler.php — flujo Cero Filas completo (matriculas.js)
   GET    /matriculas[?semestre=&estado=&estudiante=]
   GET    /matriculas/{cod}
   GET    /matriculas/proponer?estudiante=E0001
   GET    /matriculas/restantes?semestre=&carrera=&turno=
   GET    /matriculas/en-tramite/{estudiante}/{semestre}
   POST   /matriculas                      → registrar (Sec/Admin, con pago previo)
   POST   /matriculas/iniciar-tramite      → estudiante inicia (En trámite)
   POST   /matriculas/{cod}/conformidad    → Sec: conformidad final (TRANSACCIÓN VACANTES)
   POST   /matriculas/{cod}/reservar       → Sec
   POST   /matriculas/{cod}/anular         → Sec
   PUT    /matriculas/{cod}                → Sec: actualizar (valida vacantes si pasa a Matriculado) */

final class MatriculasHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $id = $resto[0] ?? null;
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET' && $id === 'proponer')    return self::proponer();
        if ($metodo === 'GET' && $id === 'restantes')    return self::restantes();
        if ($metodo === 'GET' && $id === 'en-tramite')  return self::enTramite($resto[1] ?? '', $resto[2] ?? '');
        if ($metodo === 'GET' && $id === 'por-liberar')  return self::porLiberar();

        if ($metodo === 'POST' && $id === 'iniciar-tramite') return self::iniciarTramite();
        if ($metodo === 'POST' && $accion === 'conformidad')  return self::conformidad((string)$id);
        if ($metodo === 'POST' && $accion === 'reservar')     return self::reservar((string)$id);
        if ($metodo === 'POST' && $accion === 'anular')       return self::cambiarEstado((string)$id, 'Anulada');
        if ($metodo === 'POST' && $accion === 'liberar')      return self::liberar((string)$id);

        if ($metodo === 'GET' && $id) return self::obtener((string)$id);
        if ($metodo === 'GET')        return self::listar();
        if ($metodo === 'POST')       return self::registrar();
        if ($metodo === 'PUT' || $metodo === 'PATCH') return self::actualizar((string)$id);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- helpers de negocio (espejo de Matriculas) ---------- */

    public static function vigente(string $estudiante, string $semestre): ?array
    {
        return Database::fila(
            "SELECT * FROM matriculas WHERE estudiante=? AND semestre=? AND estado IN ('Matriculado','Reservada') LIMIT 1",
            [$estudiante, $semestre]
        );
    }

    public static function ocupadas(string $carrera, string $turno, string $semestre): int
    {
        return (int)Database::escalar(
            "SELECT COUNT(*) FROM matriculas WHERE semestre=? AND carrera=? AND turno=? AND estado='Matriculado'",
            [$semestre, $carrera, $turno]
        );
    }

    public static function vacanteTotal(string $carrera, string $turno, string $semestre): int
    {
        $t = Database::escalar(
            "SELECT total FROM vacantes WHERE semestre=? AND carrera=? AND turno=?",
            [$semestre, $carrera, $turno]
        );
        return $t === null ? 0 : (int)$t;
    }

    public static function restantesDe(string $carrera, string $turno, string $semestre): int
    {
        return max(0, self::vacanteTotal($carrera, $turno, $semestre) - self::ocupadas($carrera, $turno, $semestre));
    }

    public static function enTramiteDe(string $estudiante, string $semestre): ?array
    {
        return Database::fila(
            "SELECT * FROM matriculas WHERE estudiante=? AND semestre=? AND estado='En trámite' LIMIT 1",
            [$estudiante, $semestre]
        );
    }

    /* ---------- lecturas ---------- */

    private static function listar(): void
    {
        Auth::requiere();
        $where = [];
        $params = [];
        foreach (['semestre', 'estado', 'estudiante', 'carrera', 'turno', 'ciclo'] as $f) {
            if (isset($_GET[$f]) && $_GET[$f] !== '') {
                $where[] = Tablas::campo($f) . ' = ?';
                $params[] = $_GET[$f];
            }
        }
        $sql = 'SELECT * FROM matriculas' . ($where ? ' WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY codigo';
        Responder::lista(Tablas::filasAJs(Database::filas($sql, $params), 'matriculas'));
    }

    private static function obtener(string $cod): void
    {
        Auth::requiere();
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        $reg = Tablas::filaAJs($m, 'matriculas');
        $reg['estudianteDatos'] = Tablas::filaAJs(
            Database::fila('SELECT * FROM estudiantes WHERE codigo = ?', [$m['estudiante']]) ?? [],
            'estudiantes'
        );
        Responder::ok(['registro' => $reg]);
    }

    private static function proponer(): void
    {
        Auth::requiere();
        $cod = Validador::limpiar($_GET['estudiante'] ?? '');
        $anterior = Database::fila(
            'SELECT * FROM matriculas WHERE estudiante = ? ORDER BY semestre DESC LIMIT 1', [$cod]
        );
        if (!$anterior) {
            Responder::ok(['registro' => ['ciclo' => 'C1', 'condicion' => 'Ingresante', 'tipo' => 'TM1', 'turno' => 'M', 'carrera' => 'CEI']]);
        }
        $sigCiclo = $anterior['ciclo'] !== 'C6' ? 'C' . ((int)substr($anterior['ciclo'], 1) + 1) : 'C6';
        Responder::ok(['registro' => [
            'ciclo' => $sigCiclo,
            'condicion' => 'Promovido',
            'tipo' => 'TM1',
            'turno' => $anterior['turno'],
            'carrera' => $anterior['carrera'],
        ]]);
    }

    private static function restantes(): void
    {
        Auth::requiere();
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $carrera = Validador::limpiar($_GET['carrera'] ?? '');
        $turno = Validador::limpiar($_GET['turno'] ?? '');
        Responder::ok(['registro' => [
            'semestre' => $sem, 'carrera' => $carrera, 'turno' => $turno,
            'total' => self::vacanteTotal($carrera, $turno, $sem),
            'ocupadas' => self::ocupadas($carrera, $turno, $sem),
            'restantes' => self::restantesDe($carrera, $turno, $sem),
        ]]);
    }

    private static function enTramite(string $est, string $sem): void
    {
        Auth::requiere();
        $m = self::enTramiteDe($est, $sem ?: Semestre::activo() ?? '');
        Responder::ok(['registro' => $m ? Tablas::filaAJs($m, 'matriculas') : null]);
    }

    /* ---------- escrituras ---------- */

    /** Matriculas.registrar (matriculas.js:61-83) — Sec/Admin, exige pago previo */
    private static function registrar(): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeEditarMatriculas($u)) {
            Responder::error(['Su rol no permite registrar matrículas (solo Secretaría)'], 403);
        }
        $datos = Responder::cuerpo();
        $datos['estudiante'] = $datos['estudiante'] ?? '';
        $datos['semestre'] = $datos['semestre'] ?? '';

        /* validarPrecondiciones */
        $est = Database::fila('SELECT * FROM estudiantes WHERE codigo = ?', [$datos['estudiante']]);
        if (!$est) Responder::error(['El estudiante no existe']);
        $sem = Database::fila('SELECT * FROM semestres WHERE codigo = ?', [$datos['semestre']]);
        if (!$sem) Responder::error(['El semestre no existe']);
        $tienePago = Database::escalar(
            "SELECT COUNT(*) FROM pagos WHERE estudiante=? AND semestre=? AND tipo_pago='TPM'",
            [$datos['estudiante'], $datos['semestre']]
        );
        if ((int)$tienePago === 0) {
            Responder::error(['El estudiante no tiene pago de matrícula registrado en ' . $datos['semestre'] . '. Regístrelo en Pagos antes de matricular.']);
        }

        /* vigente */
        $estado = $datos['estado'] ?? 'Matriculado';
        if ($estado !== 'Anulada' && self::vigente($datos['estudiante'], $datos['semestre'])) {
            $v = self::vigente($datos['estudiante'], $datos['semestre']);
            Responder::error(['El estudiante ya tiene una matrícula vigente (' . $v['codigo'] . ') en ' . $datos['semestre'] . '. Anúlela o resérvela antes de crear otra.']);
        }
        if ($estado === 'Matriculado') {
            $rest = self::restantesDe($datos['carrera'] ?? '', $datos['turno'] ?? '', $datos['semestre']);
            if ($rest <= 0) {
                Responder::error(['No hay vacantes disponibles en ' . $datos['carrera'] . ' turno ' . $datos['turno'] .
                    ' (' . self::ocupadas($datos['carrera'], $datos['turno'], $datos['semestre']) . '/' . self::vacanteTotal($datos['carrera'], $datos['turno'], $datos['semestre']) . ' ocupadas)']);
            }
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::matricula($datos['semestre']);
            $st = $pdo->prepare(
                'INSERT INTO matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha, observaciones_cursos)
                 VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)'
            );
            $st->execute([
                $codigo, $datos['semestre'], $datos['estudiante'], $datos['carrera'], $datos['ciclo'],
                $datos['turno'], $datos['tipo'] ?? 'TM1', $datos['condicion'] ?? 'Ingresante',
                $estado, $estado === 'Matriculado' ? 'Matriculado' : null, 0, 0, date('Y-m-d'),
                $datos['observacionesCursos'] ?? '',
            ]);
            Bitacora::registrar('Registrar matrícula', $codigo . ' — ' . $datos['estudiante'] . ' (' . $datos['carrera'] . ', ' . $datos['ciclo'] . ', turno ' . $datos['turno'] . ')');
            $pdo->commit();
            $fila = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$codigo]);
            Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], 'matriculas')]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            /* 1062 en uq_mat_vigente = matrícula vigente duplicada */
            if (str_contains($e->getMessage(), '1062')) {
                Responder::error(['El estudiante ya tiene una matrícula vigente en ' . $datos['semestre'] . '.']);
            }
            throw $e;
        }
    }

    /** Matriculas.iniciarTramite (matriculas.js:90-119) — el estudiante inicia; NO consume vacante */
    private static function iniciarTramite(): void
    {
        $u = Auth::requiere();
        $cuerpo = Responder::cuerpo();

        /* estudiante: el de su sesión (o pasado por Sec/Admin) */
        $codEst = $cuerpo['estudiante'] ?? null;
        if ($codEst === null && $u['rol'] === 'Estudiante') {
            $codEst = Auth::estudianteDeUsuario($u);
        }
        if (!$codEst) Responder::error(['No se pudo determinar el estudiante']);
        if ($u['rol'] === 'Estudiante' && Auth::estudianteDeUsuario($u) !== $codEst) {
            Responder::prohibido();
        }

        $semCod = Semestre::activo();
        if (!$semCod) Responder::error(['No hay semestre activo']);

        /* PEI 2026-2031: solo DSI/GA/CON admiten nuevo ingreso. CEI/ADM siguen
           existiendo (ratificación de alumnos activos, historial, egresados)
           pero ya no reciben postulantes del próximo proceso de admisión. */
        $carrera = (string)($cuerpo['carrera'] ?? '');
        $condicion = (string)($cuerpo['condicion'] ?? 'Ingresante');
        if ($condicion === 'Ingresante' && $carrera !== '') {
            $admite = Database::fila(
                'SELECT admite_ingreso FROM carreras WHERE codigo = ?', [$carrera]
            );
            if (!$admite) Responder::error(['La carrera indicada no existe'], 404);
            if (!(int)$admite['admite_ingreso']) {
                /* la carrera vigente equivalente es la que la tiene como predecesora */
                $pre = Database::fila(
                    'SELECT codigo, nombre FROM carreras WHERE carrera_predecesora = ? LIMIT 1',
                    [$carrera]
                );
                Responder::error([
                    'La carrera ' . $carrera . ' ya no admite nuevo ingreso (malla antigua, PEI 2026-2031).'
                    . ($pre ? ' La carrera vigente equivalente es: ' . $pre['nombre'] . '.' : '')
                ], 409);
            }
        }

        $existente = Database::fila(
            "SELECT * FROM matriculas WHERE estudiante=? AND semestre=? AND estado <> 'Anulada' LIMIT 1",
            [$codEst, $semCod]
        );
        if ($existente) {
            Responder::error(['Ya tiene un trámite o matrícula en ' . $semCod . ' (' . $existente['codigo'] . ', ' . $existente['estado'] . ').']);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::matricula($semCod);
            $pdo->prepare(
                'INSERT INTO matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha, observaciones_cursos)
                 VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)'
            )->execute([
                $codigo, $semCod, $codEst, $cuerpo['carrera'] ?? '', $cuerpo['ciclo'] ?? '',
                $cuerpo['turno'] ?? '', $cuerpo['tipo'] ?? 'TM1', $cuerpo['condicion'] ?? 'Ingresante',
                'En trámite', 'Documentos pendientes', 0, 0, date('Y-m-d'), $cuerpo['observacionesCursos'] ?? '',
            ]);
            Bitacora::registrar('Iniciar trámite de matrícula', $codigo . ' — ' . $codEst);
            $pdo->commit();
            $fila = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$codigo]);
            Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], 'matriculas')]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            if (str_contains($e->getMessage(), '1062')) {
                Responder::error(['Ya tiene un trámite o matrícula en ' . $semCod . '.']);
            }
            throw $e;
        }
    }

    /** Matriculas.darConformidad (matriculas.js:130-148) — CONSUME VACANTE EN TRANSACCIÓN */
    private static function conformidad(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarTramites($u)) {
            Responder::error(['Su rol no permite dar conformidad (solo Secretaría)'], 403);
        }
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        if ($m['estado'] !== 'En trámite') Responder::error(['Solo se da conformidad a matrículas en trámite']);
        if (!(int)$m['voucher_ok'] || !(int)$m['foto_ok']) {
            Responder::error(['No se puede dar conformidad: faltan documentos aprobados (voucher/foto).']);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* FOR UPDATE sobre la fila de vacantes — evita sobreventa concurrente (B.5.1) */
            $st = $pdo->prepare("SELECT total FROM vacantes WHERE semestre=? AND carrera=? AND turno=? FOR UPDATE");
            $st->execute([$m['semestre'], $m['carrera'], $m['turno']]);
            $vac = $st->fetch(PDO::FETCH_ASSOC);
            $ocupadas = self::ocupadas($m['carrera'], $m['turno'], $m['semestre']);
            $total = $vac ? (int)$vac['total'] : 0;
            if ($ocupadas >= $total) {
                $pdo->rollBack();
                Responder::error(['No hay vacantes para activar esta matrícula (' . $ocupadas . '/' . $total . ' ocupadas)']);
            }
            $pdo->prepare(
                "UPDATE matriculas SET estado='Matriculado', etapa='Matriculado', fecha_conformidad=?, conformidad_cod=? WHERE codigo=?"
            )->execute([date('Y-m-d'), $u['codigo'], $cod]);
            Bitacora::registrar('Conformidad final de matrícula', $cod);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Notificaciones::crear($m['estudiante'], 'Matrícula finalizada',
            'Su matrícula ' . $cod . ' fue confirmada por Secretaría. Ya puede descargar su Ficha de Matrícula y solicitar su Carné de Medio Pasaje.');
        Responder::ok();
    }

    /** reservar/anular */
    private static function cambiarEstado(string $cod, string $nuevo): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeEditarMatriculas($u)) {
            Responder::error(['Su rol no permite modificar matrículas (solo Secretaría)'], 403);
        }
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        Database::ejecutar('UPDATE matriculas SET estado = ? WHERE codigo = ?', [$nuevo, $cod]);
        Bitacora::registrar('Actualizar matrícula', $cod . ' → ' . $nuevo);
        Responder::ok();
    }

    /** POST /{cod}/reservar — TUPA 4.8 (S/30) + RI Art. 38: máximo 4 ciclos
     *  consecutivos de reserva/licencia; al 5º el sistema rechaza. */
    private static function reservar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeEditarMatriculas($u)) {
            Responder::error(['Su rol no permite modificar matrículas (solo Secretaría)'], 403);
        }
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        if ($m['estado'] === 'Reservada') Responder::error(['La matrícula ya está reservada']);

        /* RI Art. 38: reservas/licencias consecutivas ≤ 4 ciclos */
        $consecutivas = (int)Database::escalar(
            "SELECT COUNT(*) FROM matriculas
              WHERE estudiante = ? AND estado = 'Reservada'
                AND semestre < ?
              AND semestre >= (
                SELECT COALESCE(MAX(x.semestre), '') FROM matriculas x
                  WHERE x.estudiante = matriculas.estudiante
                    AND x.estado IN ('Matriculado','Anulada')
                    AND x.semestre < matriculas.semestre
              )",
            [$m['estudiante'], $m['semestre']]
        );
        if ($consecutivas >= 4) {
            Responder::error(['El estudiante ya agotó el máximo de 4 ciclos consecutivos de reserva/licencia (RI Art. 38). Debe reingresar.'], 409);
        }

        Database::ejecutar("UPDATE matriculas SET estado='Reservada', tipo='TM6' WHERE codigo = ?", [$cod]);
        Bitacora::registrar('Reservar matrícula', $cod . ' — TUPA 4.8 (reserva ' . ((int)$consecutivas + 1) . '/4)');
        Notificaciones::crear($m['estudiante'], 'Matrícula reservada',
            'Su matrícula ' . $cod . ' quedó reservada. La reserva no puede exceder 4 ciclos consecutivos.');
        Responder::ok(['registro' => ['codigo' => $cod, 'estado' => 'Reservada', 'reservasConsecutivas' => $consecutivas + 1]]);
    }

    /** GET /matriculas/por-liberar — RI Art. 24 (modif. 2025): ingresantes con
     *  trámite En trámite > 20 días hábiles sin reserva pierden la vacante. */
    private static function porLiberar(): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $filas = Database::filas(
            "SELECT m.codigo, m.estudiante, m.semestre, m.carrera, m.turno, m.fecha,
                    p.apellidos, p.nombres, p.numero_documento AS dni,
                    GREATEST(0, DATEDIFF(CURDATE(), m.fecha)) AS dias_transcurridos
             FROM matriculas m
             JOIN estudiantes e ON e.codigo = m.estudiante
             JOIN personas p ON p.id = e.persona_id
             WHERE m.estado = 'En trámite'
               AND m.condicion = 'Ingresante'
               AND m.fecha < DATE_SUB(CURDATE(), INTERVAL 28 DAY)
             ORDER BY m.fecha ASC"
        );
        /* filtro fino en PHP: 20 días HÁBILES (sin fines de semana ni feriados) */
        $salida = [];
        foreach ($filas as $f) {
            if (self::diasHabiles((string)$f['fecha'], date('Y-m-d')) > 20) {
                $f['diasHabiles'] = self::diasHabiles((string)$f['fecha'], date('Y-m-d'));
                $salida[] = [
                    'codigo' => $f['codigo'], 'estudiante' => $f['estudiante'],
                    'nombre' => trim($f['apellidos'] . ', ' . $f['nombres']), 'dni' => $f['dni'],
                    'semestre' => $f['semestre'], 'carrera' => $f['carrera'], 'turno' => $f['turno'],
                    'fecha' => $f['fecha'], 'diasHabiles' => $f['diasHabiles'],
                ];
            }
        }
        Responder::lista($salida);
    }

    /** POST /{cod}/liberar — Art. 24: anula el trámite vencido y libera la
     *  vacante para el siguiente postulante por mérito. */
    private static function liberar(string $cod): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        if ($m['estado'] !== 'En trámite') Responder::error(['Solo se liberan trámites En trámite']);
        if (self::diasHabiles((string)$m['fecha'], date('Y-m-d')) <= 20) {
            Responder::error(['El trámite aún no cumple los 20 días hábiles del RI Art. 24']);
        }
        Database::ejecutar(
            "UPDATE matriculas SET estado='Anulada', etapa=NULL,
                    observaciones_cursos=CONCAT('Vacante liberada (RI Art. 24): ', COALESCE(observaciones_cursos,''))
              WHERE codigo = ?", [$cod]
        );
        Bitacora::registrar('Liberar vacante', $cod . ' — ingresante sin matricularse en 20 días hábiles (Art. 24)');
        Notificaciones::crear($m['estudiante'], 'Vacante liberada',
            'Su trámite de matrícula ' . $cod . ' fue anulado por vencimiento del plazo de 20 días hábiles (RI Art. 24).');
        Responder::ok();
    }

    /** días hábiles entre dos fechas (excluye sáb/dom y tabla feriados) —
     *  misma lógica que fecha_limite_tupa() en la BD. */
    public static function diasHabiles(string $desde, string $hasta): int
    {
        $n = 0;
        $d = strtotime($desde);
        $fin = strtotime($hasta);
        $feriados = [];
        $filas = Database::filas('SELECT fecha FROM feriados');
        foreach ($filas as $f) $feriados[date('Y-m-d', strtotime((string)$f['fecha']))] = true;
        while ($d < $fin) {
            $dia = (int)date('N', $d);
            $iso = date('Y-m-d', $d);
            if ($dia < 6 && !isset($feriados[$iso])) $n++;
            $d = strtotime('+1 day', $d);
        }
        return $n;
    }

    /** PUT general (Sec/Admin) — valida vacantes al pasar a Matriculado (matriculas.js:161-178) */
    private static function actualizar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeEditarMatriculas($u)) {
            Responder::error(['Su rol no permite modificar matrículas (solo Secretaría)'], 403);
        }
        $m = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        if (!$m) Responder::error(['Matrícula no encontrada'], 404);
        $datos = Responder::cuerpo();

        if (($datos['estado'] ?? '') === 'Matriculado' && $m['estado'] !== 'Matriculado') {
            if (self::restantesDe($m['carrera'], $m['turno'], $m['semestre']) <= 0) {
                Responder::error(['No hay vacantes para activar esta matrícula']);
            }
        }
        $sets = [];
        $vals = [];
        $mapaCampos = [
            'estado' => 'estado', 'etapa' => 'etapa', 'turno' => 'turno', 'turnoOrigen' => 'turno_origen',
            'voucherOk' => 'voucher_ok', 'fotoOk' => 'foto_ok', 'observacionesCursos' => 'observaciones_cursos',
            'carrera' => 'carrera', 'ciclo' => 'ciclo', 'tipo' => 'tipo', 'condicion' => 'condicion',
        ];
        foreach ($mapaCampos as $jsN => $col) {
            if (array_key_exists($jsN, $datos)) {
                $v = $datos[$jsN];
                $sets[] = "`$col` = ?";
                $vals[] = is_bool($v) ? (int)$v : $v;
            }
        }
        if ($sets) {
            $vals[] = $cod;
            Database::ejecutar('UPDATE matriculas SET ' . implode(', ', $sets) . ' WHERE codigo = ?', $vals);
        }
        $transicion = isset($datos['estado']) ? ' → ' . $datos['estado'] : '';
        Bitacora::registrar('Actualizar matrícula', $cod . $transicion);
        $fila = Database::fila('SELECT * FROM matriculas WHERE codigo = ?', [$cod]);
        Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], 'matriculas')]);
    }
}
