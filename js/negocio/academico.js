/* academico.js — capa de negocio de la intranet académica (alumno-intranet.pdf):
   - Unidades didácticas y horarios (plan de estudios).
   - Notas: carga por docente (solo sus cursos), récord, promedio ponderado.
   - Asistencias: % por curso; ventanas de auto-asistencia (self-service del estudiante).
   - Encuestas docente/curso: responder bloquea/desbloquea notas del estudiante. */
"use strict";

const Academico = {
  /* ---------- semestre activo ---------- */
  semestreActivo() { return Pagos.semestreActivo(); },
  /* código del semestre activo (string) — usar para comparaciones */
  semCod() { const s = this.semestreActivo(); return s ? s.codigo : ""; },

  /* ---------- unidades didácticas ---------- */
  unidades(carrera, ciclo) {
    return Store.leer("unidadesDidacticas").filter(u =>
      u.estado === "Activo" && (!carrera || u.carrera === carrera) && (!ciclo || u.ciclo === ciclo));
  },

  unidad(codigo) { return Store.obtener("unidadesDidacticas", codigo); },

  /* ---------- horarios ---------- */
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

  /* valida que la nota final sea coherente con el estado */
  guardarNota(codEstudiante, codUnidad, semestre, nota, veces) {
    const n = Number(nota);
    if (Number.isNaN(n) || n < 0 || n > 20) return { ok: false, errores: ["La nota debe estar entre 0 y 20"] };
    if (n >= 10.5) {
      return this._upsertNota({ estudiante: codEstudiante, unidad: codUnidad, semestre, nota: n, estado: "Aprobado", veces: veces || 1 });
    }
    return this._upsertNota({ estudiante: codEstudiante, unidad: codUnidad, semestre, nota: n, estado: "Desaprobado", veces: veces || 1 });
  },

  _upsertNota(datos) {
    const lista = Store.leer("notas");
    const previa = lista.find(x => x.estudiante === datos.estudiante && x.unidad === datos.unidad && x.semestre === datos.semestre);
    if (previa) {
      previa.nota = datos.nota;
      previa.estado = datos.estado;
      previa.veces = datos.veces;
      previa.actualizado = ahoraISO();
      Store.escribir("notas", lista);
      return { ok: true, registro: previa };
    }
    const res = Store.insertar("notas", Object.assign({
      codigo: "N" + String(lista.length + 1).padStart(4, "0")
    }, datos, { creado: ahoraISO(), actualizado: ahoraISO() }));
    return res;
  },

  /* promedio ponderado por créditos */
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
    const plan = this.unidades(est.carrera);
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

  /* el curso tiene "código rojo" (desaprobado → matrícula obligatoria) */
  esDesaprobado(codEstudiante, codUnidad) {
    const rec = Store.leer("notas").find(n => n.estudiante === codEstudiante && n.unidad === codUnidad && n.estado === "Desaprobado");
    return !!rec;
  },

  /* pre-requisitos cumplidos */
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

  /* % de asistencia por curso (Presente + Tardanza cuentan como asistido) */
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

  abrirVentana(codUnidad, turno, horaInicio, horaFin, creadoPor) {
    if (!codUnidad || !horaInicio || !horaFin) return { ok: false, errores: ["Unidad, hora inicio y hora fin son obligatorios"] };
    if (horaInicio >= horaFin) return { ok: false, errores: ["La hora de inicio debe ser menor a la de fin"] };
    const res = Store.insertar("autoAsistenciaVentanas", {
      codigo: "V" + String(Store.leer("autoAsistenciaVentanas").length + 1).padStart(4, "0"),
      unidad: codUnidad, turno, fecha: hoyISO(), horaInicio, horaFin, activa: true, creadoPor,
      creado: ahoraISO(), actualizado: ahoraISO()
    });
    if (res.ok) Sesion.registrarAccion("Abrir ventana auto-asistencia", codUnidad + " " + horaInicio + "-" + horaFin);
    return res;
  },

  cerrarVentana(codigo) {
    const v = Store.obtener("autoAsistenciaVentanas", codigo);
    if (!v) return { ok: false, errores: ["Ventana no encontrada"] };
    v.activa = false; v.actualizado = ahoraISO();
    Store.actualizar("autoAsistenciaVentanas", codigo, v);
    Sesion.registrarAccion("Cerrar ventana auto-asistencia", codigo);
    return { ok: true };
  },

  /* el estudiante confirma su asistencia (solo dentro de la ventana) */
  confirmarAsistencia(codEstudiante, codUnidad) {
    const v = this.ventanaActiva(codUnidad);
    if (!v) return { ok: false, errores: ["No hay ventana de auto-asistencia activa para este curso"] };
    const ya = Store.leer("asistencias").find(a =>
      a.estudiante === codEstudiante && a.unidad === codUnidad && a.fecha === hoyISO());
    if (ya) return { ok: false, errores: ["Ya registraste tu asistencia hoy para este curso"] };
    const res = Store.insertar("asistencias", {
      codigo: "A" + String(Store.leer("asistencias").length + 1).padStart(4, "0"),
      estudiante: codEstudiante, unidad: codUnidad, semestre: this.semCod(),
      fecha: hoyISO(), estado: "Presente",
      creado: ahoraISO(), actualizado: ahoraISO()
    });
    if (res.ok) Notificaciones.crear(codEstudiante, "Asistencia registrada", "Tu asistencia a " + (this.unidad(codUnidad) || {}).nombre + " fue registrada (auto-asistencia).");
    return res;
  },

  registrarAsistenciaManual(codEstudiante, codUnidad, fecha, estado) {
    return Store.insertar("asistencias", {
      codigo: "A" + String(Store.leer("asistencias").length + 1).padStart(4, "0"),
      estudiante: codEstudiante, unidad: codUnidad, semestre: this.semCod(),
      fecha, estado, creado: ahoraISO(), actualizado: ahoraISO()
    });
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

  /* bloqueo de notas: el estudiante debe resolver las encuestas activas primero */
  notasBloqueadas(codEstudiante) {
    return !this.respondioTodas(codEstudiante);
  },

  responderEncuesta(codEstudiante, codEncuesta, respuestas) {
    const enc = Store.obtener("encuestas", codEncuesta);
    if (!enc || !enc.activa) return { ok: false, errores: ["Encuesta no encontrada o inactiva"] };
    if (Store.leer("encuestasRespuestas").some(r => r.estudiante === codEstudiante && r.encuesta === codEncuesta)) {
      return { ok: false, errores: ["Ya respondiste esta encuesta"] };
    }
    if (!Array.isArray(respuestas) || respuestas.length !== (enc.preguntas || []).length) {
      return { ok: false, errores: ["Debes responder todas las preguntas"] };
    }
    const res = Store.insertar("encuestasRespuestas", {
      codigo: "ER" + String(Store.leer("encuestasRespuestas").length + 1).padStart(3, "0"),
      encuesta: codEncuesta, estudiante: codEstudiante, respuestas, fecha: hoyISO(),
      creado: ahoraISO(), actualizado: ahoraISO()
    });
    if (res.ok) Sesion.registrarAccion("Responder encuesta", codEncuesta);
    return res;
  },

  /* reporte para el docente: promedio por pregunta + participación */
  reporteDeEncuesta(codEncuesta) {
    const enc = Store.obtener("encuestas", codEncuesta);
    if (!enc) return null;
    const respuestas = Store.leer("encuestasRespuestas").filter(r => r.encuesta === codEncuesta);
    const resumen = (enc.preguntas || []).map((p, i) => {
      const valores = respuestas.map(r => Number(r.respuestas[i])).filter(v => !Number.isNaN(v));
      const prom = valores.length ? valores.reduce((a, b) => a + b, 0) / valores.length : 0;
      return { pregunta: p, promedio: Math.round(prom * 10) / 10, respuestas: valores.length };
    });
    /* participación: alumnos matriculados en el curso (aprox. por notas del semestre o matrícula con cursos) */
    const matriculados = Store.leer("matriculas").filter(m => m.semestre === enc.semestre && m.estado !== "Anulada" && (m.cursos || []).some(c => c.unidad === enc.curso)).length
      || Store.leer("notas").filter(n => n.unidad === enc.curso && n.semestre === enc.semestre).length;
    return {
      encuesta: enc,
      resumen,
      totalRespuestas: respuestas.length,
      participacion: matriculados ? Math.round((respuestas.length / matriculados) * 100) : 0
    };
  },

  /* encuestas de los cursos del docente */
  encuestasDelDocente(usuario) {
    const cursos = this.cursosDelDocente(usuario).map(h => h.unidad);
    return Store.leer("encuestas").filter(e => cursos.includes(e.curso));
  },

  /* ---------- módulo Académica del estudiante ---------- */

  /* horario de clases del estudiante: cruce de su matrícula vigente con horarios */
  horarioDeEstudiante(codEstudiante, semestre) {
    const m = Store.leer("matriculas").find(x =>
      x.estudiante === codEstudiante && x.semestre === semestre && x.estado !== "Anulada");
    if (!m) return [];
    const cursos = m.cursos || [];
    /* si la matrícula tiene cursos seleccionados, usa esos; si no, los de su carrera/ciclo/turno */
    const codigos = cursos.length ? cursos.map(c => c.unidad) : null;
    return Store.leer("horarios").filter(h => {
      if (h.carrera !== m.carrera || h.turno !== m.turno) return false;
      if (h.ciclo !== m.ciclo) return false;
      return codigos ? codigos.includes(h.unidad) : true;
    }).map(h => {
      const u = this.unidad(h.unidad) || {};
      return { unidad: h.unidad, nombre: u.nombre || h.unidad, creditos: u.creditos || 0,
               seccion: h.seccion, dia: h.dia, horaInicio: h.horaInicio, horaFin: h.horaFin,
               aula: h.aula, docente: h.docente };
    });
  },

  /* notas del periodo para el estudiante — bloqueadas si tiene encuestas sin responder */
  notasDelPeriodo(codEstudiante, semestre) {
    if (this.notasBloqueadas(codEstudiante)) return { bloqueado: true, filas: [] };
    const filas = this.notasDe(codEstudiante, semestre).map(n => {
      const u = this.unidad(n.unidad) || {};
      return { unidad: n.unidad, nombre: u.nombre || n.unidad, creditos: u.creditos || 0,
               nota: n.nota, estado: n.estado, veces: n.veces };
    });
    return { bloqueado: false, filas, promedio: this.promedioPonderado(codEstudiante, semestre) };
  },

  /* récord académico: TODAS las notas históricas del estudiante (cualquier semestre) */
  recordAcademico(codEstudiante) {
    return Store.leer("notas").filter(n => n.estudiante === codEstudiante).map(n => {
      const u = this.unidad(n.unidad) || {};
      return { semestre: n.semestre, unidad: n.unidad, nombre: u.nombre || n.unidad,
               creditos: u.creditos || 0, nota: n.nota, estado: n.estado, veces: n.veces };
    }).sort((a, b) => a.semestre.localeCompare(b.semestre));
  },

  /* resumen del avance curricular: % de cursos aprobados del plan */
  resumenAvance(codEstudiante) {
    const avance = this.avanceCurricular(codEstudiante);
    const aprobados = avance.filter(a => a.observacion === "Aprobado").length;
    return { total: avance.length, aprobados, pendientes: avance.length - aprobados,
             porcentaje: avance.length ? Math.round((aprobados / avance.length) * 100) : 0 };
  },

  /* ========== evaluaciones ========== */

  /* evaluaciones de un curso en un semestre */
  evaluacionesDe(codUnidad, semestre) {
    return Store.leer("evaluaciones").filter(e =>
      e.unidad === codUnidad && (!semestre || e.semestre === semestre));
  },

  /* evaluaciones de TODOS los cursos donde está matriculado el estudiante */
  evaluacionesDelEstudiante(codEstudiante, semestre) {
    const sem = semestre || this.semCod();
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return [];
    /* cursos del estudiante: de sus matrículas del semestre activo */
    const mats = Store.leer("matriculas").filter(m => m.estudiante === codEstudiante && m.semestre === sem && (m.estado === "Matriculado" || m.estado === "Reservada"));
    const cursosSet = new Set();
    mats.forEach(m => (m.cursos || []).forEach(c => cursosSet.add(c.unidad)));
    /* buscar evaluaciones de esos cursos */
    const evals = Store.leer("evaluaciones").filter(e => e.semestre === sem && cursosSet.has(e.unidad));
    return evals.sort((a, b) => (a.fecha || "").localeCompare(b.fecha || ""));
  },

  /* crear o actualizar evaluación (upsert por unidad+semestre+tipo) */
  guardarEvaluacion(datos) {
    if (!datos.unidad || !datos.semestre || !datos.tipo || !datos.fecha) {
      return { ok: false, errores: ["Unidad, semestre, tipo y fecha son obligatorios"] };
    }
    const lista = Store.leer("evaluaciones");
    const existente = lista.find(e =>
      e.unidad === datos.unidad && e.semestre === datos.semestre && e.tipo === datos.tipo);
    if (existente) {
      existente.fecha = datos.fecha;
      existente.horaInicio = datos.horaInicio || "";
      existente.horaFin = datos.horaFin || "";
      existente.peso = datos.peso != null ? Number(datos.peso) : existente.peso;
      existente.observaciones = datos.observaciones || "";
      existente.actualizado = ahoraISO();
      Store.escribir("evaluaciones", lista);
      Sesion.registrarAccion("Actualizar evaluación", existente.codigo + " " + datos.tipo + " " + datos.fecha);
      return { ok: true, registro: existente };
    }
    const nuevo = Store.insertar("evaluaciones", Object.assign({
      codigo: "EV" + String(lista.length + 1).padStart(4, "0"),
      creado: ahoraISO(), actualizado: ahoraISO()
    }, datos));
    if (nuevo.ok) Sesion.registrarAccion("Crear evaluación", nuevo.registro.codigo + " " + datos.tipo + " " + datos.fecha);
    return nuevo;
  },

  /* eliminar evaluación por código */
  eliminarEvaluacion(codigo) {
    const ev = Store.obtener("evaluaciones", codigo);
    if (!ev) return { ok: false, errores: ["Evaluación no encontrada"] };
    const lista = Store.leer("evaluaciones").filter(e => e.codigo !== codigo);
    Store.escribir("evaluaciones", lista);
    Sesion.registrarAccion("Eliminar evaluación", codigo + " " + ev.tipo);
    return { ok: true };
  }
};
