<?php
/* PracticasHandler.php — módulo de prácticas (labcontrol-style, 2026-09-11).
   Apartados reales de labcontrol separados por rol:
   - Practicante: mi asistencia (marcar entrada/salida), justificaciones,
     asistencia de emergencia, registrar préstamo, mi historial.
   - Jefe de Soporte (Soporte/Admin): tomar asistencia de practicantes,
     gestionar/validar emergencias, revisar justificaciones, préstamos.
   3NF: sin duplicar datos de persona — todo por FK.
   Rutas (prefijo /practicas):
   GET  /practicas/panel                        → métricas del módulo
   GET  /practicas/mi-perfil                    → datos del practicante logueado
   POST /practicas/asistencia/marcar            → {accion: entrada|salida}
   GET  /practicas/asistencias[?practicante=]   → listado (jefe: todos; practicante: las suyas)
   POST /practicas/asistencias                  → el jefe registra manualmente
   GET  /practicas/justificaciones[?estado=]    → listado
   POST /practicas/justificaciones              → practicante crea (Pendiente)
   POST /practicas/justificaciones/{cod}/revisar → {estado: Aprobada|Rechazada} (jefe)
   GET  /practicas/emergencias[?estado=]        → listado
   POST /practicas/emergencias                  → practicante registra (Pendiente)
   POST /practicas/emergencias/{cod}/validar   → {estado: Validada|Rechazada} (jefe)
   GET  /practicas/prestamos                    → listado (jefe: todos; practicante: los que registró)
   POST /practicas/prestamos                    → registrar préstamo a alumno (practicante/jefe)
   POST /practicas/prestamos/{cod}/devolver     → registrar devolución */

final class PracticasHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $r0 = $resto[0] ?? '';
        $r2 = $resto[2] ?? '';
        if ($metodo === 'GET'  && $r0 === 'panel')            return self::panel();
        if ($metodo === 'GET'  && $r0 === 'mi-perfil')        return self::miPerfil();
        if ($metodo === 'POST' && $r0 === 'asistencia' && $r2 === 'marcar') return self::marcar();
        if ($metodo === 'GET'  && $r0 === 'asistencias' && empty($resto[1])) return self::listar('asistencias');
        if ($metodo === 'POST' && $r0 === 'asistencias' && empty($resto[1])) return self::crearAsistencia();
        if ($metodo === 'GET'  && $r0 === 'justificaciones' && empty($resto[1])) return self::listar('justificaciones');
        if ($metodo === 'POST' && $r0 === 'justificaciones' && empty($resto[1])) return self::crearJustificacion();
        if ($metodo === 'POST' && $r0 === 'justificaciones' && $r2 === 'revisar') return self::revisarJustificacion((string)$resto[1]);
        if ($metodo === 'GET'  && $r0 === 'emergencias' && empty($resto[1])) return self::listar('emergencias');
        if ($metodo === 'POST' && $r0 === 'emergencias' && empty($resto[1])) return self::crearEmergencia();
        if ($metodo === 'POST' && $r0 === 'emergencias' && $r2 === 'validar') return self::validarEmergencia((string)$resto[1]);
        if ($metodo === 'GET'  && $r0 === 'prestamos' && empty($resto[1])) return self::listar('prestamos');
        if ($metodo === 'POST' && $r0 === 'prestamos' && empty($resto[1])) return self::crearPrestamo();
        if ($metodo === 'POST' && $r0 === 'prestamos' && $r2 === 'devolver') return self::devolverPrestamo((string)$resto[1]);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ================= utilidades ================= */

    /** ¿El usuario logueado es el jefe (Soporte/Admin)? */
    private static function esJefe(array $u): bool
    {
        return Auth::puedeGestionarSoporte($u);
    }

    /** Practicante (tabla) asociado al usuario logueado; error si no lo es. */
    private static function practicanteDe(array $u): array
    {
        $fila = Database::fila(
            "SELECT p.*, pe.apellidos, pe.nombres, pe.numero_documento AS dni, pe.correo, pe.telefono
             FROM practicantes p
             JOIN personas pe ON pe.id = p.persona_id
             WHERE p.codigo = ?",
            [self::codigoPracticanteDeUsuario($u)]
        );
        if (!$fila) Responder::error(['Su usuario no tiene perfil de practicante'], 403);
        return $fila;
    }

    /** codigo de practicante a partir del usuario (misma persona). */
    private static function codigoPracticanteDeUsuario(array $u): string
    {
        $cod = Database::escalar(
            "SELECT p.codigo FROM practicantes p JOIN personas pe ON pe.id = p.persona_id
             JOIN usuarios u2 ON u2.persona_id = pe.id WHERE u2.codigo = ?",
            [$u['codigo']]
        );
        return (string)$cod;
    }

    private static function mapAsist(array $a): array
    {
        $reg = Tablas::filaAJs($a, 'asistenciasPracticantes');
        $reg['practicanteNombre'] = trim(($a['apellidos'] ?? '') . ', ' . ($a['nombres'] ?? ''));
        $reg['horas'] = null;
        if (!empty($a['hora_entrada']) && !empty($a['hora_salida'])) {
            $seg = strtotime($a['hora_salida']) - strtotime($a['hora_entrada']);
            if ($seg > 0) $reg['horas'] = round($seg / 3600, 2);
        }
        return $reg;
    }

    /* ================= panel de métricas ================= */

    private static function panel(): void
    {
        $u = Auth::requiere();
        $esJefe = self::esJefe($u);
        $esPracticante = $u['rol'] === 'Practicante';

        $out = [];
        $out['practicantes_activos'] = (int)Database::escalar("SELECT COUNT(*) FROM practicantes WHERE estado = 'Activo'");
        $out['asistencias_hoy'] = (int)Database::escalar("SELECT COUNT(*) FROM asistencias_practicantes WHERE fecha = CURDATE()");
        $out['asistencias_hoy_presentes'] = (int)Database::escalar(
            "SELECT COUNT(*) FROM asistencias_practicantes WHERE fecha = CURDATE() AND estado IN ('Presente','Completa','Tardanza')"
        );
        $out['emergencias_pendientes'] = (int)Database::escalar("SELECT COUNT(*) FROM asistencia_emergencia WHERE estado = 'Pendiente'");
        $out['justificaciones_pendientes'] = (int)Database::escalar("SELECT COUNT(*) FROM justificaciones WHERE estado = 'Pendiente'");
        $out['prestamos_activos'] = (int)Database::escalar("SELECT COUNT(*) FROM prestamos_equipos WHERE estado = 'Prestado'");

        if ($esPracticante && !$esJefe) {
            $codPrac = self::codigoPracticanteDeUsuario($u);
            $out['mis_asistencias'] = (int)Database::escalar("SELECT COUNT(*) FROM asistencias_practicantes WHERE practicante = ?", [$codPrac]);
            $out['mis_horas'] = (float)Database::escalar(
                "SELECT COALESCE(SUM(TIME_TO_SEC(hora_salida - hora_entrada))/3600, 0)
                 FROM asistencias_practicantes WHERE practicante = ? AND hora_salida IS NOT NULL",
                [$codPrac]
            );
            $out['mis_justificaciones_pendientes'] = (int)Database::escalar(
                "SELECT COUNT(*) FROM justificaciones WHERE practicante = ? AND estado = 'Pendiente'", [$codPrac]
            );
            $out['mi_asistencia_hoy'] = Database::fila(
                "SELECT codigo, hora_entrada, hora_salida, estado FROM asistencias_practicantes WHERE practicante = ? AND fecha = CURDATE()",
                [$codPrac]
            );
            $out['mi_emergencia_hoy'] = Database::fila(
                "SELECT codigo, hora, estado FROM asistencia_emergencia WHERE practicante = ? AND fecha = CURDATE()",
                [$codPrac]
            );
        }
        Responder::ok(['registro' => $out]);
    }

    /* ================= mi perfil (practicante) ================= */

    private static function miPerfil(): void
    {
        $u = Auth::requiere();
        $p = self::practicanteDe($u);
        Responder::ok(['registro' => Tablas::filaAJs($p, 'practicantes')]);
    }

    /* ================= asistencias ================= */

    /** El practicante marca su entrada/salida de HOY (como asistencia_facial.php). */
    private static function marcar(): void
    {
        $u = Auth::requiere();
        $p = self::practicanteDe($u);
        $cuerpo = Responder::cuerpo();
        $accion = (string)($cuerpo['accion'] ?? '');
        if (!in_array($accion, ['entrada', 'salida'], true)) Responder::error(['Acción inválida: entrada|salida']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $st = $pdo->prepare("SELECT codigo, hora_entrada, hora_salida FROM asistencias_practicantes WHERE practicante = ? AND fecha = CURDATE() FOR UPDATE");
            $st->execute([$p['codigo']]);
            $hoy = $st->fetch(PDO::FETCH_ASSOC);

            if ($accion === 'entrada') {
                if ($hoy) {
                    $pdo->rollBack();
                    Responder::error(['Ya registró su entrada de hoy a las ' . substr($hoy['hora_entrada'], 0, 5)]);
                }
                $hora = date('H:i:s');
                /* Tardanza si supera su horario de entrada + 10 min */
                $estado = (strtotime($hora) > strtotime($p['horario_entrada'] . ' +10 minutes')) ? 'Tardanza' : 'Presente';
                $codigo = Codigos::siguiente('asistenciasPracticantes');
                $pdo->prepare("INSERT INTO asistencias_practicantes (codigo, practicante, fecha, hora_entrada, estado)
                                VALUES (?,?,CURDATE(),?,?)")
                    ->execute([$codigo, $p['codigo'], $hora, $estado]);
                Bitacora::registrar('Marcar asistencia', "$codigo entrada $hora ($estado)");
                $pdo->commit();
                Responder::ok(['registro' => ['codigo' => $codigo, 'horaEntrada' => $hora, 'estado' => $estado]]);
            }

            /* salida */
            if (!$hoy) {
                $pdo->rollBack();
                Responder::error(['No tiene entrada registrada hoy']);
            }
            if ($hoy['hora_salida'] !== null) {
                $pdo->rollBack();
                Responder::error(['Ya registró su salida de hoy a las ' . substr($hoy['hora_salida'], 0, 5)]);
            }
            $hora = date('H:i:s');
            $estado = ($hora < $p['horario_salida']) ? 'Salida' : 'Completa';
            $pdo->prepare("UPDATE asistencias_practicantes SET hora_salida = ?, estado = ? WHERE codigo = ?")
                ->execute([$hora, $estado, $hoy['codigo']]);
            Bitacora::registrar('Marcar asistencia', "{$hoy['codigo']} salida $hora ($estado)");
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $hoy['codigo'], 'horaSalida' => $hora, 'estado' => $estado]]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /** Jefe registra asistencia manual de un practicante (gestión_asistencias). */
    private static function crearAsistencia(): void
    {
        $u = Auth::requiere();
        if (!self::esJefe($u)) Responder::error(['Solo el jefe de soporte registra asistencias manuales'], 403);
        $datos = Responder::cuerpo();
        $practicante = (string)($datos['practicante'] ?? '');
        $fecha = (string)($datos['fecha'] ?? date('Y-m-d'));
        $horaEntrada = (string)($datos['horaEntrada'] ?? '');
        if (!$practicante || !$horaEntrada) Responder::error(['Practicante y hora de entrada son obligatorios']);
        $p = Database::fila("SELECT p.*, pe.apellidos, pe.nombres FROM practicantes p JOIN personas pe ON pe.id=p.persona_id WHERE p.codigo = ?", [$practicante]);
        if (!$p) Responder::error(['Practicante no encontrado'], 404);

        try {
            $codigo = Codigos::siguiente('asistenciasPracticantes');
            Database::ejecutar(
                "INSERT INTO asistencias_practicantes (codigo, practicante, fecha, hora_entrada, hora_salida, estado, observaciones)
                 VALUES (?,?,?,?,?,?,?)",
                [$codigo, $practicante, $fecha, $horaEntrada . ':00', ($datos['horaSalida'] ?? null) ?: null,
                 $datos['estado'] ?? 'Presente', $datos['observaciones'] ?? null]
            );
        } catch (PDOException $e) {
            Responder::error([$e->getCode() === '23000' ? 'Ese practicante ya tiene asistencia registrada ese día' : 'No se pudo registrar la asistencia']);
        }
        Bitacora::registrar('Registrar asistencia practicante', "$codigo — $practicante $fecha");
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function listar(string $que): void
    {
        $u = Auth::requiere();
        $esJefe = self::esJefe($u);
        $esPracticante = $u['rol'] === 'Practicante';
        $codPrac = ($esPracticante && !$esJefe) ? self::codigoPracticanteDeUsuario($u) : null;

        if ($que === 'asistencias') {
            $where = []; $params = [];
            if ($codPrac) { $where[] = 'a.practicante = ?'; $params[] = $codPrac; }
            elseif (isset($_GET['practicante']) && $_GET['practicante'] !== '') { $where[] = 'a.practicante = ?'; $params[] = $_GET['practicante']; }
            $sql = "SELECT a.*, pe.apellidos, pe.nombres, p.horario_entrada, p.horario_salida
                    FROM asistencias_practicantes a
                    JOIN practicantes p ON p.codigo = a.practicante
                    JOIN personas pe ON pe.id = p.persona_id"
                . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
                . " ORDER BY a.fecha DESC, a.hora_entrada DESC LIMIT 200";
            Responder::lista(array_map('self::mapAsist', Database::filas($sql, $params)));
        }

        if ($que === 'justificaciones') {
            $where = []; $params = [];
            if ($codPrac) { $where[] = 'j.practicante = ?'; $params[] = $codPrac; }
            if (isset($_GET['estado']) && $_GET['estado'] !== '') { $where[] = 'j.estado = ?'; $params[] = $_GET['estado']; }
            $sql = "SELECT j.*, pe.apellidos, pe.nombres, ru.usuario AS revisado_por
                    FROM justificaciones j
                    JOIN practicantes p ON p.codigo = j.practicante
                    JOIN personas pe ON pe.id = p.persona_id
                    LEFT JOIN usuarios ru ON ru.codigo = j.revisado_por"
                . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
                . " ORDER BY j.creado DESC LIMIT 200";
            Responder::lista(array_map(function ($j) {
                $reg = Tablas::filaAJs($j, 'justificaciones');
                $reg['practicanteNombre'] = trim(($j['apellidos'] ?? '') . ', ' . ($j['nombres'] ?? ''));
                return $reg;
            }, Database::filas($sql, $params)));
        }

        if ($que === 'emergencias') {
            $where = []; $params = [];
            if ($codPrac) { $where[] = 'a.practicante = ?'; $params[] = $codPrac; }
            if (isset($_GET['estado']) && $_GET['estado'] !== '') { $where[] = 'a.estado = ?'; $params[] = $_GET['estado']; }
            $sql = "SELECT a.*, pe.apellidos, pe.nombres, vu.usuario AS validado_por
                    FROM asistencia_emergencia a
                    JOIN practicantes p ON p.codigo = a.practicante
                    JOIN personas pe ON pe.id = p.persona_id
                    LEFT JOIN usuarios vu ON vu.codigo = a.validado_por"
                . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
                . " ORDER BY a.creado DESC LIMIT 200";
            Responder::lista(array_map(function ($a) {
                $reg = Tablas::filaAJs($a, 'asistenciaEmergencia');
                $reg['practicanteNombre'] = trim(($a['apellidos'] ?? '') . ', ' . ($a['nombres'] ?? ''));
                return $reg;
            }, Database::filas($sql, $params)));
        }

        if ($que === 'prestamos') {
            $where = []; $params = [];
            if ($codPrac) { $where[] = 'pr.registrado_por = ?'; $params[] = $u['codigo']; }
            $sql = "SELECT pr.*, e.nombre AS equipo_nombre, e.marca AS equipo_marca,
                           CONCAT(pe.apellidos, ', ', pe.nombres) AS estudiante_nombre,
                           ru.usuario AS registrado_por
                    FROM prestamos_equipos pr
                    JOIN equipos e ON e.codigo = pr.equipo
                    JOIN estudiantes es ON es.codigo = pr.estudiante
                    JOIN personas pe ON pe.id = es.persona_id
                    JOIN usuarios ru ON ru.codigo = pr.registrado_por"
                . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
                . " ORDER BY pr.creado DESC LIMIT 200";
            Responder::lista(array_map(function ($p) {
                $reg = Tablas::filaAJs($p, 'prestamosEquipos');
                $reg['equipoNombre'] = $p['equipo_nombre'];
                $reg['estudianteNombre'] = $p['estudiante_nombre'];
                return $reg;
            }, Database::filas($sql, $params)));
        }
    }

    /* ================= justificaciones ================= */

    private static function crearJustificacion(): void
    {
        $u = Auth::requiere();
        $p = self::practicanteDe($u);
        $datos = Responder::cuerpo();
        $tipo = (string)($datos['tipo'] ?? '');
        $fechaFalta = (string)($datos['fechaFalta'] ?? '');
        $motivo = Validador::limpiar((string)($datos['motivo'] ?? ''));
        if (!in_array($tipo, ['Tardanza', 'Inasistencia', 'Salida temprana'], true)) Responder::error(['Tipo inválido']);
        if (!$fechaFalta) Responder::error(['La fecha de la falta es obligatoria']);
        if (mb_strlen($motivo) < 10) Responder::error(['El motivo debe tener al menos 10 caracteres']);

        try {
            $codigo = Codigos::siguiente('justificaciones');
            Database::ejecutar(
                "INSERT INTO justificaciones (codigo, practicante, fecha_falta, tipo, motivo)
                 VALUES (?,?,?,?,?)",
                [$codigo, $p['codigo'], $fechaFalta, $tipo, $motivo]
            );
        } catch (PDOException $e) {
            Responder::error([$e->getCode() === '23000' ? 'Ya tiene una justificación para esa fecha' : 'No se pudo registrar la justificación']);
        }
        Notificaciones::crear($u['usuario'], 'Justificación enviada', "Su justificación $codigo está pendiente de revisión.");
        Bitacora::registrar('Registrar justificación', "$codigo — {$p['codigo']} $fechaFalta");
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function revisarJustificacion(string $cod): void
    {
        $u = Auth::requiere();
        if (!self::esJefe($u)) Responder::error(['Solo el jefe de soporte revisa justificaciones'], 403);
        $cuerpo = Responder::cuerpo();
        $nuevo = (string)($cuerpo['estado'] ?? '');
        if (!in_array($nuevo, ['Aprobada', 'Rechazada'], true)) Responder::error(['Estado inválido: Aprobada|Rechazada']);
        $j = Database::fila("SELECT * FROM justificaciones WHERE codigo = ?", [$cod]);
        if (!$j) Responder::error(['Justificación no encontrada'], 404);
        if ($j['estado'] !== 'Pendiente') Responder::error(['La justificación ya fue ' . strtolower($j['estado'])]);

        Database::ejecutar(
            "UPDATE justificaciones SET estado = ?, revisado_por = ?, revisado_en = NOW() WHERE codigo = ?",
            [$nuevo, $u['codigo'], $cod]
        );
        $practicante = Database::escalar(
            "SELECT u2.usuario FROM justificaciones j JOIN practicantes p ON p.codigo = j.practicante
             JOIN personas pe ON pe.id = p.persona_id JOIN usuarios u2 ON u2.persona_id = pe.id WHERE j.codigo = ?",
            [$cod]
        );
        Notificaciones::crear((string)$practicante, 'Justificación ' . $nuevo,
            "Su justificación $cod fue " . strtolower($nuevo) . ".");
        Bitacora::registrar('Revisar justificación', "$cod → $nuevo");
        Responder::ok();
    }

    /* ================= emergencias ================= */

    private static function crearEmergencia(): void
    {
        $u = Auth::requiere();
        $p = self::practicanteDe($u);
        $datos = Responder::cuerpo();
        $motivo = Validador::limpiar((string)($datos['motivo'] ?? ''));
        if (mb_strlen($motivo) < 10) Responder::error(['Describa el motivo de la emergencia (mínimo 10 caracteres)']);

        try {
            $codigo = Codigos::siguiente('asistenciaEmergencia');
            Database::ejecutar(
                "INSERT INTO asistencia_emergencia (codigo, practicante, fecha, hora, motivo)
                 VALUES (?,?,CURDATE(),CURTIME(),?)",
                [$codigo, $p['codigo'], $motivo]
            );
        } catch (PDOException $e) {
            Responder::error([$e->getCode() === '23000' ? 'Ya registró una emergencia hoy' : 'No se pudo registrar la emergencia']);
        }
        Notificaciones::crear($u['usuario'], 'Emergencia registrada', "Su registro de emergencia $codigo está pendiente de validación.");
        Bitacora::registrar('Registrar asistencia emergencia', "$codigo — {$p['codigo']}");
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function validarEmergencia(string $cod): void
    {
        $u = Auth::requiere();
        if (!self::esJefe($u)) Responder::error(['Solo el jefe de soporte valida emergencias'], 403);
        $cuerpo = Responder::cuerpo();
        $nuevo = (string)($cuerpo['estado'] ?? '');
        if (!in_array($nuevo, ['Validada', 'Rechazada'], true)) Responder::error(['Estado inválido: Validada|Rechazada']);
        $a = Database::fila("SELECT * FROM asistencia_emergencia WHERE codigo = ?", [$cod]);
        if (!$a) Responder::error(['Emergencia no encontrada'], 404);
        if ($a['estado'] !== 'Pendiente') Responder::error(['La emergencia ya fue ' . strtolower($a['estado'])]);

        Database::ejecutar(
            "UPDATE asistencia_emergencia SET estado = ?, validado_por = ?, validado_en = NOW() WHERE codigo = ?",
            [$nuevo, $u['codigo'], $cod]
        );
        $practicante = Database::escalar(
            "SELECT u2.usuario FROM asistencia_emergencia a JOIN practicantes p ON p.codigo = a.practicante
             JOIN personas pe ON pe.id = p.persona_id JOIN usuarios u2 ON u2.persona_id = pe.id WHERE a.codigo = ?",
            [$cod]
        );
        Notificaciones::crear((string)$practicante, 'Emergencia ' . $nuevo,
            "Su registro de emergencia $cod fue " . strtolower($nuevo) . ".");
        Bitacora::registrar('Validar emergencia', "$cod → $nuevo");
        Responder::ok();
    }

    /* ================= préstamos a alumnos ================= */

    private static function crearPrestamo(): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarIncidencias($u)) Responder::error(['Su rol no puede registrar préstamos'], 403);
        $datos = Responder::cuerpo();
        $equipo = (string)($datos['equipo'] ?? '');
        $estudiante = (string)($datos['estudiante'] ?? '');
        $observaciones = Validador::limpiar((string)($datos['observaciones'] ?? ''));

        $eq = Database::fila("SELECT * FROM equipos WHERE codigo = ?", [$equipo]);
        if (!$eq) Responder::error(['Equipo no encontrado'], 404);
        if (!$eq['es_prestable']) Responder::error(['Ese equipo no es prestable']);
        if ($eq['estado'] !== 'Operativo') Responder::error(['El equipo no está operativo (estado: ' . $eq['estado'] . ')']);
        $est = Database::fila(
            "SELECT es.codigo, pe.apellidos, pe.nombres FROM estudiantes es JOIN personas pe ON pe.id = es.persona_id WHERE es.codigo = ?",
            [$estudiante]
        );
        if (!$est) Responder::error(['Estudiante no encontrado (código E....)'], 404);

        try {
            $codigo = Codigos::siguiente('prestamosEquipos');
            Database::ejecutar(
                "INSERT INTO prestamos_equipos (codigo, equipo, estudiante, fecha_prestamo, hora_prestamo, estado, observaciones, registrado_por)
                 VALUES (?,?,?,CURDATE(),CURTIME(),'Prestado',?,?)",
                [$codigo, $equipo, $estudiante, $observaciones ?: null, $u['codigo']]
            );
        } catch (PDOException $e) {
            Responder::error([$e->getCode() === '23000'
                ? 'El equipo ' . $equipo . ' ya tiene un préstamo activo — debe registrarse su devolución primero'
                : 'No se pudo registrar el préstamo']);
        }
        Bitacora::registrar('Registrar préstamo', "$codigo — $equipo a $estudiante");
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function devolverPrestamo(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarIncidencias($u)) Responder::error(['Su rol no puede gestionar préstamos'], 403);
        $pr = Database::fila("SELECT * FROM prestamos_equipos WHERE codigo = ?", [$cod]);
        if (!$pr) Responder::error(['Préstamo no encontrado'], 404);
        if ($pr['estado'] !== 'Prestado') Responder::error(['El préstamo ya está ' . strtolower($pr['estado'])]);

        Database::ejecutar(
            "UPDATE prestamos_equipos SET estado = 'Devuelto', fecha_devolucion = CURDATE(), hora_devolucion = CURTIME() WHERE codigo = ?",
            [$cod]
        );
        Bitacora::registrar('Devolver préstamo', "$cod — {$pr['equipo']}");
        Responder::ok();
    }
}
