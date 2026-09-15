<?php
/* EntidadesHandler.php — CRUD genérico sobre tablas con la misma semántica que Store:
   GET /api/{entidad}[?filtros]  → {ok, registros:[...]}
   POST /api/{entidad}           → insertar (Validador + código auto)
   PUT /api/{entidad}/{id}       → actualizar
   DELETE /api/{entidad}/{id}     → eliminar
   Contrato respuesta: igual que Store.insertar/actualizar → {ok, registro} | {ok:false, errores} */

final class EntidadesHandler
{
    /** roles permitidos por entidad para escritura (espejo de menú por rol del sistema) */
    private static array $escrituraRoles = [
        'usuarios'            => ['Administrador'],
        'carreras'            => ['Administrador', 'Secretaría'],
        'turnos'              => ['Administrador', 'Secretaría'],
        'ciclos'              => ['Administrador', 'Secretaría'],
        'semestres'           => ['Administrador'],
        'conceptosPago'        => ['Administrador', 'Secretaría'],
        'tiposMatricula'       => ['Administrador', 'Secretaría'],
        'docentes'            => ['Administrador', 'Secretaría'],
        'unidadesDidacticas'  => ['Administrador', 'Secretaría'],
        'horarios'            => ['Administrador', 'Secretaría'],
        'vacantes'            => ['Administrador', 'Secretaría'],
        'encuestas'           => ['Administrador', 'Secretaría'],
        'notificaciones'      => ['Administrador', 'Secretaría'],
        'bitacora'            => ['Administrador'],           // solo lectura igualmente
    ];

    public static function manejar(string $entidad, string $metodo, array $resto): void
    {
        switch ($metodo) {
            case 'GET':
                self::listar($entidad, $_GET);
                break;
            case 'POST':
                self::insertar($entidad, Responder::cuerpo());
                break;
            case 'PUT':
            case 'PATCH':
                self::actualizar($entidad, $resto[0] ?? '', Responder::cuerpo());
                break;
            case 'DELETE':
                self::eliminar($entidad, $resto[0] ?? '');
                break;
            default:
                Responder::error(['Método no soportado'], 405);
        }
    }

    /* ---------- lectura: cualquier usuario con sesión ---------- */
    public static function listar(string $entidad, array $qs): void
    {
        Auth::requiere();
        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::defId($entidad);

        /* filtros whitelisted por entidad (columnas reales) */
        $filtrable = self::columnasFiltrables($entidad);
        $where = [];
        $params = [];
        foreach ($qs as $k => $v) {
            if ($k === 'q' || $k === 'activo' || in_array($k, $filtrable, true)) {
                $col = Tablas::campo($k);
                if ($k === 'q') continue;             // búsqueda texto se maneja abajo
                if (in_array($k, ['activo', 'voucherEstado', 'leida'], true)) {
                    $where[] = "`$col` = ?";
                    $params[] = $v;
                } else {
                    $where[] = "`$col` = ?";
                    $params[] = $v;
                }
            }
        }
        /* búsqueda textual q (solo estudiantes por ahora — misma semántica que vistas) */
        $select = $entidad === 'usuarios'
            ? "codigo, usuario, rol, nombre, estado, creado, actualizado"   /* sin clave_hash */
            : '*';
        /* 3NF: entidades aplanadas vía JOIN (personas / tipos_pago) */
        $from = '`' . $tabla . '`';
        if ($entidad === 'estudiantes') {
            $select = "e.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.fecha_nac, p.sexo, p.direccion, p.distrito, p.telefono, p.correo";
            $from = "estudiantes e JOIN personas p ON p.id = e.persona_id";
        } elseif ($entidad === 'docentes') {
            $select = "d.*, p.nombres AS nombre, p.apellidos AS apellido, p.correo AS email, p.telefono";
            $from = "docentes d JOIN personas p ON p.id = d.persona_id";
        } elseif ($entidad === 'conceptosPago') {
            $select = "cp.*, tp.nombre AS tipo";
            $from = "conceptos_pago cp JOIN tipos_pago tp ON tp.codigo = cp.tipo_pago";
        } elseif ($entidad === 'tiposTramite') {
            /* ficha TUPA aplanada: precio del concepto + requisitos embebidos */
            $select = "tt.*, cp.nombre AS concepto_nombre, cp.monto AS concepto_monto";
            $from = "tipos_tramite tt LEFT JOIN conceptos_pago cp ON cp.codigo = tt.concepto_pago";
        } elseif ($entidad === 'evaluaciones') {
            $select = "ev.*, u.usuario AS creado_por";
            $from = "evaluaciones ev LEFT JOIN usuarios u ON u.codigo = ev.creado_por_cod";
        } elseif ($entidad === 'autoAsistenciaVentanas') {
            $select = "v.*, u.usuario AS creado_por";
            $from = "auto_asistencia_ventanas v LEFT JOIN usuarios u ON u.codigo = v.creado_por_cod";
        } elseif ($entidad === 'equipos') {
            $select = "eq.*, te.nombre AS tipoNombre, lb.nombre AS labNombre";
            $from = "equipos eq LEFT JOIN tipos_equipo te ON te.codigo = eq.tipo_equipo LEFT JOIN laboratorios lb ON lb.codigo = eq.laboratorio";
        } elseif ($entidad === 'practicantes') {
            $select = "pr.*, pe.apellidos, pe.nombres, pe.numero_documento AS dni, pe.correo, pe.telefono";
            $from = "practicantes pr JOIN personas pe ON pe.id = pr.persona_id";
        } elseif ($entidad === 'mantenimientos') {
            $select = "m.*, u.nombre AS realizadoPor";
            $from = "mantenimientos m LEFT JOIN usuarios u ON u.codigo = m.realizado_cod";
        }
        $sql = "SELECT $select FROM $from" . ($where ? ' WHERE ' . implode(' AND ', $where) : '');
        $sql .= " ORDER BY `$idCampo` ASC";
        $filas = Database::filas($sql, $params);
        Responder::lista(Tablas::filasAJs($filas, $entidad));
    }

    private static function columnasFiltrables(string $entidad): array
    {
        $mapa = [
            'semestres'          => ['activo'],
            'unidadesDidacticas' => ['carrera', 'ciclo', 'estado'],
            'horarios'           => ['unidad', 'carrera', 'ciclo', 'turno', 'docente'],
            'vacantes'           => ['semestre', 'carrera', 'turno'],
            'notificaciones'     => ['destinatario', 'leida'],
        ];
        return $mapa[$entidad] ?? [];
    }

    /* ---------- escritura ---------- */
    public static function insertar(string $entidad, array $datos): void
    {
        $u = Auth::requiere();
        $roles = self::$escrituraRoles[$entidad] ?? null;
        if ($roles !== null && !Auth::esRol($u, ...$roles)) {
            Responder::prohibido('Su rol no permite modificar este catálogo');
        }

        /* usuarios: convertir clave → clave_hash bcrypt */
        $datos = self::preparar($entidad, $datos, null);

        $res = Validador::validar($entidad, $datos);
        if (!$res['ok']) Responder::error($res['errores']);
        if ($entidad === 'conceptosPago') $datos = self::traducirTipoPago($datos);

        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::defId($entidad);
        $def = Validador::def($entidad);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* 3NF: entidades con datos personales → persona primero */
            $personaId = self::insertarPersonaSiAplica($entidad, $datos);

            /* código autogenerado si la entidad no usa PK manual y falta */
            $tienePkManual = false;
            foreach ($def['campos'] as $c) if (!empty($c['pk'])) $tienePkManual = true;
            if (!$tienePkManual && Validador::limpiar($datos[$idCampo] ?? '') === '') {
                $datos[$idCampo] = Codigos::siguiente($entidad);
            }
            $cols = [];
            $vals = [];
            $ph = [];
            foreach ($datos as $k => $v) {
                if ($k === 'creado' || $k === 'actualizado') continue;
                if (self::esCampoPersona($entidad, $k)) continue;   /* ya vive en personas */
                $cols[] = '`' . Tablas::campo($k) . '`';
                $vals[] = self::valorSql($v);
                $ph[] = '?';
            }
            if ($personaId !== null) {
                $cols[] = '`persona_id`';
                $vals[] = $personaId;
                $ph[] = '?';
            }
            $sql = "INSERT INTO `$tabla` (" . implode(',', $cols) . ") VALUES (" . implode(',', $ph) . ")";
            $st = $pdo->prepare($sql);
            foreach ($vals as $i => $v) $st->bindValue($i + 1, $v);
            $st->execute();
            $id = (string)$datos[$idCampo];
            Bitacora::registrar('Registrar ' . self::etiqueta($entidad), $id);
            $pdo->commit();

            $fila = self::leerRegistro($entidad, $id);
            Responder::ok(['registro' => $fila]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            self::traducirErrorSql($e, $entidad);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    public static function actualizar(string $entidad, string $id, array $datos): void
    {
        $u = Auth::requiere();
        $roles = self::$escrituraRoles[$entidad] ?? null;
        if ($roles !== null && !Auth::esRol($u, ...$roles)) {
            Responder::prohibido('Su rol no permite modificar este catálogo');
        }
        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::defId($entidad);

        $fila = Database::fila(self::sqlLeer($entidad) . " WHERE `$idCampo` = ?", [$id]);
        if (!$fila) Responder::error(['Registro no encontrado'], 404);

        $datos = self::preparar($entidad, $datos, $id);
        $res = Validador::validar($entidad, array_merge(Tablas::filaAJs($fila, $entidad), $datos), $id);
        if (!$res['ok']) Responder::error($res['errores']);
        if ($entidad === 'conceptosPago') $datos = self::traducirTipoPago($datos);

        /* regla especial: activar semestre desactiva los demás (B.5.5) */
        if ($entidad === 'semestres' && !empty($datos['activo'])) {
            Database::ejecutar("UPDATE semestres SET activo = 0 WHERE activo = 1 AND codigo <> ?", [$id]);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* 3NF: actualizar datos personales en personas */
            self::actualizarPersonaSiAplica($entidad, $id, $datos);
            $sets = [];
            $vals = [];
            foreach ($datos as $k => $v) {
                if ($k === 'creado' || $k === 'actualizado' || $k === Tablas::defId($entidad)) continue;
                if (self::esCampoPersona($entidad, $k)) continue;   /* ya se actualizó en personas */
                $sets[] = '`' . Tablas::campo($k) . '` = ?';
                $vals[] = self::valorSql($v);
            }
            if ($sets) {
                $vals[] = $id;
                $sql = "UPDATE `$tabla` SET " . implode(', ', $sets) . " WHERE `$idCampo` = ?";
                $pdo->prepare($sql)->execute($vals);
            }
            /* N:M preRequisitos de unidadesDidacticas */
            if ($entidad === 'unidadesDidacticas' && array_key_exists('preRequisitos', $datos)) {
                $pdo->prepare("DELETE FROM unidades_prerequisitos WHERE unidad = ?")->execute([$id]);
                foreach ((array)$datos['preRequisitos'] as $pre) {
                    $pdo->prepare("INSERT INTO unidades_prerequisitos (unidad, prerequisito) VALUES (?, ?)")
                        ->execute([$id, $pre]);
                }
            }
            Bitacora::registrar('Actualizar ' . self::etiqueta($entidad), $id);
            $pdo->commit();
            $fila = self::leerRegistro($entidad, $id);
            Responder::ok(['registro' => $fila]);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            self::traducirErrorSql($e, $entidad);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    public static function eliminar(string $entidad, string $id): void
    {
        $u = Auth::requiere();
        $roles = self::$escrituraRoles[$entidad] ?? null;
        if ($roles !== null && !Auth::esRol($u, ...$roles)) {
            Responder::prohibido('Su rol no permite modificar este catálogo');
        }
        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::defId($entidad);
        $n = Database::ejecutar("DELETE FROM `$tabla` WHERE `$idCampo` = ?", [$id]);
        if ($n === 0) Responder::error(['Registro no encontrado'], 404);
        Bitacora::registrar('Eliminar ' . self::etiqueta($entidad), $id);
        Responder::ok();
    }

    /* ---------- helpers ---------- */

    /** transformaciones previas por entidad (hash de claves, defaults) */
    private static function preparar(string $entidad, array $datos, ?string $id): array
    {
        if ($entidad === 'usuarios' && isset($datos['clave']) && $datos['clave'] !== '') {
            $datos['claveHash'] = password_hash((string)$datos['clave'], PASSWORD_DEFAULT);
            unset($datos['clave']);
        }
        return $datos;
    }

    /** 3NF conceptosPago: 'tipo' legible (validado) → columna tipo_pago (código) */
    private static function traducirTipoPago(array $datos): array
    {
        if (!isset($datos['tipo'])) return $datos;
        $tp = Database::escalar('SELECT codigo FROM tipos_pago WHERE nombre = ?', [(string)$datos['tipo']]);
        if (!$tp) Responder::error(['Tipo de pago no válido']);
        $datos['tipoPago'] = $tp;
        unset($datos['tipo']);
        return $datos;
    }

    private static function valorSql($v)
    {
        if (is_bool($v)) return $v ? 1 : 0;
        if (is_array($v)) return json_encode($v, JSON_UNESCAPED_UNICODE);
        return $v;
    }

    private static function etiqueta(string $entidad): string
    {
        $mapa = [
            'usuarios' => 'usuario', 'carreras' => 'carrera', 'turnos' => 'turno',
            'ciclos' => 'ciclo', 'semestres' => 'semestre', 'conceptosPago' => 'concepto de pago',
            'tiposMatricula' => 'tipo de matrícula', 'docentes' => 'docente',
            'unidadesDidacticas' => 'unidad didáctica', 'horarios' => 'horario',
            'vacantes' => 'vacantes', 'encuestas' => 'encuesta',
        ];
        return $mapa[$entidad] ?? $entidad;
    }

    /* ---------- helpers 3NF (personas) ---------- */

    /** entidades con datos personales en tabla personas */
    private static function tienePersona(string $entidad): bool
    {
        return in_array($entidad, ['estudiantes', 'docentes'], true);
    }

    /** campos del payload que viven en personas, no en la tabla propia */
    private static function esCampoPersona(string $entidad, string $campo): bool
    {
        if (!self::tienePersona($entidad)) return false;
        $mapa = [
            'apellidos', 'nombres', 'dni', 'fechaNac', 'sexo', 'direccion',
            'distrito', 'telefono', 'correo', 'nombre', 'apellido', 'email',
        ];
        return in_array($campo, $mapa, true);
    }

    /** INSERT en personas con los datos personales; devuelve persona_id (null si no aplica) */
    private static function insertarPersonaSiAplica(string $entidad, array $datos): ?int
    {
        if (!self::tienePersona($entidad)) return null;

        if ($entidad === 'estudiantes') {
            $doc = Validador::limpiar($datos['dni'] ?? '');
            $tipoDoc = 'DNI';
        } else {   /* docentes: sin DNI → email como documento provisional */
            $doc = Validador::limpiar($datos['email'] ?? '');
            $tipoDoc = 'Email';
        }
        $existe = (int)Database::escalar(
            "SELECT id FROM personas WHERE tipo_documento = ? AND numero_documento = ?",
            [$tipoDoc, $doc]
        );
        if ($existe > 0) {
            Responder::error([$entidad === 'estudiantes' ? 'El DNI ya está registrado' : 'El email ya está registrado']);
        }
        $pdo = Database::pdo();
        $st = $pdo->prepare(
            "INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres, sexo, fecha_nac, direccion, distrito, telefono, correo)
             VALUES (?,?,?,?,?,?,?,?,?,?)"
        );
        $st->execute([
            $tipoDoc, $doc,
            Validador::limpiar($datos['apellidos'] ?? $datos['apellido'] ?? ''),
            Validador::limpiar($datos['nombres'] ?? $datos['nombre'] ?? ''),
            Validador::limpiar($datos['sexo'] ?? '') ?: null,
            !empty($datos['fechaNac']) ? $datos['fechaNac'] : null,
            Validador::limpiar($datos['direccion'] ?? '') ?: null,
            Validador::limpiar($datos['distrito'] ?? '') ?: null,
            Validador::limpiar($datos['telefono'] ?? '') ?: null,
            Validador::limpiar($datos['correo'] ?? $datos['email'] ?? '') ?: null,
        ]);
        return (int)$pdo->lastInsertId();
    }

    /** UPDATE de los datos personales en personas */
    private static function actualizarPersonaSiAplica(string $entidad, string $id, array $datos): void
    {
        if (!self::tienePersona($entidad)) return;
        $hayPersona = array_filter(array_keys($datos), fn($k) => self::esCampoPersona($entidad, $k));
        if (!$hayPersona) return;

        $tabla = Tablas::tabla($entidad);
        $pid = (int)Database::escalar("SELECT persona_id FROM `$tabla` WHERE codigo = ?", [$id]);

        $sets = []; $params = [];
        $mapaSql = [
            'apellidos' => 'apellidos', 'nombres' => 'nombres', 'dni' => 'numero_documento',
            'fechaNac' => 'fecha_nac', 'sexo' => 'sexo', 'direccion' => 'direccion',
            'distrito' => 'distrito', 'telefono' => 'telefono', 'correo' => 'correo',
            'nombre' => 'nombres', 'apellido' => 'apellidos', 'email' => 'correo',
        ];
        foreach ($datos as $k => $v) {
            if (!isset($mapaSql[$k]) || !in_array($k, $hayPersona, true)) continue;
            $sets[] = "`{$mapaSql[$k]}` = ?";
            $params[] = self::valorSql($v);
        }
        if ($sets) {
            $params[] = $pid;
            Database::ejecutar("UPDATE personas SET " . implode(', ', $sets) . " WHERE id = ?", $params);
        }
    }

    /** SELECT con JOIN a personas (lee la fila "aplanada" como la UI espera) */
    private static function sqlLeer(string $entidad): string
    {
        if ($entidad === 'conceptosPago') {
            return "SELECT cp.*, tp.nombre AS tipo FROM conceptos_pago cp JOIN tipos_pago tp ON tp.codigo = cp.tipo_pago";
        }
        if (!self::tienePersona($entidad)) return "SELECT * FROM `" . Tablas::tabla($entidad) . "`";
        if ($entidad === 'estudiantes') {
            return "SELECT e.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.fecha_nac,
                           p.sexo, p.direccion, p.distrito, p.telefono, p.correo
                    FROM estudiantes e JOIN personas p ON p.id = e.persona_id";
        }
        return "SELECT d.*, p.nombres AS nombre, p.apellidos AS apellido, p.correo AS email, p.telefono
                FROM docentes d JOIN personas p ON p.id = d.persona_id";
    }

    /** fila aplanada → formato JS (compat UI) */
    private static function leerRegistro(string $entidad, string $id): array
    {
        $fila = Database::fila(self::sqlLeer($entidad) . " WHERE `" . Tablas::defId($entidad) . "` = ?", [$id]);
        return Tablas::filaAJs($fila ?? [], $entidad);
    }

    /** traduce errores SQL (duplicados, FK) a los mensajes que el Store producía */
    private static function traducirErrorSql(PDOException $e, string $entidad): void
    {
        $msg = $e->getMessage();
        if (str_contains($msg, '1062')) {
            /* Duplicate entry */
            if (preg_match("/Duplicate entry '([^']*)' for key '([^']*)'/", $msg, $m)) {
                Responder::error(['El código ' . $m[1] . ' ya existe']);
            }
            Responder::error(['El registro ya existe (valor duplicado)']);
        }
        if (str_contains($msg, '1452')) {
            Responder::error(['Hay referencias a registros que no existen (FK). Revise los campos de catálogo.']);
        }
        if (str_contains($msg, '1451')) {
            Responder::error(['No se puede eliminar: hay registros relacionados.']);
        }
        throw $e;
    }
}
