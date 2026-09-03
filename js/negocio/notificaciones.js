/* notificaciones.js — bandeja de notificaciones y envío simulado de correo (Portal Matrícula 2.0) */
"use strict";

const Notificaciones = {
  crear(destinatario, tipo, mensaje) {
    const lista = Store.leer("notificaciones");
    const anterior = lista.length ? lista[lista.length - 1] : null;
    const id = anterior ? (Number(anterior.id) || 0) + 1 : 1;
    lista.push({
      id, destinatario, tipo, mensaje,
      leida: false, emailSimulado: true, fecha: ahoraISO()
    });
    Store.escribir("notificaciones", lista);
    return { ok: true };
  },

  noLeidas(destinatario) {
    return Store.buscar("notificaciones", n => n.destinatario === destinatario && !n.leida);
  },

  marcarLeida(id) {
    return Store.actualizar("notificaciones", id, { leida: true });
  },

  delEstudiante(codEstudiante) {
    return Store.buscar("notificaciones", n => n.destinatario === codEstudiante);
  },

  delUsuario(usuario) {
    return Store.buscar("notificaciones", n => n.destinatario === usuario);
  }
};