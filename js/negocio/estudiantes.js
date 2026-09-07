/* estudiantes.js — workflow de fotografía contra la API (Portal 2.0) */

"use strict";

const EstudiantesNegocio = {
  async subirFoto(codEstudiante, dataURL) {
    if (!dataURL || !/^data:image\/(png|jpe?g)/.test(dataURL))
      return { ok: false, errores: ["La foto debe ser imagen PNG o JPG"] };
    const r = await NegocioRemoto.subirFoto(codEstudiante, dataURL);
    if (r.ok) await Store.recargar(["estudiantes", "bitacora"]);
    return r;
  },

  async aprobarFoto(codEstudiante) {
    const r = await NegocioRemoto.aprobarFoto(codEstudiante);
    if (r.ok) await Store.recargar(["estudiantes", "matriculas", "notificaciones"]);
    return r;
  },

  async rechazarFoto(codEstudiante, motivo) {
    const r = await NegocioRemoto.rechazarFoto(codEstudiante, motivo);
    if (r.ok) await Store.recargar(["estudiantes", "matriculas", "notificaciones"]);
    return r;
  },

  fotosPendientes() {
    return Store.buscar("estudiantes", e => e.fotoEstado === "Pendiente");
  }
};
