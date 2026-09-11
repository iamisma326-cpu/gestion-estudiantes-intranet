<?php
/* IncidenciasHandler.php — reporte y gestión de incidencias de equipos/laboratorios
   Cualquier login reporta (estudiante/docente principalmente); Soporte/Practicante
   ven TODAS, asignan y resuelven. Autores solo ven las suyas.
   Rutas:
   GET  /incidencias[?estado=&mias=1]
   POST /incidencias                        → reportar (Reportada)
   POST /incidencias/{cod}/asignar          → tomarse/tomar (Soporte/Practicante) → En atención
   POST /incidencias/{cod}/resolver         → {solucion} → Resuelta
   POST /incidencias/{cod}/rechazar         → {motivo} → Rechazada */

final class IncidenciasHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        if ($metodo === 'GET' && empty($resto)) return self::listar();
        if ($metodo === 'POST' && empty($resto)) return self::reportar();
        $cod = (string)($resto[0] ?? '');
        $accion = (string)($resto[1] ?? '');
        if ($metodo === 'POST' && $cod && $accion === 'asignar') return self::asignar($cod);
        if ($metodo === 'POST' && $cod && $accion === 'resolver') return self::resolver($cod);
        if ($metodo === 'POST' && $cod && $accion === 'rechazar') return self::rechazar($cod);
        Responder::error(['Ruta no encontrada'], 404);
    }

    private static function listar(): void
    {
        $u = Auth::requiere();
        $where = []; $params = [];
        if (isset($_GET['estado']) && $_GET['estado'] !== '') {
            $where[] = 'i.estado = ?'; $params[] = $_GET['estado'];
        }
        $esGestor = Auth::puedeGestionarIncidencias($u);
        if (isset($_GET['mias']) || !$esGestor) {
            $where[] = '(i.reportado_cod = ?' . ($esGestor ? ' OR i.asignado_cod = ?' : '') . ')';
            $params[] = $u['codigo'];
            if ($esGestor) $params[] = $u['codigo'];
        }
        $sql = "SELECT i.*, e.nombre AS equipo_nombre, l.nombre AS lab_nombre,
                       ru.usuario AS reportado_por, au.usuario AS asignado_a
                FROM incidencias i
                LEFT JOIN equipos e ON e.codigo = i.equipo
                LEFT JOIN laboratorios l ON l.codigo = i.laboratorio
                JOIN usuarios ru ON ru.codigo = i.reportado_cod
                LEFT JOIN usuarios au ON au.codigo = i.asignado_cod"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY FIELD(i.estado,'Reportada','En atención','Resuelta','Rechazada'), i.creado DESC";
        $filas = Database::filas($sql, $params);
        Responder::lista(array_map(function ($i) {
            $reg = Tablas::filaAJs($i, 'incidencias');
            $reg['equipoNombre'] = $i['equipo_nombre'];
            $reg['labNombre'] = $i['lab_nombre'];
            $reg['reportadoPor'] = $i['reportado_por'];
            $reg['asignadoA'] = $i['asignado_a'];
            return $reg;
        }, $filas));
    }

    private static function reportar(): void
    {
        $u = Auth::requiere();
        $datos = Responder::cuerpo();
        $res = Validador::validar('incidencias', $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        $equipo = Validador::limpiar($datos['equipo'] ?? '') ?: null;
        $lab = Validador::limpiar($datos['laboratorio'] ?? '') ?: null;
        if (!$equipo && !$lab) Responder::error(['Indique el equipo o el laboratorio afectado']);

        $codigo = Codigos::siguiente('incidencias');
        Database::ejecutar(
            "INSERT INTO incidencias (codigo, equipo, laboratorio, reportado_cod, tipo, gravedad, descripcion, estado)
             VALUES (?,?,?,?,?,?,?,'Reportada')",
            [$codigo, $equipo, $lab, $u['codigo'], $datos['tipo'], $datos['gravedad'], $datos['descripcion']]
        );
        /* notificar a soporte (al responsable del lab si existe) */
        $resp = $lab ? Database::escalar("SELECT responsable_cod FROM laboratorios WHERE codigo = ?", [$lab]) : null;
        $dest = $resp ?: 'soporte';
        Notificaciones::crear((string)$dest, 'Incidencia reportada',
            "Nueva incidencia $codigo (" . $datos['gravedad'] . '): ' . mb_substr($datos['descripcion'], 0, 80));
        Bitacora::registrar('Reportar incidencia', "$codigo — " . ($equipo ?: $lab) . ' (' . $datos['tipo'] . ')');
        Responder::ok(['registro' => ['codigo' => $codigo]]);
    }

    private static function asignar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarIncidencias($u)) {
            Responder::error(['Su rol no permite gestionar incidencias'], 403);
        }
        $i = Database::fila("SELECT * FROM incidencias WHERE codigo = ?", [$cod]);
        if (!$i) Responder::error(['Incidencia no encontrada'], 404);
        if ($i['estado'] !== 'Reportada') {
            Responder::error(['La incidencia ya fue tomada (estado: ' . $i['estado'] . ')']);
        }
        Database::ejecutar("UPDATE incidencias SET estado='En atención', asignado_cod=? WHERE codigo=?", [$u['codigo'], $cod]);
        Bitacora::registrar('Tomar incidencia', "$cod");
        Responder::ok();
    }

    private static function resolver(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarIncidencias($u)) {
            Responder::error(['Su rol no permite resolver incidencias'], 403);
        }
        $i = Database::fila("SELECT * FROM incidencias WHERE codigo = ?", [$cod]);
        if (!$i) Responder::error(['Incidencia no encontrada'], 404);
        if (!in_array($i['estado'], ['Reportada', 'En atención'], true)) {
            Responder::error(['La incidencia no está abierta (estado: ' . $i['estado'] . ')']);
        }
        $cuerpo = Responder::cuerpo();
        $solucion = Validador::limpiar($cuerpo['solucion'] ?? '');
        if ($solucion === '') Responder::error(['Describa la solución aplicada']);
        Database::ejecutar(
            "UPDATE incidencias SET estado='Resuelta', solucion=?, fecha_solucion=?, asignado_cod=COALESCE(asignado_cod, ?) WHERE codigo=?",
            [$solucion, date('Y-m-d'), $u['codigo'], $cod]
        );
        $reporta = Database::escalar("SELECT usuario FROM usuarios WHERE codigo = ?", [$i['reportado_cod']]);
        Notificaciones::crear((string)$reporta, 'Incidencia resuelta', "Su incidencia $cod fue resuelta: " . mb_substr($solucion, 0, 90));
        Bitacora::registrar('Resolver incidencia', "$cod");
        Responder::ok();
    }

    private static function rechazar(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeGestionarIncidencias($u)) {
            Responder::error(['Su rol no permite gestionar incidencias'], 403);
        }
        $i = Database::fila("SELECT * FROM incidencias WHERE codigo = ?", [$cod]);
        if (!$i) Responder::error(['Incidencia no encontrada'], 404);
        if (!in_array($i['estado'], ['Reportada', 'En atención'], true)) {
            Responder::error(['La incidencia no está abierta']);
        }
        $cuerpo = Responder::cuerpo();
        $motivo = Validador::limpiar($cuerpo['motivo'] ?? '') ?: 'No corresponde al área de soporte';
        Database::ejecutar("UPDATE incidencias SET estado='Rechazada', solucion=?, asignado_cod=COALESCE(asignado_cod, ?) WHERE codigo=?",
            [$motivo, $u['codigo'], $cod]);
        $reporta = Database::escalar("SELECT usuario FROM usuarios WHERE codigo = ?", [$i['reportado_cod']]);
        Notificaciones::crear((string)$reporta, 'Incidencia rechazada', "La incidencia $cod fue rechazada: " . $motivo);
        Bitacora::registrar('Rechazar incidencia', "$cod — $motivo");
        Responder::ok();
    }
}
