<?php
/* EstudiantesHandler.php — estudiantes + workflow de fotografía (Portal 2.0)
   Rutas:
   GET    /estudiantes[?q=&fotoEstado=]
   GET    /estudiantes/fotos-pendientes
   GET    /estudiantes/{cod}
   GET    /estudiantes/{cod}/foto          → dataURL (compat UI)
   POST   /estudiantes                     → insertar
   PUT    /estudiantes/{cod}              → actualizar
   DELETE /estudiantes/{cod}              → eliminar
   POST   /estudiantes/{cod}/subir-foto   → workflow F2 (EstudiantesNegocio.subirFoto)
   POST   /estudiantes/{cod}/aprobar-foto → Secretaría (EstudiantesNegocio.aprobarFoto)
   POST   /estudiantes/{cod}/rechazar-foto→ Secretaría */

final class EstudiantesHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        $accion = $resto[1] ?? '';

        if ($metodo === 'GET' && ($resto[0] ?? '') === 'fotos-pendientes') return self::fotosPendientes();
        if ($metodo === 'GET' && $accion === 'foto')  return self::foto($resto[0]);
        if ($metodo === 'POST' && $accion === 'subir-foto')    return self::subirFoto($resto[0]);
        if ($metodo === 'POST' && $accion === 'aprobar-foto')  return self::aprobarFoto($resto[0]);
        if ($metodo === 'POST' && $accion === 'rechazar-foto') return self::rechazarFoto($resto[0]);

        /* CRUD delegado al genérico con parámetros de lista propios */
        if ($metodo === 'GET' && empty($resto)) return self::listar();

        /* el resto al CRUD genérico */
        $id = $resto[0] ?? null;
        if ($metodo === 'GET' && $id) return self::obtener($id);
        if ($metodo === 'POST') return EntidadesHandler::insertar('estudiantes', Responder::cuerpo());
        if ($metodo === 'PUT' || $metodo === 'PATCH') return EntidadesHandler::actualizar('estudiantes', (string)$id, Responder::cuerpo());
        if ($metodo === 'DELETE' && $id) return EntidadesHandler::eliminar('estudiantes', (string)$id);
        Responder::error(['Ruta no encontrada'], 404);
    }

    private static function listar(): void
    {
        Auth::requiere();
        $q = Validador::limpiar($_GET['q'] ?? '');
        $fotoEstado = Validador::limpiar($_GET['fotoEstado'] ?? '');
        $sql = 'SELECT e.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.fecha_nac,
                       p.sexo, p.direccion, p.distrito, p.telefono, p.correo
                FROM estudiantes e JOIN personas p ON p.id = e.persona_id';
        $where = [];
        $params = [];
        if ($q !== '') {
            $where[] = '(e.codigo LIKE ? OR p.apellidos LIKE ? OR p.nombres LIKE ? OR p.numero_documento LIKE ? OR CONCAT(p.apellidos, " ", p.nombres) LIKE ?)';
            $like = "%$q%";
            array_push($params, $like, $like, $like, $like, $like);
        }
        if ($fotoEstado !== '') { $where[] = 'e.foto_estado = ?'; $params[] = $fotoEstado; }
        if ($where) $sql .= ' WHERE ' . implode(' AND ', $where);
        $sql .= ' ORDER BY p.apellidos, p.nombres';
        Responder::lista(Tablas::filasAJs(Database::filas($sql, $params), 'estudiantes'));
    }

    private static function obtener(string $cod): void
    {
        Auth::requiere();
        $fila = Database::fila(
            'SELECT e.*, p.apellidos, p.nombres, p.numero_documento AS dni, p.fecha_nac,
                    p.sexo, p.direccion, p.distrito, p.telefono, p.correo
             FROM estudiantes e JOIN personas p ON p.id = e.persona_id
             WHERE e.codigo = ?', [$cod]);
        if (!$fila) Responder::error(['Estudiante no encontrado'], 404);
        $registro = Tablas::filaAJs($fila, 'estudiantes');
        /* foto como dataURL (compat UI) */
        $foto = Database::fila(
            "SELECT mime, datos FROM archivos WHERE entidad='estudiantes' AND registro=? AND tipo_documento='foto' ORDER BY id DESC LIMIT 1",
            [$cod]
        );
        $registro['foto'] = $foto ? 'data:' . $foto['mime'] . ';base64,' . base64_encode($foto['datos']) : '';
        Responder::ok(['registro' => $registro]);
    }

    private static function fotosPendientes(): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        Responder::lista(Tablas::filasAJs(
            Database::filas("SELECT e.*, p.apellidos, p.nombres, p.numero_documento AS dni
                             FROM estudiantes e JOIN personas p ON p.id = e.persona_id
                             WHERE foto_estado = 'Pendiente' ORDER BY p.apellidos"),
            'estudiantes'
        ));
    }

    private static function foto(string $cod): void
    {
        Auth::requiere();
        $f = Database::fila(
            "SELECT mime, datos FROM archivos WHERE entidad='estudiantes' AND registro=? AND tipo_documento='foto' ORDER BY id DESC LIMIT 1",
            [$cod]
        );
        if (!$f) Responder::error(['Sin foto'], 404);
        Responder::ok(['dataUrl' => 'data:' . $f['mime'] . ';base64,' . base64_encode($f['datos'])]);
    }

    /* ============ workflow foto (estudiantes.js:9-83) ============ */

    private static function subirFoto(string $cod): void
    {
        $u = Auth::requiere();
        $cuerpo = Responder::cuerpo();
        $dataURL = (string)($cuerpo['dataURL'] ?? '');

        $est = Database::fila('SELECT * FROM estudiantes WHERE codigo = ?', [$cod]);
        if (!$est) Responder::error(['Estudiante no existe'], 404);
        if (!preg_match('#^data:image/(png|jpe?g)#', $dataURL)) {
            Responder::error(['La foto debe ser imagen PNG o JPG']);
        }
        $bin = self::decodificarDataUrl($dataURL, $mime);
        if ($bin === null) Responder::error(['La foto debe ser imagen PNG o JPG']);
        if (strlen($bin) > 1200000) Responder::error(['La foto excede 1 MB. Tómela con menor resolución.']);
        $reintentos = (int)$est['reintentos_foto'];
        if ($reintentos >= 3 && $est['foto_estado'] === 'Rechazada') {
            Responder::error(['Ha agotado los 3 intentos para la foto. Contacte a Secretaría.']);
        }
        /* el propio estudiante o Secretaría/Admin pueden subir */
        $esDueño = Auth::estudianteDeUsuario($u) === $cod;
        if (!$esDueño && !Auth::esRol($u, 'Administrador', 'Secretaría')) {
            Responder::prohibido();
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* reemplaza blob previo */
            $pdo->prepare("DELETE FROM archivos WHERE entidad='estudiantes' AND registro=? AND tipo_documento='foto'")->execute([$cod]);
            $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_por) VALUES ('estudiantes', ?, 'foto', ?, ?, ?, ?)")
                ->execute([$cod, $mime, strlen($bin), $bin, $u['usuario']]);
            $pdo->prepare("UPDATE estudiantes SET foto_estado='Pendiente', motivo_rechazo_foto='', reintentos_foto = reintentos_foto + 1, fecha_aprobacion_foto=NULL WHERE codigo=?")
                ->execute([$cod]);
            Bitacora::registrar('Subir foto', $cod);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }

    private static function aprobarFoto(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeAprobarFoto($u)) {
            Responder::error(['Su rol no permite aprobar fotos (solo Secretaría)'], 403);
        }
        $est = Database::fila('SELECT * FROM estudiantes WHERE codigo = ?', [$cod]);
        if (!$est) Responder::error(['Estudiante no existe'], 404);
        if ($est['foto_estado'] !== 'Pendiente') {
            Responder::error(['La foto no está pendiente de revisión']);
        }
        $hoy = date('Y-m-d');
        Database::ejecutar("UPDATE estudiantes SET foto_estado='Aprobada', motivo_rechazo_foto=NULL, fecha_aprobacion_foto=? WHERE codigo=?", [$hoy, $cod]);
        Bitacora::registrar('Aprobar foto', $cod);
        /* sincroniza matrícula en trámite (estudiantes.js:44-47) */
        $sem = Semestre::activo();
        if ($sem) {
            Database::ejecutar("UPDATE matriculas SET foto_ok = 1 WHERE estudiante = ? AND semestre = ? AND estado = 'En trámite'", [$cod, $sem]);
        }
        Notificaciones::crear($cod, 'Foto aprobada', 'Su fotografía fue aprobada por Secretaría Académica.');
        Responder::ok();
    }

    private static function rechazarFoto(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeAprobarFoto($u)) {
            Responder::error(['Su rol no permite rechazar fotos (solo Secretaría)'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $motivo = Validador::limpiar($cuerpo['motivo'] ?? '');
        $est = Database::fila('SELECT * FROM estudiantes WHERE codigo = ?', [$cod]);
        if (!$est) Responder::error(['Estudiante no existe'], 404);
        if ($est['foto_estado'] !== 'Pendiente') {
            Responder::error(['La foto no está pendiente de revisión']);
        }
        if ($motivo === '') Responder::error(['Indique el motivo del rechazo']);
        Database::ejecutar("UPDATE estudiantes SET foto_estado='Rechazada', motivo_rechazo_foto=? WHERE codigo=?", [$motivo, $cod]);
        Bitacora::registrar('Rechazar foto', $cod . ' (' . $motivo . ')');
        $sem = Semestre::activo();
        if ($sem) {
            Database::ejecutar("UPDATE matriculas SET foto_ok = 0 WHERE estudiante = ? AND semestre = ? AND estado = 'En trámite'", [$cod, $sem]);
        }
        Notificaciones::crear($cod, 'Foto rechazada',
            'Su fotografía fue rechazada. Motivo: ' . $motivo . '. Puede volver a subirla (intento ' . (int)$est['reintentos_foto'] . ' de 3).');
        Responder::ok();
    }

    /** dataURL → (bytes, mime); null si inválido */
    public static function decodificarDataUrl(string $dataURL, ?string &$mime = null): ?string
    {
        if (!preg_match('#^data:([^;]+);base64,(.*)$#s', $dataURL, $m)) return null;
        $mime = $m[1];
        $bin = base64_decode($m[2], true);
        return $bin === false ? null : $bin;
    }
}
