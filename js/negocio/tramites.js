/* tramites.js — lógica de trámites contra la API (Módulo M4) */

"use strict";

const Tramites = {
  semestreActivo() { return Pagos.semestreActivo(); },

  async registrar(datos) {
    const sem = datos.semestre || (this.semestreActivo() || {}).codigo || "";
    const r = await Store.insertar("tramites", Object.assign({ semestre: sem }, datos));
    if (r.ok) await Store.recargar(["tramites", "bitacora"]);
    return r;
  },

  async actualizarEstado(codigo, nuevoEstado, resolucion) {
    const r = await NegocioRemoto.actualizarEstadoTramite(codigo, nuevoEstado, resolucion);
    if (r.ok) await Store.recargar(["tramites", "matriculas", "carnes", "bitacora"]);
    return r;
  },

  async eliminar(codigo) {
    const r = await Store.eliminar("tramites", codigo);
    if (r.ok) await Store.recargar(["tramites", "carnes", "bitacora"]);
    return r;
  },

  porEstudiante(codEstudiante) {
    return Store.buscar("tramites", t => t.estudiante === codEstudiante)
      .sort((a, b) => (b.fechaSolicitud || "").localeCompare(a.fechaSolicitud || ""));
  },

  carnéDe(codEstudiante, semestre) {
    return Store.buscar("carnes", c =>
      c.estudiante === codEstudiante && (!semestre || c.semestre === semestre)
    )[0] || null;
  }
};
