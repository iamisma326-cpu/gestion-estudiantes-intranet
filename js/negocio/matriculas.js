/* matriculas.js — lógica de matrículas contra la API (Módulo M3 / Portal 2.0) */

"use strict";

const Matriculas = {
  semestreActivo() { return Pagos.semestreActivo(); },

  /* precondiciones de matrícula (la re-valida el backend al registrar) */
  validarPrecondiciones(codEstudiante, semestre) {
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["El estudiante no existe"] };
    const sem = Store.obtener("semestres", semestre);
    if (!sem) return { ok: false, errores: ["El semestre no existe"] };
    if (!Pagos.tienePagoMatricula(codEstudiante, semestre))
      return { ok: false, errores: ["El estudiante no tiene pago de matrícula registrado en " + semestre + ". Regístrelo en Pagos antes de matricular."] };
    return { ok: true, estudiante: est };
  },

  vigente(codEstudiante, semestre) {
    return Store.buscar("matriculas", m =>
      m.estudiante === codEstudiante && m.semestre === semestre &&
      (m.estado === "Matriculado" || m.estado === "Reservada")
    )[0] || null;
  },

  proponer(codEstudiante) {
    const mAnterior = Store.buscar("matriculas", m => m.estudiante === codEstudiante)
      .sort((a, b) => (b.semestre || "").localeCompare(a.semestre || ""))[0] || null;
    return {
      ciclo: mAnterior ? (mAnterior.ciclo !== "C6" ? "C" + (parseInt(mAnterior.ciclo.slice(1), 10) + 1) : "C6") : "C1",
      condicion: mAnterior ? "Promovido" : "Ingresante",
      tipo: "TM1",
      turno: mAnterior ? mAnterior.turno : "M",
      carrera: mAnterior ? mAnterior.carrera : "CEI"
    };
  },

  vacante(carrera, turno, semestre) {
    return Store.buscar("vacantes", v =>
      v.semestre === semestre && v.carrera === carrera && v.turno === turno
    )[0] || null;
  },

  ocupadas(carrera, turno, semestre) {
    return Store.buscar("matriculas", m =>
      m.semestre === semestre && m.carrera === carrera && m.turno === turno &&
      m.estado === "Matriculado"
    ).length;
  },

  restantes(carrera, turno, semestre) {
    const v = this.vacante(carrera, turno, semestre);
    const total = v ? v.total : 0;
    return Math.max(0, total - this.ocupadas(carrera, turno, semestre));
  },

  async registrar(datos) {
    if (Sesion.usuario && !Sesion.puedeEditarMatriculas())
      return { ok: false, errores: ["Su rol no permite registrar matrículas (solo Secretaría)"] };
    const r = await Store.insertar("matriculas", datos);
    if (r.ok) await Store.recargar(["matriculas", "bitacora"]);
    return r;
  },

  /* ===== Portal Matrícula 2.0 (flujo Cero Filas) ===== */

  async iniciarTramite(codEstudiante, datos) {
    const r = await NegocioRemoto.iniciarTramiteMatricula(Object.assign({ estudiante: codEstudiante }, datos));
    if (r.ok) await Store.recargar(["matriculas", "bitacora"]);
    return r;
  },

  enTramite(codEstudiante, semestre) {
    return Store.buscar("matriculas", m =>
      m.estudiante === codEstudiante && m.semestre === semestre && m.estado === "En trámite"
    )[0] || null;
  },

  async darConformidad(codigo) {
    const r = await NegocioRemoto.darConformidad(codigo);
    if (r.ok) await Store.recargar(["matriculas", "notificaciones", "bitacora"]);
    return r;
  },

  deEstudiante(codEstudiante, semestre) {
    const lista = Store.buscar("matriculas", m => m.estudiante === codEstudiante && m.semestre === semestre);
    if (!lista.length) return null;
    const prio = { "En trámite": 0, "Matriculado": 1, "Reservada": 1, "Anulada": 2 };
    lista.sort((a, b) => (prio[a.estado] ?? 3) - (prio[b.estado] ?? 3));
    return lista[0];
  },

  async actualizar(codigo, cambios) {
    if (Sesion.usuario && !Sesion.puedeEditarMatriculas())
      return { ok: false, errores: ["Su rol no permite modificar matrículas (solo Secretaría)"] };
    const r = await Store.actualizar("matriculas", codigo, cambios);
    if (r.ok) await Store.recargar(["matriculas", "bitacora"]);
    return r;
  },

  async reservar(codigo) {
    /* TUPA 4.8 + RI Art. 38: el backend valida máx. 4 ciclos consecutivos,
       fija tipo TM6 y registra la bitácora — el PUT genérico lo saltaría. */
    const r = await NegocioRemoto.reservarMatricula(codigo);
    if (r.ok) await Store.recargar(["matriculas", "bitacora"]);
    return r;
  },
  async liberar(codigo) {
    /* RI Art. 24: anula el trámite vencido (>20 días hábiles) del ingresante. */
    const r = await NegocioRemoto.liberarMatricula(codigo);
    if (r.ok) await Store.recargar(["matriculas", "notificaciones", "bitacora"]);
    return r;
  },
  async anular(codigo)   { return this.actualizar(codigo, { estado: "Anulada" }); },

  porSemestre(semestre) {
    return Store.buscar("matriculas", m => m.semestre === semestre);
  },

  nomina(semestre, carrera, ciclo, turno) {
    return Store.buscar("matriculas", m =>
      m.semestre === semestre && m.carrera === carrera &&
      m.ciclo === ciclo && m.turno === turno && m.estado === "Matriculado"
    ).map(m => {
      const e = Store.obtener("estudiantes", m.estudiante);
      return { matricula: m, estudiante: e };
    })
      .filter(x => x.estudiante)
      .sort((a, b) => (a.estudiante.apellidos + a.estudiante.nombres)
        .localeCompare(b.estudiante.apellidos + b.estudiante.nombres, "es"));
  }
};
