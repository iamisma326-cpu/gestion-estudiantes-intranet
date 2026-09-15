/* api.js — capa de datos contra el backend PHP + MySQL.
   Store = caché en memoria hidratada desde la API (App.iniciar → Store.hidratar).
   insertar/actualizar/eliminar son remotas y mantienen la caché sincronizada.
   Los workflows (foto, voucher, conformidad...) van por NegocioRemoto → {ok, errores[]}. */

"use strict";

/* ===== utilidades de fecha (zona America/Lima, igual que el backend) ===== */
function hoyISO() {
  return new Date().toLocaleDateString("sv-SE", { timeZone: "America/Lima" });
}
function ahoraISO() {
  return new Date().toLocaleString("sv-SE", { timeZone: "America/Lima" }).replace(" ", "T");
}

const Api = {
  base: "api/",
  token: null,

  _headers() {
    const h = { "Content-Type": "application/json" };
    if (this.token) h["Authorization"] = "Bearer " + this.token;
    return h;
  },

  async _fetch(metodo, ruta, cuerpo) {
    try {
      const resp = await fetch(this.base + ruta, {
        method: metodo,
        headers: this._headers(),
        body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo)
      });
      const texto = await resp.text();
      let datos;
      try { datos = JSON.parse(texto); } catch (e) { datos = { ok: false, errores: ["Respuesta inválida del servidor"] }; }
      if (resp.status === 401) {
        /* sesión expirada → volver al login */
        this.token = null;
        localStorage.removeItem("ia_token");
        if (typeof App !== "undefined" && App.entrarApp) {
          Sesion.usuario = null;
          document.getElementById("app")?.classList.add("oculto");
          VistaLogin.mostrar();
        }
      }
      return datos;
    } catch (e) {
      return { ok: false, errores: ["No hay conexión con el servidor (¿está corriendo api?)"] };
    }
  },

  get(ruta)    { return this._fetch("GET", ruta); },
  post(ruta, cuerpo) { return this._fetch("POST", ruta, cuerpo); },
  put(ruta, cuerpo)  { return this._fetch("PUT", ruta, cuerpo); },
  del(ruta)    { return this._fetch("DELETE", ruta); },

  /* ---------- login / sesión ---------- */
  async login(usuario, clave) {
    const r = await this.post("login", { usuario, clave });
    if (r.ok) {
      this.token = r.token;
      localStorage.setItem("ia_token", r.token);
    }
    return r;
  },

  async verificarSesion() {
    if (!this.token) return { ok: false };
    const r = await this.get("me");
    if (r.ok) return { ok: true, usuario: r.usuario };
    return r;
  },

  logout() {
    if (this.token) this.post("logout", {});
    this.token = null;
    localStorage.removeItem("ia_token");
  }
};

/* ============ Store remoto: MISMA interfaz que datos/store.js ============ */
/* Estrategia: caché en memoria por entidad, hidratada bajo demanda con
   carga masiva al entrar a la app. insertar/actualizar/eliminar son remotas
   y actualizan la caché local para que la UI re-renderice al instante. */

const Store = {
  _cache: {},
  _cargadas: {},
  prefijo: "ia_",

  /* entidades que se cargan completas al hidratar (todas: el sistema es pequeño) */
  _entidades: ["usuarios","carreras","turnos","ciclos","semestres","conceptosPago","tiposMatricula",
               "docentes","unidadesDidacticas","estudiantes","vacantes","matriculas","pagos",
               "laboratorios","tiposEquipo","equipos","practicantes","mantenimientos",
               "reservasEquipos","incidencias","proyectos","requisitosCatalogo","tiposTramite",
               "tramites","carnes","horarios","notas","asistencias","autoAsistenciaVentanas",
               "encuestas","encuestasRespuestas","evaluaciones","silabos","cursosExternos",
               "certificadosExternos","notificaciones","bitacora"],

  async hidratar() {
    /* silabos y trámites usan endpoints propios (traen archivos/requisitos embebidos) */
    const especiales = {
      silabos: () => Api.get("recursos/silabos"),
      tramites: () => Api.get("tramites"),
    };
    const resultados = await Promise.all(this._entidades.map(e => (especiales[e] || (() => Api.get(e)))()));
    this._entidades.forEach((e, i) => {
      if (resultados[i] && resultados[i].ok) {
        this._cache[e] = resultados[i].registros || [];
        this._cargadas[e] = true;
      }
    });
    return { ok: true };
  },

  /* recarga una o varias entidades tras una escritura */
  async recargar(entidades) {
    const lista = Array.isArray(entidades) ? entidades : [entidades];
    const especiales = {
      silabos: () => Api.get("recursos/silabos"),
    };
    await Promise.all(lista.map(async e => {
      const r = await (especiales[e] ? especiales[e]() : Api.get(e));
      if (r.ok) { this._cache[e] = r.registros || []; this._cargadas[e] = true; }
    }));
  },

  leer(entidad) {
    if (!this._cargadas[entidad]) return [];
    return this._cache[entidad] || [];
  },

  async insertar(entidad, datos) {
    const r = await Api.post(entidad, datos);
    if (r.ok && r.registro) {
      this._cache[entidad] = this._cache[entidad] || [];
      this._cache[entidad].push(r.registro);
    }
    return r;
  },

  async actualizar(entidad, id, cambios) {
    const r = await Api.put(entidad + "/" + encodeURIComponent(id), cambios);
    if (r.ok && r.registro) {
      const lista = this._cache[entidad] || [];
      const i = lista.findIndex(x => String(x[ESQUEMA[entidad].id]) === String(id));
      if (i >= 0) lista[i] = Object.assign({}, lista[i], r.registro);
    }
    return r;
  },

  async eliminar(entidad, id) {
    const r = await Api.del(entidad + "/" + encodeURIComponent(id));
    if (r.ok) {
      const lista = this._cache[entidad] || [];
      const i = lista.findIndex(x => String(x[ESQUEMA[entidad].id]) === String(id));
      if (i >= 0) lista.splice(i, 1);
    }
    return r;
  },

  obtener(entidad, id) {
    const def = ESQUEMA[entidad];
    return this.leer(entidad).find(x => String(x[def.id]) === String(id)) || null;
  },

  buscar(entidad, filtroFn) { return this.leer(entidad).filter(filtroFn); },

  /* limpia la caché en memoria (al cerrar sesión) */
  vaciarTodo() {
    this._cache = {};
    this._cargadas = {};
  }
};

/* ============ NegocioRemoto: workflows contra la API ============ */
const NegocioRemoto = {
  /* foto (estudiantes.js) */
  subirFoto: (cod, dataURL) => Api.post("estudiantes/" + cod + "/subir-foto", { dataURL }),
  aprobarFoto: cod => Api.post("estudiantes/" + cod + "/aprobar-foto", {}),
  rechazarFoto: (cod, motivo) => Api.post("estudiantes/" + cod + "/rechazar-foto", { motivo }),
  fotosPendientes: () => Api.get("estudiantes/fotos-pendientes"),

  /* voucher (pagos.js) */
  subirVoucherEstudiante: (codEst, dataURL) => Api.post("pagos/subir-voucher", { estudiante: codEst, dataURL }),
  validarVoucher: (codPago, aprobar, motivo) => Api.post("pagos/" + codPago + "/validar-voucher", { aprobar, motivo }),
  vouchersPendientes: () => Api.get("pagos/vouchers-pendientes"),

  /* matrícula flujo Cero Filas */
  iniciarTramiteMatricula: datos => Api.post("matriculas/iniciar-tramite", datos),
  darConformidad: cod => Api.post("matriculas/" + cod + "/conformidad", {}),
  reservarMatricula: cod => Api.post("matriculas/" + cod + "/reservar", {}),
  liberarMatricula: cod => Api.post("matriculas/" + cod + "/liberar", {}),
  matriculasPorLiberar: () => Api.get("matriculas/por-liberar"),
  anularMatricula: cod => Api.post("matriculas/" + cod + "/anular", {}),
  proponerMatricula: codEst => Api.get("matriculas/proponer?estudiante=" + encodeURIComponent(codEst)),
  restantes: (sem, carrera, turno) => Api.get("matriculas/restantes?semestre=" + encodeURIComponent(sem) + "&carrera=" + encodeURIComponent(carrera) + "&turno=" + encodeURIComponent(turno)),
  matriculaEnTramite: (codEst, sem) => Api.get("matriculas/en-tramite/" + encodeURIComponent(codEst) + "/" + encodeURIComponent(sem)),

  /* trámites */
  actualizarEstadoTramite: (cod, estado, resolucion) => Api.post("tramites/" + cod + "/estado", { estado, resolucion }),
  subirRequisito: (cod, i, dataURL, tipoArchivo, nombreArchivo) => Api.post("tramites/" + cod + "/requisitos/" + i + "/subir", { dataURL, tipoArchivo, nombreArchivo }),
  validarRequisito: (cod, i, ok, observacion) => Api.post("tramites/" + cod + "/requisitos/" + i + "/validar", { ok, observacion }),

  /* académico */
  guardarNota: n => Api.post("academico/notas", n),
  guardarNotasLote: cuerpo => Api.post("academico/notas-lote", cuerpo),
  notasEstudiante: sem => Api.get("academico/notas-estudiante" + (sem ? "?semestre=" + encodeURIComponent(sem) : "")),
  horarioEstudiante: () => Api.get("academico/horario"),
  asistenciasEstudiante: () => Api.get("academico/asistencias"),
  confirmarAutoAsistencia: unidad => Api.post("academico/asistencias-confirmar", { unidad }),
  marcarAsistencia: a => Api.post("academico/asistencias", a),
  abrirVentana: v => Api.post("academico/ventana-abrir", v),
  cerrarVentana: cod => Api.post("academico/ventana-cerrar", { codigo: cod }),
  encuestasPendientes: () => Api.get("academico/encuestas-pendientes"),
  responderEncuesta: (cod, respuestas) => Api.post("academico/encuestas/" + cod + "/responder", { respuestas }),
  cursosDocente: () => Api.get("academico/cursos-docente"),
  encuestasDocente: () => Api.get("academico/encuestas-docente"),
  guardarEvaluacion: ev => Api.post("academico/evaluaciones", ev),
  eliminarEvaluacion: cod => Api.del("academico/evaluaciones/" + cod),
  evaluacionesDe: unidad => Api.get("academico/evaluaciones?unidad=" + encodeURIComponent(unidad)),
  evaluacionesEstudiante: () => Api.get("academico/evaluaciones-estudiante"),

  /* recursos */
  silabos: sem => Api.get("recursos/silabos" + (sem ? "?semestre=" + encodeURIComponent(sem) : "")),
  subirSilabo: cuerpo => Api.post("recursos/silabos", cuerpo),
  eliminarSilabo: cod => Api.del("recursos/silabos/" + cod),
  guardarCursoExterno: datos => Api.post("recursos/cursos-externos", datos),
  actualizarCursoExterno: (cod, datos) => Api.put("recursos/cursos-externos/" + cod, datos),
  eliminarCursoExterno: cod => Api.del("recursos/cursos-externos/" + cod),
  certificadosDe: () => Api.get("recursos/certificados"),
  registrarCertificado: c => Api.post("recursos/certificados", c),
  validarCertificado: (cod, ok) => Api.post("recursos/certificados/" + cod + "/validar", { ok }),

  /* reportes */
  nomina: (sem, carrera, ciclo, turno) => Api.get("reportes/nomina?semestre=" + encodeURIComponent(sem) + "&carrera=" + encodeURIComponent(carrera) + "&ciclo=" + encodeURIComponent(ciclo) + "&turno=" + encodeURIComponent(turno)),
  dashboard: () => Api.get("reportes/dashboard"),

  /* ===== módulo soporte + reservas + incidencias + proyectos (2026-09-10) ===== */
  soportePanel: () => Api.get("soporte/panel"),
  soporteLista: ent => Api.get("soporte/" + ent),
  soporteCrear: (ent, datos) => Api.post("soporte/" + ent, datos),
  soporteActualizar: (ent, cod, datos) => Api.put("soporte/" + ent + "/" + cod, datos),
  soporteEliminar: (ent, cod) => Api.del("soporte/" + ent + "/" + cod),

  equiposDisponibles: (fecha, hi, hf) => Api.get("reservas/equipos-disponibles?fecha=" + encodeURIComponent(fecha) + "&horaInicio=" + encodeURIComponent(hi) + "&horaFin=" + encodeURIComponent(hf)),
  crearReserva: datos => Api.post("reservas", datos),
  cambiarEstadoReserva: (cod, estado, obs) => Api.post("reservas/" + cod + "/estado", { estado, observaciones: obs || "" }),

  reportarIncidencia: datos => Api.post("incidencias", datos),
  asignarIncidencia: cod => Api.post("incidencias/" + cod + "/asignar", {}),
  resolverIncidencia: (cod, solucion) => Api.post("incidencias/" + cod + "/resolver", { solucion }),
  rechazarIncidencia: (cod, motivo) => Api.post("incidencias/" + cod + "/rechazar", { motivo }),

  publicarProyecto: datos => Api.post("proyectos", datos),
  estadoProyecto: (cod, estado, motivo) => Api.post("proyectos/" + cod + "/estado", { estado, motivo }),
  descargarProyecto: cod => Api.get("proyectos/" + cod + "/descargar"),
  eliminarProyecto: cod => Api.del("proyectos/" + cod),

  /* ===== módulo de prácticas (labcontrol-style, 2026-09-11) ===== */
  practicasPanel: () => Api.get("practicas/panel"),
  practicasMiPerfil: () => Api.get("practicas/mi-perfil"),
  practicasMarcar: accion => Api.post("practicas/asistencia/x/marcar", { accion }),
  practicasAsistencias: () => Api.get("practicas/asistencias"),
  practicasJustificaciones: () => Api.get("practicas/justificaciones"),
  practicasEmergencias: () => Api.get("practicas/emergencias"),
  practicasPrestamos: () => Api.get("practicas/prestamos"),
  crearJustificacion: datos => Api.post("practicas/justificaciones", datos),
  revisarJustificacion: (cod, estado) => Api.post("practicas/justificaciones/" + cod + "/revisar", { estado }),
  registrarEmergencia: datos => Api.post("practicas/emergencias", datos),
  validarEmergencia: (cod, estado) => Api.post("practicas/emergencias/" + cod + "/validar", { estado }),
  registrarPrestamo: datos => Api.post("practicas/prestamos", datos),
  devolverPrestamo: cod => Api.post("practicas/prestamos/" + cod + "/devolver", {}),

  /* ===== módulo egresados (seguimiento, 2026-09-11) ===== */
  egresadosCandidatos: () => Api.get("egresados/candidatos"),
  egresadosLista: () => Api.get("egresados"),
  confirmarEgreso: (est, datos) => Api.post("egresados/" + est + "/confirmar", datos),
  egresadoMiSituacion: () => Api.get("egresados/mi-situacion"),
  egresadosSeguimiento: () => Api.get("egresados/seguimiento"),
  reportarSeguimiento: datos => Api.post("egresados/seguimiento", datos),
  egresadosPanel: () => Api.get("egresados/panel"),

  /* ===== módulo expedientes de egresados (2026-09-14) ===== */
  expedientesLista: () => Api.get("expedientes"),
  expedienteDetalle: cod => Api.get("expedientes/" + cod),
  abrirExpediente: datos => Api.post("expedientes", datos),
  eliminarExpediente: cod => Api.del("expedientes/" + cod),
  evaluarRequisito: (cod, rq, datos) => Api.post("expedientes/" + cod + "/requisitos/" + rq + "/evaluar", datos),
  reabrirRequisito: (cod, rq) => Api.post("expedientes/" + cod + "/requisitos/" + rq + "/pendiente", {})
};
