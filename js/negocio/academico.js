/* academico.js — intranet académica contra la API.
   Lecturas: caché del Store remoto (síncronas, igual que antes).
   Escrituras y consultas compuestas: endpoints del backend. */

"use strict";

const Academico = {
  /* ---------- semestre activo ---------- */
  semestreActivo() { return Pagos.semestreActivo(); },
  semCod() { const s = this.semestreActivo(); return s ? s.codigo : ""; },

  /* ---------- unidades didácticas ---------- */
  unidades(carrera, ciclo) {
    return Store.leer("unidadesDidacticas").filter(u =>
      u.estado === "Activo" && (!carrera || u.carrera === carrera) && (!ciclo || u.ciclo === ciclo));
  },

  unidad(codigo) { return Store.obtener("unidadesDidacticas", codigo); },

  horariosDeUnidad(codUnidad) {
    return Store.leer("horarios").filter(h => h.unidad === codUnidad);
  },

  /* docente: cursos (horarios) asignados a su perfil docente */
  cursosDelDocente(usuario) {
    const doc = Store.leer("docentes").find(d => d.usuario === (usuario ? usuario.codigo : ""));
    if (!doc) return [];
    return Store.leer("horarios").filter(h => h.docente === doc.codigo);
  },

  /* ---------- notas ---------- */
  notasDe(codEstudiante, semestre) {
    return Store.leer("notas").filter(n => n.estudiante === codEstudiante && (!semestre || n.semestre === semestre));
  },

  async guardarNota(codEstudiante, codUnidad, semestre, nota, veces) {
    const n = Number(nota);
    if (Number.isNaN(n) || n < 0 || n > 20) return { ok: false, errores: ["La nota debe estar entre 0 y 20"] };
    const r = await NegocioRemoto.guardarNota({ estudiante: codEstudiante, unidad: codUnidad, semestre, nota: n, veces: veces || 1 });
    if (r.ok) await Store.recargar(["notas", "bitacora"]);
    return r;
  },

  /* promedio ponderado por créditos (caché) */
  promedioPonderado(codEstudiante, semestre) {
    const notas = this.notasDe(codEstudiante, semestre).filter(n => n.estado !== "Pendiente");
    let sumaPC = 0, sumaC = 0;
    notas.forEach(n => {
      const u = this.unidad(n.unidad);
      const creditos = u ? Number(u.creditos) || 0 : 0;
      sumaPC += n.nota * creditos;
      sumaC += creditos;
    });
    return sumaC ? (sumaPC / sumaC) : 0;
  },

  /* avance curricular: cruce del plan vs notas (agrupado por ciclo) */
  avanceCurricular(codEstudiante) {
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return [];
    const notas = Store.leer("notas").filter(n => n.estudiante === codEstudiante);
    const m = Store.leer("matriculas").filter(x => x.estudiante === codEstudiante)
      .sort((a, b) => (b.semestre || "").localeCompare(a.semestre || ""))[0];
    const plan = this.unidades(m ? m.carrera : null);
    return plan.map(u => {
      const rec = notas.filter(n => n.unidad === u.codigo).sort((a, b) => b.veces - a.veces)[0];
      return {
        unidad: u, ciclo: u.ciclo,
        nota: rec ? rec.nota : null,
        veces: rec ? rec.veces : 0,
        observacion: rec ? rec.estado : "Pendiente"
      };
    });
  },

  esDesaprobado(codEstudiante, codUnidad) {
    const rec = Store.leer("notas").find(n => n.estudiante === codEstudiante && n.unidad === codUnidad && n.estado === "Desaprobado");
    return !!rec;
  },

  preRequisitosOk(codEstudiante, codUnidad) {
    const u = this.unidad(codUnidad);
    if (!u) return false;
    return (u.preRequisitos || []).every(pr => {
      const rec = Store.leer("notas").find(n => n.estudiante === codEstudiante && n.unidad === pr && n.estado === "Aprobado");
      return !!rec;
    });
  },

  /* ---------- asistencias ---------- */
  asistenciasDe(codEstudiante, semestre) {
    return Store.leer("asistencias").filter(a => a.estudiante === codEstudiante && (!semestre || a.semestre === semestre));
  },

  porcentajePorCurso(codEstudiante, semestre) {
    const asis = this.asistenciasDe(codEstudiante, semestre);
    const porUnidad = {};
    asis.forEach(a => {
      if (!porUnidad[a.unidad]) porUnidad[a.unidad] = { total: 0, asistidas: 0 };
      porUnidad[a.unidad].total++;
      if (a.estado === "Presente" || a.estado === "Tardanza") porUnidad[a.unidad].asistidas++;
    });
    return Object.keys(porUnidad).map(cod => {
      const u = this.unidad(cod);
      return {
        unidad: u ? u.nombre : cod,
        codigo: cod,
        total: porUnidad[cod].total,
        asistidas: porUnidad[cod].asistidas,
        porcentaje: porUnidad[cod].total ? Math.round((porUnidad[cod].asistidas / porUnidad[cod].total) * 100) : 0
      };
    });
  },

  /* ---------- ventanas de auto-asistencia ---------- */
  ventanaActiva(codUnidad) {
    const hoy = hoyISO();
    const h = new Date().getHours() + ":" + String(new Date().getMinutes()).padStart(2, "0");
    return Store.leer("autoAsistenciaVentanas").find(v =>
      v.activa && v.fecha === hoy && (!codUnidad || v.unidad === codUnidad) && h >= v.horaInicio && h <= v.horaFin);
  },

  async abrirVentana(codUnidad, turno, horaInicio, horaFin, creadoPor) {
    if (!codUnidad || !horaInicio || !horaFin) return { ok: false, errores: ["Unidad, hora inicio y hora fin son obligatorios"] };
    if (horaInicio >= horaFin) return { ok: false, errores: ["La hora de inicio debe ser menor a la de fin"] };
    const r = await NegocioRemoto.abrirVentana({ unidad: codUnidad, turno, horaInicio, horaFin });
    if (r.ok) await Store.recargar(["autoAsistenciaVentanas", "bitacora"]);
    return r;
  },

  async cerrarVentana(codigo) {
    const r = await NegocioRemoto.cerrarVentana(codigo);
    if (r.ok) await Store.recargar(["autoAsistenciaVentanas", "bitacora"]);
    return r;
  },

  async confirmarAsistencia(codEstudiante, codUnidad) {
    const r = await NegocioRemoto.confirmarAutoAsistencia(codUnidad);
    if (r.ok) await Store.recargar(["asistencias", "notificaciones"]);
    return r;
  },

  async registrarAsistenciaManual(codEstudiante, codUnidad, fecha, estado) {
    const r = await NegocioRemoto.marcarAsistencia({ estudiante: codEstudiante, unidad: codUnidad, fecha, estado });
    if (r.ok) await Store.recargar(["asistencias"]);
    return r;
  },

  /* ---------- encuestas ---------- */
  encuestasActivas(semestre) {
    return Store.leer("encuestas").filter(e => e.activa && (!semestre || e.semestre === semestre));
  },

  pendientesDe(codEstudiante) {
    const respondidas = Store.leer("encuestasRespuestas").filter(r => r.estudiante === codEstudiante).map(r => r.encuesta);
    return this.encuestasActivas(this.semCod()).filter(e => !respondidas.includes(e.codigo));
  },

  respondioTodas(codEstudiante) { return this.pendientesDe(codEstudiante).length === 0; },

  notasBloqueadas(codEstudiante) {
    return !this.respondioTodas(codEstudiante);
  },

  async responderEncuesta(codEstudiante, codEncuesta, respuestas) {
    const enc = Store.obtener("encuestas", codEncuesta);
    if (!enc || !enc.activa) return { ok: false, errores: ["Encuesta no encontrada o inactiva"] };
    if (!Array.isArray(respuestas) || respuestas.length !== (enc.preguntas || []).length) {
      return { ok: false, errores: ["Debes responder todas las preguntas"] };
    }
    const r = await NegocioRemoto.responderEncuesta(codEncuesta, respuestas);
    if (r.ok) await Store.recargar(["encuestasRespuestas", "bitacora"]);
    return r;
  },

  reporteDeEncuesta(codEncuesta) {
    const enc = Store.obtener("encuestas", codEncuesta);
    if (!enc) return null;
    const respuestas = Store.leer("encuestasRespuestas").filter(r => r.encuesta === codEncuesta);
    const resumen = (enc.preguntas || []).map((p, i) => {
      const valores = respuestas.map(r => Number(r.respuestas[i])).filter(v => !Number.isNaN(v));
      const prom = valores.length ? valores.reduce((a, b) => a + b, 0) / valores.length : 0;
      return { pregunta: p, promedio: Math.round(prom * 10) / 10, respuestas: valores.length };
    });
    const matriculados = Store.leer("matriculas").filter(m => m.semestre === enc.semestre && m.estado !== "Anulada" && (m.cursos || []).some(c => c.unidad === enc.curso)).length
      || Store.leer("notas").filter(n => n.unidad === enc.curso && n.semestre === enc.semestre).length;
    return {
      encuesta: enc,
      resumen,
      totalRespuestas: respuestas.length,
      participacion: matriculados ? Math.round((respuestas.length / matriculados) * 100) : 0
    };
  },

  encuestasDelDocente(usuario) {
    const cursos = this.cursosDelDocente(usuario).map(h => h.unidad);
    return Store.leer("encuestas").filter(e => cursos.includes(e.curso));
  },

  /* ---------- módulo Académica del estudiante (endpoint compuesto) ---------- */

  async horarioDeEstudiante(codEstudiante, semestre) {
    const r = await NegocioRemoto.horarioEstudiante();
    return r.ok ? (r.registros || []) : [];
  },

  async notasDelPeriodo(codEstudiante, semestre) {
    const r = await NegocioRemoto.notasEstudiante(semestre);
    if (!r.ok) return { bloqueado: true, filas: [] };
    return r.registro || { bloqueado: true, filas: [] };
  },

  async recordAcademico(codEstudiante) {
    const r = await NegocioRemoto.notasEstudiante();
    if (!r.ok) return [];
    return (r.registro && r.registro.record) || [];
  },

  resumenAvance(codEstudiante) {
    const avance = this.avanceCurricular(codEstudiante);
    const aprobados = avance.filter(a => a.observacion === "Aprobado").length;
    return { total: avance.length, aprobados, pendientes: avance.length - aprobados,
             porcentaje: avance.length ? Math.round((aprobados / avance.length) * 100) : 0 };
  },

  /* ========== evaluaciones ========== */

  evaluacionesDe(codUnidad, semestre) {
    return Store.leer("evaluaciones").filter(e =>
      e.unidad === codUnidad && (!semestre || e.semestre === semestre));
  },

  async evaluacionesDelEstudiante(codEstudiante, semestre) {
    const r = await NegocioRemoto.evaluacionesEstudiante();
    return r.ok ? (r.registros || []) : [];
  },

  async guardarEvaluacion(datos) {
    if (!datos.unidad || !datos.semestre || !datos.tipo || !datos.fecha) {
      return { ok: false, errores: ["Unidad, semestre, tipo y fecha son obligatorios"] };
    }
    const r = await NegocioRemoto.guardarEvaluacion(datos);
    if (r.ok) await Store.recargar(["evaluaciones", "bitacora"]);
    return r;
  },

  async eliminarEvaluacion(codigo) {
    const r = await NegocioRemoto.eliminarEvaluacion(codigo);
    if (r.ok) await Store.recargar(["evaluaciones", "bitacora"]);
    return r;
  }
};
