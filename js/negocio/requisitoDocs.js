/* requisitoDocs.js — subida/validación de requisitos contra la API */

"use strict";

const RequisitoDocs = {
  reglas: {
    "Copia de DNI": { pdfObligatorio: true, maxMB: 2 },
    "Foto tamaño carnet": { pdfObligatorio: false, maxMB: 2 },
    "Ficha de matrícula vigente": { pdfObligatorio: false, maxMB: 2 },
    "Solicitud escrita": { pdfObligatorio: false, maxMB: 2 },
    "Pago de derecho (recibo)": { pdfObligatorio: false, maxMB: 2 }
  },

  inicializar(tipo) {
    return (REQUISITOS_TRAMITE[tipo] || []).map(nombre => ({
      nombre, archivo: "", tipoArchivo: "", entregado: false, validado: false, observacion: ""
    }));
  },

  valida(nombre, tipoArchivo) {
    const r = this.reglas[nombre] || { pdfObligatorio: false, maxMB: 2 };
    if (r.pdfObligatorio && tipoArchivo !== "application/pdf") {
      return { ok: false, error: "«" + nombre + "» debe ser un archivo PDF (obligatorio)." };
    }
    return { ok: true };
  },

  async subir(codTramite, indiceRequisito, dataURL, tipoArchivo, nombreArchivo) {
    const r = await NegocioRemoto.subirRequisito(codTramite, indiceRequisito, dataURL, tipoArchivo, nombreArchivo);
    if (r.ok) await Store.recargar(["tramites", "notificaciones"]);
    return r;
  },

  async validar(codTramite, indiceRequisito, ok, observacion) {
    const r = await NegocioRemoto.validarRequisito(codTramite, indiceRequisito, ok, observacion);
    if (r.ok) await Store.recargar(["tramites", "notificaciones"]);
    return r;
  },

  todosValidados(t) {
    const reqs = t.requisitos || [];
    return reqs.length > 0 && reqs.every(r => r.entregado && r.validado);
  }
};
