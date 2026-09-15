<?php
/* index.php — front controller de la API (api/index.php)
   Ruteo: /api/{recurso}[/{id}[/{accion}]] por método HTTP. */

declare(strict_types=1);

/* cargar fuentes */
require __DIR__ . '/src/Database.php';
require __DIR__ . '/src/Responder.php';
require __DIR__ . '/src/Tablas.php';
require __DIR__ . '/src/Validador.php';
require __DIR__ . '/src/Codigos.php';
require __DIR__ . '/src/Auth.php';
require __DIR__ . '/src/Transversal.php';

/* handlers */
require __DIR__ . '/handlers/AuthHandler.php';
require __DIR__ . '/handlers/EntidadesHandler.php';
require __DIR__ . '/handlers/EstudiantesHandler.php';
require __DIR__ . '/handlers/MatriculasHandler.php';
require __DIR__ . '/handlers/PagosHandler.php';
require __DIR__ . '/handlers/TramitesHandler.php';
require __DIR__ . '/handlers/AcademicoHandler.php';
require __DIR__ . '/handlers/RecursosHandler.php';
require __DIR__ . '/handlers/TransversalHandler.php';
require __DIR__ . '/handlers/SoporteHandler.php';
require __DIR__ . '/handlers/ReservasHandler.php';
require __DIR__ . '/handlers/IncidenciasHandler.php';
require __DIR__ . '/handlers/ProyectosHandler.php';
require __DIR__ . '/handlers/PracticasHandler.php';
require __DIR__ . '/handlers/EgresadosHandler.php';
require __DIR__ . '/handlers/AvisosHandler.php';
require __DIR__ . '/handlers/ExpedientesHandler.php';
require __DIR__ . '/src/WahaNotificador.php';   // automación WhatsApp (2026-09-12, análisis v5)

header('Content-Type: application/json; charset=utf-8');

/* parsear ruta: soporta /api/... (Apache) y raíz (built-in server con PATH_INFO) */
$uri = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?? '/';
$uri = preg_replace('#^(.*?)/(?:api/)?index\.php#', '', $uri) ?? $uri;
if (str_starts_with($uri, '/api/')) $uri = substr($uri, 4);
$partes = array_values(array_filter(explode('/', trim($uri, '/')), 'strlen'));
$recurso = $partes[0] ?? '';
$metodo = $_SERVER['REQUEST_METHOD'] ?? 'GET';

try {
    if ($recurso === '' || $recurso === 'ping') {
        Database::escalar('SELECT 1');
        Responder::ok(['db' => true, 'ts' => date('c')]);
    }

    /* ---------- auth ---------- */
    if ($recurso === 'login'   && $metodo === 'POST') AuthHandler::login();
    if ($recurso === 'logout'  && $metodo === 'POST') AuthHandler::logout();
    if ($recurso === 'me'      && $metodo === 'GET')  AuthHandler::me();

    /* ---------- transversales ---------- */
    if ($recurso === 'archivos')       { TransversalHandler::archivos($metodo, array_slice($partes, 1)); }
    if ($recurso === 'notificaciones') { TransversalHandler::notificaciones($metodo, array_slice($partes, 1)); }
    if ($recurso === 'bitacora')       { TransversalHandler::bitacora($metodo, array_slice($partes, 1)); }
    if ($recurso === 'semestre-activo'){ TransversalHandler::semestreActivo($metodo); }

    /* ---------- whatsapp (webhook WAHA, sin auth de sesión: token propio) ---------- */
    if ($recurso === 'whatsapp' && $metodo === 'POST' && ($partes[1] ?? '') === 'inbox') {
        WahaNotificador::recibir();
    }
    if ($recurso === 'whatsapp' && $metodo === 'GET' && ($partes[1] ?? '') === 'estado') {
        Auth::requiere();
        Responder::ok([
            'waha_activo' => WahaNotificador::activo(),
            'cola' => Database::fila(
                "SELECT
                    SUM(CASE WHEN estado='pendiente' THEN 1 ELSE 0 END) AS pendiente,
                    SUM(CASE WHEN estado='enviado'  THEN 1 ELSE 0 END) AS enviado,
                    SUM(CASE WHEN estado='error'    THEN 1 ELSE 0 END) AS error
                 FROM whatsapp_despachos"
            ),
        ]);
    }

    /* ---------- dominios con workflows propios (ANTES del CRUD genérico) ---------- */
    if ($recurso === 'estudiantes') { EstudiantesHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'matriculas')  { MatriculasHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'pagos')       { PagosHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'tramites')    { TramitesHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'academico')   { AcademicoHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'recursos')    { RecursosHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'reportes')    { RecursosHandler::reportes($metodo, array_slice($partes, 1)); }
    /* ---------- módulo soporte + reservas + incidencias + proyectos (2026-09-10) ---------- */
    if ($recurso === 'soporte')     { SoporteHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'reservas')    { ReservasHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'incidencias') { IncidenciasHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'proyectos')   { ProyectosHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'practicas')   { PracticasHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'egresados')   { EgresadosHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'avisos')       { AvisosHandler::manejar($metodo, array_slice($partes, 1)); }
    if ($recurso === 'expedientes')  { ExpedientesHandler::manejar($metodo, array_slice($partes, 1)); }

    /* ---------- CRUD genérico: catálogos y entidades simples ---------- */
    $genericas = ['usuarios','carreras','turnos','ciclos','semestres','conceptosPago','tiposMatricula',
                  'docentes','unidadesDidacticas','horarios','vacantes','encuestas','carnes',
                  'autoAsistenciaVentanas','notas','asistencias','encuestasRespuestas',
                  'tiposEquipo','laboratorios','equipos','practicantes','mantenimientos',
                  'whatsappPlantillas','whatsappRegistrados','whatsappMensajes','whatsappDespachos',
                  'requisitosCatalogo','tiposTramite'];
    if (in_array($recurso, $genericas, true)) {
        EntidadesHandler::manejar($recurso, $metodo, array_slice($partes, 1));
    }

    Responder::error(['Recurso no encontrado: ' . $recurso], 404);
} catch (PDOException $e) {
    http_response_code(500);
    echo json_encode(['ok' => false, 'errores' => ['Error de base de datos', $e->getMessage()]], JSON_UNESCAPED_UNICODE);
} catch (Throwable $e) {
    http_response_code(500);
    echo json_encode(['ok' => false, 'errores' => ['Error interno: ' . $e->getMessage()]], JSON_UNESCAPED_UNICODE);
}
