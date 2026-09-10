<?php
/* RecursosHandler.php — recursos académicos (recursos.js) + reportes (documentos.js)
   GET    /recursos/silabos?curso=&semestre=          → lista con dataURL
   POST   /recursos/silabos                          → subir PDF (upsert curso+semestre)
   DELETE /recursos/silabos/{cod}
   GET    /recursos/cursos-externos                  → activos
   POST   /recursos/cursos-externos                  → crear (Sec/Admin)
   PUT    /recursos/cursos-externos/{cod} · DELETE /recursos/cursos-externos/{cod}
   GET    /recursos/certificados                     → del estudiante
   POST   /recursos/certificados                     → registrar PDF
   POST   /recursos/certificados/{cod}/validar
   GET    /reportes/nomina?semestre=&carrera=&ciclo=&turno=
   GET    /reportes/dashboard                        → resumen por rol */

final class RecursosHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $id = $resto[0] ?? null;
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET'  && $id === 'silabos')         return self::listarSilabos();
        if ($metodo === 'POST' && $id === 'silabos')         return self::subirSilabo();
        if ($metodo === 'DELETE' && $id === 'silabos')       return self::eliminarSilabo((string)($resto[1] ?? ''));

        if ($metodo === 'GET'  && $id === 'cursos-externos') return self::listarCursosExternos();
        if ($metodo === 'POST' && $id === 'cursos-externos') return self::guardarCursoExterno(null);
        if ($metodo === 'PUT'  && $id === 'cursos-externos') return self::guardarCursoExterno((string)($resto[1] ?? ''));
        if ($metodo === 'DELETE' && $id === 'cursos-externos') return self::eliminarCursoExterno((string)($resto[1] ?? ''));

        if ($metodo === 'GET'  && $id === 'certificados')    return self::listarCertificados();
        if ($metodo === 'POST' && $id === 'certificados')    return self::registrarCertificado();
        if ($metodo === 'POST' && $accion === 'validar')     return self::validarCertificado((string)$id);

        Responder::error(['Ruta no encontrada'], 404);
    }

    public static function reportes(string $metodo, array $resto)
    {
        $id = $resto[0] ?? '';
        if ($id === 'nomina')    return self::nomina();
        if ($id === 'dashboard') return self::dashboard();
        Responder::error(['Reporte no encontrado'], 404);
    }

    /* ================= sílabos ================= */

    private static function listarSilabos(): void
    {
        Auth::requiere();
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $curso = Validador::limpiar($_GET['curso'] ?? '');
        $where = ['s.semestre = ?'];
        $params = [$sem];
        if ($curso !== '') { $where[] = 's.curso = ?'; $params[] = $curso; }
        $filas = Database::filas(
            'SELECT s.*, ud.nombre AS curso_nombre, u.usuario AS subido_por FROM silabos s
             JOIN unidades_didacticas ud ON ud.codigo = s.curso
             LEFT JOIN usuarios u ON u.codigo = s.subido_cod
             WHERE ' . implode(' AND ', $where),
            $params
        );
        $salida = [];
        foreach ($filas as $s) {
            $arch = Database::fila(
                "SELECT mime, datos FROM archivos WHERE entidad='silabos' AND registro=? AND tipo_documento='silabo' ORDER BY id DESC LIMIT 1",
                [$s['codigo']]
            );
            $salida[] = [
                'codigo' => $s['codigo'], 'curso' => $s['curso'], 'cursoNombre' => $s['curso_nombre'],
                'semestre' => $s['semestre'], 'nombreArchivo' => $s['nombre_archivo'], 'subidoPor' => $s['subido_por'],
                'archivo' => $arch ? 'data:' . $arch['mime'] . ';base64,' . base64_encode($arch['datos']) : '',
            ];
        }
        Responder::lista($salida);
    }

    /** Recursos.subirSilabo (recursos.js:16-38) — PDF, upsert curso+semestre */
    private static function subirSilabo(): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        $curso = (string)($c['curso'] ?? '');
        $sem = (string)($c['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $dataURL = (string)($c['dataURL'] ?? '');
        $nombreArchivo = (string)($c['nombreArchivo'] ?? '');
        if ($curso === '') Responder::error(['Seleccione un curso']);
        if (!str_starts_with($dataURL, 'data:application/pdf')) {
            Responder::error(['El silabo debe ser un archivo PDF']);
        }
        $bin = EstudiantesHandler::decodificarDataUrl($dataURL, $mime);
        if ($bin === null) Responder::error(['PDF inválido']);
        if (strlen($bin) > 2000000) Responder::error(['El archivo excede 2 MB']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $previo = Database::fila('SELECT * FROM silabos WHERE curso = ? AND semestre = ?', [$curso, $sem]);
            if ($previo) {
                $codigo = $previo['codigo'];
                $pdo->prepare("DELETE FROM archivos WHERE entidad='silabos' AND registro=? AND tipo_documento='silabo'")->execute([$codigo]);
                $pdo->prepare('UPDATE silabos SET nombre_archivo=?, subido_cod=? WHERE codigo=?')
                    ->execute([$nombreArchivo, $u['codigo'], $codigo]);
                Bitacora::registrar('Actualizar silabo', $curso);
            } else {
                $codigo = Codigos::siguiente('silabos');
                $pdo->prepare('INSERT INTO silabos (codigo, curso, semestre, nombre_archivo, subido_cod) VALUES (?,?,?,?,?)')
                    ->execute([$codigo, $curso, $sem, $nombreArchivo, $u['codigo']]);
                Bitacora::registrar('Subir silabo', $curso);
            }
            $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod) VALUES ('silabos', ?, 'silabo', ?, ?, ?, ?)")
                ->execute([$codigo, $mime, strlen($bin), $bin, $u['codigo']]);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function eliminarSilabo(string $cod): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $s = Database::fila('SELECT * FROM silabos WHERE codigo = ?', [$cod]);
        if (!$s) Responder::error(['Silabo no encontrado'], 404);
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $pdo->prepare("DELETE FROM archivos WHERE entidad='silabos' AND registro=? AND tipo_documento='silabo'")->execute([$cod]);
            $pdo->prepare('DELETE FROM silabos WHERE codigo = ?')->execute([$cod]);
            Bitacora::registrar('Eliminar silabo', $cod);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    /* ================= cursos externos ================= */

    private static function listarCursosExternos(): void
    {
        Auth::requiere();
        $soloActivos = !isset($_GET['todos']);
        $sql = 'SELECT * FROM cursos_externos' . ($soloActivos ? ' WHERE activo = 1' : '') . ' ORDER BY nombre';
        Responder::lista(Tablas::filasAJs(Database::filas($sql), 'cursosExternos'));
    }

    /** Recursos.guardarCursoExterno (recursos.js:53-69) */
    private static function guardarCursoExterno(?string $cod): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $c = Responder::cuerpo();
        if (empty($c['nombre']) || empty($c['entidad']) || empty($c['url'])) {
            Responder::error(['Nombre, entidad y enlace son obligatorios']);
        }
        if (!preg_match('#^https?://#', $c['url'])) {
            Responder::error(['El enlace debe iniciar con http:// o https://']);
        }
        if ($cod) {
            Database::ejecutar(
                'UPDATE cursos_externos SET nombre=?, entidad=?, url=?, categoria=?, duracion=?, certificado=?, activo=? WHERE codigo=?',
                [$c['nombre'], $c['entidad'], $c['url'], $c['categoria'] ?? 'Otro', $c['duracion'] ?? '',
                !empty($c['certificado']) ? 1 : 0, !empty($c['activo']) ? 1 : 0, $cod]
            );
            Bitacora::registrar('Actualizar curso externo', $c['nombre']);
            Responder::ok(['registro' => ['codigo' => $cod]]);
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('cursosExternos');
            $pdo->prepare('INSERT INTO cursos_externos (codigo, nombre, entidad, url, categoria, duracion, certificado, activo) VALUES (?,?,?,?,?,?,?,1)')
                ->execute([$codigo, $c['nombre'], $c['entidad'], $c['url'], $c['categoria'] ?? 'Otro', $c['duracion'] ?? '', !empty($c['certificado']) ? 1 : 0]);
            Bitacora::registrar('Registrar curso externo', $c['nombre']);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function eliminarCursoExterno(string $cod): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $n = Database::ejecutar('DELETE FROM cursos_externos WHERE codigo = ?', [$cod]);
        if ($n === 0) Responder::error(['Curso externo no encontrado'], 404);
        Bitacora::registrar('Eliminar curso externo', $cod);
        Responder::ok();
    }

    /* ================= certificados externos ================= */

    private static function listarCertificados(): void
    {
        $u = Auth::requiere();
        $est = Validador::limpiar($_GET['estudiante'] ?? '');
        if ($est === '' || $u['rol'] === 'Estudiante') $est = Auth::estudianteDeUsuario($u) ?? $est;
        if ($est === '') Responder::lista([]);
        $filas = Database::filas(
            'SELECT cx.*, ce.nombre AS curso_nombre, ce.entidad, ce.url FROM certificados_externos cx
             JOIN cursos_externos ce ON ce.codigo = cx.curso WHERE cx.estudiante = ?',
            [$est]
        );
        $salida = [];
        foreach ($filas as $f) {
            $arch = Database::fila(
                "SELECT mime, datos FROM archivos WHERE entidad='certificados_externos' AND registro=? AND tipo_documento='certificado' ORDER BY id DESC LIMIT 1",
                [$f['codigo']]
            );
            $salida[] = [
                'codigo' => $f['codigo'], 'estudiante' => $f['estudiante'], 'curso' => $f['curso'],
                'cursoDatos' => ['nombre' => $f['curso_nombre'], 'entidad' => $f['entidad'], 'url' => $f['url']],
                'nombreArchivo' => $f['nombre_archivo'], 'fechaRegistro' => $f['fecha_registro'],
                'validado' => (bool)$f['validado'],
                'archivo' => $arch ? 'data:' . $arch['mime'] . ';base64,' . base64_encode($arch['datos']) : '',
            ];
        }
        Responder::lista($salida);
    }

    /** Recursos.registrarCertificado (recursos.js:84-104) — 1 por estudiante+curso */
    private static function registrarCertificado(): void
    {
        $u = Auth::requiere();
        $c = Responder::cuerpo();
        $codEst = $c['estudiante'] ?? null;
        if ($codEst === null && $u['rol'] === 'Estudiante') $codEst = Auth::estudianteDeUsuario($u);
        if (!$codEst) Responder::error(['No se pudo determinar el estudiante']);
        if ($u['rol'] === 'Estudiante' && Auth::estudianteDeUsuario($u) !== $codEst) Responder::prohibido();

        $curso = (string)($c['curso'] ?? '');
        $dataURL = (string)($c['dataURL'] ?? '');
        $nombreArchivo = (string)($c['nombreArchivo'] ?? '');

        $cursoObj = Database::fila('SELECT * FROM cursos_externos WHERE codigo = ?', [$curso]);
        if (!$cursoObj) Responder::error(['Curso externo no encontrado']);
        if (!str_starts_with($dataURL, 'data:application/pdf')) {
            Responder::error(['El certificado debe ser un archivo PDF']);
        }
        $ya = Database::escalar('SELECT COUNT(*) FROM certificados_externos WHERE estudiante=? AND curso=?', [$codEst, $curso]);
        if ((int)$ya > 0) Responder::error(['Ya registraste un certificado para este curso']);
        $bin = EstudiantesHandler::decodificarDataUrl($dataURL, $mime);
        if ($bin === null) Responder::error(['PDF inválido']);
        if (strlen($bin) > 2000000) Responder::error(['El archivo excede 2 MB']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('certificadosExternos');
            $pdo->prepare('INSERT INTO certificados_externos (codigo, estudiante, curso, nombre_archivo, fecha_registro, validado) VALUES (?,?,?,?,?,0)')
                ->execute([$codigo, $codEst, $curso, $nombreArchivo, date('Y-m-d')]);
            $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod) VALUES ('certificados_externos', ?, 'certificado', ?, ?, ?, ?)")
                ->execute([$codigo, $mime, strlen($bin), $bin, $u['codigo']]);
            Bitacora::registrar('Registrar certificado externo', $cursoObj['nombre']);
            Notificaciones::crear($codEst, 'Certificado registrado',
                'Tu certificado de «' . $cursoObj['nombre'] . '» quedó registrado y será validado por Secretaría.');
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    /** Recursos.validarCertificado (recursos.js:106-117) */
    private static function validarCertificado(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeValidarCertificado($u)) {
            Responder::error(['Su rol no permite validar certificados (solo Secretaría)'], 403);
        }
        $ok = !empty(Responder::cuerpo()['ok']);
        $cx = Database::fila('SELECT * FROM certificados_externos WHERE codigo = ?', [$cod]);
        if (!$cx) Responder::error(['Certificado no encontrado'], 404);
        Database::ejecutar('UPDATE certificados_externos SET validado = ? WHERE codigo = ?', [(int)$ok, $cod]);
        $curso = Database::fila('SELECT nombre FROM cursos_externos WHERE codigo = ?', [$cx['curso']]);
        Bitacora::registrar($ok ? 'Validar certificado externo' : 'Rechazar certificado externo', $cod . ' — ' . ($curso['nombre'] ?? ''));
        Notificaciones::crear($cx['estudiante'], $ok ? 'Certificado validado' : 'Certificado no validado',
            $ok ? 'Tu certificado fue validado por Secretaría.' : 'Tu certificado no pudo validarse. Acércate a Secretaría.');
        Responder::ok();
    }

    /* ================= reportes ================= */

    /** Matriculas.nomina (matriculas.js:188-199) — nómina MINEDU */
    private static function nomina(): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $sem = Validador::limpiar($_GET['semestre'] ?? '') ?: Semestre::activo() ?? '';
        $carrera = Validador::limpiar($_GET['carrera'] ?? '');
        $ciclo = Validador::limpiar($_GET['ciclo'] ?? '');
        $turno = Validador::limpiar($_GET['turno'] ?? '');
        $filas = Database::filas(
            "SELECT m.codigo AS matricula, m.estudiante, p.apellidos, p.nombres, p.numero_documento AS dni, m.carrera, m.ciclo, m.turno
             FROM matriculas m
             JOIN estudiantes e ON e.codigo = m.estudiante
             JOIN personas p ON p.id = e.persona_id
             WHERE m.semestre = ? AND m.carrera = ? AND m.ciclo = ? AND m.turno = ? AND m.estado = 'Matriculado'
             ORDER BY p.apellidos, p.nombres",
            [$sem, $carrera, $ciclo, $turno]
        );
        Responder::lista(array_map(fn($f) => [
            'matricula' => ['codigo' => $f['matricula'], 'estudiante' => $f['estudiante'], 'carrera' => $f['carrera'], 'ciclo' => $f['ciclo'], 'turno' => $f['turno']],
            'estudiante' => ['codigo' => $f['estudiante'], 'apellidos' => $f['apellidos'], 'nombres' => $f['nombres'], 'dni' => $f['dni']],
        ], $filas));
    }

    /** resumen del dashboard por rol (dashboard.js) */
    private static function dashboard(): void
    {
        $u = Auth::requiere();
        $sem = Semestre::activo() ?? '';
        $salida = ['semestre' => $sem];

        if (Auth::esRol($u, 'Administrador', 'Secretaría')) {
            $salida['matriculas'] = Database::fila(
                "SELECT SUM(estado='Matriculado') matriculados, SUM(estado='En trámite') enTramite,
                        SUM(estado='Reservada') reservadas, SUM(estado='Anulada') anuladas, COUNT(*) total
                 FROM matriculas WHERE semestre = ?", [$sem]
            ) ?: [];
            $salida['pagosPendientes'] = (int)Database::escalar("SELECT COUNT(*) FROM pagos WHERE voucher_estado='Pendiente'");
            $salida['tramites'] = Database::filas(
                'SELECT estado, COUNT(*) n FROM tramites GROUP BY estado'
            );
            $salida['fotosPendientes'] = (int)Database::escalar("SELECT COUNT(*) FROM estudiantes WHERE foto_estado='Pendiente'");
            $salida['estudiantesTotal'] = (int)Database::escalar('SELECT COUNT(*) FROM estudiantes');
        }
        if (Auth::esRol($u, 'Tesorería')) {
            $salida['vouchersPendientes'] = (int)Database::escalar("SELECT COUNT(*) FROM pagos WHERE voucher_estado='Pendiente'");
            $salida['pagosHoy'] = (int)Database::escalar('SELECT COUNT(*) FROM pagos WHERE fecha = CURDATE()');
        }
        if ($u['rol'] === 'Estudiante') {
            $est = Auth::estudianteDeUsuario($u);
            if ($est) {
                $m = Database::fila(
                    "SELECT * FROM matriculas WHERE estudiante = ? AND semestre = ? AND estado <> 'Anulada' LIMIT 1",
                    [$est, $sem]
                );
                $salida['matricula'] = $m ? Tablas::filaAJs($m, 'matriculas') : null;
                $salida['tramitesAbiertos'] = (int)Database::escalar(
                    "SELECT COUNT(*) FROM tramites WHERE estudiante = ? AND estado IN ('Pendiente','En proceso','Listo para recojo')", [$est]
                );
                $salida['notificacionesNoLeidas'] = (int)Database::escalar(
                    'SELECT COUNT(*) FROM notificaciones WHERE destinatario IN (?, ?) AND leida = 0', [$u['usuario'], $est]
                );
            }
        }
        if ($u['rol'] === 'Docente') {
            $codDoc = Auth::docenteDeUsuario($u);
            $salida['cursos'] = $codDoc ? (int)Database::escalar(
                'SELECT COUNT(DISTINCT unidad) FROM horarios WHERE docente = ?', [$codDoc]
            ) : 0;
        }
        Responder::ok(['registro' => $salida]);
    }
}
