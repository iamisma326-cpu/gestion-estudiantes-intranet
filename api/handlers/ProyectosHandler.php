<?php
/* ProyectosHandler.php — repositorio de proyectos
   Publica cualquier login (nace Pendiente); aprueba Secretaría/Admin (curaduría);
   todos ven los Publicados; el autor ve los suyos en cualquier estado.
   Archivos: tabla `archivos` (entidad='proyectos', tipo_documento='proyecto').
   Rutas:
   GET  /proyectos[?estado=&carrera=&categoria=&q=]
   GET  /proyectos/{cod}                  → detalle (+1 vista) con archivo dataURL
   POST /proyectos                        → publicar (titulo, descripcion, carrera, semestre, autoresExt, categorias[], dataURL)
   POST /proyectos/{cod}/estado           → {estado: Publicado|Rechazado, motivo} — Secretaría/Admin
   DELETE /proyectos/{cod}                → autor propio o Admin */

final class ProyectosHandler
{
    const CATEGORIAS = ['IA','Web','Móvil','Redes','Datos','Robótica','Otro'];

    public static function manejar(string $metodo, array $resto)
    {
        if ($metodo === 'GET' && empty($resto)) return self::listar();
        if ($metodo === 'GET' && ($resto[1] ?? '') === 'descargar') return self::descargar((string)$resto[0]);
        if ($metodo === 'GET' && !empty($resto)) return self::obtener((string)$resto[0]);
        if ($metodo === 'POST' && ($resto[1] ?? '') === 'estado') return self::cambiarEstado((string)$resto[0]);
        if ($metodo === 'POST' && empty($resto)) return self::publicar();
        if ($metodo === 'DELETE' && !empty($resto)) return self::eliminar((string)$resto[0]);
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- listado público (Publicados) + propios del autor ---------- */

    private static function listar(): void
    {
        $u = Auth::requiere();
        $where = []; $params = [];
        $esCurador = Auth::puedeAprobarProyecto($u);

        if (isset($_GET['estado']) && $_GET['estado'] !== '' && $esCurador) {
            $where[] = 'p.estado = ?'; $params[] = $_GET['estado'];
        } elseif (!$esCurador) {
            /* público: Publicados para todos; los propios del autor en cualquier estado */
            $where[] = "(p.estado = 'Publicado' OR p.autor_cod = ?)"; $params[] = $u['codigo'];
        }
        if (isset($_GET['carrera']) && $_GET['carrera'] !== '') {
            $where[] = 'p.carrera = ?'; $params[] = $_GET['carrera'];
        }
        if (isset($_GET['q']) && $_GET['q'] !== '') {
            $where[] = '(p.titulo LIKE ? OR p.descripcion LIKE ? OR p.autores_ext LIKE ?)';
            $like = '%' . $_GET['q'] . '%';
            array_push($params, $like, $like, $like);
        }
        if (isset($_GET['categoria']) && $_GET['categoria'] !== '') {
            $where[] = 'EXISTS (SELECT 1 FROM proyectos_categorias pc WHERE pc.proyecto = p.codigo AND pc.categoria = ?)';
            $params[] = $_GET['categoria'];
        }

        $sql = "SELECT p.*, u.usuario AS autor, u.nombre AS autor_nombre, c.nombre AS carrera_nombre
                FROM proyectos p
                JOIN usuarios u ON u.codigo = p.autor_cod
                LEFT JOIN carreras c ON c.codigo = p.carrera"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY p.fecha_aprobacion DESC, p.creado DESC";
        $filas = Database::filas($sql, $params);
        Responder::lista(array_map(function ($p) {
            $reg = Tablas::filaAJs($p, 'proyectos');
            $reg['autorNombre'] = $p['autor_nombre'];
            $reg['carreraNombre'] = $p['carrera_nombre'];
            $reg['categorias'] = array_map('current', Database::filas(
                "SELECT categoria FROM proyectos_categorias WHERE proyecto = ? ORDER BY categoria", [$p['codigo']]
            ) ?: []);
            $reg['tieneArchivo'] = (int)Database::escalar(
                "SELECT COUNT(*) FROM archivos WHERE entidad='proyectos' AND registro=? AND tipo_documento='proyecto'", [$p['codigo']]
            ) > 0;
            return $reg;
        }, $filas));
    }

    private static function obtener(string $cod): void
    {
        $u = Auth::requiere();
        $p = Database::fila(
            "SELECT p.*, u.usuario AS autor, u.nombre AS autor_nombre FROM proyectos p
             JOIN usuarios u ON u.codigo = p.autor_cod WHERE p.codigo = ?", [$cod]
        );
        if (!$p) Responder::error(['Proyecto no encontrado'], 404);
        /* privado hasta aprobar (excepto autor y curadores) */
        if ($p['estado'] !== 'Publicado' && $p['autor_cod'] !== $u['codigo'] && !Auth::puedeAprobarProyecto($u)) {
            Responder::error(['Este proyecto aún no es público'], 403);
        }
        /* +1 vista solo en Publicados (antes de armar la respuesta, para que el
           contador ya refleje esta visita) */
        if ($p['estado'] === 'Publicado') {
            Database::ejecutar("UPDATE proyectos SET vistas = vistas + 1 WHERE codigo = ?", [$cod]);
            $p['vistas'] = (int)$p['vistas'] + 1;
        }
        $reg = Tablas::filaAJs($p, 'proyectos');
        $reg['autorNombre'] = $p['autor_nombre'];
        $reg['categorias'] = array_map('current', Database::filas(
            "SELECT categoria FROM proyectos_categorias WHERE proyecto = ? ORDER BY categoria", [$cod]
        ) ?: []);
        $f = Database::fila(
            "SELECT mime, tamano, nombre_archivo_original FROM archivos WHERE entidad='proyectos' AND registro=? AND tipo_documento='proyecto' ORDER BY id DESC LIMIT 1", [$cod]
        );
        $reg['archivo'] = $f ? ['mime' => $f['mime'], 'tamano' => (int)$f['tamano'], 'nombre' => $f['nombre_archivo_original']] : null;
        Responder::ok(['registro' => $reg]);
    }

    private static function descargar(string $cod): void
    {
        $u = Auth::requiere();
        $p = Database::fila("SELECT * FROM proyectos WHERE codigo = ?", [$cod]);
        if (!$p) Responder::error(['Proyecto no encontrado'], 404);
        if ($p['estado'] !== 'Publicado' && $p['autor_cod'] !== $u['codigo'] && !Auth::puedeAprobarProyecto($u)) {
            Responder::error(['Este proyecto aún no es público'], 403);
        }
        $f = Database::fila(
            "SELECT mime, datos, nombre_archivo_original FROM archivos WHERE entidad='proyectos' AND registro=? AND tipo_documento='proyecto' ORDER BY id DESC LIMIT 1", [$cod]
        );
        if (!$f) Responder::error(['El proyecto no tiene archivo adjunto'], 404);
        Responder::ok(['dataUrl' => 'data:' . $f['mime'] . ';base64,' . base64_encode($f['datos']),
                       'nombre' => $f['nombre_archivo_original'] ?: ($cod . '.pdf')]);
    }

    /* ---------- publicar (cualquier login) ---------- */

    private static function publicar(): void
    {
        $u = Auth::requiere();
        $datos = Responder::cuerpo();
        $res = Validador::validar('proyectos', $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        $categorias = (array)($datos['categorias'] ?? []);
        foreach ($categorias as $cat) {
            if (!in_array($cat, self::CATEGORIAS, true)) Responder::error(['Categoría no válida: ' . $cat]);
        }

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('proyectos');
            $pdo->prepare("INSERT INTO proyectos (codigo, titulo, descripcion, carrera, semestre, autor_cod, autores_ext, estado)
                            VALUES (?,?,?,?,?,?,?,'Pendiente')")
                ->execute([
                    $codigo, $datos['titulo'], $datos['descripcion'],
                    Validador::limpiar($datos['carrera'] ?? '') ?: null,
                    Validador::limpiar($datos['semestre'] ?? '') ?: null,
                    $u['codigo'], Validador::limpiar($datos['autoresExt'] ?? '') ?: null,
                ]);
            foreach ($categorias as $cat) {
                $pdo->prepare("INSERT INTO proyectos_categorias (proyecto, categoria) VALUES (?,?)")->execute([$codigo, $cat]);
            }
            /* archivo adjunto opcional (dataURL) — reutiliza tabla archivos */
            $dataURL = (string)($datos['dataURL'] ?? '');
            if ($dataURL !== '') {
                $bin = EstudiantesHandler::decodificarDataUrl($dataURL, $mime);
                if ($bin === null) Responder::error(['Archivo inválido']);
                if (strlen($bin) > 5000000) Responder::error(['El archivo excede 5 MB']);
                $pdo->prepare("INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod, nombre_archivo_original)
                                VALUES ('proyectos', ?, 'proyecto', ?, ?, ?, ?, ?)")
                    ->execute([$codigo, $mime, strlen($bin), $bin, $u['codigo'],
                               Validador::limpiar($datos['nombreArchivo'] ?? '') ?: ($codigo . '.pdf')]);
            }
            Notificaciones::crear('secretaria', 'Proyecto pendiente de aprobación',
                "El proyecto '$codigo — " . mb_substr($datos['titulo'], 0, 60) . "' espera revisión.");
            Bitacora::registrar('Publicar proyecto', "$codigo — " . $datos['titulo']);
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $codigo]]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /* ---------- aprobar/rechazar (Secretaría/Admin — curaduría D3) ---------- */

    private static function cambiarEstado(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeAprobarProyecto($u)) {
            Responder::error(['Solo Secretaría puede aprobar proyectos'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $nuevo = (string)($cuerpo['estado'] ?? '');
        if (!in_array($nuevo, ['Publicado', 'Rechazado'], true)) Responder::error(['Estado no válido']);

        $p = Database::fila("SELECT * FROM proyectos WHERE codigo = ?", [$cod]);
        if (!$p) Responder::error(['Proyecto no encontrado'], 404);
        if ($p['estado'] !== 'Pendiente') Responder::error(['El proyecto ya fue ' . strtolower($p['estado'])]);

        $fecha = $nuevo === 'Publicado' ? date('Y-m-d') : null;
        Database::ejecutar("UPDATE proyectos SET estado=?, aprobado_cod=?, fecha_aprobacion=? WHERE codigo=?",
            [$nuevo, $u['codigo'], $fecha, $cod]);
        $autor = Database::escalar("SELECT usuario FROM usuarios WHERE codigo = ?", [$p['autor_cod']]);
        Notificaciones::crear((string)$autor, 'Proyecto ' . $nuevo,
            $nuevo === 'Publicado'
                ? "¡Su proyecto $cod fue PUBLICADO en el repositorio institucional!"
                : "Su proyecto $cod fue rechazado." . (!empty($cuerpo['motivo']) ? ' Motivo: ' . $cuerpo['motivo'] : ''));
        Bitacora::registrar($nuevo === 'Publicado' ? 'Aprobar proyecto' : 'Rechazar proyecto', $cod);
        Responder::ok();
    }

    /* ---------- eliminar (autor propio o Admin) ---------- */

    private static function eliminar(string $cod): void
    {
        $u = Auth::requiere();
        $p = Database::fila("SELECT * FROM proyectos WHERE codigo = ?", [$cod]);
        if (!$p) Responder::error(['Proyecto no encontrado'], 404);
        if ($p['autor_cod'] !== $u['codigo'] && !Auth::esRol($u, 'Administrador')) {
            Responder::prohibido('Solo el autor o Administrador pueden eliminar el proyecto');
        }
        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $pdo->prepare("DELETE FROM archivos WHERE entidad='proyectos' AND registro=?")->execute([$cod]);
            $pdo->prepare("DELETE FROM proyectos WHERE codigo = ?")->execute([$cod]);  /* categorias: ON DELETE CASCADE */
            Bitacora::registrar('Eliminar proyecto', $cod);
            $pdo->commit();
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
        Responder::ok();
    }
}
