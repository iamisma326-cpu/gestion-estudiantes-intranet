<?php
/* AcademicoHandler.php — intranet académica (academico.js)
   GET  /academico/cursos-docente                       → horarios del docente (con cupo ocupado)
   GET  /academico/notas?estudiante=&semestre=          → notas del estudiante
   POST /academico/notas                                → docente guarda nota (upsert)
   POST /academico/notas-lote                           → docente guarda varias
   GET  /academico/notas-estudiante?semestre=           → notasDelPeriodo (bloqueo encuestas) + récord + avance + promedio
   GET  /academico/horario                              → horario del estudiante logueado
   POST /academico/asistencias                          → docente marca manual
   POST /academico/asistencias/confirmar                → auto-asistencia del estudiante
   GET  /academico/asistencias?estudiante=&semestre=    → % por curso
   POST /academico/ventana-abrir / ventana-cerrar       → ventanas auto-asistencia
   GET  /academico/encuestas-activas                    → encuestas activas del semestre
   GET  /academico/encuestas-pendientes                 → sin responder del estudiante
   POST /academico/encuestas/{cod}/responder
   GET  /academico/encuestas-docente                    → reportes de sus cursos
   GET  /academico/evaluaciones?unidad=&semestre=
   POST /academico/evaluaciones                         → upsert (unidad,semestre,tipo)
   DELETE /academico/evaluaciones/{cod}
   GET  /academico/evaluaciones-estudiante              → de los cursos matriculados */

final class AcademicoHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $id = $resto[0] ?? null;
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET') {
            if ($id === 'cursos-docente')       return self::cursosDocente();
            if ($id === 'notas-estudiante')      return self::notasDelPeriodo();
            if ($id === 'horario')               return self::horarioEstudiante();
            if ($id === 'asistencias')           return self::listarAsistencias();
            if ($id === 'encuestas-activas')     return self::encuestasActivas();
            if ($id === 'encuestas-pendientes')  return self::encuestasPendientes();
            if ($id === 'encuestas-docente')     return self::encuestasDocente();
            if ($id === 'evaluaciones')          return self::listarEvaluaciones();
            if ($id === 'evaluaciones-estudiante') return self::evaluacionesEstudiante();
            if ($id === 'notas')                 return self::listarNotas();
        }
        if ($metodo === 'POST') {
            if ($id === 'notas')                return self::guardarNota();
            if ($id === 'notas-lote')           return self::guardarNotasLote();
            if ($id === 'asistencias')          return self::marcarAsistencia();
            if ($id === 'asistencias' && $accion === 'confirmar') return self::confirmarAsistencia();
            if ($id === 'asistencias' . '' && $accion === '') { }
            if ($id === 'ventana-abrir')        return self::abrirVentana();
            if ($id === 'ventana-cerrar')        return self::cerrarVentana();
            if ($id === 'encuestas' && $resto[2] === 'responder') return self::responderEncuesta((string)($resto[1] ?? ''));
            if ($id === 'evaluaciones')         return self::guardarEvaluacion();
        }
        if ($metodo === 'POST' && $id === 'asistencias-confirmar') return self::confirmarAsistencia();
        if ($metodo === 'DELETE' && $id === 'evaluaciones') return self::eliminarEvaluacion((string)($resto[1] ?? ''));
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ================= cursos del docente ================= */

    private static function cursosDocente(): void
    {
        $u = Auth::requiere();
        $codDoc = Auth::docenteDeUsuario($u);
        if (!$codDoc) Responder::lista([]);
        $sem = Semestre::activo() ?? '';
        $sql = 'SELECT h.*, ud.nombre AS unidad_nombre, ud.creditos,
                       (SELECT COUNT(*) FROM matricula_cursos mc JOIN matriculas m ON m.codigo = mc.matricula
                          WHERE mc.unidad = h.unidad AND m.semestre = ? AND m.estado <> \'Anulada\') AS matriculados
                FROM horarios h JOIN unidades_didacticas ud ON ud.codigo = h.unidad
                WHERE h.docente = ?
                ORDER BY h.dia, h.hora_inicio';
        $filas = Database::filas($sql, [$sem, $codDoc]);
        $salida = array_map(function ($h) {
            return [
                'codigo' => $h['codigo'], 'unidad' => $h['unidad'], 'nombre' => $h['unidad_nombre'],
                'carrera' => $h['carrera'], 'ciclo' => $h['ciclo'], 'turno' => $h['turno'],
                'seccion' => $h['seccion'], 'dia' => $h['dia'], 'horaInicio' => substr((string)$h['hora_inicio'], 0, 5),
                'horaFin' => substr((string)$h['hora_fin'], 0, 5), 'aula' => $h['aula'],
                'docente' => $h['docente'], 'cupoTotal' => (int)$h['cupo_total'],
                'matriculados' => (int)$h['matriculados'],
            ];
        }, $filas);
        Responder::lista($salida);
    }

    /* ================= notas ================= */

    private static function listarNotas(): void
    {
        Auth::requiere();
        $est = Validador::limpiar($_GET['estudiante'] ?? '');
        $sem = Validador::limpiar($_GET['semestre'] ?? '');
        $where = [];
        $params = [];
        if ($est !== '') { $where[] = 'n.estudiante = ?'; $params[] = $est; }
        if ($sem !== '') { $where[] = 'n.semestre = ?'; $params[] = $sem; }
        $sql = 'SELECT n.*, ud.nombre AS unidad_nombre, ud.creditos FROM notas n JOIN unidades_didacticas ud ON ud.codigo = n.unidad'
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY n.semestre, ud.nombre';
        Responder::lista(array_map(fn($f) => Tablas::filaAJs($f, 'notas') + ['nombre' => $f['unidad_nombre'], 'creditos' => (int)$f['creditos']], Database::filas($sql, $params)));
    }

    /** Academico.guardarNota (academico.js:40-64) — nota 0-20, ≥10.5 aprueba */
    private static function guardarNota(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        self::upsertNota($c, $u);
        Responder::ok();
    }

    private static function guardarNotasLote(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $unidad = (string)($c['unidad'] ?? '');
        $semestre = (string)($c['semestre'] ?? '') ?: Semestre::activo() ?? '';
        foreach ((array)($c['notas'] ?? []) as $item) {
            $item['unidad'] = $item['unidad'] ?? $unidad;
            $item['semestre'] = $item['semestre'] ?? $semestre;
            self::upsertNota($item, $u);
        }
        Responder::ok();
    }

    private static function upsertNota(array $c, array $u): void
    {
        $est = (string)($c['estudiante'] ?? '');
        $unidad = (string)($c['unidad'] ?? '');
        $semestre = (string)($c['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $veces = max(1, (int)($c['veces'] ?? 1));
        if ($est === '' || $unidad === '' || $semestre === '') {
            Responder::error(['Estudiante, unidad y semestre son obligatorios']);
        }
        $nota = $c['nota'] ?? null;
        if ($nota === null || !is_numeric($nota) || (float)$nota < 0 || (float)$nota > 20) {
            Responder::error(['La nota debe estar entre 0 y 20']);
        }
        $nota = (float)$nota;
        /* RI Art. 83: la nota mínima de aprobación de UD es 13 (igual que el
           CHECK chk_notas_aprobado de la BD — la BD es la última línea) */
        $estado = $nota >= 13 ? 'Aprobado' : 'Desaprobado';

        /* docente: solo sus cursos (cursosDelDocente) */
        if ($u['rol'] === 'Docente') {
            $codDoc = Auth::docenteDeUsuario($u);
            $esSuCurso = Database::escalar('SELECT COUNT(*) FROM horarios WHERE unidad = ? AND docente = ?', [$unidad, $codDoc]);
            if (!(int)$esSuCurso) Responder::error(['Solo puede registrar notas de sus cursos']);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $existe = Database::fila('SELECT codigo FROM notas WHERE estudiante=? AND unidad=? AND semestre=?', [$est, $unidad, $semestre]);
            if ($existe) {
                $pdo->prepare('UPDATE notas SET nota=?, estado=?, veces=? WHERE codigo=?')
                    ->execute([$nota, $estado, $veces, $existe['codigo']]);
                $codigo = $existe['codigo'];
            } else {
                $codigo = Codigos::siguiente('notas');
                $pdo->prepare('INSERT INTO notas (codigo, estudiante, unidad, semestre, nota, estado, veces) VALUES (?,?,?,?,?,?,?)')
                    ->execute([$codigo, $est, $unidad, $semestre, $nota, $estado, $veces]);
            }
            Bitacora::registrar('Guardar nota', $codigo . ' ' . $est . ' ' . $unidad . ' ' . $nota);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /** notasDelPeriodo + bloqueo encuestas + récord + avance (academico.js:277-302) */
    private static function notasDelPeriodo(): void
    {
        $u = Auth::requiere();
        $est = Validador::limpiar($_GET['estudiante'] ?? '');
        if ($est === '' || $u['rol'] === 'Estudiante') $est = Auth::estudianteDeUsuario($u) ?? $est;
        if ($est === '') Responder::error(['No se pudo determinar el estudiante']);
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';

        /* bloqueo: encuestas activas sin responder (academico.js:205-207) */
        $pendientes = Database::escalar(
            "SELECT COUNT(*) FROM encuestas e
             WHERE e.activa = 1 AND e.semestre = ?
               AND NOT EXISTS (SELECT 1 FROM encuestas_respuestas er WHERE er.encuesta = e.codigo AND er.estudiante = ?)",
            [$sem, $est]
        );
        if ((int)$pendientes > 0) {
            Responder::ok(['registro' => ['bloqueado' => true, 'filas' => []]]);
        }

        $filas = Database::filas(
            'SELECT n.unidad, ud.nombre, ud.creditos, n.nota, n.estado, n.veces
             FROM notas n JOIN unidades_didacticas ud ON ud.codigo = n.unidad
             WHERE n.estudiante = ? AND n.semestre = ? ORDER BY ud.nombre',
            [$est, $sem]
        );
        /* promedio ponderado (antes vw_promedio_ponderado — inline: InfinityFree deniega CREATE VIEW) */
        $prom = Database::fila(
            "SELECT ROUND(SUM(n.nota * u.creditos) / NULLIF(SUM(u.creditos), 0), 2) AS promedio
             FROM notas n JOIN unidades_didacticas u ON u.codigo = n.unidad
             WHERE n.estado <> 'Pendiente' AND n.estudiante = ? AND n.semestre = ?",
            [$est, $sem]
        );
        /* récord histórico */
        $record = Database::filas(
            'SELECT n.semestre, n.unidad, ud.nombre, ud.creditos, n.nota, n.estado, n.veces
             FROM notas n JOIN unidades_didacticas ud ON ud.codigo = n.unidad
             WHERE n.estudiante = ? ORDER BY n.semestre, ud.nombre',
            [$est]
        );
        /* avance curricular: plan de la carrera vs notas */
        $avance = self::avanceCurricular($est);
        Responder::ok(['registro' => [
            'bloqueado' => false,
            'filas' => array_map(fn($f) => [
                'unidad' => $f['unidad'], 'nombre' => $f['nombre'], 'creditos' => (int)$f['creditos'],
                'nota' => (float)$f['nota'], 'estado' => $f['estado'], 'veces' => (int)$f['veces'],
            ], $filas),
            'promedio' => $prom ? (float)$prom['promedio'] : 0,
            'record' => array_map(fn($f) => [
                'semestre' => $f['semestre'], 'unidad' => $f['unidad'], 'nombre' => $f['nombre'],
                'creditos' => (int)$f['creditos'], 'nota' => (float)$f['nota'], 'estado' => $f['estado'], 'veces' => (int)$f['veces'],
            ], $record),
            'avance' => $avance,
            'resumenAvance' => [
                'total' => count($avance),
                'aprobados' => count(array_filter($avance, fn($a) => $a['observacion'] === 'Aprobado')),
                'pendientes' => count(array_filter($avance, fn($a) => $a['observacion'] !== 'Aprobado')),
                'porcentaje' => count($avance) ? (int)round(100 * count(array_filter($avance, fn($a) => $a['observacion'] === 'Aprobado')) / count($avance)) : 0,
            ],
        ]]);
    }

    /** avanceCurricular (academico.js:80-94): plan de la carrera vs notas históricas */
    private static function avanceCurricular(string $est): array
    {
        $info = Database::fila(
            "SELECT m.carrera FROM matriculas m WHERE m.estudiante = ? ORDER BY m.semestre DESC LIMIT 1", [$est]
        );
        if (!$info) return [];
        $plan = Database::filas(
            "SELECT u.codigo, u.nombre, u.ciclo FROM unidades_didacticas u WHERE u.carrera = ? AND u.estado='Activo' ORDER BY u.ciclo, u.nombre",
            [$info['carrera']]
        );
        $salida = [];
        foreach ($plan as $ud) {
            $rec = Database::fila(
                'SELECT nota, veces, estado FROM notas WHERE estudiante=? AND unidad=? ORDER BY veces DESC LIMIT 1',
                [$est, $ud['codigo']]
            );
            $salida[] = [
                'codigo' => $ud['codigo'], 'nombre' => $ud['nombre'], 'ciclo' => $ud['ciclo'],
                'nota' => $rec ? (float)$rec['nota'] : null,
                'veces' => $rec ? (int)$rec['veces'] : 0,
                'observacion' => $rec ? $rec['estado'] : 'Pendiente',
            ];
        }
        return $salida;
    }

    /* ================= horario del estudiante ================= */

    private static function horarioEstudiante(): void
    {
        $u = Auth::requiere();
        $est = Validador::limpiar($_GET['estudiante'] ?? '');
        if ($est === '' || $u['rol'] === 'Estudiante') $est = Auth::estudianteDeUsuario($u) ?? $est;
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $m = Database::fila(
            "SELECT * FROM matriculas WHERE estudiante=? AND semestre=? AND estado <> 'Anulada' LIMIT 1",
            [$est, $sem]
        );
        if (!$m) { Responder::lista([]); }
        /* cursos explícitos (matricula_cursos) o carrera/ciclo/turno (academico.js:261-267) */
        $cursos = Database::filas('SELECT unidad FROM matricula_cursos WHERE matricula = ?', [$m['codigo']]);
        $codigos = $cursos ? array_column($cursos, 'unidad') : null;
        $sql = 'SELECT h.*, ud.nombre AS unidad_nombre, ud.creditos, p.nombres AS docente_nombre, p.apellidos AS docente_apellido
                FROM horarios h
                JOIN unidades_didacticas ud ON ud.codigo = h.unidad
                LEFT JOIN docentes d ON d.codigo = h.docente
                LEFT JOIN personas p ON p.id = d.persona_id
                WHERE h.carrera = ? AND h.turno = ? AND h.ciclo = ?';
        $params = [$m['carrera'], $m['turno'], $m['ciclo']];
        if ($codigos) {
            $sql .= ' AND h.unidad IN (' . implode(',', array_fill(0, count($codigos), '?')) . ')';
            array_push($params, ...$codigos);
        }
        $sql .= " ORDER BY FIELD(h.dia,'LU','MA','MI','JU','VI','SA'), h.hora_inicio";
        $filas = Database::filas($sql, $params);
        Responder::lista(array_map(fn($h) => [
            'unidad' => $h['unidad'], 'nombre' => $h['unidad_nombre'], 'creditos' => (int)$h['creditos'],
            'seccion' => $h['seccion'], 'dia' => $h['dia'],
            'horaInicio' => substr((string)$h['hora_inicio'], 0, 5), 'horaFin' => substr((string)$h['hora_fin'], 0, 5),
            'aula' => $h['aula'], 'docente' => $h['docente'],
            'docenteNombre' => trim(($h['docente_nombre'] ?? '') . ' ' . ($h['docente_apellido'] ?? '')),
        ], $filas));
    }

    /* ================= asistencias ================= */

    private static function listarAsistencias(): void
    {
        $u = Auth::requiere();
        $est = Validador::limpiar($_GET['estudiante'] ?? '');
        if ($est === '' || $u['rol'] === 'Estudiante') $est = Auth::estudianteDeUsuario($u) ?? $est;
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $filas = Database::filas(
            'SELECT a.*, ud.nombre AS unidad_nombre FROM asistencias a JOIN unidades_didacticas ud ON ud.codigo = a.unidad
             WHERE a.estudiante = ? AND a.semestre = ? ORDER BY a.fecha DESC',
            [$est, $sem]
        );
        /* % por curso (antes vw_asistencia_curso — inline: InfinityFree deniega CREATE VIEW) */
        $pct = Database::filas(
            "SELECT a.unidad, ud.nombre, COUNT(*) AS total,
                    SUM(a.estado IN ('Presente','Tardanza')) AS asistidas,
                    ROUND(100 * SUM(a.estado IN ('Presente','Tardanza')) / COUNT(*)) AS porcentaje
             FROM asistencias a JOIN unidades_didacticas ud ON ud.codigo = a.unidad
             WHERE a.estudiante = ? AND a.semestre = ?
             GROUP BY a.unidad, ud.nombre", [$est, $sem]
        );
        Responder::ok(['registro' => [
            'filas' => array_map(fn($a) => [
                'codigo' => $a['codigo'], 'unidad' => $a['unidad'], 'nombre' => $a['unidad_nombre'],
                'fecha' => $a['fecha'], 'estado' => $a['estado'],
            ], $filas),
            'porCurso' => array_map(fn($p) => [
                'unidad' => $p['unidad'], 'nombre' => $p['nombre'], 'codigo' => $p['unidad'],
                'total' => (int)$p['total'], 'asistidas' => (int)$p['asistidas'], 'porcentaje' => (int)$p['porcentaje'],
            ], $pct),
        ]]);
    }

    /** docente marca asistencia manual (reemplaza la del día si existe — docente.js:147-154) */
    private static function marcarAsistencia(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $est = (string)($c['estudiante'] ?? '');
        $unidad = (string)($c['unidad'] ?? '');
        $estado = (string)($c['estado'] ?? '');
        $fecha = (string)($c['fecha'] ?? date('Y-m-d'));
        if (!in_array($estado, ['Presente', 'Ausente', 'Tardanza'], true)) {
            Responder::error(['Estado de asistencia inválido']);
        }
        if ($u['rol'] === 'Docente') {
            $codDoc = Auth::docenteDeUsuario($u);
            $esSuCurso = Database::escalar('SELECT COUNT(*) FROM horarios WHERE unidad = ? AND docente = ?', [$unidad, $codDoc]);
            if (!(int)$esSuCurso) Responder::error(['Solo puede registrar asistencias de sus cursos']);
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* reemplaza registro del día (docente.js:149-151) */
            $pdo->prepare('DELETE FROM asistencias WHERE estudiante=? AND unidad=? AND fecha=?')->execute([$est, $unidad, $fecha]);
            $codigo = Codigos::siguiente('asistencias');
            $pdo->prepare('INSERT INTO asistencias (codigo, estudiante, unidad, semestre, fecha, estado) VALUES (?,?,?,?,?,?)')
                ->execute([$codigo, $est, $unidad, Semestre::activo() ?? '', $fecha, $estado]);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    /** confirmarAsistencia del estudiante (academico.js:168-182): ventana activa + 1/día */
    private static function confirmarAsistencia(): void
    {
        $u = Auth::requiere();
        $est = Auth::estudianteDeUsuario($u);
        if (!$est) Responder::error(['Su usuario no está asociado a un estudiante']);
        $c = Responder::cuerpo();
        $unidad = (string)($c['unidad'] ?? '');
        $hoy = date('Y-m-d');
        $hora = date('H:i');

        $ventana = Database::fila(
            "SELECT * FROM auto_asistencia_ventanas
             WHERE activa = 1 AND fecha = ? AND unidad = ? AND ? BETWEEN hora_inicio AND hora_fin LIMIT 1",
            [$hoy, $unidad, $hora . ':00']
        );
        if (!$ventana) Responder::error(['No hay ventana de auto-asistencia activa para este curso']);

        $ya = Database::escalar('SELECT COUNT(*) FROM asistencias WHERE estudiante=? AND unidad=? AND fecha=?', [$est, $unidad, $hoy]);
        if ((int)$ya > 0) Responder::error(['Ya registraste tu asistencia hoy para este curso']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('asistencias');
            $pdo->prepare("INSERT INTO asistencias (codigo, estudiante, unidad, semestre, fecha, estado) VALUES (?,?,?,?,?, 'Presente')")
                ->execute([$codigo, $est, $unidad, Semestre::activo() ?? '', $hoy]);
            $ud = Database::fila('SELECT nombre FROM unidades_didacticas WHERE codigo = ?', [$unidad]);
            Notificaciones::crear($est, 'Asistencia registrada', 'Tu asistencia a ' . ($ud['nombre'] ?? $unidad) . ' fue registrada (auto-asistencia).');
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    /* ================= ventanas auto-asistencia ================= */

    private static function abrirVentana(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $unidad = (string)($c['unidad'] ?? '');
        $turno = (string)($c['turno'] ?? 'M');
        $hi = (string)($c['horaInicio'] ?? '');
        $hf = (string)($c['horaFin'] ?? '');
        if ($unidad === '' || $hi === '' || $hf === '') {
            Responder::error(['Unidad, hora inicio y hora fin son obligatorios']);
        }
        if ($hi >= $hf) Responder::error(['La hora de inicio debe ser menor a la de fin']);
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('autoAsistenciaVentanas');
            $pdo->prepare("INSERT INTO auto_asistencia_ventanas (codigo, unidad, turno, fecha, hora_inicio, hora_fin, activa, creado_por_cod) VALUES (?,?,?,?,?,?,1,?)")
                ->execute([$codigo, $unidad, $turno, date('Y-m-d'), $hi . ':00', $hf . ':00', $u['codigo']]);
            Bitacora::registrar('Abrir ventana auto-asistencia', $unidad . ' ' . $hi . '-' . $hf);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function cerrarVentana(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $codigo = (string)($c['codigo'] ?? '');
        $v = Database::fila('SELECT * FROM auto_asistencia_ventanas WHERE codigo = ?', [$codigo]);
        if (!$v) Responder::error(['Ventana no encontrada']);
        Database::ejecutar('UPDATE auto_asistencia_ventanas SET activa = 0 WHERE codigo = ?', [$codigo]);
        Bitacora::registrar('Cerrar ventana auto-asistencia', $codigo);
        Responder::ok();
    }

    /* ================= encuestas ================= */

    private static function encuestasActivas(): void
    {
        Auth::requiere();
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $filas = Database::filas(
            'SELECT e.*, ud.nombre AS curso_nombre FROM encuestas e JOIN unidades_didacticas ud ON ud.codigo = e.curso
             WHERE e.activa = 1 AND e.semestre = ?', [$sem]
        );
        Responder::lista(self::encuestasAJs($filas));
    }

    private static function encuestasPendientes(): void
    {
        $u = Auth::requiere();
        $est = Auth::estudianteDeUsuario($u);
        if (!$est) { Responder::lista([]); }
        $sem = Semestre::activo() ?? '';
        $filas = Database::filas(
            "SELECT e.*, ud.nombre AS curso_nombre FROM encuestas e JOIN unidades_didacticas ud ON ud.codigo = e.curso
             WHERE e.activa = 1 AND e.semestre = ?
               AND NOT EXISTS (SELECT 1 FROM encuestas_respuestas er WHERE er.encuesta = e.codigo AND er.estudiante = ?)",
            [$sem, $est]
        );
        Responder::lista(self::encuestasAJs($filas));
    }

    private static function encuestasAJs(array $filas): array
    {
        return array_map(function ($e) {
            return [
                'codigo' => $e['codigo'], 'titulo' => $e['titulo'], 'semestre' => $e['semestre'],
                'curso' => $e['curso'], 'cursoNombre' => $e['curso_nombre'] ?? '', 'docente' => $e['docente'],
                'preguntas' => json_decode((string)$e['preguntas'], true) ?? [], 'activa' => (bool)$e['activa'],
            ];
        }, $filas);
    }

    /** responderEncuesta (academico.js:209-225) */
    private static function responderEncuesta(string $codEnc): void
    {
        $u = Auth::requiere();
        $est = Auth::estudianteDeUsuario($u);
        if (!$est) Responder::error(['Su usuario no está asociado a un estudiante']);
        $c = Responder::cuerpo();
        $respuestas = (array)($c['respuestas'] ?? []);

        $enc = Database::fila('SELECT * FROM encuestas WHERE codigo = ?', [$codEnc]);
        if (!$enc || !(int)$enc['activa']) Responder::error(['Encuesta no encontrada o inactiva']);
        $ya = Database::escalar('SELECT COUNT(*) FROM encuestas_respuestas WHERE encuesta=? AND estudiante=?', [$codEnc, $est]);
        if ((int)$ya > 0) Responder::error(['Ya respondiste esta encuesta']);
        $preguntas = json_decode((string)$enc['preguntas'], true) ?? [];
        if (count($respuestas) !== count($preguntas)) {
            Responder::error(['Debes responder todas las preguntas']);
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('encuestasRespuestas');
            $pdo->prepare('INSERT INTO encuestas_respuestas (codigo, encuesta, estudiante, respuestas, fecha) VALUES (?,?,?,?,?)')
                ->execute([$codigo, $codEnc, $est, json_encode($respuestas), date('Y-m-d')]);
            Bitacora::registrar('Responder encuesta', $codEnc);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    /** reportes de encuestas del docente (academico.js:228-246) */
    private static function encuestasDocente(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $codDoc = Auth::docenteDeUsuario($u);
        if ($u['rol'] === 'Docente' && !$codDoc) { Responder::lista([]); }
        $sql = 'SELECT e.*, ud.nombre AS curso_nombre FROM encuestas e JOIN unidades_didacticas ud ON ud.codigo = e.curso';
        $params = [];
        if ($codDoc && $u['rol'] === 'Docente') {
            $sql .= ' WHERE e.docente = ?';
            $params[] = $codDoc;
        }
        $filas = Database::filas($sql, $params);
        $salida = [];
        foreach ($filas as $e) {
            $resp = Database::filas(
                'SELECT respuestas FROM encuestas_respuestas WHERE encuesta = ?', [$e['codigo']]
            );
            $preguntas = json_decode((string)$e['preguntas'], true) ?? [];
            $resumen = [];
            foreach ($preguntas as $i => $p) {
                $valores = [];
                foreach ($resp as $r) {
                    $arr = json_decode((string)$r['respuestas'], true) ?? [];
                    if (is_numeric($arr[$i] ?? null)) $valores[] = (float)$arr[$i];
                }
                $resumen[] = [
                    'pregunta' => $p,
                    'promedio' => $valores ? round(array_sum($valores) / count($valores), 1) : 0,
                    'respuestas' => count($valores),
                ];
            }
            /* participación (antes vw_encuesta_participacion — inline: InfinityFree deniega CREATE VIEW) */
            $part = Database::fila(
                "SELECT COUNT(er.codigo) AS respuestas,
                        ROUND(100 * COUNT(er.codigo) / NULLIF((SELECT COUNT(*)
                           FROM matricula_cursos mc
                           JOIN matriculas m ON m.codigo = mc.matricula
                           WHERE mc.unidad = e.curso AND m.semestre = e.semestre AND m.estado <> 'Anulada'), 0)) AS participacion
                 FROM encuestas e
                 LEFT JOIN encuestas_respuestas er ON er.encuesta = e.codigo
                 WHERE e.codigo = ?
                 GROUP BY e.codigo, e.curso, e.semestre",
                [$e['codigo']]
            );
            $salida[] = [
                'codigo' => $e['codigo'], 'titulo' => $e['titulo'], 'semestre' => $e['semestre'],
                'curso' => $e['curso'], 'cursoNombre' => $e['curso_nombre'] ?? '', 'docente' => $e['docente'],
                'preguntas' => $preguntas,
                'resumen' => $resumen,
                'totalRespuestas' => count($resp),
                'participacion' => $part ? (int)$part['participacion'] : 0,
            ];
        }
        Responder::lista($salida);
    }

    /* ================= evaluaciones ================= */

    private static function listarEvaluaciones(): void
    {
        Auth::requiere();
        $unidad = Validador::limpiar($_GET['unidad'] ?? '');
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $where = ['e.semestre = ?'];
        $params = [$sem];
        if ($unidad !== '') { $where[] = 'e.unidad = ?'; $params[] = $unidad; }
        $filas = Database::filas(
            'SELECT e.*, ud.nombre AS unidad_nombre, u.usuario AS creado_por FROM evaluaciones e
             JOIN unidades_didacticas ud ON ud.codigo = e.unidad
             LEFT JOIN usuarios u ON u.codigo = e.creado_por_cod
             WHERE ' . implode(' AND ', $where) . ' ORDER BY e.fecha',
            $params
        );
        Responder::lista(array_map(fn($e) => [
            'codigo' => $e['codigo'], 'unidad' => $e['unidad'], 'nombre' => $e['unidad_nombre'],
            'semestre' => $e['semestre'], 'tipo' => $e['tipo'], 'fecha' => $e['fecha'],
            'horaInicio' => $e['hora_inicio'] ? substr((string)$e['hora_inicio'], 0, 5) : '',
            'horaFin' => $e['hora_fin'] ? substr((string)$e['hora_fin'], 0, 5) : '',
            'peso' => $e['peso'] !== null ? (float)$e['peso'] : null,
            'observaciones' => $e['observaciones'], 'creadoPor' => $e['creado_por'],
        ], $filas));
    }

    /** guardarEvaluacion (academico.js:327-351) — upsert unidad+semestre+tipo */
    private static function guardarEvaluacion(): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $unidad = (string)($c['unidad'] ?? '');
        $semestre = (string)($c['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $tipo = (string)($c['tipo'] ?? '');
        $fecha = (string)($c['fecha'] ?? '');
        if ($unidad === '' || $semestre === '' || $tipo === '' || $fecha === '') {
            Responder::error(['Unidad, semestre, tipo y fecha son obligatorios']);
        }
        if ($u['rol'] === 'Docente') {
            $codDoc = Auth::docenteDeUsuario($u);
            $esSuCurso = Database::escalar('SELECT COUNT(*) FROM horarios WHERE unidad = ? AND docente = ?', [$unidad, $codDoc]);
            if (!(int)$esSuCurso) Responder::error(['Solo puede programar evaluaciones de sus cursos']);
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $ex = Database::fila('SELECT codigo FROM evaluaciones WHERE unidad=? AND semestre=? AND tipo=?', [$unidad, $semestre, $tipo]);
            if ($ex) {
                $pdo->prepare('UPDATE evaluaciones SET fecha=?, hora_inicio=?, hora_fin=?, peso=?, observaciones=? WHERE codigo=?')
                    ->execute([
                        $fecha,
                        $c['horaInicio'] ? $c['horaInicio'] . ':00' : null,
                        $c['horaFin'] ? $c['horaFin'] . ':00' : null,
                        isset($c['peso']) && $c['peso'] !== null && $c['peso'] !== '' ? (float)$c['peso'] : null,
                        $c['observaciones'] ?? '', $ex['codigo'],
                    ]);
                $codigo = $ex['codigo'];
                Bitacora::registrar('Actualizar evaluación', $codigo . ' ' . $tipo . ' ' . $fecha);
            } else {
                $codigo = Codigos::siguiente('evaluaciones');
                $pdo->prepare('INSERT INTO evaluaciones (codigo, unidad, semestre, tipo, fecha, hora_inicio, hora_fin, peso, observaciones, creado_por_cod) VALUES (?,?,?,?,?,?,?,?,?,?)')
                    ->execute([
                        $codigo, $unidad, $semestre, $tipo, $fecha,
                        $c['horaInicio'] ? $c['horaInicio'] . ':00' : null,
                        $c['horaFin'] ? $c['horaFin'] . ':00' : null,
                        isset($c['peso']) && $c['peso'] !== null && $c['peso'] !== '' ? (float)$c['peso'] : null,
                        $c['observaciones'] ?? '', $u['codigo'],
                    ]);
                Bitacora::registrar('Crear evaluación', $codigo . ' ' . $tipo . ' ' . $fecha);
            }
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function eliminarEvaluacion(string $cod): void
    {
        $u = Auth::requiereRol(['Docente', 'Administrador', 'Secretaría']);
        $ev = Database::fila('SELECT * FROM evaluaciones WHERE codigo = ?', [$cod]);
        if (!$ev) Responder::error(['Evaluación no encontrada']);
        Database::ejecutar('DELETE FROM evaluaciones WHERE codigo = ?', [$cod]);
        Bitacora::registrar('Eliminar evaluación', $cod . ' ' . $ev['tipo']);
        Responder::ok();
    }

    /** evaluacionesDelEstudiante (academico.js:313-324) — de sus cursos matriculados */
    private static function evaluacionesEstudiante(): void
    {
        $u = Auth::requiere();
        $est = Auth::estudianteDeUsuario($u);
        if (!$est) { Responder::lista([]); }
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        /* cursos del estudiante: matricula_cursos o carrera/ciclo/turno */
        $mats = Database::filas(
            "SELECT m.* FROM matriculas m WHERE m.estudiante=? AND m.semestre=? AND m.estado IN ('Matriculado','Reservada')",
            [$est, $sem]
        );
        if (!$mats) { Responder::lista([]); }
        $unidadSet = [];
        foreach ($mats as $m) {
            $cursos = Database::filas('SELECT unidad FROM matricula_cursos WHERE matricula = ?', [$m['codigo']]);
            if ($cursos) {
                foreach ($cursos as $cu) $unidadSet[] = $cu['unidad'];
            } else {
                $hor = Database::filas('SELECT unidad FROM horarios WHERE carrera=? AND turno=? AND ciclo=?', [$m['carrera'], $m['turno'], $m['ciclo']]);
                foreach ($hor as $h) $unidadSet[] = $h['unidad'];
            }
        }
        $unidadSet = array_values(array_unique($unidadSet));
        if (!$unidadSet) { Responder::lista([]); }
        $marcas = implode(',', array_fill(0, count($unidadSet), '?'));
        $params = array_merge([$sem], $unidadSet);
        $filas = Database::filas(
            "SELECT e.*, ud.nombre AS unidad_nombre FROM evaluaciones e JOIN unidades_didacticas ud ON ud.codigo = e.unidad
             WHERE e.semestre = ? AND e.unidad IN ($marcas) ORDER BY e.fecha",
            $params
        );
        Responder::lista(array_map(fn($e) => [
            'codigo' => $e['codigo'], 'unidad' => $e['unidad'], 'nombre' => $e['unidad_nombre'],
            'semestre' => $e['semestre'], 'tipo' => $e['tipo'], 'fecha' => $e['fecha'],
            'horaInicio' => $e['hora_inicio'] ? substr((string)$e['hora_inicio'], 0, 5) : '',
            'horaFin' => $e['hora_fin'] ? substr((string)$e['hora_fin'], 0, 5) : '',
            'peso' => $e['peso'] !== null ? (float)$e['peso'] : null,
            'observaciones' => $e['observaciones'],
        ], $filas));
    }
}
