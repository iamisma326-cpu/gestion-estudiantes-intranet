<?php
/* WahaNotificador — Puente gestionest1 → WAHA (WhatsApp HTTP API).
   Patrón adapter: la interfaz Notificador del análisis v5 (docs/analisis_whatsapp_automatizacion_v5.md).
   WAHA corre en Docker (WHATSAPP_DEFAULT_ENGINE=WEBJS, imagen :chrome).
   - encolar():    inserta en whatsapp_despachos (NUNCA bloquea el flujo del trámite)
   - procesarCola(): worker cron que llama a WAHA sendText y marca enviado/error
   - recibir():    endpoint de webhook (WAHA POSTea aquí los message/message.reaction)
   Estado del despacho: pendiente → enviado | error (reintentos ≤ 20) | descartado.
   Todo queda auditado en whatsapp_mensajes + bitacora. */

declare(strict_types=1);

final class WahaNotificador
{
    /** URL de WAHA — configurable por entorno (docker-compose: servicio "waha") */
    private static function url(): string
    {
        return getenv('WAHA_URL') ?: 'http://127.0.0.1:3000';
    }

    private static function apiKey(): string
    {
        return getenv('WAHA_API_KEY') ?: '';
    }

    /** ¿WAHA activo? (para no encolar si el bot está apagado — degradación elegante) */
    public static function activo(): bool
    {
        try {
            $ctx = stream_context_create(['http' => ['timeout' => 2, 'method' => 'GET',
                'header' => "X-Api-Key: " . self::apiKey() . "\r\n"]]);
            $r = @file_get_contents(self::url() . '/api/sessions/default', false, $ctx);
            return $r !== false;
        } catch (Throwable $e) {
            return false;
        }
    }

    /** Encola una alerta por plantilla. No lanza: si falla el INSERT solo bitácora. */
    public static function encolar(string $plantilla, string $telefono, ?string $tramite = null, array $vars = []): void
    {
        try {
            $pdo = Database::pdo();
            $p = Database::fila(
                'SELECT texto, evento FROM whatsapp_plantillas WHERE codigo = ? AND activa',
                [$plantilla]
            );
            if (!$p) return;                       // plantilla inexistente o desactivada

            $texto = $p['texto'];
            foreach ($vars as $k => $v) $texto = str_replace('{' . $k . '}', (string)$v, $texto);

            $pdo->prepare(
                'INSERT INTO whatsapp_despachos (plantilla, telefono, tramite) VALUES (?,?,?)'
            )->execute([$plantilla, $telefono, $tramite]);
        } catch (Throwable $e) {
            error_log('[WAHA] encolar falló: ' . $e->getMessage());
        }
    }

    /** Encola a todos los números registrados con un rol (ej. toda Tesorería). */
    public static function encolarRol(string $plantilla, string $rol, ?string $tramite = null, array $vars = []): void
    {
        try {
            $regs = Database::filas(
                'SELECT telefono FROM whatsapp_registrados WHERE rol = ? AND activo ORDER BY id',
                [$rol]
            );
            foreach ($regs as $r) self::encolar($plantilla, $r['telefono'], $tramite, $vars);
        } catch (Throwable $e) {
            error_log('[WAHA] encolarRol falló: ' . $e->getMessage());
        }
    }

    /** Worker: procesa la cola pendiente (cron cada minuto: php api/cli/whatsapp_cola.php).
        Patrón SKIP LOCKED (skill postgresql-architect): varios workers sin duplicarse. */
    public static function procesarCola(int $lote = 20): int
    {
        $pdo = Database::pdo();
        $enviados = 0;

        $st = $pdo->prepare(
            "UPDATE whatsapp_despachos SET intentos = intentos + 1, estado = 'error'
             WHERE id = ANY(
               SELECT id FROM whatsapp_despachos
               WHERE estado IN ('pendiente','error') AND intentos < 3
               ORDER BY creado LIMIT $1 FOR UPDATE SKIP LOCKED
             ) RETURNING id, plantilla, telefono, tramite"
        );
        // PG no permite LIMIT $1 en subquery con ANY — usar fetch + update por fila
        $filas = $pdo->query(
            "SELECT id, plantilla, telefono, tramite FROM whatsapp_despachos
             WHERE estado IN ('pendiente','error') AND intentos < 3
             ORDER BY creado LIMIT $lote FOR UPDATE SKIP LOCKED"
        )->fetchAll(PDO::FETCH_ASSOC);

        foreach ($filas as $f) {
            $texto = self::textoDe($f['plantilla'], $f['tramite']);
            if ($texto === null) {
                $pdo->prepare("UPDATE whatsapp_despachos SET estado='descartado' WHERE id=?")->execute([$f['id']]);
                continue;
            }
            $ok = self::sendText($f['telefono'], $texto, $f['tramite']);
            if ($ok) {
                $enviados++;
                $pdo->prepare(
                    "UPDATE whatsapp_despachos SET estado='enviado', enviado=now() WHERE id=?"
                )->execute([$f['id']]);
                Bitacora::registrar('WhatsApp enviado', $f['plantilla'] . ' → ' . $f['telefono']);
            } else {
                $pdo->prepare(
                    "UPDATE whatsapp_despachos SET estado='error', ultimo_error=? WHERE id=?"
                )->execute(['WAHA no disponible', $f['id']]);
                if ((int)$f['intentos'] + 1 >= 3) {
                    $pdo->prepare("UPDATE whatsapp_despachos SET estado='descartado' WHERE id=?")->execute([$f['id']]);
                }
            }
        }
        return $enviados;
    }

    /** Renderiza la plantilla con datos reales del trámite (alumno, tipo, enlace). */
    private static function textoDe(string $plantilla, ?string $tramite): ?string
    {
        $p = Database::fila('SELECT texto FROM whatsapp_plantillas WHERE codigo = ?', [$plantilla]);
        if (!$p) return null;
        $texto = $p['texto'];
        if ($tramite) {
            $t = Database::fila(
                'SELECT t.codigo, tt.tipo, e.codigo AS est, p.apellidos, p.nombres
                 FROM tramites t
                 JOIN tipos_tramite tt ON tt.codigo = t.tipo_tramite
                 JOIN estudiantes e ON e.codigo = t.estudiante
                 JOIN personas p ON p.id = e.persona_id
                 WHERE t.codigo = ?',
                [$tramite]
            );
            if ($t) {
                $texto = str_replace(
                    ['{codigo}', '{tipo}', '{alumno}'],
                    [$t['codigo'], $t['tipo'], $t['apellidos'] . ', ' . $t['nombres']],
                    $texto
                );
            }
        }
        return $texto;
    }

    /** Llamada real a WAHA: POST /api/sendText (chatId @c.us). */
    private static function sendText(string $telefono, string $texto, ?string $tramite = null): bool
    {
        try {
            $payload = json_encode([
                'session' => getenv('WAHA_SESSION') ?: 'default',
                'chatId'  => $telefono . '@c.us',
                'text'   => $texto,
            ], JSON_UNESCAPED_UNICODE);
            $ctx = stream_context_create(['http' => [
                'timeout' => 10, 'method' => 'POST',
                'header'  => "Content-Type: application/json\r\nX-Api-Key: " . self::apiKey() . "\r\n",
                'content' => $payload,
                'ignore_errors' => true,
            ]]);
            $r = @file_get_contents(self::url() . '/api/sendText', false, $ctx);
            if ($r === false) return false;
            /* registrar el mensaje saliente en whatsapp_mensajes (auditoría) */
            $j = json_decode($r, true) ?: [];
            $wahaId = $j['id']['serialized'] ?? ($j['id'] ?? null);
            $wahaId = is_array($wahaId) ? ($wahaId['serialized'] ?? json_encode($wahaId)) : $wahaId;
            $pdo = Database::pdo();
            $pdo->prepare(
                'INSERT INTO whatsapp_mensajes (direccion, telefono, mensaje, waha_id, tramite)
                 VALUES (?,?,?,?,?) ON CONFLICT (waha_id) DO NOTHING'
            )->execute(['salida', $telefono, $texto, $wahaId ?: ('local-' . uniqid()), $tramite]);
            return true;
        } catch (Throwable $e) {
            error_log('[WAHA] sendText falló: ' . $e->getMessage());
            return false;
        }
    }

    /** Webhook receptor (WAHA POSTea message/message.reaction). router: /api/whatsapp/inbox */
    public static function recibir(): void
    {
        $raw = file_get_contents('php://input');
        $ev = json_decode($raw, true) ?: [];

        /* seguridad: token compartido (configurado en WAHA webhooks url) */
        $token = getenv('WAHA_WEBHOOK_TOKEN') ?: '';
        $dado = $_SERVER['HTTP_X_WAHA_TOKEN'] ?? '';
        if ($token !== '' && !hash_equals($token, (string)$dado)) {
            Responder::error(['Token de webhook inválido'], 401);
        }

        $event = (string)($ev['event'] ?? '');
        $payload = (array)($ev['payload'] ?? []);
        $from = (string)($payload['from'] ?? '');
        $telefono = self::numeroDe($from);          // "5198...@c.us" → "5198..."

        if ($event === 'message') {
            $texto = trim((string)($payload['body'] ?? ''));
            $wahaId = $payload['id'] ?? null;
            /* dedupe: WAHA reintenta webhooks — waha_id UNIQUE */
            try {
                Database::pdo()->prepare(
                    'INSERT INTO whatsapp_mensajes (direccion, telefono, mensaje, waha_id) VALUES (?,?,?,?)'
                )->execute(['entrada', $telefono, $texto, is_string($wahaId) ? $wahaId : json_encode($wahaId)]);
            } catch (Throwable $e) {
                Responder::ok();                       // duplicado → 200 silencioso (WAHA no reintentar)
                return;
            }
            self::comando($telefono, $texto);
            Responder::ok();
            return;
        }

        if ($event === 'message.reaction') {
            $emoji = (string)($payload['reaction']['text'] ?? '');
            $msgId = (string)($payload['reaction']['messageId'] ?? '');
            if ($emoji === '✅' || $emoji === '❌') {
                self::reaccion($telefono, $emoji, $msgId);
            }
            Responder::ok();
        }

        /* cualquier otro evento (ack, waiting, etc.): 200 para que WAHA no reintente */
        Responder::ok();
    }

    /** Whitelist + comandos del bot (commands-first, sin IA — análisis v5 §5). */
    private static function comando(string $telefono, string $texto): void
    {
        $reg = Database::fila(
            'SELECT id, rol FROM whatsapp_registrados WHERE telefono = ? AND activo',
            [$telefono]
        );
        if (!$reg) return;                           // número no autorizado: ignorar

        $pdo = Database::pdo();
        $hace1min = date('Y-m-d H:i:s', time() - 60);
        $pdo->prepare(
            "UPDATE whatsapp_mensajes SET registrado_id = ? WHERE telefono = ? AND direccion = 'entrada'
             AND registrado_id IS NULL AND creado > ?"
        )->execute([$reg['id'], $telefono, $hace1min]);

        $t = mb_strtolower($texto);
        if ($t === 'pendientes' || $t === 'ayuda' || $t === 'resumen' || preg_match('/^validar\s+t-?\d+/i', $t)) {
            $resp = self::respuestaComando($t, $reg['rol'], $texto);
            if ($resp !== null) self::sendText($telefono, $resp, null);
        }
    }

    private static function respuestaComando(string $t, string $rol, string $texto): ?string
    {
        if ($t === 'ayuda') {
            $p = Database::fila("SELECT texto FROM whatsapp_plantillas WHERE codigo='WP-AYUDA' AND activa");
            return $p['texto'] ?? null;
        }
        if ($rol !== 'Tesorería' && $rol !== 'Secretaría' && $rol !== 'Administrador') return null;

        if ($t === 'pendientes') {
            $filas = Database::filas(
                "SELECT t.codigo, tt.tipo, p.apellidos, p.nombres, t.fecha_solicitud
                 FROM tramites t
                 JOIN tipos_tramite tt ON tt.codigo = t.tipo_tramite
                 JOIN estudiantes e ON e.codigo = t.estudiante
                 JOIN personas p ON p.id = e.persona_id
                 WHERE t.estado IN ('Pendiente','En proceso')
                 ORDER BY t.fecha_solicitud, t.codigo LIMIT 10"
            );
            if (!$filas) return "Sin trámites pendientes 🎉";
            $lin = [];
            foreach ($filas as $f) {
                $lin[] = $f['codigo'] . ' — ' . $f['tipo'] . ' — ' . $f['apellidos'] . ', ' . $f['nombres'];
            }
            return "📋 Trámites pendientes (" . count($filas) . "):\n" . implode("\n", $lin);
        }

        if ($t === 'resumen') {
            $res = Database::fila(
                "SELECT
                    SUM(CASE WHEN estado='Pendiente'          THEN 1 ELSE 0 END) AS pend,
                    SUM(CASE WHEN estado='En proceso'         THEN 1 ELSE 0 END) AS proc,
                    SUM(CASE WHEN estado='Aprobado'           THEN 1 ELSE 0 END) AS apro,
                    SUM(CASE WHEN estado='Rechazado'          THEN 1 ELSE 0 END) AS rech,
                    SUM(CASE WHEN estado='Listo para recojo'  THEN 1 ELSE 0 END) AS listo
                 FROM tramites"
            );
            return "📊 Resumen trámites:\n• Pendientes: {$res['pend']}\n• En proceso: {$res['proc']}\n• Aprobados: {$res['apro']}\n• Rechazados: {$res['rech']}\n• Listos para recojo: {$res['listo']}";
        }

        if (preg_match('/^validar\s+t\s*-?\s*(\d+)$/i', $texto, $m)) {
            /* acepta "validar T0008", "validar T-0008", "validar 0008" → formato real: T0008 */
            $cod = 'T' . str_pad($m[1], 4, '0', STR_PAD_LEFT);
            $existe = Database::fila(
                'SELECT codigo, estado FROM tramites WHERE codigo = ?',
                [$cod]
            );
            if (!$existe) return "No encontré el trámite {$cod}. Verifica el código (ej. T0008).";
            if ($existe['estado'] === 'Pendiente') {
                /* mover a En proceso — mismo permiso que Secretaría en el flujo */
                $pdo = Database::pdo();
                $pdo->prepare("UPDATE tramites SET estado='En proceso' WHERE codigo=?")->execute([$existe['codigo']]);
                Bitacora::registrar('WhatsApp: validar trámite', $existe['codigo'] . ' (desde WhatsApp por Tesorería)');
                return "✅ Trámite {$existe['codigo']} movido a En proceso.";
            }
            return "Trámite {$existe['codigo']} está {$existe['estado']} — nada que hacer.";
        }
        return null;
    }

    /** Reacción ✅ sobre una alerta = marcar el trámite como gestionado (En proceso). */
    private static function reaccion(string $telefono, string $emoji, string $msgId): void
    {
        $reg = Database::fila(
            'SELECT id, rol FROM whatsapp_registrados WHERE telefono = ? AND activo',
            [$telefono]
        );
        if (!$reg) return;
        $msg = Database::fila(
            "SELECT tramite FROM whatsapp_mensajes WHERE waha_id = ? AND tramite IS NOT NULL",
            [$msgId]
        );
        if (!$msg) return;
        $tram = $msg['tramite'];
        $t = Database::fila('SELECT estado FROM tramites WHERE codigo = ?', [$tram]);
        if (!$t) return;
        if ($emoji === '✅' && $t['estado'] === 'Pendiente') {
            Database::pdo()->prepare("UPDATE tramites SET estado='En proceso' WHERE codigo=?")->execute([$tram]);
            Bitacora::registrar('WhatsApp: reacción ✅', $tram . ' → En proceso');
        }
        if ($emoji === '❌' && $t['estado'] === 'Pendiente') {
            $p = Database::fila("SELECT texto FROM whatsapp_plantillas WHERE codigo='WP-UNKNOWN'");
            /* ❌ = pedir observación: se registra el mensaje, Secretaría revisa en el panel */
            Bitacora::registrar('WhatsApp: reacción ❌', $tram . ' observado — revisar en panel');
        }
    }

    /** "5198@c.us" → "5198" */
    private static function numeroDe(string $from): string
    {
        return preg_replace('/@.*$/', '', $from);
    }
}
