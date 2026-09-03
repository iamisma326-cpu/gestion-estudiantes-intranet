/* estudiantes.js — lógica de fotografía del estudiante (Portal Matrícula 2.0)
   Sprint 2: subir foto (carga documentaria del estudiante).
   Sprint 3: aprobar/rechazar foto (bandeja de Secretaría). */
"use strict";

const EstudiantesNegocio = {
  /* Paso 2: el estudiante sube su fotografía digital (recortada, fondo blanco).
     Se guarda como dataURL con compresión (resize a 400px por canvas en la vista). */
  subirFoto(codEstudiante, dataURL) {
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["Estudiante no existe"] };
    if (!dataURL || !/^data:image\/(png|jpe?g)/.test(dataURL))
      return { ok: false, errores: ["La foto debe ser imagen PNG o JPG"] };
    if (dataURL.length > 1.2 * 1024 * 1024)
      return { ok: false, errores: ["La foto excede 1 MB. Tómela con menor resolución."] };
    if ((est.reintentosFoto || 0) >= 3 && est.fotoEstado === "Rechazada")
      return { ok: false, errores: ["Ha agotado los 3 intentos para la foto. Contacte a Secretaría."] };

    const res = Store.actualizar("estudiantes", codEstudiante, {
      foto: dataURL,
      fotoEstado: "Pendiente",
      motivoRechazoFoto: "",
      reintentosFoto: (est.reintentosFoto || 0) + 1,
      fechaAprobacionFoto: ""
    });
    if (res.ok) Sesion.registrarAccion("Subir foto", codEstudiante);
    return res;
  },

  /* Paso 3: Secretaría aprueba o rechaza la foto */
  aprobarFoto(codEstudiante) {
    if (Sesion.usuario && !Sesion.esRol("Administrador", "Secretaría"))
      return { ok: false, errores: ["Su rol no permite aprobar fotos (solo Secretaría)"] };
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["Estudiante no existe"] };
    if (est.fotoEstado !== "Pendiente")
      return { ok: false, errores: ["La foto no está pendiente de revisión"] };
    const res = Store.actualizar("estudiantes", codEstudiante, {
      fotoEstado: "Aprobada", motivoRechazoFoto: "", fechaAprobacionFoto: hoyISO()
    });
    if (res.ok) {
      Sesion.registrarAccion("Aprobar foto", codEstudiante);
      /* sincroniza matrícula en trámite (acceso directo: la validación ya está protegida por rol) */
      const sem = Pagos.semestreActivo();
      if (sem) {
        const m = Matriculas.enTramite(codEstudiante, sem.codigo);
        if (m) Store.actualizar("matriculas", m.codigo, { fotoOk: true });
      }
      Notificaciones.crear(codEstudiante, "Foto aprobada",
        "Su fotografía fue aprobada por Secretaría Académica.");
    }
    return res;
  },

  rechazarFoto(codEstudiante, motivo) {
    if (Sesion.usuario && !Sesion.esRol("Administrador", "Secretaría"))
      return { ok: false, errores: ["Su rol no permite rechazar fotos (solo Secretaría)"] };
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["Estudiante no existe"] };
    if (est.fotoEstado !== "Pendiente")
      return { ok: false, errores: ["La foto no está pendiente de revisión"] };
    if (!(motivo || "").trim())
      return { ok: false, errores: ["Indique el motivo del rechazo"] };
    const res = Store.actualizar("estudiantes", codEstudiante, {
      fotoEstado: "Rechazada", motivoRechazoFoto: motivo.trim()
    });
    if (res.ok) {
      Sesion.registrarAccion("Rechazar foto", codEstudiante + " (" + motivo + ")");
      const sem = Pagos.semestreActivo();
      if (sem) {
        const m = Matriculas.enTramite(codEstudiante, sem.codigo);
        if (m) Store.actualizar("matriculas", m.codigo, { fotoOk: false });
      }
      Notificaciones.crear(codEstudiante, "Foto rechazada",
        "Su fotografía fue rechazada. Motivo: " + motivo.trim() + ". Puede volver a subirla (intento " + (est.reintentosFoto || 0) + " de 3).");
    }
    return res;
  },

  /* estudiantes con foto pendiente de revisión (bandeja Secretaría) */
  fotosPendientes() {
    return Store.buscar("estudiantes", e => e.fotoEstado === "Pendiente");
  }
};