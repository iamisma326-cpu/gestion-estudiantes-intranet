/* pagos.js — lógica de pagos y recibos (Módulo M5) */
"use strict";

const Pagos = {
  semestreActivo() {
    const s = Store.leer("semestres").find(x => x.activo);
    return s || null;
  },

  tienePagoMatricula(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && p.semestre === semestre && p.tipo === "Matrícula"
    ).length > 0;
  },

  registrar(datos) {
    const sem = datos.semestre || (this.semestreActivo() || {}).codigo || "";
    const completo = Object.assign({}, datos, { semestre: sem, tipo: datos.tipo || "Otro" });
    const res = Store.insertar("pagos", completo);
    if (res.ok) {
      Sesion.registrarAccion("Registrar pago", res.registro.codigo + " — estudiante " + completo.estudiante + ", S/ " + completo.monto);
    }
    return res;
  },

  eliminar(codigo) {
    const res = Store.eliminar("pagos", codigo);
    if (res.ok) Sesion.registrarAccion("Eliminar pago", codigo);
    return res;
  },

  porEstudiante(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && (!semestre || p.semestre === semestre)
    );
  }
};
