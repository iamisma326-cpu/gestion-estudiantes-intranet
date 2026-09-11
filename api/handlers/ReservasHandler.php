<?php
/* ReservasHandler.php — reservas de equipos prestables (laptops)
   Cualquier login reserva; Soporte/Practicante resuelven (aprobación/entrega/devolución).
   Anti-solapamiento: SELECT FOR UPDATE sobre las reservas del equipo ese día.
   Rutas:
   GET  /reservas[?estado=&mias=1]
   POST /reservas                        → crear (Pendiente)
   POST /reservas/{cod}/estado           → {estado, observaciones} — resolver (Soporte/Practicante)
   GET  /reservas/equipos-disponibles?fecha=&horaInicio=&horaFin= → laptops libres en franja */

final class ReservasHandler
{
    public static function manejar(string $metodo, array $resto)
    {
        if ($metodo === 'GET' && ($resto[0] ?? '') === 'equipos-disponibles') return self::disponibles();
        if ($metodo === 'GET' && empty($resto)) return self::listar();
        if ($metodo === 'POST' && ($resto[1] ?? '') === 'estado') return self::cambiarEstado((string)$resto[0]);
        if ($metodo === 'POST' && empty($resto)) return self::crear();
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- listado (rol ve todas; usuario normal solo las suyas) ---------- */

    private static function listar(): void
    {
        $u = Auth::requiere();
        $where = []; $params = [];
        if (isset($_GET['estado']) && $_GET['estado'] !== '') {
            $where[] = 'r.estado = ?'; $params[] = $_GET['estado'];
        }
        if (isset($_GET['mias']) || !Auth::puedeResolverReserva($u)) {
            /* quien no resuelve reservas solo ve las propias */
            $where[] = 'r.solicitante_cod = ?'; $params[] = $u['codigo'];
        }
        $sql = "SELECT r.*, e.nombre AS equipo_nombre, e.es_prestable,
                       u.usuario AS solicitante, ru.usuario AS resuelto_por
                FROM reservas_equipos r
                JOIN equipos e ON e.codigo = r.equipo
                JOIN usuarios u ON u.codigo = r.solicitante_cod
                LEFT JOIN usuarios ru ON ru.codigo = r.resuelto_cod"
            . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
            . " ORDER BY r.fecha DESC, r.hora_inicio DESC, r.codigo DESC";
        $filas = Database::filas($sql, $params);
        Responder::lista(array_map(function ($r) {
            $reg = Tablas::filaAJs($r, 'reservasEquipos');
            $reg['equipoNombre'] = $r['equipo_nombre'];
            $reg['solicitanteNombre'] = $r['solicitante'];
            $reg['resueltoPor'] = $r['resuelto_por'];
            unset($reg['esPrestable']);
            return $reg;
        }, $filas));
    }

    /* ---------- equipos disponibles en una franja ---------- */

    private static function disponibles(): void
    {
        Auth::requiere();
        $fecha = Validador::limpiar($_GET['fecha'] ?? date('Y-m-d'));
        $hi = Validador::limpiar($_GET['horaInicio'] ?? '08:00') . ':00';
        $hf = Validador::limpiar($_GET['horaFin'] ?? '20:00') . ':00';
        $sql = "SELECT e.codigo, e.nombre, e.marca, e.modelo
                FROM equipos e
                WHERE e.es_prestable = 1 AND e.estado = 'Operativo'
                  AND NOT EXISTS (
                    SELECT 1 FROM reservas_equipos r
                    WHERE r.equipo = e.codigo AND r.fecha = ? AND r.estado IN ('Pendiente','Aprobada')
                      AND r.hora_inicio < ? AND r.hora_fin > ?
                  )
                ORDER BY e.codigo";
        Responder::lista(Tablas::filasAJs(Database::filas($sql, [$fecha, $hf, $hi]), 'equipos'));
    }

    /* ---------- crear reserva (cualquier login) ---------- */

    private static function crear(): void
    {
        $u = Auth::requiere();
        $datos = Responder::cuerpo();
        $res = Validador::validar('reservasEquipos', $datos);
        if (!$res['ok']) Responder::error($res['errores']);

        $equipo = $datos['equipo'];
        $fecha = $datos['fecha'];
        $hi = $datos['horaInicio'] . ':00';
        $hf = $datos['horaFin'] . ':00';

        $eq = Database::fila("SELECT * FROM equipos WHERE codigo = ?", [$equipo]);
        if (!$eq) Responder::error(['El equipo no existe']);
        if (!$eq['es_prestable']) Responder::error(['Ese equipo no es prestable']);
        if ($eq['estado'] !== 'Operativo') Responder::error(['El equipo no está operativo (estado: ' . $eq['estado'] . ')']);
        if ($fecha < date('Y-m-d')) Responder::error(['La fecha no puede ser anterior a hoy']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            /* anti-solapamiento: bloquear las reservas del equipo ese día y validar franja */
            $st = $pdo->prepare(
                "SELECT codigo, hora_inicio, hora_fin FROM reservas_equipos
                 WHERE equipo = ? AND fecha = ? AND estado IN ('Pendiente','Aprobada') FOR UPDATE"
            );
            $st->execute([$equipo, $fecha]);
            foreach ($st->fetchAll(PDO::FETCH_ASSOC) as $r) {
                if ($hi < $r['hora_fin'] && $hf > $r['hora_inicio']) {
                    $pdo->rollBack();
                    Responder::error(['El equipo ya está reservado de ' . substr($r['hora_inicio'],0,5) . ' a ' . substr($r['hora_fin'],0,5) . ' ese día']);
                }
            }
            /* máx 1 reserva activa propia por equipo-día */
            $ya = $pdo->prepare("SELECT COUNT(*) FROM reservas_equipos WHERE equipo=? AND fecha=? AND solicitante_cod=? AND estado IN ('Pendiente','Aprobada')");
            $ya->execute([$equipo, $fecha, $u['codigo']]);
            if ((int)$ya->fetchColumn() > 0) {
                $pdo->rollBack();
                Responder::error(['Ya tiene una reserva activa para ese equipo ese día']);
            }

            $codigo = Codigos::siguiente('reservasEquipos');
            $pdo->prepare("INSERT INTO reservas_equipos (codigo, equipo, solicitante_cod, fecha, hora_inicio, hora_fin, motivo, estado)
                            VALUES (?,?,?,?,?,?,?,'Pendiente')")
                ->execute([$codigo, $equipo, $u['codigo'], $fecha, $hi, $hf, $datos['motivo'] ?? null]);
            Notificaciones::crear($u['usuario'], 'Reserva registrada',
                "Su reserva $codigo para el equipo $equipo ($fecha " . $datos['horaInicio'] . "-" . $datos['horaFin'] . ") está pendiente de aprobación.");
            Bitacora::registrar('Registrar reserva equipo', "$codigo — $equipo $fecha");
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $codigo]]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            throw $e;
        }
    }

    /* ---------- resolver (Soporte/Practicante): FLUJO estados ---------- */

    private static function cambiarEstado(string $cod): void
    {
        $u = Auth::requiere();
        if (!Auth::puedeResolverReserva($u)) {
            Responder::error(['Su rol no permite gestionar reservas'], 403);
        }
        $cuerpo = Responder::cuerpo();
        $nuevo = (string)($cuerpo['estado'] ?? '');
        $observaciones = Validador::limpiar($cuerpo['observaciones'] ?? '');

        $r = Database::fila("SELECT * FROM reservas_equipos WHERE codigo = ?", [$cod]);
        if (!$r) Responder::error(['Reserva no encontrada'], 404);

        /* FLUJO: Pendiente→Aprobada|Rechazada|Anulada; Aprobada→Devuelta|Anulada */
        $FLUJO = [
            'Pendiente' => ['Aprobada', 'Rechazada', 'Anulada'],
            'Aprobada'  => ['Devuelta', 'Anulada'],
            'Rechazada' => [], 'Devuelta' => [], 'Anulada' => [],
        ];
        if (!in_array($nuevo, $FLUJO[$r['estado']] ?? [], true)) {
            Responder::error(['No se puede pasar de ' . $r['estado'] . ' a ' . $nuevo]);
        }

        $sets = 'estado = ?, resuelto_cod = ?, fecha_resolucion = ?';
        $vals = [$nuevo, $u['codigo'], date('Y-m-d')];
        if ($observaciones !== '') { $sets .= ', observaciones = ?'; $vals[] = $observaciones; }
        $vals[] = $cod;
        Database::ejecutar("UPDATE reservas_equipos SET $sets WHERE codigo = ?", $vals);

        /* notificar al solicitante */
        $solicitante = Database::escalar("SELECT usuario FROM usuarios WHERE codigo = ?", [$r['solicitante_cod']]);
        $mensajes = [
            'Aprobada'  => "Su reserva $cod fue APROBADA. Recoja el equipo en el horario acordado.",
            'Rechazada' => "Su reserva $cod fue rechazada." . ($observaciones ? " Motivo: $observaciones" : ''),
            'Devuelta'  => "Devolución de $cod registrada. Gracias.",
            'Anulada'   => "Su reserva $cod fue anulada.",
        ];
        if (isset($mensajes[$nuevo])) {
            Notificaciones::crear((string)$solicitante, 'Reserva ' . $nuevo, $mensajes[$nuevo]);
        }
        Bitacora::registrar('Actualizar reserva', "$cod → $nuevo");
        Responder::ok();
    }
}
