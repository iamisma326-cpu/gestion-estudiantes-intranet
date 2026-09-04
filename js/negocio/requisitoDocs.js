/* requisitoDocs.js — subida de archivos por requisito de trámite (alumno-intranet.pdf):
   - El estudiante entrega cada requisito como archivo (dataURL).
   - REGLA: "Copia de DNI" solo acepta PDF (obligatorio); los demás aceptan imagen o PDF.
   - Secretaría valida u observa cada requisito desde el detalle del trámite. */
"use strict";

const RequisitoDocs = {
  /* reglas por requisito: pdfObligatorio fuerza application/pdf */
  reglas: {
    "Copia de DNI": { pdfObligatorio: true, maxMB: 2 },
    "Foto tamaño carnet": { pdfObligatorio: false, maxMB: 2 },
    "Ficha de matrícula vigente": { pdfObligatorio: false, maxMB: 2 },
    "Solicitud escrita": { pdfObligatorio: false, maxMB: 2 },
    "Pago de derecho (recibo)": { pdfObligatorio: false, maxMB: 2 }
  },

  /* inicializa el array de requisitos de un trámite al registrarlo */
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

  /* sube/reemplaza el archivo de un requisito */
  subir(codTramite, indiceRequisito, dataURL, tipoArchivo, nombreArchivo) {
    const t = Store.obtener("tramites", codTramite);
    if (!t) return { ok: false, errores: ["Trámite no encontrado"] };
    if (!["Pendiente", "En proceso"].includes(t.estado))
      return { ok: false, errores: ["Solo puede entregar requisitos en trámites Pendientes o En proceso"] };
    const reqs = t.requisitos && t.requisitos.length ? t.requisitos : this.inicializar(t.tipo);
    const req = reqs[indiceRequisito];
    if (!req) return { ok: false, errores: ["Requisito no encontrado"] };
    const v = this.valida(req.nombre, tipoArchivo);
    if (!v.ok) return { ok: false, errores: [v.error] };
    req.archivo = dataURL;
    req.tipoArchivo = tipoArchivo;
    req.nombreArchivo = nombreArchivo || "";
    req.entregado = true;
    req.validado = false; /* vuelve a validación si se reemplaza */
    t.requisitos = reqs;
    t.actualizado = ahoraISO();
    Store.actualizar("tramites", codTramite, t);
    Notificaciones.crear(t.estudiante, "Requisito recibido", "Su «" + req.nombre + "» fue recibido y está pendiente de validación.");
    return { ok: true };
  },

  /* Secretaría valida el requisito (o lo observa con motivo) */
  validar(codTramite, indiceRequisito, ok, observacion) {
    const t = Store.obtener("tramites", codTramite);
    if (!t || !t.requisitos || !t.requisitos[indiceRequisito]) return { ok: false, errores: ["Requisito no encontrado"] };
    const req = t.requisitos[indiceRequisito];
    if (!req.entregado) return { ok: false, errores: ["El requisito aún no fue entregado"] };
    req.validado = !!ok;
    req.observacion = ok ? "" : (observacion || "Documento no conforme");
    t.requisitos = t.requisitos;
    t.actualizado = ahoraISO();
    Store.actualizar("tramites", codTramite, t);
    Sesion.registrarAccion(ok ? "Validar requisito" : "Observar requisito", codTramite + " — " + req.nombre);
    Notificaciones.crear(t.estudiante, ok ? "Requisito validado" : "Requisito observado",
      ok ? "Su «" + req.nombre + "» fue validado." : "Su «" + req.nombre + "» fue observado: " + req.observacion);
    return { ok: true };
  },

  /* ¿todos los requisitos entregados están validados? (los obligatorios deben estar entregados) */
  todosValidados(t) {
    const reqs = t.requisitos || [];
    return reqs.length > 0 && reqs.every(r => r.entregado && r.validado);
  }
};
