/* matriculas.js — lógica de matrículas (Módulo M3 / Portal 2.0): flujo documental Cero Filas */
"use strict";

const Matriculas = {
  semestreActivo() { return Pagos.semestreActivo(); },

  validarPrecondiciones(codEstudiante, semestre) {
    const est = Store.obtener("estudiantes", codEstudiante);
    if (!est) return { ok: false, errores: ["El estudiante no existe"] };
    const sem = Store.obtener("semestres", semestre);
    if (!sem) return { ok: false, errores: ["El semestre no existe"] };
    if (!Pagos.tienePagoMatricula(codEstudiante, semestre))
      return { ok: false, errores: ["El estudiante no tiene pago de matrícula registrado en " + semestre + ". Regístrelo en Pagos antes de matricular."] };
    return { ok: true, estudiante: est };
  },

  /* matrícula vigente (estado Matriculado o Reservada) del semestre dado */
  vigente(codEstudiante, semestre) {
    return Store.buscar("matriculas", m =>
      m.estudiante === codEstudiante && m.semestre === semestre &&
      (m.estado === "Matriculado" || m.estado === "Reservada")
    )[0] || null;
  },

  /* condición sugerida: primera matrícula = Ingresante; luego Promovido.
     Secretaría la ajusta manualmente según lo informado por el sistema MINEDU. */
  _propCondicion(mAnterior) { return mAnterior ? "Promovido" : "Ingresante"; },

  /* propuesta simple para el formulario: ciclo siguiente al anterior, condición por defecto */
  proponer(codEstudiante) {
    const mAnterior = Store.buscar("matriculas", m => m.estudiante === codEstudiante)
      .sort((a, b) => (b.semestre || "").localeCompare(a.semestre || ""))[0] || null;
    return {
      ciclo: mAnterior ? (mAnterior.ciclo !== "C6" ? "C" + (parseInt(mAnterior.ciclo.slice(1), 10) + 1) : "C6") : "C1",
      condicion: this._propCondicion(mAnterior),
      tipo: "Ordinaria",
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

  registrar(datos) {
    if (Sesion.usuario && !Sesion.puedeEditarMatriculas())
      return { ok: false, errores: ["Su rol no permite registrar matrículas (solo Secretaría)"] };
    const pre = this.validarPrecondiciones(datos.estudiante, datos.semestre);
    if (!pre.ok) return pre;

    const existente = this.vigente(datos.estudiante, datos.semestre);
    if (existente && datos.estado !== "Anulada")
      return { ok: false, errores: ["El estudiante ya tiene una matrícula vigente (" + existente.codigo + ") en " + datos.semestre + ". Anúlela o resérvela antes de crear otra."] };

    if (datos.estado === "Matriculado") {
      const restantes = this.restantes(datos.carrera, datos.turno, datos.semestre);
      if (restantes <= 0)
        return { ok: false, errores: ["No hay vacantes disponibles en " + datos.carrera + " turno " + datos.turno + " (" + this.ocupadas(datos.carrera, datos.turno, datos.semestre) + "/" + (this.vacante(datos.carrera, datos.turno, datos.semestre)?.total ?? 0) + " ocupadas)"] };
    }

    const res = Store.insertar("matriculas", Object.assign({}, datos, {
      codigo: "MAT-" + String(datos.semestre).replace("-", "") + "-" +
              String(Store.siguienteId("matriculas")).padStart(3, "0")
    }));
    if (res.ok) Sesion.registrarAccion("Registrar matrícula", res.registro.codigo + " — " + datos.estudiante + " (" + datos.carrera + ", " + datos.ciclo + ", turno " + datos.turno + ")");
    return res;
  },

  /* ===== Portal Matrícula 2.0 (flujo Cero Filas) ===== */

  /* Paso 2: el estudiante inicia su trámite de matrícula en el semestre activo.
     Crea la matrícula en estado "En trámite" (etapa Documentos pendientes).
     NO consume vacante todavía: solo la consume la conformidad final (Paso 4). */
  iniciarTramite(codEstudiante, datos) {
    const sem = Pagos.semestreActivo();
    if (!sem) return { ok: false, errores: ["No hay semestre activo"] };
    const semCod = sem.codigo;
    const existente = Store.buscar("matriculas", m =>
      m.estudiante === codEstudiante && m.semestre === semCod &&
      m.estado !== "Anulada"
    )[0];
    if (existente)
      return { ok: false, errores: ["Ya tiene un trámite o matrícula en " + semCod + " (" + existente.codigo + ", " + existente.estado + ")."] };

    /* el pago (voucher) aún no existe: en el portal el estudiante sube el voucher
       de su derecho de matrícula y Tesorería lo valida (Paso 3). */
    const res = Store.insertar("matriculas", {
      codigo: "MAT-" + String(semCod).replace("-", "") + "-" +
              String(Store.siguienteId("matriculas")).padStart(3, "0"),
      semestre: semCod,
      estudiante: codEstudiante,
      carrera: datos.carrera, ciclo: datos.ciclo, turno: datos.turno,
      tipo: datos.tipo || "Ordinaria",
      condicion: datos.condicion || "Ingresante",
      estado: "En trámite",
      etapa: "Documentos pendientes",
      voucherOk: false, fotoOk: false,
      fecha: hoyISO(),
      observacionesCursos: datos.observacionesCursos || ""
    });
    if (res.ok) Sesion.registrarAccion("Iniciar trámite de matrícula", res.registro.codigo + " — " + codEstudiante);
    return res;
  },

  /* matrícula "en trámite" del estudiante en el semestre activo */
  enTramite(codEstudiante, semestre) {
    return Store.buscar("matriculas", m =>
      m.estudiante === codEstudiante && m.semestre === semestre && m.estado === "En trámite"
    )[0] || null;
  },

  /* Paso 4: conformidad final — ambos documentos aprobados → "Matriculado".
     Consume la vacante (validación en actualizar) y registra conformidad. */
  darConformidad(codigo) {
    if (Sesion.usuario && !Sesion.puedeGestionarTramites())
      return { ok: false, errores: ["Su rol no permite dar conformidad (solo Secretaría)"] };
    const m = Store.obtener("matriculas", codigo);
    if (!m) return { ok: false, errores: ["Matrícula no encontrada"] };
    if (m.estado !== "En trámite") return { ok: false, errores: ["Solo se da conformidad a matrículas en trámite"] };
    if (!m.voucherOk || !m.fotoOk)
      return { ok: false, errores: ["No se puede dar conformidad: faltan documentos aprobados (voucher/foto)."] };
    const res = this.actualizar(codigo, {
      estado: "Matriculado", etapa: "Matriculado",
      fechaConformidad: hoyISO(), conformidadPor: Sesion.usuario ? Sesion.usuario.usuario : "sistema"
    });
    if (res.ok) {
      Sesion.registrarAccion("Conformidad final de matrícula", codigo);
      Notificaciones.crear(m.estudiante, "Matrícula finalizada",
        "Su matrícula " + codigo + " fue confirmada por Secretaría. Ya puede descargar su Ficha de Matrícula y solicitar su Carné de Medio Pasaje.");
    }
    return res;
  },

  /* matrícula más relevante del estudiante en el semestre:
     prefiere En trámite > Matriculado/Reservada > Anulada (p. ej. tras anular
     una matrícula y abrir un nuevo trámite, el portal debe mostrar el trámite) */
  deEstudiante(codEstudiante, semestre) {
    const lista = Store.buscar("matriculas", m => m.estudiante === codEstudiante && m.semestre === semestre);
    if (!lista.length) return null;
    const prio = { "En trámite": 0, "Matriculado": 1, "Reservada": 1, "Anulada": 2 };
    lista.sort((a, b) => (prio[a.estado] ?? 3) - (prio[b.estado] ?? 3));
    return lista[0];
  },

  actualizar(codigo, cambios) {
    if (Sesion.usuario && !Sesion.puedeEditarMatriculas())
      return { ok: false, errores: ["Su rol no permite modificar matrículas (solo Secretaría)"] };
    const m = Store.obtener("matriculas", codigo);
    if (!m) return { ok: false, errores: ["Matrícula no encontrada"] };

    if (cambios.estado === "Matriculado" && m.estado !== "Matriculado") {
      const restantes = this.restantes(m.carrera, m.turno, m.semestre);
      if (restantes <= 0)
        return { ok: false, errores: ["No hay vacantes para activar esta matrícula"] };
    }
    const res = Store.actualizar("matriculas", codigo, cambios);
    if (res.ok) {
      const transicion = Object.keys(cambios).includes("estado") ? " → " + cambios.estado : "";
      Sesion.registrarAccion("Actualizar matrícula", codigo + transicion);
    }
    return res;
  },

  reservar(codigo) { return this.actualizar(codigo, { estado: "Reservada" }); },
  anular(codigo) { return this.actualizar(codigo, { estado: "Anulada" }); },

  porSemestre(semestre) {
    return Store.buscar("matriculas", m => m.semestre === semestre);
  },

  /* filtra matriculados por carrera/ciclo/turno y ordena alfabéticamente (nómina MINEDU) */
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
