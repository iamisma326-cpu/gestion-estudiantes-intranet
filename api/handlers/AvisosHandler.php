<?php
/* AvisosHandler.php — buzón de avisos de Secretaría Académica
   Rutas (api/index.php):
     GET    /buzon                    → mis avisos (JOIN aplanado, no leídas primero) — TODOS
     GET    /buzon/no-leidas         → conteo para la campana — TODOS
     POST   /buzon/{cod}/leer        → marcar leída (solo la propia) — TODOS
     GET    /avisos                  → enviados con % leídos — Administrador/Secretaría
     POST   /avisos                  → crear + fan-out (rol o destinatarios[]) — Admin/Secretaría
     DELETE /avisos/{cod}            → retirar aviso (CASCADE borra entregas) — Admin/Secretaría */

final class AvisosHandler
{
    public static function manejar(string $metodo, array $resto): void
    {
        $accion = $resto[0] ?? '';
        if ($accion === 'buzon')            { self::buzon($metodo, array_slice($resto, 1)); return; }
        if ($accion === '' && $metodo === 'GET')     { self::listar(); return; }
        if ($accion === '' && $metodo === 'POST')    { self::crear(); return; }
        if ($metodo === 'DELETE')                     { self::retirar($accion); return; }
        Responder::error(['Ruta no encontrada'], 404);
    }

    /* ---------- buzón (todos los roles) ---------- */

    private static function buzon(string $metodo, array $resto): void
    {
        $u = Auth::requiere();
        $yo = $u['codigo'];

        /* POST /buzon/{cod}/leer — marcar leída SOLO la entrega propia */
        if ($metodo === 'POST' && ($resto[1] ?? '') === 'leer') {
            $cod = Validador::limpiar($resto[0] ?? '');
            $n = Database::ejecutar(
                'UPDATE avisos_destinatarios SET leida = 1, leida_en = NOW()
                 WHERE aviso = ? AND destinatario_cod = ?',
                [$cod, $yo]
            );
            if ($n === 0) Responder::error(['El aviso no está en su buzón'], 404);
            Bitacora::registrar('Leer aviso', $cod);
            Responder::ok();
            return;
        }

        /* GET /buzon/no-leidas — conteo para la campana */
        if ($metodo === 'GET' && ($resto[0] ?? '') === 'no-leidas') {
            $n = (int)Database::escalar(
                'SELECT COUNT(*) FROM avisos_destinatarios ad
                 JOIN avisos a ON a.codigo = ad.aviso
                 WHERE ad.destinatario_cod = ? AND ad.leida = 0
                   AND (a.vigencia_hasta IS NULL OR a.vigencia_hasta >= CURDATE())',
                [$yo]
            );
            Responder::ok(['registro' => ['noLeidas' => $n]]);
            return;
        }

        /* GET /buzon — mis avisos vigentes, no leídas primero */
        $filas = Database::filas(
            'SELECT a.codigo, a.titulo, a.mensaje, a.categoria, a.rol_destino,
                    a.vigencia_hasta, a.remitente_cod, a.creado,
                    u.nombre AS remitente, ad.leida, ad.leida_en
             FROM avisos_destinatarios ad
             JOIN avisos a   ON a.codigo = ad.aviso
             JOIN usuarios u ON u.codigo = a.remitente_cod
             WHERE ad.destinatario_cod = ?
               AND (a.vigencia_hasta IS NULL OR a.vigencia_hasta >= CURDATE())
             ORDER BY ad.leida ASC, a.creado DESC',
            [$yo]
        );
        $salida = array_map(function ($f) {
            return [
                'codigo' => $f['codigo'], 'titulo' => $f['titulo'], 'mensaje' => $f['mensaje'],
                'categoria' => $f['categoria'], 'vigenciaHasta' => $f['vigencia_hasta'],
                'remitente' => $f['remitente'], 'leida' => (bool)$f['leida'],
                'fecha' => substr((string)$f['creado'], 0, 16),
            ];
        }, $filas);
        Responder::lista($salida);
    }

    /* ---------- gestión (Administrador / Secretaría) ---------- */

    private static function listar(): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $filas = Database::filas(
            'SELECT a.codigo, a.titulo, a.mensaje, a.categoria, a.rol_destino,
                    a.vigencia_hasta, a.creado, u.nombre AS remitente,
                    COUNT(ad.destinatario_cod) AS entregas,
                    SUM(ad.leida)               AS leidas
             FROM avisos a
             JOIN usuarios u ON u.codigo = a.remitente_cod
             LEFT JOIN avisos_destinatarios ad ON ad.aviso = a.codigo
             GROUP BY a.codigo, a.titulo, a.mensaje, a.categoria, a.rol_destino,
                      a.vigencia_hasta, a.creado, u.nombre
             ORDER BY a.creado DESC'
        );
        $salida = array_map(function ($f) {
            $entregas = (int)$f['entregas'];
            return [
                'codigo' => $f['codigo'], 'titulo' => $f['titulo'], 'mensaje' => $f['mensaje'],
                'categoria' => $f['categoria'], 'rolDestino' => $f['rol_destino'],
                'vigenciaHasta' => $f['vigencia_hasta'], 'remitente' => $f['remitente'],
                'fecha' => substr((string)$f['creado'], 0, 16),
                'entregas' => $entregas, 'leidas' => (int)$f['leidas'],
                'porcentajeLeidos' => $entregas ? round(100 * (int)$f['leidas'] / $entregas) : 0,
            ];
        }, $filas);
        Responder::lista($salida);
    }

    private static function crear(): void
    {
        $u = Auth::requiereRol(['Administrador', 'Secretaría']);
        $datos = Responder::cuerpo();
        $datos['titulo']    = $datos['titulo']    ?? '';
        $datos['mensaje']   = $datos['mensaje']   ?? '';
        $datos['categoria'] = $datos['categoria'] ?? 'Informativo';
        $rolDestino  = $datos['rolDestino'] ?? null;         // 'Docente', 'TODOS', … o null
        $destinatarios = $datos['destinatarios'] ?? [];      // usuarios.codigo[]
        $vigencia  = $datos['vigenciaHasta'] ?? null;

        if ($rolDestino !== 'TODOS' && $rolDestino !== null && $destinatarios === []) {
            /* individual: exige destinatarios */
        }
        if (($rolDestino === null || $rolDestino === '') && $destinatarios === []) {
            Responder::error(['Indique el rol destino o al menos un destinatario']);
        }
        if ($rolDestino === 'TODOS') $rolDestino = null;      /* aviso general */

        $res = Validador::validar('avisos', array_merge($datos, ['rolDestino' => $rolDestino]));
        if (!$res['ok']) Responder::error($res['errores']);

        $pdo = Database::pdo();
        $pdo->beginTransaction();
        try {
            $codigo = Codigos::siguiente('avisos');
            $pdo->prepare(
                'INSERT INTO avisos (codigo, titulo, mensaje, categoria, rol_destino, vigencia_hasta, remitente_cod)
                 VALUES (?,?,?,?,?,?,?)'
            )->execute([
                $codigo, $datos['titulo'], $datos['mensaje'], $datos['categoria'],
                $rolDestino, $vigencia ?: null, $u['codigo'],
            ]);

            /* fan-out: por rol (INSERT…SELECT) o por lista explícita.
               Ojo: 'Egresado' es una AUDIENCIA, no un rol de usuario (desde
               2026-09-11 el egresado conserva rol Estudiante) → entrega por
               EXISTS(egresos) sobre la misma persona. */
            if ($rolDestino === 'Egresado') {
                $n = $pdo->prepare(
                    "INSERT IGNORE INTO avisos_destinatarios (aviso, destinatario_cod, leida)
                     SELECT ?, u.codigo, 0 FROM usuarios u
                     JOIN estudiantes e ON e.persona_id = u.persona_id
                     JOIN egresos eg ON eg.estudiante = e.codigo
                     WHERE u.estado = 'Activo'"
                );
                $n->execute([$codigo]);
                $entregas = $n->rowCount();
                if ($entregas === 0) {
                    throw new RuntimeException('No hay egresados registrados para notificar');
                }
            } elseif ($rolDestino !== null) {
                $n = $pdo->prepare(
                    "INSERT IGNORE INTO avisos_destinatarios (aviso, destinatario_cod, leida)
                     SELECT ?, u.codigo, 0 FROM usuarios u
                     WHERE u.rol = ? AND u.estado = 'Activo'"
                );
                $n->execute([$codigo, $rolDestino]);
                $entregas = $n->rowCount();
                if ($entregas === 0) {
                    throw new RuntimeException('No hay usuarios activos con el rol ' . $rolDestino);
                }
            } else {
                $entregas = 0;
                $st = $pdo->prepare(
                    'INSERT IGNORE INTO avisos_destinatarios (aviso, destinatario_cod, leida) VALUES (?,?,0)'
                );
                foreach ($destinatarios as $cod) {
                    if (Database::escalar('SELECT COUNT(*) FROM usuarios WHERE codigo = ?', [$cod]) == 0) {
                        throw new RuntimeException('El usuario ' . $cod . ' no existe');
                    }
                    $st->execute([$codigo, $cod]);
                    $entregas += $st->rowCount();
                }
                if ($entregas === 0) {
                    throw new RuntimeException('No se entregó a ningún destinatario');
                }
            }

            Bitacora::registrar('Enviar aviso', $codigo . ' — ' . ($rolDestino ?? 'individual') . ' (' . $entregas . ' entregas)');
            $pdo->commit();
            Responder::ok(['registro' => ['codigo' => $codigo, 'entregas' => $entregas]]);
        } catch (Throwable $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            Responder::error([$e->getMessage()], 409);
        }
    }

    private static function retirar(string $cod): void
    {
        Auth::requiereRol(['Administrador', 'Secretaría']);
        $existe = Database::fila('SELECT * FROM avisos WHERE codigo = ?', [$cod]);
        if (!$existe) Responder::error(['Aviso no encontrado'], 404);
        /* CASCADE retira las entregas de todos los buzones */
        Database::ejecutar('DELETE FROM avisos WHERE codigo = ?', [$cod]);
        Bitacora::registrar('Retirar aviso', $cod);
        Responder::ok();
    }
}
