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
        $sql = "SELECT $select FROM `$tabla`" . ($where ? ' WHERE ' . implode(' AND ', $where) : '');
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

        $tabla = Tablas::tabla($entidad);
        $idCampo = Tablas::defId($entidad);
        $def = Validador::def($entidad);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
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
                $cols[] = '`' . Tablas::campo($k) . '`';
                $vals[] = self::valorSql($v);
                $ph[] = '?';
            }
            $sql = "INSERT INTO `$tabla` (" . implode(',', $cols) . ") VALUES (" . implode(',', $ph) . ")";
            $st = $pdo->prepare($sql);
            foreach ($vals as $i => $v) $st->bindValue($i + 1, $v);
            $st->execute();
            $id = (string)$datos[$idCampo];
            Bitacora::registrar('Registrar ' . self::etiqueta($entidad), (string)$id);
            $pdo->commit();

            $fila = Database::fila("SELECT * FROM `$tabla` WHERE `$idCampo` = ?", [$id]);
            Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], $entidad)]);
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

        $fila = Database::fila("SELECT * FROM `$tabla` WHERE `$idCampo` = ?", [$id]);
        if (!$fila) Responder::error(['Registro no encontrado'], 404);

        $datos = self::preparar($entidad, $datos, $id);
        $res = Validador::validar($entidad, array_merge(Tablas::filaAJs($fila, $entidad), $datos), $id);
        if (!$res['ok']) Responder::error($res['errores']);

        /* regla especial: activar semestre desactiva los demás (B.5.5) */
        if ($entidad === 'semestres' && !empty($datos['activo'])) {
            Database::ejecutar("UPDATE semestres SET activo = 0 WHERE activo = 1 AND codigo <> ?", [$id]);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $sets = [];
            $vals = [];
            foreach ($datos as $k => $v) {
                if ($k === 'creado' || $k === 'actualizado' || $k === Tablas::defId($entidad)) continue;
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
            $fila = Database::fila("SELECT * FROM `$tabla` WHERE `$idCampo` = ?", [$id]);
            Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], $entidad)]);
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
