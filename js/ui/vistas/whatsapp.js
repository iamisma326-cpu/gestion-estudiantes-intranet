/* whatsapp.js — PANEL DE AUTOMATIZACIÓN WHATSAPP (2026-09-12, análisis v5).
   Monitor del bot WAHA: estado del servidor, cola de alertas, whitelist y últimos
   mensajes. Comandos del bot (los escribe Tesorería en su WhatsApp):
   pendientes · validar T0008 · resumen · ayuda. Roles: Admin/Secretaría/Tesorería. */
"use strict";

const VistaWhatsApp = {
  tab: "monitor",

  async render(cont) {
    const esAdminOTes = Sesion.esRol("Administrador", "Secretaría", "Tesorería");
    if (!esAdminOTes) {
      cont.innerHTML = '<div class="tarjeta"><h3>Automatización WhatsApp</h3><p class="mudo">Apartado de Secretaría y Tesorería.</p></div>';
      return;
    }

    const TABS = [["monitor", "Monitor"], ["numeros", "Números autorizados"], ["mensajes", "Mensajes"]];
    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Automatización WhatsApp</h3></div>' +
      '<p class="mudo">Bot de alertas y consultas de trámites vía WAHA. Tesorería recibe una alerta por cada ' +
      'trámite nuevo y por cada trámite listo para recojo, y puede escribirle los comandos: ' +
      '<code>pendientes</code>, <code>validar T0008</code>, <code>resumen</code>, <code>ayuda</code>.</p>' +
      '<div class="tabs">' + TABS.map(([id, et]) =>
        '<button class="tab' + (this.tab === id ? " activa" : "") + '" data-tab="' + id + '">' + et + "</button>").join("") + "</div>" +
      '<div id="wa-cont" class="mudo">Cargando…</div></div>';

    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    const cuerpo = document.getElementById("wa-cont");
    if (this.tab === "monitor")  await this.pMonitor(cuerpo);
    if (this.tab === "numeros")  await this.pNumeros(cuerpo);
    if (this.tab === "mensajes") await this.pMensajes(cuerpo);
  },

  async pMonitor(c) {
    const r = await Api.get("whatsapp/estado");
    if (!r.ok) { c.innerHTML = '<p class="error">' + UI.esc((r.errores || []).join(" ")) + "</p>"; return; }
    const cola = r.cola || {};
    const fila = (et, val) =>
      '<div style="display:inline-block;border:1px solid var(--borde,#ccc);border-radius:8px;padding:10px 16px;margin:4px 8px 4px 0">' +
      '<div class="mudo" style="font-size:.78rem">' + et + '</div><div style="font-size:1.4rem;font-weight:600">' + val + "</div></div>";
    c.className = "";
    c.innerHTML =
      (r.waha_activo ? fila("Servidor WAHA", "🟢 Activo") : fila("Servidor WAHA", "🔴 Apagado")) +
      fila("Alertas en cola", cola.pendiente ?? 0) +
      fila("Enviadas", cola.enviado ?? 0) +
      fila("Errores", cola.error ?? 0) +
      '<p class="mudo" style="font-size:.82rem">Si el servidor está apagado, las alertas quedan en cola y se envían al reactivarlo. ' +
      "La reacción ✅ a una alerta pasa el trámite a En proceso; el comando <code>validar</code> hace lo mismo por texto.</p>";
  },

  async pNumeros(c) {
    const r = await Api.get("whatsappRegistrados");
    c.className = "";
    if (!r.ok) { c.innerHTML = '<p class="error">No se pudo listar: ' + UI.esc((r.errores || []).join(" ")) + "</p>"; return; }
    const filas = r.registros || [];
    const columnas = [
      { et: "Teléfono", val: f => UI.esc(f.telefono || "") },
      { et: "Persona", val: f => UI.esc(f.persona_id ? "Persona #" + f.persona_id : "—") },
      { et: "Rol", val: f => UI.esc(f.rol || "") },
      { et: "Activo", val: f => f.activo ? "✅" : "—" }
    ];
    c.innerHTML =
      "<p>Whitelist: el bot SOLO responde a los números registrados aquí (tabla <code>whatsapp_registrados</code>).</p>" +
      UI.tabla({ columnas, filas, vacio: "Sin números registrados todavía — inserte filas en Catálogos." });
  },

  async pMensajes(c) {
    const r = await Api.get("whatsappMensajes");
    c.className = "";
    if (!r.ok) { c.innerHTML = '<p class="error">No se pudo listar: ' + UI.esc((r.errores || []).join(" ")) + "</p>"; return; }
    const filas = (r.registros || []).slice(-30).reverse();
    const columnas = [
      { et: "Fecha", val: f => UI.esc((f.creado || "").replace("T", " ").slice(0, 16)) },
      { et: "Dir.", val: f => f.direccion === "salida" ? "📤" : "📥" },
      { et: "Teléfono", val: f => UI.esc(f.telefono || "") },
      { et: "Mensaje", val: f => UI.esc((f.mensaje || "").slice(0, 80)) },
      { et: "Trámite", val: f => UI.esc(f.tramite || "—") }
    ];
    c.innerHTML = UI.tabla({ columnas, filas, vacio: "Sin mensajes todavía — encienda WAHA y escanee el QR." });
  }
};

window.VistaWhatsApp = VistaWhatsApp;
