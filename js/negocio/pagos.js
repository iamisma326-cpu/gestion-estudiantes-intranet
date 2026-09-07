/* pagos.js — lógica de pagos contra la API (Módulo M5 / Portal 2.0) */

"use strict";

const Pagos = {
  semestreActivo() {
    return Store.leer("semestres").find(x => x.activo) || null;
  },

  tienePagoMatricula(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && p.semestre === semestre && p.tipo === "Matrícula"
    ).length > 0;
  },

  async registrar(datos) {
    const sem = datos.semestre || (this.semestreActivo() || {}).codigo || "";
    const completo = Object.assign({}, datos, { semestre: sem, tipo: datos.tipo || "Otro" });
    const r = await Store.insertar("pagos", completo);
    return r;
  },

  async eliminar(codigo) {
    const r = await Store.eliminar("pagos", codigo);
    return r;
  },

  porEstudiante(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && (!semestre || p.semestre === semestre)
    );
  },

  /* ===== Portal Matrícula 2.0: voucher ===== */

  pagoMatricula(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && p.semestre === semestre && p.tipo === "Matrícula"
    )[0] || null;
  },

  async subirVoucher(codEstudiante, dataURL, concepto = "CP01") {
    const sem = this.semestreActivo();
    if (!sem) return { ok: false, errores: ["No hay semestre activo"] };
    if (!dataURL || !/^data:image\/(png|jpe?g)|^data:application\/pdf/.test(dataURL))
      return { ok: false, errores: ["El voucher debe ser imagen (PNG/JPG) o PDF"] };
    /* límite 2.5MB validado también en el servidor */

    const r = await NegocioRemoto.subirVoucherEstudiante(codEstudiante, dataURL);
    if (r.ok) await Store.recargar(["pagos", "matriculas", "notificaciones"]);
    return r;
  },

  async validarVoucher(codigoPago, aprobar, motivo) {
    const r = await NegocioRemoto.validarVoucher(codigoPago, aprobar, motivo);
    if (r.ok) await Store.recargar(["pagos", "matriculas", "notificaciones"]);
    return r;
  },

  vouchersPendientes() {
    return Store.buscar("pagos", p => p.voucherEstado === "Pendiente");
  }
};
