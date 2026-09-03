/* pagos.js — lógica de pagos, recibos y voucher (Módulo M5 / Portal 2.0) */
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
  },

  /* ===== Portal Matrícula 2.0: voucher ===== */

  /* pago de matrícula del estudiante en el semestre (para adjuntar voucher) */
  pagoMatricula(codEstudiante, semestre) {
    return Store.buscar("pagos", p =>
      p.estudiante === codEstudiante && p.semestre === semestre && p.tipo === "Matrícula"
    )[0] || null;
  },

  /* Paso 2: el estudiante sube el voucher de su derecho de matrícula.
     Crea el pago si aún no existe (concepto CP01 por defecto) y lo deja en
     "Pendiente" para que Tesorería lo valide (Paso 3). */
  subirVoucher(codEstudiante, dataURL, concepto = "CP01") {
    const sem = this.semestreActivo();
    if (!sem) return { ok: false, errores: ["No hay semestre activo"] };
    if (!dataURL || !/^data:image\/(png|jpe?g)|^data:application\/pdf/.test(dataURL))
      return { ok: false, errores: ["El voucher debe ser imagen (PNG/JPG) o PDF"] };
    if (dataURL.length > 2.5 * 1024 * 1024)
      return { ok: false, errores: ["El voucher excede 2 MB (comprimido). Use una imagen más liviana."] };

    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["Estudiante no existe"] };
    const conceptoObj = Store.obtener("conceptosPago", concepto) || { nombre: "Derecho de matrícula", monto: 0 };

    const existente = this.pagoMatricula(codEstudiante, sem.codigo);
    const datos = {
      estudiante: codEstudiante, concepto, monto: conceptoObj.monto,
      fecha: hoyISO(), semestre: sem.codigo, tipo: "Matrícula",
      voucher: dataURL, voucherEstado: "Pendiente", motivoRechazo: "",
      fechaValidacion: "", validadoPor: "", intentos: (existente ? (existente.intentos || 0) + 1 : 1)
    };
    const res = existente
      ? Store.actualizar("pagos", existente.codigo, datos)
      : Store.insertar("pagos", datos);
    if (res.ok) {
      Sesion.registrarAccion("Subir voucher", res.registro.codigo + " — " + codEstudiante);
      /* avanza la etapa del trámite y notifica al estudiante */
      const m = Matriculas.enTramite(codEstudiante, sem.codigo);
      if (m) {
        Store.actualizar("matriculas", m.codigo, { etapa: "En validación" });
        Notificaciones.crear(codEstudiante, "Voucher recibido",
          "Su voucher de matrícula fue recibido y está pendiente de validación por Tesorería (" + res.registro.codigo + ").");
      }
    }
    return res;
  },

  /* Paso 3: Tesorería valida el voucher */
  validarVoucher(codigoPago, aprobar, motivo) {
    if (Sesion.usuario && !Sesion.esRol("Administrador", "Tesorería"))
      return { ok: false, errores: ["Su rol no permite validar vouchers (solo Tesorería)"] };
    const p = Store.obtener("pagos", codigoPago);
    if (!p) return { ok: false, errores: ["Pago no encontrado"] };
    if (p.voucherEstado !== "Pendiente")
      return { ok: false, errores: ["El voucher ya fue validado (" + p.voucherEstado + ")"] };
    const cambios = aprobar
      ? { voucherEstado: "Aprobado", motivoRechazo: "", fechaValidacion: hoyISO(), validadoPor: Sesion.usuario ? Sesion.usuario.usuario : "tesoreria" }
      : { voucherEstado: "Rechazado", motivoRechazo: (motivo || "").trim(), fechaValidacion: hoyISO(), validadoPor: Sesion.usuario ? Sesion.usuario.usuario : "tesoreria" };
    if (!aprobar && !cambios.motivoRechazo)
      return { ok: false, errores: ["Indique el motivo del rechazo"] };
    const res = Store.actualizar("pagos", codigoPago, cambios);
    if (res.ok) {
      Sesion.registrarAccion(aprobar ? "Aprobar voucher" : "Rechazar voucher", codigoPago + " — " + p.estudiante + (aprobar ? "" : " (" + cambios.motivoRechazo + ")"));
      /* sincroniza la matrícula en trámite (acceso directo: la validación ya está protegida por rol) */
      const m = Matriculas.enTramite(p.estudiante, p.semestre);
      if (m) Store.actualizar("matriculas", m.codigo, { voucherOk: aprobar });
      /* notificación al estudiante (email simulado) */
      Notificaciones.crear(p.estudiante, aprobar ? "Voucher aprobado" : "Voucher rechazado",
        aprobar
          ? "Su voucher de matrícula (" + p.codigo + ") fue aprobado por Tesorería."
          : "Su voucher de matrícula (" + p.codigo + ") fue rechazado. Motivo: " + cambios.motivoRechazo + ". Puede volver a subirlo.");
    }
    return res;
  },

  /* vouchers pendientes de validación (bandeja Tesorería) */
  vouchersPendientes() {
    return Store.buscar("pagos", p => p.voucherEstado === "Pendiente");
  }
};
