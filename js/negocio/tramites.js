/* tramites.js — lógica de trámites (Módulo M4): carné de medio pasaje, cambio de turno, mesa de partes */
"use strict";

const Tramites = {
  semestreActivo() { return Pagos.semestreActivo(); },

  registrar(datos) {
    const sem = datos.semestre || (this.semestreActivo() || {}).codigo || "";
    const completo = Object.assign({}, datos, { semestre: sem, estado: "Pendiente" });
    if (completo.tipo === "Cambio de Turno") {
      if (!completo.datos || !completo.datos.turnoActual || !completo.datos.turnoDeseado)
        return { ok: false, errores: ["Indique el turno actual y el turno deseado"] };
      if (completo.datos.turnoActual === completo.datos.turnoDeseado)
        return { ok: false, errores: ["El turno deseado debe ser distinto del actual"] };
      /* valida vacantes en el turno destino */
      const m = Matriculas.vigente(completo.estudiante, completo.semestre);
      const carrera = m ? m.carrera : null;
      const restantes = carrera ? Matriculas.restantes(carrera, completo.datos.turnoDeseado, completo.semestre) : 0;
      if (carrera && restantes <= 0)
        return { ok: false, errores: ["No hay vacantes en el turno deseado (" + Matriculas.ocupadas(carrera, completo.datos.turnoDeseado, completo.semestre) + "/" + (Matriculas.vacante(carrera, completo.datos.turnoDeseado, completo.semestre)?.total ?? 0) + ")"] };
      if (m) completo.datos.carrera = m.carrera;
      if (m) completo.datos.ciclo = m.ciclo;
    }
    if (completo.tipo === "Carné de Medio Pasaje") {
      const m = Matriculas.vigente(completo.estudiante, completo.semestre);
      if (!m)
        return { ok: false, errores: ["El estudiante no tiene matrícula vigente en " + completo.semestre + ". Requisito obligatorio para el carné de medio pasaje."] };
      const yaTiene = Store.buscar("carnes", c =>
        c.estudiante === completo.estudiante
      );
      completo.datos = completo.datos || {};
      completo.datos.tipoEmision = yaTiene.length ? "Renovación" : "Nueva";
    }
    const res = Store.insertar("tramites", Object.assign(completo, {
      requisitos: RequisitoDocs.inicializar(completo.tipo)
    }));
    if (res.ok)
      Sesion.registrarAccion("Solicitar trámite", res.registro.codigo + " — " + completo.tipo + " (" + completo.estudiante + ")");
    return res;
  },

  actualizarEstado(codigo, nuevoEstado, resolucion) {
    if (Sesion.usuario && !Sesion.puedeGestionarTramites())
      return { ok: false, errores: ["Su rol no permite gestionar trámites (solo Secretaría)"] };
    const t = Store.obtener("tramites", codigo);
    if (!t) return { ok: false, errores: ["Trámite no encontrado"] };

    const FLUJO = { "Pendiente": ["En proceso", "Aprobado", "Rechazado"], "En proceso": ["Aprobado", "Rechazado"], "Aprobado": ["Listo para recojo"], "Rechazado": [], "Listo para recojo": [] };
    if (!(FLUJO[t.estado] || []).includes(nuevoEstado))
      return { ok: false, errores: ["No se puede pasar de " + t.estado + " a " + nuevoEstado] };

    const cambios = { estado: nuevoEstado };
    if (resolucion != null) cambios.resolucion = resolucion;
    if (["Aprobado", "Rechazado"].includes(nuevoEstado)) cambios.fechaResolucion = hoyISO();

    /* efectos de lado al aprobar */
    if (nuevoEstado === "Aprobado") {
      if (t.tipo === "Cambio de Turno") {
        const m = Matriculas.vigente(t.estudiante, t.semestre);
        if (!m) return { ok: false, errores: ["El estudiante ya no tiene matrícula vigente; no se puede aplicar el cambio de turno"] };
        const r = Matriculas.actualizar(m.codigo, { turno: t.datos.turnoDeseado, turnoOrigen: m.turno });
        if (!r.ok) return r;
        Sesion.registrarAccion("Cambio de turno aplicado", m.codigo + ": " + t.datos.turnoActual + " → " + t.datos.turnoDeseado);
      }
      if (t.tipo === "Carné de Medio Pasaje") {
        const existente = Store.buscar("carnes", c => c.tramite === codigo)[0];
        if (existente) return { ok: true, registro: t }; /* idempotente */
        const sem = Store.obtener("semestres", t.semestre);
        const car = Store.insertar("carnes", {
          tramite: codigo, estudiante: t.estudiante, semestre: t.semestre,
          tipoEmision: (t.datos && t.datos.tipoEmision) || "Nueva",
          fechaEmision: hoyISO(),
          vigenciaHasta: sem ? sem.fechaFin : hoyISO(),
          estado: "Emitido"
        });
        if (!car.ok) return car;
        Sesion.registrarAccion("Emitir carné de medio pasaje", car.registro.codigo + " — " + t.estudiante + " (" + car.registro.tipoEmision + ")");
      }
    }
    const res = Store.actualizar("tramites", codigo, cambios);
    if (res.ok) Sesion.registrarAccion("Actualizar trámite", codigo + " → " + nuevoEstado);
    return res;
  },

  eliminar(codigo) {
    if (Sesion.usuario && !Sesion.puedeGestionarTramites())
      return { ok: false, errores: ["Su rol no permite eliminar trámites (solo Secretaría)"] };
    const t = Store.obtener("tramites", codigo);
    if (!t) return { ok: false, errores: ["Trámite no encontrado"] };
    if (t.estado === "Aprobado" || t.estado === "Listo para recojo")
      return { ok: false, errores: ["No se puede eliminar un trámite aprobado"] };
    if (t.tipo === "Carné de Medio Pasaje") {
      const car = Store.buscar("carnes", c => c.tramite === codigo)[0];
      if (car) Store.eliminar("carnes", car.codigo);
    }
    const res = Store.eliminar("tramites", codigo);
    if (res.ok) Sesion.registrarAccion("Eliminar trámite", codigo + " (" + t.tipo + ")");
    return res;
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
