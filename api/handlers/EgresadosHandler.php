<?php
/* EgresadosHandler.php — seguimiento de egresados (Secretaría Académica, 2026-09-11).
   Flujo: DETECCIÓN automática de candidatos (todas las unidades de su carrera con
   nota Aprobado) → CONFIRMACIÓN de Secretaría (transacción: egreso + flip rol
   Estudiante→Egresado) → el egresado auto-reporta SEGUIMIENTO laboral con su
   mismo login → PANEL de inserción para Secretaría.
   Rutas (prefijo /egresados):
   GET  /egresados/candidatos                    → semáforo (solo Secretaría/Admin)
   GET  /egresados[?estudiante=&carrera=]        → egresos (Secretaría ve todos; egresado el suyo)
   POST /egresados/{est}/confirmar               → {fecha?, obs?} transacción (Secretaría)
   GET  /egresados/mi-situacion                  → snapshot académico del egresado logueado
   GET  /egresados/seguimiento[?egreso=]         → reportes (egresado: los suyos; Secretaría: todos)
   POST /egresados/seguimiento                   → auto-reportar (egresado o Secretaría)
   GET  /egresados/panel                         → métricas de inserción (Secretaría/Admin) */

final class EgresadosHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $r0 = $resto[0] ?? '';
        $r1 = $resto[1] ?? '';
        if ($metodo === 'GET'  && $r0 === 'candidatos')    return self::candidatos();
        if ($metodo === 'GET'  && $r0 === 'mi-situacion')  return self::miSituacion();
        if ($metodo === 'GET'  && $r0 === 'seguimiento' && empty($r1)) return self::listarSeguimiento();
        if ($metodo === 'POST' && $r0 === 'seguimiento' && empty($r1)) return self::crearSeguimiento();
        if ($metodo === 'GET'  && $r0 === 'panel')         return self::panel();
        if ($metodo === 'POST' && $r1 === 'confirmar')    return self::confirmar((string)$r0);
        if ($metodo === 'GET'  && empty($r0))             return self::listar();
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ================= permisos ================= */

    private static function esSecretaria(array $u): bool
    {
        return Auth::esRol($u, 'Administrador', 'Secretaría');
    }

    /** egreso del egresado logueado (por su estudiante E####); null si no es egresado */
    private static function egresoDeUsuario(array $u): ?array
    {
        $est = Auth::estudianteDeUsuario($u);
        if (!$est) return null;
        return Database::fila(
            "SELECT * FROM egresos WHERE estudiante = ? ORDER BY fecha_egreso DESC LIMIT 1",
            [$est]
        );
    }

    /* ================= 1) detección de candidatos (el semáforo) ================= */

    private static function candidatos(): void
    {
        $u = Auth::requiere();
        if (!self::esSecretaria($u)) Responder::error(['Solo Secretaría ve candidatos a egreso'], 403);

        /* matrícula vigente, sin egreso de esa carrera, y TODAS las unidades de la
           carrera con nota Aprobado (count distinct = count total). Se muestran
           también los "casi" (para que Secretaría vea qué falta) como progreso. */
        $sql = "SELECT m.estudiante, m.carrera, c.nombre AS carrera_nombre,
                       pe.apellidos, pe.nombres, pe.numero_documento AS dni,
                       (SELECT COUNT(*) FROM unidades_didacticas ud WHERE ud.carrera = m.carrera) AS unidades_total,
                       COUNT(DISTINCT CASE WHEN n.estado = 'Aprobado' THEN n.unidad END) AS aprobadas,
                       ROUND(AVG(CASE WHEN n.estado = 'Aprobado' THEN n.nota END), 2) AS promedio,
                       MAX(m.semestre) AS semestre_fin,
                       (SELECT GROUP_CONCAT(ud2.codigo SEPARATOR ', ')
                          FROM unidades_didacticas ud2
                         WHERE ud2.carrera = m.carrera
                           AND ud2.codigo NOT IN (SELECT unidad FROM notas n2
                                                   WHERE n2.estudiante = m.estudiante AND n2.estado = 'Aprobado')) AS faltan
                FROM matriculas m
                JOIN carreras c ON c.codigo = m.carrera
                JOIN estudiantes e ON e.codigo = m.estudiante
                JOIN personas pe ON pe.id = e.persona_id
                JOIN notas n ON n.estudiante = m.estudiante
                            AND n.unidad IN (SELECT codigo FROM unidades_didacticas WHERE carrera = m.carrera)
                WHERE m.estado = 'Matriculado'
                  AND NOT EXISTS (SELECT 1 FROM egresos eg
                                   WHERE eg.estudiante = m.estudiante AND eg.carrera = m.carrera)
                GROUP BY m.estudiante, m.carrera, c.nombre, pe.apellidos, pe.nombres, pe.numero_documento
                HAVING aprobadas > 0
                ORDER BY aprobadas DESC, m.estudiante";
        $filas = Database::filas($sql);
        /* candidatos plenos (todas aprobadas) vs en progreso */
        Responder::lista(array_map(function ($f) {
            return [
                'estudiante' => $f['estudiante'],
                'nombre' => trim($f['apellidos'] . ', ' . $f['nombres']),
                'dni' => $f['dni'],
                'carrera' => $f['carrera'],
                'carreraNombre' => $f['carrera_nombre'],
                'unidadesTotal' => (int)$f['unidades_total'],
                'aprobadas' => (int)$f['aprobadas'],
                'faltan' => $f['faltan'] ?: '',
                'promedio' => $f['promedio'] !== null ? (float)$f['promedio'] : null,
                'semestreFin' => $f['semestre_fin'],
                'listo' => ((int)$f['aprobadas'] >= (int)$f['unidades_total']),
            ];
        }, $filas));
    }

    /* ================= 2) confirmar egreso (transacción; egresado = ESTADO) ================= */

    private static function confirmar(string $est): void
    {
        $u = Auth::requiere();
        if (!self::esSecretaria($u)) Responder::error(['Solo Secretaría confirma egresos'], 403);
        $cuerpo = Responder::cuerpo();
        $fecha = (string)($cuerpo['fecha'] ?? date('Y-m-d'));
        $obs = Validador::limpiar((string)($cuerpo['obs'] ?? ''));
        if ($fecha > date('Y-m-d')) Responder::error(['La fecha de egreso no puede ser futura']);

        /* matrícula vigente de la carrera sin egreso previo */
        $m = Database::fila(
            "SELECT m.* FROM matriculas m
              WHERE m.estudiante = ? AND m.estado = 'Matriculado'
                AND NOT EXISTS (SELECT 1 FROM egresos eg WHERE eg.estudiante = m.estudiante AND eg.carrera = m.carrera)
              ORDER BY m.semestre DESC LIMIT 1",
            [$est]
        );
        if (!$m) Responder::error(['El estudiante no tiene matrícula vigente sin egreso registrado'], 404);

        /* verificar que realmente culminó (todas las unidades de la carrera aprobadas) */
        $total = (int)Database::escalar("SELECT COUNT(*) FROM unidades_didacticas WHERE carrera = ?", [$m['carrera']]);
        $aprobadas = (int)Database::escalar(
            "SELECT COUNT(DISTINCT n.unidad) FROM notas n
              WHERE n.estudiante = ? AND n.estado = 'Aprobado'
                AND n.unidad IN (SELECT codigo FROM unidades_didacticas WHERE carrera = ?)",
            [$est, $m['carrera']]
        );
        if ($aprobadas < $total) {
            $faltan = Database::filas(
                "SELECT ud.codigo FROM unidades_didacticas ud
                  WHERE ud.carrera = ? AND ud.codigo NOT IN (SELECT unidad FROM notas WHERE estudiante = ? AND estado = 'Aprobado')",
                [$m['carrera'], $est]
            );
            Responder::error(['Aún no culmina: faltan ' . implode(', ', array_column($faltan, 'codigo'))]);
        }
        $promedio = Database::escalar(
            "SELECT ROUND(AVG(n.nota), 2) FROM notas n
              WHERE n.estudiante = ? AND n.estado = 'Aprobado'
                AND n.unidad IN (SELECT codigo FROM unidades_didacticas WHERE carrera = ?)",
            [$est, $m['carrera']]
        );

        /* transacción: insert del egreso (el alumno pasa a ESTADO egresado) */
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('egresos');
            $pdo->prepare(
                "INSERT INTO egresos (codigo, estudiante, carrera, semestre_fin, promedio, fecha_egreso, confirmado_por, obs)
                 VALUES (?,?,?,?,?,?,?,?)"
            )->execute([$codigo, $est, $m['carrera'], $m['semestre'], $promedio, $fecha, $u['codigo'], $obs ?: null]);

            /* desde 2026-09-11 "egresado" es ESTADO (EXISTS en egresos), NO un flip de rol:
               el alumno conserva su usuario Estudiante y su portal desbloquea "Mi Egreso"
               por flag (AuthHandler: egresado=true). El flip le robaba al egresado sus
               vistas de estudiante (matrículas, académica, trámites, pagos). */

            /* notificar al alumno con SU usuario (por persona) y sugerir su buzón */
            $usuario = Database::escalar(
                "SELECT u.usuario FROM usuarios u JOIN estudiantes e ON e.persona_id = u.persona_id WHERE e.codigo = ?",
                [$est]
            );
            if ($usuario) {
                Notificaciones::crear((string)$usuario, '¡Egresado!',
                    "Su egreso de {$m['carrera']} fue confirmado por Secretaría. Ya puede ver su panel de egresado en 'Mi Egreso' y reportar su situación laboral.");
            }
            Bitacora::registrar('Confirmar egreso', "$codigo — $est {$m['carrera']} prom $promedio (estado → egresado, sin cambio de rol)");
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $codigo, 'promedio' => $promedio]]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            if ($e instanceof PDOException && $e->getCode() === '23000') {
                Responder::error(['El estudiante ya tiene egreso registrado de esa carrera']);
            }
            throw $e;
        }
    }

    /* ================= 3) egresos: listado ================= */

    private static function listar(): void
    {
        $u = Auth::requiere();
        $esSec = self::esSecretaria($u);
        $est = trim((string)($_GET['estudiante'] ?? ''));

        if (!$esSec) {
            /* egresado: solo SU egreso */
            $mio = self::egresoDeUsuario($u);
            if (!$mio) Responder::error(['Su usuario no tiene egreso registrado'], 403);
            Responder::lista([self::mapEgreso($mio)]);
        }
        $where = []; $params = [];
        if ($est !== '') { $where[] = 'eg.estudiante = ?'; $params[] = $est; }
        if (isset($_GET['carrera']) && $_GET['carrera'] !== '') { $where[] = 'eg.carrera = ?'; $params[] = $_GET['carrera']; }
        $sql = "SELECT eg.*, c.nombre AS carrera_nombre, pe.apellidos, pe.nombres,
                       u.usuario AS confirmado_por_usuario
                FROM egresos eg
                JOIN carreras c ON c.codigo = eg.carrera
                JOIN estudiantes e ON e.codigo = eg.estudiante
                JOIN personas pe ON pe.id = e.persona_id
                LEFT JOIN usuarios u ON u.codigo = eg.confirmado_por"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY eg.fecha_egreso DESC";
        Responder::lista(array_map('self::mapEgreso', Database::filas($sql, $params)));
    }

    private static function mapEgreso(array $eg): array
    {
        $reg = Tablas::filaAJs($eg, 'egresos');
        $reg['nombre'] = trim(($eg['apellidos'] ?? '') . ', ' . ($eg['nombres'] ?? ''));
        $reg['carreraNombre'] = $eg['carrera_nombre'] ?? '';
        return $reg;
    }

    /* ================= 4) mi situación (panel del egresado) ================= */

    private static function miSituacion(): void
    {
        $u = Auth::requiere();
        $eg = self::egresoDeUsuario($u);
        if (!$eg) Responder::error(['Su usuario no tiene egreso registrado'], 403);

        /* snapshot del egreso + último seguimiento */
        $ultimoSeg = Database::fila(
            "SELECT * FROM seguimiento_egresados WHERE egreso = ? ORDER BY fecha DESC LIMIT 1",
            [$eg['codigo']]
        );
        $totalSegs = (int)Database::escalar("SELECT COUNT(*) FROM seguimiento_egresados WHERE egreso = ?", [$eg['codigo']]);

        $reg = self::mapEgreso($eg);
        $reg['ultimoSeguimiento'] = $ultimoSeg ? Tablas::filaAJs($ultimoSeg, 'seguimientoEgresados') : null;
        $reg['totalSeguimientos'] = $totalSegs;
        Responder::ok(['registro' => $reg]);
    }

    /* ================= 5) seguimiento: listar + auto-reportar ================= */

    private static function listarSeguimiento(): void
    {
        $u = Auth::requiere();
        $esSec = self::esSecretaria($u);
        $where = []; $params = [];

        if (!$esSec) {
            $eg = self::egresoDeUsuario($u);
            if (!$eg) Responder::error(['Su usuario no tiene egreso registrado'], 403);
            $where[] = 's.egreso = ?'; $params[] = $eg['codigo'];
        } elseif (isset($_GET['egreso']) && $_GET['egreso'] !== '') {
            $where[] = 's.egreso = ?'; $params[] = $_GET['egreso'];
        }
        $sql = "SELECT s.*, pe.apellidos, pe.nombres, eg.estudiante, eg.carrera
                FROM seguimiento_egresados s
                JOIN egresos eg ON eg.codigo = s.egreso
                JOIN estudiantes e ON e.codigo = eg.estudiante
                JOIN personas pe ON pe.id = e.persona_id"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY s.fecha DESC, s.codigo DESC";
        Responder::lista(array_map(function ($s) {
            $reg = Tablas::filaAJs($s, 'seguimientoEgresados');
            $reg['nombre'] = trim(($s['apellidos'] ?? '') . ', ' . ($s['nombres'] ?? ''));
            $reg['estudiante'] = $s['estudiante'];
            $reg['carrera'] = $s['carrera'];
            return $reg;
        }, Database::filas($sql, $params)));
    }

    private static function crearSeguimiento(): void
    {
        $u = Auth::requiere();
        $esSec = self::esSecretaria($u);
        $datos = Responder::cuerpo();

        /* Secretaría puede reportar por cualquier egreso; egresado solo el suyo */
        if ($esSec && !empty($datos['egreso'])) {
            $egreso = Database::fila("SELECT * FROM egresos WHERE codigo = ?", [$datos['egreso']]);
        } else {
            $egreso = self::egresoDeUsuario($u);
        }
        if (!$egreso) Responder::error(['Egreso no encontrado (¿es egresado?)'], 404);

        $situacion = (string)($datos['situacion'] ?? '');
        $fecha = (string)($datos['fecha'] ?? date('Y-m-d'));
        if (!in_array($situacion, ['Trabajando', 'Buscando', 'Estudiando', 'Sin definir'], true)) {
            Responder::error(['Situación inválida: Trabajando|Buscando|Estudiando|Sin definir']);
        }
        if ($fecha > date('Y-m-d')) Responder::error(['La fecha no puede ser futura']);

        /* campos según situación (la BD también lo exige con chk_seg_cond_trabajando) */
        $empresa = $cargo = $fechaIngreso = $rango = $relacion = $nivel = $estudios = null;
        if ($situacion === 'Trabajando') {
            $empresa = Validador::limpiar((string)($datos['empresa'] ?? ''));
            $cargo = Validador::limpiar((string)($datos['cargo'] ?? ''));
            if ($empresa === '' || $cargo === '') Responder::error(['Si está trabajando, indique empresa y cargo']);
            $fechaIngreso = (string)($datos['fechaIngreso'] ?? '');
            if ($fechaIngreso === '') $fechaIngreso = null;
            if ($fechaIngreso !== null && $fechaIngreso > date('Y-m-d')) Responder::error(['La fecha de ingreso al trabajo no puede ser futura']);
            $rango = (string)($datos['rangoSalarial'] ?? '');
            if ($rango === '') $rango = null;
        }
        if (in_array($situacion, ['Trabajando', 'Buscando'], true)) {
            $relacion = (string)($datos['relacionCarrera'] ?? '');
            if ($relacion === '') $relacion = null;
        }
        if ($situacion === 'Estudiando' || !empty($datos['nivelEstudios'])) {
            $nivel = (string)($datos['nivelEstudios'] ?? '');
            if ($nivel === '') $nivel = null;
            $estudios = Validador::limpiar((string)($datos['estudiosDesc'] ?? ''));
            if ($estudios === '') $estudios = null;
        }

        try {
            $codigo = Codigos::siguiente('seguimientoEgresados');
            Database::ejecutar(
                "INSERT INTO seguimiento_egresados
                    (codigo, egreso, fecha, situacion, empresa, cargo, fecha_ingreso,
                     rango_salarial, relacion_carrera, nivel_estudios, estudios_desc, comentario)
                 VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
                [$codigo, $egreso['codigo'], $fecha, $situacion, $empresa, $cargo, $fechaIngreso,
                 $rango, $relacion, $nivel, $estudios, Validador::limpiar((string)($datos['comentario'] ?? '')) ?: null]
            );
        } catch (PDOException $e) {
            if ($e->getCode() === '23000') {
                Responder::error(['Ya existe un reporte de ese egreso para esa fecha (' . $fecha . ')']);
            }
            /* CHECK condicional de la BD como última línea de defensa */
            if (strpos($e->getMessage(), 'chk_seg_cond_trabajando') !== false) {
                Responder::error(['Si está Trabajando debe indicar empresa y cargo']);
            }
            throw $e;
        }

        /* notificar a Secretaría cuando el egresado reporta (no cuando Secretaría registra) */
        if (!$esSec) {
            Notificaciones::crear('secretaria', 'Nuevo reporte de egresado',
                $u['nombre'] . " reportó: $situacion (" . $egreso['estudiante'] . " — {$egreso['carrera']}).");
        }
        Bitacora::registrar('Reportar seguimiento', "$codigo — {$egreso['codigo']} $situacion");
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    /* ================= 6) panel de métricas de inserción ================= */

    private static function panel(): void
    {
        $u = Auth::requiere();
        if (!self::esSecretaria($u)) Responder::error(['Solo Secretaría ve el panel de egresados'], 403);

        $out = [];
        $out['egresados_total'] = (int)Database::escalar("SELECT COUNT(*) FROM egresos");
        $out['con_seguimiento'] = (int)Database::escalar("SELECT COUNT(DISTINCT egreso) FROM seguimiento_egresados");
        $out['trabajando'] = (int)Database::escalar(
            "SELECT COUNT(DISTINCT egreso) FROM seguimiento_egresados WHERE situacion = 'Trabajando'"
        );
        /* situación actual = último reporte de cada egreso */
        $out['situacion_actual'] = Database::filas(
            "SELECT s.situacion, COUNT(*) AS total
             FROM seguimiento_egresados s
             JOIN (SELECT egreso, MAX(fecha) AS ultima FROM seguimiento_egresados GROUP BY egreso) u2
               ON u2.egreso = s.egreso AND u2.ultima = s.fecha
             GROUP BY s.situacion"
        );
        /* tasa de inserción: egresos con algún reporte Trabajando / total egresados */
        $out['tasa_insercion'] = $out['egresados_total'] > 0
            ? round($out['trabajando'] / $out['egresados_total'] * 100, 1) : 0;
        /* tiempo promedio egreso → primer empleo (días), solo quienes reportaron ingreso */
        $out['dias_promedio_primer_empleo'] = (float)(Database::escalar(
            "SELECT ROUND(AVG(DATEDIFF(s.fecha_ingreso, eg.fecha_egreso)), 1)
             FROM seguimiento_egresados s
             JOIN egresos eg ON eg.codigo = s.egreso
             WHERE s.fecha_ingreso IS NOT NULL"
        ) ?? 0);
        /* distribución por rango salarial (último reporte Trabajando de cada egreso) */
        $out['rangos'] = Database::filas(
            "SELECT s.rango_salarial AS rango, COUNT(*) AS total
             FROM seguimiento_egresados s
             JOIN (SELECT egreso, MAX(fecha) AS ultima FROM seguimiento_egresados WHERE situacion = 'Trabajando' GROUP BY egreso) u2
               ON u2.egreso = s.egreso AND u2.ultima = s.fecha
             WHERE s.situacion = 'Trabajando' AND s.rango_salarial IS NOT NULL
             GROUP BY s.rango_salarial"
        );
        /* egresados por carrera */
        $out['por_carrera'] = Database::filas(
            "SELECT eg.carrera, c.nombre AS nombre, COUNT(*) AS total
             FROM egresos eg JOIN carreras c ON c.codigo = eg.carrera
             GROUP BY eg.carrera, c.nombre ORDER BY total DESC"
        );
        Responder::ok(['registro' => $out]);
    }
}
