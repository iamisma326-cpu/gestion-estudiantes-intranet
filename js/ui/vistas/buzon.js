/* buzon.js — "Mi Buzón": avisos de Secretaría Académica + notificaciones del sistema
   (todos los roles). Los avisos vienen de /avisos/buzon (JOIN aplanado, vigencia
   respetada, no leídas primero); las notificaciones legadas de /notificaciones. */
"use strict";

const VistaBuzon = {
  render(cont, params) {
    this.tab = (params && params[0]) || "avisos";
    const pestanas = [
      ["avisos", "Avisos de Secretaría"],
      ["sistema", "Notificaciones del sistema"]
    ].map(([id, et]) => '<a class="btn ' + (this.tab === id ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/buzon/' + id + '">' + UI.esc(et) + "</a>").join("");

    cont.innerHTML =
      '<div class="fila esp-mb">' + pestanas + '<span id="buzon-badge" class="mudo peq"></span></div>' +
      '<div id="buzon-zona"></div>';
    this._pintar();
  },

  async _pintar() {
    const zona = document.getElementById("buzon-zona");
    if (!zona) return;
    if (this.tab === "sistema") { this._sistema(zona); return; }

    const r = await Api.get("avisos/buzon");
    const avisos = r.ok ? (r.registros || []) : [];
    const noLeidas = avisos.filter(a => !a.leida).length;
    const badge = document.getElementById("buzon-badge");
    if (badge) badge.textContent = avisos.length ? (noLeidas + " sin leer de " + avisos.length) : "";

    if (!avisos.length) {
      zona.innerHTML = '<div class="tarjeta"><p class="mudo">No tiene avisos por ahora.</p></div>';
      return;
    }

    const chipPorCategoria = {
      "Informativo": "chip-azul", "Urgente": "chip-rojo", "Fechas": "chip-ambar",
      "Académico": "chip-verde", "Pagos": "chip-ambar", "Prácticas": "chip-azul"
    };

    zona.innerHTML = avisos.map(a =>
      '<div class="tarjeta' + (a.leida ? "" : " aviso-nuevo") + '">' +
      '<div class="fila esp-mb">' +
      '<span class="chip ' + (chipPorCategoria[a.categoria] || "chip-azul") + '">' + UI.esc(a.categoria) + "</span>" +
      "<strong>" + UI.esc(a.titulo) + "</strong>" +
      (a.leida ? '<span class="chip chip-verde">Leído</span>' : '<span class="chip chip-ambar">Nuevo</span>') +
      "</div>" +
      '<p style="white-space:pre-wrap">' + UI.esc(a.mensaje) + "</p>" +
      '<p class="peq mudo">Enviado por ' + UI.esc(a.remitente) + " · " + UI.esc(a.fecha) +
      (a.vigenciaHasta ? " · Vigente hasta " + UI.esc(a.vigenciaHasta) : "") + "</p>" +
      (a.leida ? "" : '<button class="btn btn-chico" data-leer="' + UI.esc(a.codigo) + '">Marcar como leído</button>') +
      "</div>"
    ).join("");

    zona.querySelectorAll("[data-leer]").forEach(btn => {
      btn.onclick = async () => {
        const r2 = await Api.post("avisos/buzon/" + btn.dataset.leer + "/leer", {});
        if (r2.ok) { UI.toast("Aviso marcado como leído", "ok"); this._pintar(); App?.campana?.(); }
        else UI.toast((r2.errores || ["No se pudo marcar"])[0], "mal");
      };
    });
  },

  async _sistema(zona) {
    const r = await Api.get("notificaciones");
    const notifs = r.ok ? (r.registros || []) : [];
    if (!notifs.length) {
      zona.innerHTML = '<div class="tarjeta"><p class="mudo">Sin notificaciones del sistema.</p></div>';
      return;
    }
    zona.innerHTML = notifs.map(n =>
      '<div class="tarjeta">' +
      '<div class="fila esp-mb"><span class="chip chip-azul">' + UI.esc(n.tipo) + "</span>" +
      (n.leida ? "" : '<span class="chip chip-ambar">Nuevo</span>') + "</div>" +
      "<p>" + UI.esc(n.mensaje) + "</p>" +
      '<p class="peq mudo">' + UI.esc(String(n.fecha).slice(0, 16)) + "</p>" +
      (n.leida ? "" : '<button class="btn btn-chico" data-nleer="' + n.id + '">Marcar como leída</button>') +
      "</div>"
    ).join("");
    zona.querySelectorAll("[data-nleer]").forEach(btn => {
      btn.onclick = async () => {
        const r2 = await Api.post("notificaciones/" + btn.dataset.nleer + "/leer", {});
        if (r2.ok) this._sistema(zona);
      };
    });
  }
};
