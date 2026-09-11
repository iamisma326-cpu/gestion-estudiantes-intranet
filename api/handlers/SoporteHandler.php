<?php
/* SoporteHandler.php — módulo de soporte técnico (inspirado en labcontrol, adaptado 3NF)
   Roles: Soporte (dueño) + Admin. Practicante: solo lectura de inventario.
   Rutas:
   GET    /soporte/laboratorios | /soporte/equipos | /soporte/practicantes | /soporte/mantenimientos
   POST   /soporte/laboratorios | /soporte/equipos | /soporte/practicantes | /soporte/mantenimientos
   PUT    /soporte/{entidad}/{cod} | DELETE /soporte/{entidad}/{cod}
   GET    /soporte/panel          → resumen (dashboard soporte) */

final class SoporteHandler
{
    /** entidades CRUD del módulo → [tabla, requierePersona] */
    private static array $entidades = [
        'laboratorios'   => ['laboratorios', false],
        'tiposEquipo'    => ['tipos_equipo', false],
        'equipos'        => ['equipos', false],
        'mantenimientos' => ['mantenimientos', false],
        'practicantes'   => ['practicantes', true],
    ];

    public static function manejar(string $metodo, array $resto)
    {
        $u = Auth::requiere();
        $entidad = $resto[0] ?? '';
        if (!isset(self::$entidades[$entidad])) {
            if ($entidad === 'panel') return self::panel();
            Responder::error(['Recurso de soporte no válido: ' . $entidad], 404);
        }
        [$tabla, $conPersona] = self::$entidades[$entidad];

        /* lectura: cualquier usuario autenticado (estudiantes ven inventario para reservar) */
        if ($metodo === 'GET') return self::listar($entidad, $tabla, $conPersona);

        /* escritura: solo Soporte/Admin */
        if (!Auth::puedeGestionarSoporte($u)) {
            Responder::prohibido('Su rol no permite gestionar el módulo de soporte');
        }
        $id = $resto[1] ?? '';
        if ($metodo === 'POST' && $id === '')  return self::insertar($entidad, $tabla, $conPersona);
        if (($metodo === 'PUT' || $metodo === 'PATCH') && $id !== '') return self::actualizar($entidad, $tabla, $conPersona, $id);
        if ($metodo === 'DELETE' && $id !== '') return self::eliminar($entidad, $tabla, $id);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- lecturas (JOIN aplanado como el resto del sistema) ---------- */

    private static function listar(string $entidad, string $tabla, bool $conPersona): void
    {
        switch ($entidad) {
            case 'laboratorios':
                $sql = "SELECT l.*, u.usuario AS responsable FROM laboratorios l LEFT JOIN usuarios u ON u.codigo = l.responsable_cod ORDER BY l.codigo";
                break;
            case 'equipos':
                $sql = "SELECT e.*, te.nombre AS tipo_nombre, l.nombre AS lab_nombre
                        FROM equipos e
                        JOIN tipos_equipo te ON te.codigo = e.tipo_equipo
                        LEFT JOIN laboratorios l ON l.codigo = e.laboratorio
                        ORDER BY e.codigo";
                break;
            case 'mantenimientos':
                $sql = "SELECT m.*, u.usuario AS realizado_por, e.nombre AS equipo_nombre
                        FROM mantenimientos m
                        JOIN equipos e ON e.codigo = m.equipo
                        LEFT JOIN usuarios u ON u.codigo = m.realizado_cod
                        ORDER BY m.fecha DESC, m.codigo";
                break;
            case 'practicantes':
                $sql = "SELECT pr.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.correo, p.telefono,
                               u.usuario AS supervisor
                        FROM practicantes pr
                        JOIN personas p ON p.id = pr.persona_id
                        LEFT JOIN usuarios u ON u.codigo = pr.supervisor_cod
                        ORDER BY pr.codigo";
                break;
            default:
                $sql = "SELECT * FROM `$tabla` ORDER BY codigo";
        }
        Responder::lista(Tablas::filasAJs(Database::filas($sql), $entidad));
    }

    /* ---------- panel de soporte (dashboard) ---------- */

    private static function panel(): void
    {
        $u = Auth::requiere();
        $esSoporte = Auth::puedeGestionarIncidencias($u);
        $salida = [
            'equipos_total'     => (int)Database::escalar("SELECT COUNT(*) FROM equipos"),
            'equipos_operativos'=> (int)Database::escalar("SELECT COUNT(*) FROM equipos WHERE estado = 'Operativo'"),
            'laptops_disponibles' => (int)Database::escalar("SELECT COUNT(*) FROM equipos WHERE es_prestable = 1 AND estado = 'Operativo'"),
            'reservas_pendientes' => (int)Database::escalar("SELECT COUNT(*) FROM reservas_equipos WHERE estado = 'Pendiente'"),
            'incidencias_abiertas' => (int)Database::escalar("SELECT COUNT(*) FROM incidencias WHERE estado IN ('Reportada','En atención')"),
            'practicantes_activos' => (int)Database::escalar("SELECT COUNT(*) FROM practicantes WHERE estado = 'Activo'"),
            'proyectos_pendientes' => (int)Database::escalar("SELECT COUNT(*) FROM proyectos WHERE estado = 'Pendiente'"),
        ];
        if ($esSoporte) {
            $salida['mis_incidencias'] = (int)Database::escalar(
                "SELECT COUNT(*) FROM incidencias WHERE asignado_cod = ? AND estado IN ('Reportada','En atención')", [$u['codigo']]
            );
        }
        Responder::ok(['registro' => $salida]);
    }

    /* ---------- escrituras ---------- */

    private static function insertar(string $entidad, string $tabla, bool $conPersona): void
    {
        $u = Auth::requiere();
        $datos = Responder::cuerpo();
        $res = Validador::validar($entidad, $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $personaId = null;
            $usuarioCod = null;
            if ($conPersona) {
                /* practicante = persona + usuario(rol Practicante) + fila de rol — 3NF */
                $personaId = self::crearPersona($datos);
                $usuarioCod = self::crearUsuarioPracticante($personaId, $datos);
                $datos['supervisor'] = $datos['supervisor'] ?? $u['codigo'];
            }
            $codigo = self::insertarFila($entidad, $tabla, $datos, $personaId, $usuarioCod, $u);
            Bitacora::registrar('Registrar ' . self::etiqueta($entidad), $codigo);
            $pdo->commit();
            self::responderRegistro($entidad, $tabla, $codigo);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            self::traducirError($e);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    private static function actualizar(string $entidad, string $tabla, bool $conPersona, string $id): void
    {
        $datos = Responder::cuerpo();
        $fila = Database::fila(self::sqlFila($entidad, $tabla) . " WHERE t.codigo = ?", [$id]);
        if (!$fila) Responder::error(['Registro no encontrado'], 404);
        $res = Validador::validar($entidad, array_merge(Tablas::filaAJs($fila, $entidad), $datos), $id);
        if (!$res['ok']) Responder::error($res['errores']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            if ($conPersona) self::actualizarPersonaPracticante($id, $datos);
            self::actualizarFila($entidad, $tabla, $datos, $id);
            Bitacora::registrar('Actualizar ' . self::etiqueta($entidad), $id);
            $pdo->commit();
            self::responderRegistro($entidad, $tabla, $id);
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            self::traducirError($e);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    private static function eliminar(string $entidad, string $tabla, string $id): void
    {
        $n = Database::ejecutar("DELETE FROM `$tabla` WHERE codigo = ?", [$id]);
        if ($n === 0) Responder::error(['Registro no encontrado'], 404);
        Bitacora::registrar('Eliminar ' . self::etiqueta($entidad), $id);
        Responder::ok();
    }

    /* ---------- helpers 3NF (persona/usuario del practicante) ---------- */

    private static function crearPersona(array $datos): int
    {
        $doc = Validador::limpiar($datos['dni'] ?? '');
        $existe = (int)Database::escalar("SELECT id FROM personas WHERE tipo_documento='DNI' AND numero_documento = ?", [$doc]);
        if ($existe > 0) return $existe;   /* 3NF: la persona ya existe (p.ej. es estudiante) */
        $pdo = Database::pdo();
        $pdo->prepare("INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres, telefono, correo) VALUES ('DNI', ?, ?, ?, ?, ?)")
            ->execute([
                $doc,
                Validador::limpiar($datos['apellidos'] ?? ''),
                Validador::limpiar($datos['nombres'] ?? ''),
                Validador::limpiar($datos['telefono'] ?? '') ?: null,
                Validador::limpiar($datos['correo'] ?? '') ?: null,
            ]);
        return (int)$pdo->lastInsertId();
    }

    private static function crearUsuarioPracticante(int $personaId, array $datos): string
    {
        $doc = Validador::limpiar($datos['dni'] ?? '');
        $existe = Database::fila("SELECT * FROM usuarios WHERE usuario = ?", [$doc]);
        if ($existe) {
            /* ya tiene login (p.ej. como Estudiante) → solo re-asignar rol */
            Database::ejecutar("UPDATE usuarios SET rol='Practicante' WHERE codigo = ?", [$existe['codigo']]);
            return $existe['codigo'];
        }
        $codigo = 'U' . str_pad((string)((int)Database::escalar("SELECT COUNT(*) FROM usuarios") + 1), 3, '0', STR_PAD_LEFT);
        $clave = Validador::limpiar($datos['dni'] ?? '') ?: 'temporal123';
        $pdo = Database::pdo();
        $pdo->prepare("INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado) VALUES (?,?,?,?,?,?,?)")
            ->execute([$codigo, $personaId, $doc, password_hash($clave, PASSWORD_DEFAULT), 'Practicante',
                       trim(Validador::limpiar($datos['nombres'] ?? '') . ' ' . Validador::limpiar($datos['apellidos'] ?? '')), 'Activo']);
        return $codigo;
    }

    private static function actualizarPersonaPracticante(string $id, array $datos): void
    {
        $pid = (int)Database::escalar("SELECT persona_id FROM practicantes WHERE codigo = ?", [$id]);
        $sets = []; $params = [];
        foreach ([['apellidos','apellidos'],['nombres','nombres'],['telefono','telefono'],['correo','correo']] as [$campoJs, $col]) {
            if (isset($datos[$campoJs])) { $sets[] = "$col = ?"; $params[] = Validador::limpiar($datos[$campoJs]) ?: null; }
        }
        if ($sets) {
            $params[] = $pid;
            Database::ejecutar("UPDATE personas SET " . implode(', ', $sets) . " WHERE id = ?", $params);
        }
    }

    /* ---------- SQL por entidad ---------- */

    private static function sqlFila(string $entidad, string $tabla): string
    {
        if ($entidad === 'practicantes') {
            return "SELECT t.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.correo, p.telefono
                    FROM practicantes t JOIN personas p ON p.id = t.persona_id";
        }
        return "SELECT t.* FROM `$tabla` t";
    }

    /** INSERT genérico: mapea campos del payload JS → columnas */
    private static function insertarFila(string $entidad, string $tabla, array $datos, ?int $personaId, ?string $usuarioCod, array $u): string
    {
        $mapas = [
            'laboratorios' => [
                'cols' => ['codigo','nombre','ubicacion','responsable_cod','activo'],
                'vals' => fn($d) => [Validador::limpiar($d['codigo'] ?? '') ?: Codigos::siguiente('laboratorios'),
                                     $d['nombre'], $d['ubicacion'] ?? null, $d['responsable'] ?? null, !empty($d['activo']) ? 1 : 0],
            ],
            'tiposEquipo' => [
                'cols' => ['codigo','nombre'],
                'vals' => fn($d) => [strtoupper(Validador::limpiar($d['codigo'] ?? '')), $d['nombre']],
            ],
            'equipos' => [
                'cols' => ['codigo','tipo_equipo','laboratorio','nombre','marca','modelo','serie','es_prestable','estado'],
                'vals' => fn($d) => [Validador::limpiar($d['codigo'] ?? '') ?: Codigos::siguiente('equipos'),
                                     $d['tipoEquipo'], $d['laboratorio'] ?: null, $d['nombre'],
                                     $d['marca'] ?? null, $d['modelo'] ?? null, $d['serie'] ?? null,
                                     !empty($d['esPrestable']) ? 1 : 0, $d['estado'] ?? 'Operativo'],
            ],
            'mantenimientos' => [
                'cols' => ['codigo','equipo','fecha','tipo','descripcion','realizado_cod','costo'],
                'vals' => fn($d) => [Codigos::siguiente('mantenimientos'), $d['equipo'], $d['fecha'],
                                     $d['tipo'], $d['descripcion'], $u['codigo'], isset($d['costo']) ? (float)$d['costo'] : null],
            ],
            'practicantes' => [
                'cols' => ['codigo','persona_id','area','horario_entrada','horario_salida','estado','supervisor_cod'],
                'vals' => fn($d) => [Codigos::siguiente('practicantes'), $personaId,
                                     $d['area'] ?? 'Soporte Técnico',
                                     ($d['horarioEntrada'] ?? '08:00') . ':00', ($d['horarioSalida'] ?? '15:00') . ':00',
                                     $d['estado'] ?? 'Activo', $d['supervisor'] ?? $u['codigo']],
            ],
        ];
        [$cols, $fn] = [$mapas[$entidad]['cols'], $mapas[$entidad]['vals']];
        $vals = $fn($datos);
        $ph = implode(',', array_fill(0, count($cols), '?'));
        $sql = "INSERT INTO `$tabla` (" . implode(',', $cols) . ") VALUES ($ph)";
        Database::pdo()->prepare($sql)->execute($vals);
        return $vals[0];
    }

    private static function actualizarFila(string $entidad, string $tabla, array $datos, string $id): void
    {
        $mapas = [
            'laboratorios' => ['nombre','ubicacion','responsable_cod','activo'],
            'tiposEquipo'  => ['nombre'],
            'equipos'      => ['tipo_equipo','laboratorio','nombre','marca','modelo','serie','es_prestable','estado'],
            'mantenimientos' => ['equipo','fecha','tipo','descripcion','costo'],
            'practicantes' => ['area','horario_entrada','horario_salida','estado','supervisor_cod'],
        ];
        $camposJs = [
            'tipo_equipo' => 'tipoEquipo', 'es_prestable' => 'esPrestable',
            'horario_entrada' => 'horarioEntrada', 'horario_salida' => 'horarioSalida',
            'supervisor_cod' => 'supervisor', 'responsable_cod' => 'responsable',
        ];
        $sets = []; $params = [];
        foreach ($mapas[$entidad] as $col) {
            $js = $camposJs[$col] ?? $col;
            if (!array_key_exists($js, $datos)) continue;
            $v = $datos[$js];
            if ($col === 'horario_entrada' || $col === 'horario_salida') $v = $v . ':00';
            if (in_array($col, ['activo','es_prestable'], true)) $v = !empty($v) ? 1 : 0;
            $sets[] = "`$col` = ?"; $params[] = $v;
        }
        if ($sets) {
            $params[] = $id;
            Database::ejecutar("UPDATE `$tabla` SET " . implode(', ', $sets) . " WHERE codigo = ?", $params);
        }
    }

    private static function responderRegistro(string $entidad, string $tabla, string $codigo): void
    {
        $fila = Database::fila(self::sqlFila($entidad, $tabla) . " WHERE t.codigo = ?", [$codigo]);
        Responder::ok(['registro' => Tablas::filaAJs($fila ?? [], $entidad)]);
    }

    private static function etiqueta(string $entidad): string
    {
        $m = ['laboratorios'=>'laboratorio','equipos'=>'equipo','mantenimientos'=>'mantenimiento',
              'practicantes'=>'practicante','tiposEquipo'=>'tipo de equipo'];
        return $m[$entidad] ?? $entidad;
    }

    private static function traducirError(PDOException $e): void
    {
        $msg = $e->getMessage();
        if (str_contains($msg, '1062')) Responder::error(['El registro ya existe (valor duplicado)']);
        if (str_contains($msg, '1452')) Responder::error(['Hay referencias a registros que no existen. Revise los campos de catálogo.']);
        if (str_contains($msg, '4025') || str_contains($msg, 'CHECK')) Responder::error(['El valor no cumple la regla de negocio de la BD']);
        throw $e;
    }
}
