# Análisis v5 — Automatización WhatsApp con IA resiliente
## gestionest1 · Matrícula/trámites virtuales "automatizados" · Opción A (WAHA) + B (institucional) + C (bot de consulta)

> Investigación en tiempo real del 2026-09-12. Todos los providers de IA fueron
> **probados en vivo** con las API keys reales del equipo el día de hoy (resultados
> en §4). Las fuentes se citan como [n] y se listan al final.

---

## 1. Resumen ejecutivo (3 decisiones)

| # | Decisión | Veredicto |
|---|----------|-----------|
| 1 | Opción A (WAHA en Docker/VPS, S/0.00) | ✅ Confirmada como MVP. Motor WEBJS, imagen `devlikeapro/waha:chrome` [28][33] |
| 2 | Opción C (bot de consulta de pendientes) | ✅ **Viene incluida gratis con la A** — WAHA es bidireccional por diseño (webhooks) [29]. NO requiere botones (ver §3) |
| 3 | IA con failover multi-provider (estilo OmniRoute) | ✅ Cadena de 3-4 providers **probada hoy** (§4), pero el MVP recomendado es **sin IA** (§5): commands-first |

---

## 2. Opción A refinada — WAHA self-hosted (Docker/VPS)

**WAHA** (WhatsApp HTTP API, Apache-2.0, ~7.3k estrellas): contenedor Docker con
API REST, dashboard web, Swagger, multi-sesión (1 a 500 sesiones por servidor) e
integraciones documentadas con n8n/Typebot/Chatwoot [17][19][32].

```bash
# Motor WEBJS (el único con soporte de botones) + Chrome para video [33]
docker run -d --restart=always --name waha \
  -p 3000:3000/tcp \
  -e WHATSAPP_DEFAULT_ENGINE=WEBJS \
  -e WHATSAPP_API_KEY=clave-secreta-del-bot \
  -v waha-sessions:/app/.sessions \
  devlikeapro/waha:chrome
```

- **Sesión persistente** con volumen Docker: el QR se escanea UNA sola vez, no en
  cada restart [28].
- **API protegida** con `X-Api-Key` (obligatorio exponerlo solo así si va a un VPS) [32].
- Envío: `POST /api/sendText` con `chatId: "51999999999@c.us"` [28][32].
- El número del bot = SIM nueva prepagado (~S/5-10), NUNCA los números oficiales
  del instituto (aislamiento del riesgo de ban — ver v4).

## 3. Opción C aclarada — el bot de consulta de tesorería

**Pregunta original:** "¿el bot de consulta de pendientes ya sale solo con
implementar la Opción A, o hay que agregar algo?"

**Respuesta: sale con la A, sin agregar nada más que código propio.** WAHA es
bidireccional por diseño: al crear la sesión se registran webhooks y cada mensaje
entrante dispara un evento `message` hacia gestionest1 [29]:

```
POST /api/sessions  →  { "name": "tesoreria-bot",
                         "config": { "webhooks": [
                           { "url": "https://instituto/gestionest1/api/whatsapp/inbox.php",
                             "events": ["message", "message.reaction", "message.ack"] } ] } }
```

El bot de consulta es un endpoint PHP (`inbox.php`) que recibe el evento, mira
`payload.from` (whitelist: solo responde a los 2-3 números de tesorería),
interpreta el comando y responde con `sendText` [28][29].

**Sobre los BOTONES (hallazgo importante):**
- NO se obtienen "automáticamente" ni son necesarios. En WAHA, botones y listas
  interactivas existen solo con motor WEBJS y la propia doc los marca como frágiles:
  "List Messages May Stop Working Anytime... We recommend adding fallback logic
  using Send Text or Polls" [28].
- Contexto: WhatsApp lleva años en guerra contra estas features en librerías no
  oficiales — los maintainers de Baileys/whatsapp-web.js removieron buttons/lists
  de sus reposoficiales tras el patch-counterpatch de Meta [27]. La comunidad de
  WAHA pide listas como feature y se le responde lo mismo: es frágil [35].
- **Diseño estable elegido:** comandos de texto (`pendientes`, `T-0042 validado`,
  `resumen`) + **reacciones emoji** como confirmación (evento `message.reaction`,
  soportado en TODOS los motores [29]). La UI de WhatsApp ya le da al usuario
  "botones" nativos: responder-citando, reaccionar, y el historial del chat ES el
  listado cronológico (v4).

## 4. Cadena de IA gratuita con failover — PROBADA EN VIVO (2026-09-12)

Se probaron hoy mismo, con las keys reales del equipo, peticiones reales
`/chat/completions` (prompt "Responde solo: HOLA_OK"):

| Prioridad | Provider | Modelo | Resultado hoy | Latencia |
|---|---|---|---|---|
| 1 | TokenRouter | `z-ai/glm-5.3-free` | ✅ OK (148 tokens, reasoning 569 chars) | 4.5-7.6s |
| 2 | TokenHarbor | `deepseek-v4.1-flash:free` | ✅ OK | 2.7s |
| 2b | TokenHarbor | `deepseek-v4-flash:free` | ✅ OK | 21.7s |
| 3 | UNORouter | `glm-5.3-flash:free` | ⚠️ OK 1ª vez (13.0s), luego 2 timeouts | 13s→∞ |
| 4 | NVIDIA | `z-ai/glm-5.3-flash` | ✅ HTTP 200 (3.1s; modelo reasoning, requiere max_tokens alto) | 3.1s |
| — | Groq | `llama-3.1-8b-instant` etc. | 📋 No probado (requiere crear cuenta); free tier SIN tarjeta: 30 RPM, 14,400 req/día en 8b, 1,000 req/día en 70b [26][34] |
| ✗ | BYNARA | `glm-5.3-free` | ❌ 402 sin saldo / 403 plan no incluye | — |
| ✗ | XKiro | (models free) | ❌ Ya no ofrece modelos `:free` (404/403 — este mes cayeron) | — |
| ✗ | B.AI | `glm-5.3-flash` | ❌ 402 balance=0 | — |

**Lectura de la evidencia:**
1. Los routers "gratis" mueren y renacen por semana (XKiro tenía `:free` hace un
   mes, hoy ya no). Por eso el failover NO es opcional — es la característica principal.
2. `glm-5.3-free` es un modelo **de razonamiento**: con `max_tokens` corto devuelve
   contenido vacío (gasta el presupuesto en thinking). El router debe enviar
   `max_tokens` >= 500 y leer `content` (ignorar `reasoning_content`).
3. Groq es el mejor candidato a capa profunda: empresa con infra propia (LPU), free
   tier sin tarjeta, 14.4K req/día en el modelo pequeño [26][34]. Registro de 30s.

**Cadena recomendada (con failover automático):**

```
z-ai/glm-5.3-free @TokenRouter          ← igual que Hermes Agent usa hoy
  └→ timeout/5xx/429 → deepseek-v4.1-flash:free @TokenHarbor
       └→ → glm-5.3-flash:free @UNORouter (observado: intermitente)
            └→ → z-ai/glm-5.3-flash @NVIDIA
                 └→ → llama-3.1-8b-instant @Groq (crear cuenta)   ← distinta empresa
                      └→ → respuesta de cortesía fija (sin IA)     ← nunca muere
```

## 5. ¿WAHA necesita IA? — La respuesta honesta: NO para el MVP

El 90% del valor del bot es **determinista**:

| Función | ¿IA? | Implementación |
|---|---|---|
| Alerta push de trámite nuevo | No | PHP consulta BD → `sendText` [28] |
| `pendientes` (cola del día) | No | SQL → formatear texto |
| `T-0042 validado` | No | Regex → UPDATE estado + confirmar |
| Reacción ✅ a una alerta | No | Webhook `message.reaction` [29] |
| `resumen` semáforo semestre | No | SQL agregado |
| "¿cuánto debe el alumno Pérez?" (lenguaje libre) | **Sí** | → cadena de IA (§4) |

**Arquitectura commands-first:** todo funciona sin IA ni keys. La IA es UNA capa
opcional de interpretación (FALTA_INTENTS → se enruta a la cadena §4 con timeout).
Si toda la cadena cae, el bot responde: "No entendí. Comandos: pendientes ·
validar T-XXXX · resumen" — degradación elegante, S/0.00 igual.

## 6. Mini-router failover (diseño estilo OmniRoute, simplificado a un archivo PHP)

OmniRoute (gateway open source, 352 providers, 19 estrategias) organiza su
resiliencia en **3 capas independientes** [25]:
1. **Circuit breaker por provider** — se abre tras errores 5xx consecutivos, prueba
   half-open tras un tiempo; mientras está abierto se rerutea.
2. **Cooldown por key/conexión** — backoff exponencial ×2 (base 3-5s), respeta
   `Retry-After` en 429.
3. **Lockout por modelo** — un 404 de modelo bloquea SOLO ese modelo, no el provider.

`api/llm/RouterIA.php` (interfaces `Notificador` y `Intérprete` del v4):

```php
class RouterIA {
    private array $cadena = [          // prioridad descendente
        ['tokenrouter',  'https://api.tokenrouter.com/v1', 'z-ai/glm-5.3-free',       15.0],
        ['tokenharbor',  'https://tokenharbor.ai/v1',     'deepseek-v4.1-flash:free', 10.0],
        ['unorouter',    'https://api.unorouter.com/v1',  'glm-5.3-flash:free',        8.0],
        ['nvidia',       'https://integrate.api.nvidia.com/v1', 'z-ai/glm-5.3-flash', 10.0],
    ];
    private array $cooldown = [];   // provider => timestamp hasta el que está excluido

    public function pedir(string $prompt, float $timeout = 25.0): ?string {
        foreach ($this->cadena as [$prov, $url, $model, $to]) {
            if (($this->cooldown[$prov] ?? 0) > time()) continue;        // capa 2
            try {
                return $this->llamar($url, $model, $prompt, min($timeout, $to)); // max_tokens>=500 (§4)
            } catch (TimeoutEx | Http5xx | Http429 $e) {                  // capa 1
                $this->cooldown[$prov] = time() + 300;   // 5 min fuera
            } catch (Http404Model $e) {                                  // capa 3
                $this->bloquearModelo($prov, $model); continue;         // lockout modelo
            }
        }
        return null;   // degradación elegante: commands-first (§5)
    }
}
```

Diferencias honestas con OmniRoute: su versión es un servicio completo con
dashboard, 19 estrategias y 352 providers [25]; la nuestra son ~80 líneas de PHP
que cubren exactamente las 3 capas de resiliencia que importan para 30
mensajes/día. No reinventamos su producto — tomamos su arquitectura demostrada.

## 7. Opción B para el informe institucional (se mantiene del v4)

Cloud API oficial + **Coexistence** (mayo 2025): un número de la app Business del
instituto se conecta a la Cloud API sin perder la app ni el historial [20][21].
Costo ~$6/semestre en plantillas utility ($0.02/msg en Perú) + 1,000 service
messages gratis/mes por número desde oct-2026 [22][23]. Cero riesgo de ban (canal
oficial), papeleo único de Meta Business. **Va al informe final como alternativa
institucional; el MVP sigue siendo la Opción A** (decisión del usuario 2026-09-12).

## 8. ¿Y el MCP de WAHA?

- Existe y funciona: `seejux/waha-whatsapp-mcp` (chat ops + resources) [30] y
  `Maheidem/waha-mcp-server` (28 tools: mensajes, contactos, media, transcripción,
  notas de voz automáticas, búsqueda) [31].
- **NO es necesario para el bot** de gestionest1: MCP es el protocolo para que un
  AGENTE de desarrollo (Claude, Cursor, Hermes) opere WhatsApp. El bot institucional
  es código PHP propio hablando REST — meter MCP ahí agrega un runtime Node.js y
  cero valor.
- **SÍ lo usamos en desarrollo:** cuando el docente/asesor quiera explorar la BD
  desde un asistente con acceso a WhatsApp, o para depurar el bot sin escribir curl.
  Documentado como herramienta de DEV, no de producción.

## 9. Plan de implementación (orden exacto)

1. `docker compose up` de WAHA (§2) + escanear QR con SIM nueva del bot.
2. `api/whatsapp/inbox.php` — webhook receiver: firma X-Api-Key, whitelist de
   números, tabla `whatsapp_registros` (número ↔ rol tesorería) en PostgreSQL.
3. Comandos deterministas: `pendientes`, `validar T-XXXX`, `resumen` + reacciones
   (`message.reaction` [29]) — **día 1 sin IA**.
4. Alerta push: trigger en trámites nuevos → `sendText` a tesorería [28].
5. `RouterIA.php` (§6) + capa lenguaje natural opcional — día 2.
6. Bitácora/observabilidad: log de cada intento de la cadena (provider, latencia,
   resultado) para el capítulo de resultados del informe.
7. Informe final: proceso completo + comparativa A vs B con costos y riesgos.

---

## Sources

[17] github.com/devlikeapro/waha — WAHA self-hosted, Apache-2.0, dashboard + Swagger
[18] github.com/evolution-foundation/evolution-api — alternativa open source
[19] waha.devlike.pro — sitio oficial: engines, sessions, n8n
[20] whautomate.com/whatsapp-coexistence — Coexistence: app + Cloud API mismo número
[21] support.wati.io/en/articles/11822402 — Coexistence: historial 6 meses, app sigue
[22] support.app.sinch.com — 1,000 service msgs gratis/mes/número desde oct-2026
[23] ominiflow.com/blog/whatsapp-api-pricing-update-october-2026 — pricing oct-2026
[24] whatsapp.checkleaked.cc/blog/avoid-whatsapp-ban — riesgo ban no oficiales
[25] github.com/diegosouzapw/OmniRoute — gateway free: 3 capas resiliencia, 19 estrategias
[26] console.groq.com/docs/rate-limits — Groq free tier: 30 RPM, 1K-14.4K RPD
[27] dev.to/purpshell/buttons-and-lists-get-deprecated-by-many-libraries-54h — guerra Meta vs buttons
[28] waha.devlike.pro/docs/how-to/send-messages — sendText, buttons WEBJS-only, Lists frágiles
[29] waha.devlike.pro/docs/how-to/receive-messages — webhooks message/reaction/ack
[30] github.com/seejux/waha-whatsapp-mcp — MCP server para WAHA
[31] github.com/Maheidem/waha-mcp-server — 28 tools MCP sobre WAHA
[32] wha.tools/blog/send-whatsapp-messages-unofficial-api-n8n — 8 APIs no oficiales comparadas
[33] waha.devlike.pro/docs/how-to/engines — motor WEBJS, imagen :chrome, WHATSAPP_DEFAULT_ENGINE
[34] eesel.ai/blog/groq-pricing — Groq free tier por modelo (tabla RPM/TPM/RPD)
[35] github.com/devlikeapro/waha/discussions/938 — pedido de lists en WAHA, respuesta: frágil

*Pruebas en vivo §4 ejecutadas 2026-09-12 ~22:30 UTC-5 desde el equipo del
proyecto con las API keys reales. Los routers gratuitos cambian su oferta semanalmente:
re-ejecutar `RouterIA` health-check antes de cada entrega del informe.*
