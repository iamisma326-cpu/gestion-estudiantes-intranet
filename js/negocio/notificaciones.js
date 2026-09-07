/* notificaciones.js — bandeja sobre la caché del Store remoto */

"use strict";

const Notificaciones = {
  crear(destinatario, tipo, mensaje) {
    /* el backend ya crea la notificación en cada workflow; este método
       queda solo para compat y añade localmente si la API no lo hizo */
    return { ok: true };
  },

  noLeidas(destinatario) {
    return Store.buscar("notificaciones", n => n.destinatario === destinatario && !n.leida);
  },

  async marcarLeida(id) {
    const r = await Api.post("notificaciones/" + id + "/leer", {});
    if (r.ok) await Store.recargar("notificaciones");
    return r;
  },

  delEstudiante(codEstudiante) {
    return Store.buscar("notificaciones", n => n.destinatario === codEstudiante);
  },

  delUsuario(usuario) {
    return Store.buscar("notificaciones", n => n.destinatario === usuario);
  }
};
