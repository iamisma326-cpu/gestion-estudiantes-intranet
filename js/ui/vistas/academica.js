/* academica.js — vista "Académica" del Estudiante (alumno-intranet.pdf):
   - Horario de clases (tabla con día, hora, aula, docente).
   - Mis notas del periodo (bloqueadas hasta resolver encuestas) + promedio.
   - Récord académico (todas las notas históricas) + crédito acumulado.
   - Avance curricular (plan de estudios por ciclos, códigos rojos).
   - Mis asistencias (% por curso). */
"use strict";

const VistaAcademica = {
  async render(cont, params) {
    const pestana = params[0] || "horario";
    const pestanas = [
      ["horario", "Horario de clases"],
      ["notas", "Mis notas"],
      ["record", "Récord académico"],
      ["evaluaciones", "Mis evaluaciones"],
      ["avance", "Avance curricular"],
      ["asistencias", "Mis asistencias"]
    ].map(([id, et]) => '<a class="btn ' + (id === pestana ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/academica/' + id + '">' + UI.esc(et) + "</a>").join("");

    let cuerpo = "";
    if (pestana === "notas") cuerpo = await this._notas();
    else if (pestana === "record") cuerpo = await this._record();
    else if (pestana === "avance") cuerpo = this._avance();
    else if (pestana === "asistencias") cuerpo = this._asistencias();
    else if (pestana === "evaluaciones") cuerpo = await this._evaluaciones();
    else cuerpo = await this._horario();

    cont.innerHTML = '<div class="fila esp-mb">' + pestanas + "</div>" + cuerpo;
  },

  _codEstudiante() { return Sesion.estudianteCodigo() || VistaDashboard._estudianteDelUsuario(); },

  /* ---------- Horario de clases ---------- */
  async _horario() {
    const codEst = this._codEstudiante();
    const semCod = Academico.semCod();
    const filas = await Academico.horarioDeEstudiante(codEst, semCod);
    if (!filas.length) return '<div class="tarjeta"><p class="mudo">No tienes horario para el semestre ' + UI.esc(semCod) + '. Inicia tu matrícula para ver tus clases.</p></div>';
    const DIAS = { LU: "Lunes", MA: "Martes", MI: "Miércoles", JU: "Jueves", VI: "Viernes", SA: "Sábado" };
    const orden = ["LU", "MA", "MI", "JU", "VI", "SA"];
    filas.sort((a, b) => orden.indexOf(a.dia) - orden.indexOf(b.dia));
    const totalCre = filas.reduce((s, f) => s + Number(f.creditos || 0), 0);
    const cuerpoFilas = filas.map(f => '<tr>' +
      '<td>' + UI.esc(f.nombre) + '</td>' +
      '<td>' + UI.esc(DIAS[f.dia] || f.dia) + '</td>' +
      '<td>' + UI.esc(f.horaInicio) + " - " + UI.esc(f.horaFin) + '</td>' +
      '<td>' + UI.esc(f.aula || "—") + '</td>' +
      '<td>' + UI.esc(UI.ref("docentes", f.docente) || "Por asignar") + '</td>' +
      '</tr>').join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Horario de clases — ' + UI.esc(semCod) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Unidad didáctica</th><th>Día</th><th>Hora</th><th>Aula</th><th>Docente</th></tr></thead><tbody>' + cuerpoFilas + '</tbody></table>' +
      '<p class="peq mudo">Total: ' + filas.length + ' cursos · ' + totalCre + ' créditos</p></div>';
  },

  /* ---------- Mis notas del periodo ---------- */
  async _notas() {
    const codEst = this._codEstudiante();
    const semCod = Academico.semCod();
    const r = await Academico.notasDelPeriodo(codEst, semCod);
    if (r.bloqueado) {
      const pend = Academico.pendientesDe(codEst).map(e => UI.esc(e.titulo)).join(" · ");
      return '<div class="tarjeta centrado-t"><h3 class="esp-mt-0">Notas bloqueadas</h3>' +
        '<p>Debe resolver la <strong>encuesta</strong> para poder visualizar la nota definitiva.</p>' +
        '<p class="peq mudo">Pendiente(s): ' + pend + '</p>' +
        '<p class="peq mudo">Vuelva al Inicio para resolverla.</p></div>';
    }
    if (!r.filas.length) return '<div class="tarjeta"><p class="mudo">Aún no tiene notas registradas en ' + UI.esc(semCod) + '.</p></div>';
    const filas = r.filas.map(f => '<tr>' +
      '<td>' + UI.esc(f.nombre) + '</td>' +
      '<td>' + f.creditos + '</td>' +
      '<td><strong>' + f.nota + '</strong></td>' +
      '<td>' + (f.estado === "Aprobado" ? '<span class="chip chip-verde">Aprobado</span>' : '<span class="chip chip-rojo">Desaprobado</span>') + '</td>' +
      '<td>' + f.veces + '</td></tr>').join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Mis notas del periodo — ' + UI.esc(semCod) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Unidad didáctica</th><th>Créditos</th><th>Nota</th><th>Estado</th><th>Veces</th></tr></thead><tbody>' + filas + '</tbody></table>' +
      '<p>Promedio ponderado: <strong>' + r.promedio.toFixed(2) + '</strong></p></div>';
  },

  /* ---------- Récord académico ---------- */
  async _record() {
    const codEst = this._codEstudiante();
    const filas = await Academico.recordAcademico(codEst);
    if (!filas.length) return '<div class="tarjeta"><p class="mudo">Sin récord académico registrado.</p></div>';
    const creAcum = filas.filter(f => f.estado === "Aprobado").reduce((s, f) => s + Number(f.creditos || 0), 0);
    const cuerpoFilas = filas.map(f => '<tr>' +
      '<td>' + UI.esc(f.semestre) + '</td>' +
      '<td>' + UI.esc(f.nombre) + '</td>' +
      '<td>' + f.creditos + '</td>' +
      '<td><strong>' + f.nota + '</strong></td>' +
      '<td>' + f.veces + '</td>' +
      '<td>' + (f.estado === "Aprobado" ? '<span class="chip chip-verde">Aprobado</span>' : '<span class="chip chip-rojo">Desaprobado</span>') + '</td></tr>').join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Récord académico</h3>' +
      '<table class="tabla"><thead><tr><th>Semestre</th><th>Unidad didáctica</th><th>Créd.</th><th>Nota</th><th>Veces</th><th>Estado</th></tr></thead><tbody>' + cuerpoFilas + '</tbody></table>' +
      '<p>Creditaje acumulado: <strong>' + creAcum + '</strong> créditos</p>' +
      '<button class="btn" id="btn-imprimir-record">Imprimir récord</button></div>';
  },

  /* ---------- Avance curricular ---------- */
  _avance() {
    const codEst = this._codEstudiante();
    if (!codEst) return '<div class="tarjeta"><p class="mudo">No se encontró su ficha.</p></div>';
    const est = Store.obtener("estudiantes", codEst);
    const avance = Academico.avanceCurricular(codEst);
    const res = Academico.resumenAvance(codEst);
    const porCiclo = {};
    avance.forEach(a => { (porCiclo[a.ciclo] = porCiclo[a.ciclo] || []).push(a); });
    const bloques = Object.keys(porCiclo).sort().map(cic => {
      const filas = porCiclo[cic].map(a => {
        const rojo = a.observacion === "Desaprobado";
        return '<tr>' +
          '<td style="' + (rojo ? 'color:#dc2626;font-weight:600' : '') + '">' + UI.esc(a.unidad.codigo) + '</td>' +
          '<td>' + UI.esc(a.unidad.nombre) + '</td>' +
          '<td>' + a.unidad.creditos + '</td>' +
          '<td>' + UI.esc((a.unidad.preRequisitos || []).join(", ") || "—") + '</td>' +
          '<td>' + (a.veces || "—") + '</td>' +
          '<td>' + (a.nota !== null ? a.nota : "—") + '</td>' +
          '<td>' + UI.esc(a.observacion) + '</td></tr>';
      }).join("");
      return '<h4>' + UI.esc(UI.ref("ciclos", cic) || cic) + '</h4>' +
        '<table class="tabla esp-mb"><thead><tr><th>Código</th><th>Unidad didáctica</th><th>Créd.</th><th>Pre-requisitos</th><th>Veces</th><th>Nota</th><th>Observación</th></tr></thead><tbody>' + filas + '</tbody></table>';
    }).join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Avance curricular — ' + UI.esc(UI.ref("carreras", est.carrera)) + '</h3>' +
      '<p class="mudo">Avance del plan de estudios: <strong>' + res.porcentaje + '%</strong> (' + res.aprobados + ' de ' + res.total + ' cursos aprobados)</p>' +
      '<p class="peq mudo">Los códigos en rojo son cursos desaprobados: su matrícula es obligatoria el siguiente semestre.</p>' +
      bloques + '</div>';
  },

  /* ---------- Mis asistencias ---------- */
  _asistencias() {
    const codEst = this._codEstudiante();
    const semCod = Academico.semCod();
    const p = Academico.porcentajePorCurso(codEst, semCod);
    if (!p.length) return '<div class="tarjeta"><p class="mudo">Sin asistencias registradas en ' + UI.esc(semCod) + '.</p></div>';
    const filas = p.map(x => {
      const color = x.porcentaje >= 70 ? "chip-verde" : (x.porcentaje >= 50 ? "chip-ambar" : "chip-rojo");
      return '<tr><td>' + UI.esc(x.unidad) + '</td>' +
        '<td>' + x.asistidas + '/' + x.total + '</td>' +
        '<td><span class="chip ' + color + '">' + x.porcentaje + '%</span></td></tr>';
    }).join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Mis asistencias — ' + UI.esc(semCod) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Unidad didáctica</th><th>Asistencias</th><th>%</th></tr></thead><tbody>' + filas + '</tbody></table>' +
      '<p class="peq mudo">Tardanza cuenta como asistido. Mínimo recomendado: 70%.</p></div>';
  },

  /* ---------- Mis evaluaciones ---------- */
  async _evaluaciones() {
    const codEst = this._codEstudiante();
    const semCod = Academico.semCod();
    const evals = await Academico.evaluacionesDelEstudiante(codEst, semCod);
    if (!evals.length) return '<div class="tarjeta"><p class="mudo">No hay evaluaciones programadas para tus cursos en ' + UI.esc(semCod) + '.</p></div>';
    const hoy = hoyISO();
    const filas = evals.map(ev => {
      const u = Academico.unidad(ev.unidad) || {};
      let chip;
      if (ev.fecha < hoy) chip = '<span class="chip chip-gris">Realizada</span>';
      else if (ev.fecha === hoy) chip = '<span class="chip" style="background:#f59e0b;color:#000">HOY</span>';
      else {
        const diff = Math.ceil((new Date(ev.fecha) - new Date(hoy)) / 86400000);
        chip = diff <= 3 ? '<span class="chip chip-azul">Próxima (' + diff + 'd)</span>' : '<span class="chip chip-verde">Programada</span>';
      }
      return '<tr>' +
        '<td>' + ev.fecha + (ev.horaInicio ? ' ' + UI.esc(ev.horaInicio) : '') + '</td>' +
        '<td>' + UI.esc(u.nombre || ev.unidad) + '</td>' +
        '<td><strong>' + UI.esc(ev.tipo) + '</strong></td>' +
        '<td>' + (ev.peso != null ? ev.peso + '%' : '—') + '</td>' +
        '<td>' + UI.esc(ev.observaciones || '—') + '</td>' +
        '<td>' + chip + '</td></tr>';
    }).join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Calendario de evaluaciones — ' + UI.esc(semCod) + '</h3>' +
      '<p class="mudo">Tus evaluaciones programadas ordenadas por fecha.</p>' +
      '<table class="tabla"><thead><tr><th>Fecha</th><th>Curso</th><th>Tipo</th><th>Peso</th><th>Observaciones</th><th>Estado</th></tr></thead><tbody>' +
      filas + '</tbody></table></div>';
  }
};
