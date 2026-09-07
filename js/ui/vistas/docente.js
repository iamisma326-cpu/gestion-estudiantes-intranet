/* docente.js — vistas del rol Docente (intranet académica):
   - mis-cursos: unidades didácticas asignadas con horarios.
   - mis-notas: carga de notas por estudiante de sus cursos.
   - mis-asistencias: carga manual + ventanas de auto-asistencia.
   - mis-encuestas: resultados de las encuestas de sus cursos.
   - mis-evaluaciones: programar Parcial 1/2, Examen Final, Proyecto Final por curso. */
"use strict";

const VistaDocente = {
  render(cont, params) {
    const ruta = params[0] || "cursos";
    const unidad = params[1] || "";
    if (ruta === "notas") return this._notas(cont, unidad);
    if (ruta === "asistencias") return this._asistencias(cont, unidad);
    if (ruta === "encuestas") return this._encuestas(cont);
    if (ruta === "evaluaciones") return this._evaluaciones(cont, unidad);
    return this._cursos(cont);
  },

  /* ---------- Mis cursos ---------- */
  _cursos(cont) {
    const cursos = Academico.cursosDelDocente(Sesion.usuario);
    if (!cursos.length) {
      cont.innerHTML = '<div class="tarjeta vacia">No tienes cursos asignados. Solicita a Secretaría tu asignación en Horarios.</div>';
      return;
    }
    const filas = cursos.map(h => {
      const u = Academico.unidad(h.unidad) || {};
      const matriculados = Store.leer("matriculas").filter(m => m.semestre === Academico.semestreActivo() && (m.cursos || []).some(c => c.unidad === h.unidad)).length;
      return '<tr>' +
        '<td>' + UI.esc(u.codigo || h.unidad) + '</td>' +
        '<td>' + UI.esc(u.nombre || h.unidad) + '</td>' +
        '<td>' + UI.esc(h.seccion) + '</td>' +
        '<td>' + UI.esc(h.dia) + " " + UI.esc(h.horaInicio) + "-" + UI.esc(h.horaFin) + '</td>' +
        '<td>' + UI.esc(h.aula || "—") + '</td>' +
        '<td>' + matriculados + "/" + h.cupoTotal + '</td>' +
        '<td class="acciones">' +
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/notas/' + h.unidad + '">Notas</a> ' +
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/asistencias/' + h.unidad + '">Asistencias</a> ' +
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/evaluaciones/' + h.unidad + '">Evaluaciones</a> ' +
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/encuestas">Encuestas</a>' +
        '</td></tr>';
    }).join("");
    cont.innerHTML =
      '<div class="tarjeta"><h3 class="esp-mt-0">Mis cursos — ' + UI.esc(Academico.semCod()) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Código</th><th>Unidad didáctica</th><th>Sección</th><th>Horario</th><th>Aula</th><th>Matriculados</th><th>Acciones</th></tr></thead><tbody>' + filas + '</tbody></table></div>';
  },

  /* ---------- Mis notas ---------- */
  _notas(cont, codUnidadOverride) {
    const codUnidad = codUnidadOverride || "";
    const cursos = Academico.cursosDelDocente(Sesion.usuario);
    const unidades = [...new Set(cursos.map(h => h.unidad))];
    if (!unidades.length) {
      cont.innerHTML = '<div class="tarjeta vacia">No tienes cursos asignados.</div>';
      return;
    }
    const actual = unidades.includes(codUnidad) ? codUnidad : unidades[0];
    const selector = '<div class="fila esp-mb">' + unidades.map(cod => {
      const u = Academico.unidad(cod) || {};
      return '<a class="btn ' + (cod === actual ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/mis-cursos/notas/' + cod + '">' + UI.esc(u.nombre || cod) + '</a>';
    }).join("") + '</div>';

    const estudiantes = Store.leer("estudiantes").filter(e => e.estado === "Activo" || e.estado === undefined);
    const filas = estudiantes.map(e => {
      const rec = Store.leer("notas").find(n => n.estudiante === e.codigo && n.unidad === actual && n.semestre === Academico.semestreActivo());
      return '<tr>' +
        '<td>' + UI.esc(e.codigo) + '</td>' +
        '<td>' + UI.esc(e.apellidos + ", " + e.nombres) + '</td>' +
        '<td><input class="input-nota" type="number" min="0" max="20" step="0.5" value="' + (rec ? rec.nota : "") + '" data-nota-est="' + e.codigo + '"></td>' +
        '<td>' + (rec ? UI.esc(rec.estado) : "—") + '</td>' +
        '<td>' + (rec ? rec.veces : 1) + '</td>' +
        '</tr>';
    }).join("");

    cont.innerHTML = selector +
      '<div class="tarjeta"><h3 class="esp-mt-0">Notas — ' + UI.esc((Academico.unidad(actual) || {}).nombre || actual) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Código</th><th>Estudiante</th><th>Nota (0-20)</th><th>Estado</th><th>Veces</th></tr></thead><tbody>' + filas + '</tbody></table>' +
      '<button class="btn btn-primario" id="btn-guardar-notas">Guardar notas</button></div>';

    document.getElementById("btn-guardar-notas").onclick = async () => {
      let ok = 0, err = 0;
      document.querySelectorAll("[data-nota-est]").forEach(async inp => {
        const valor = inp.value.trim();
        if (valor === "") return; /* vacío = sin nota todavía */
        const r = await Academico.guardarNota(inp.dataset.notaEst, actual, Academico.semestreActivo(), valor, 1);
        r.ok ? ok++ : err++;
      });
      UI.toast("Notas guardadas: " + ok + (err ? " — errores: " + err : ""), err ? "error" : "ok");
      if (!err) this.render(cont, ["notas"]);
    };
  },

  /* ---------- Mis asistencias ---------- */
  _asistencias(cont, codUnidadOverride) {
    const codUnidad = codUnidadOverride || "";
    const cursos = Academico.cursosDelDocente(Sesion.usuario);
    const unidades = [...new Set(cursos.map(h => h.unidad))];
    if (!unidades.length) {
      cont.innerHTML = '<div class="tarjeta vacia">No tienes cursos asignados.</div>';
      return;
    }
    const actual = unidades.includes(codUnidad) ? codUnidad : unidades[0];
    const selector = '<div class="fila esp-mb">' + unidades.map(cod => {
      const u = Academico.unidad(cod) || {};
      return '<a class="btn ' + (cod === actual ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/mis-cursos/asistencias/' + cod + '">' + UI.esc(u.nombre || cod) + '</a>';
    }).join("") + '</div>';

    const ventana = Store.leer("autoAsistenciaVentanas").find(v => v.unidad === actual && v.activa);
    const estudiantes = Store.leer("estudiantes").filter(e => e.estado === "Activo" || e.estado === undefined);
    const hoy = hoyISO();
    const filas = estudiantes.map(e => {
      const reg = Store.leer("asistencias").find(a => a.estudiante === e.codigo && a.unidad === actual && a.fecha === hoy);
      return '<tr>' +
        '<td>' + UI.esc(e.codigo) + '</td>' +
        '<td>' + UI.esc(e.apellidos + ", " + e.nombres) + '</td>' +
        '<td class="acciones">' +
        ["Presente", "Ausente", "Tardanza"].map(est =>
          '<button class="btn btn-chico ' + (reg && reg.estado === est ? "btn-primario" : "btn-fantasma") + '" data-asis="' + e.codigo + '|' + est + '">' + est + '</button>'
        ).join(" ") +
        '</td></tr>';
    }).join("");

    cont.innerHTML = selector +
      '<div class="tarjeta esp-mb"><h3 class="esp-mt-0">Ventana de auto-asistencia — ' + UI.esc((Academico.unidad(actual) || {}).nombre || actual) + '</h3>' +
      (ventana
        ? '<p>Activa hoy de ' + UI.esc(ventana.horaInicio) + ' a ' + UI.esc(ventana.horaFin) + '.</p>' +
          '<button class="btn btn-peligro" id="btn-cerrar-ventana">Cerrar ventana</button>'
        : '<div class="fila"><input type="time" id="ventana-inicio" value="08:00"> <input type="time" id="ventana-fin" value="10:30"> ' +
          '<button class="btn btn-primario" id="btn-abrir-ventana">Abrir ventana hoy</button></div>') +
      '</div>' +
      '<div class="tarjeta"><h3 class="esp-mt-0">Pasar lista — ' + UI.esc(hoy) + '</h3>' +
      '<table class="tabla"><thead><tr><th>Código</th><th>Estudiante</th><th>Marcar</th></tr></thead><tbody>' + filas + '</tbody></table></div>';

    const abrir = document.getElementById("btn-abrir-ventana");
    if (abrir) abrir.onclick = async () => {
      const r = await Academico.abrirVentana(actual, "M", document.getElementById("ventana-inicio").value, document.getElementById("ventana-fin").value, Sesion.usuario ? Sesion.usuario.usuario : "");
      UI.toast(r.ok ? "Ventana abierta" : r.errores[0], r.ok ? "ok" : "error");
      if (r.ok) this.render(cont, ["asistencias"]);
    };
    const cerrar = document.getElementById("btn-cerrar-ventana");
    if (cerrar) cerrar.onclick = async () => {
      await Academico.cerrarVentana(ventana.codigo);
      UI.toast("Ventana cerrada", "ok");
      this.render(cont, ["asistencias"]);
    };
    document.querySelectorAll("[data-asis]").forEach(b => b.onclick = async () => {
      const [est, est2] = b.dataset.asis.split("|");
      const previo = Store.leer("asistencias").find(a => a.estudiante === est && a.unidad === actual && a.fecha === hoy);
      if (previo) await Store.eliminar("asistencias", previo.codigo);
      await Academico.registrarAsistenciaManual(est, actual, hoy, est2);
      UI.toast(est2 + " — " + est, "ok");
      this.render(cont, ["asistencias"]);
    });
  },

  /* ---------- Mis encuestas ---------- */
  _encuestas(cont) {
    const encuestas = Academico.encuestasDelDocente(Sesion.usuario);
    if (!encuestas.length) {
      cont.innerHTML = '<div class="tarjeta vacia">No tienes encuestas asociadas a tus cursos.</div>';
      return;
    }
    const bloques = encuestas.map(enc => {
      const rep = Academico.reporteDeEncuesta(enc.codigo);
      const filas = rep.resumen.map(r =>
        '<tr><td>' + UI.esc(r.pregunta) + '</td><td>' + r.promedio + ' / 5</td><td>' + r.respuestas + '</td></tr>').join("");
      return '<div class="tarjeta esp-mb"><h3 class="esp-mt-0">' + UI.esc(enc.titulo) + '</h3>' +
        '<p>Curso: ' + UI.esc((Academico.unidad(enc.curso) || {}).nombre || enc.curso) + ' · Semestre: ' + UI.esc(enc.semestre) +
        ' · Participación: <strong>' + rep.participacion + '%</strong> (' + rep.totalRespuestas + ' respuestas)</p>' +
        '<table class="tabla"><thead><tr><th>Pregunta</th><th>Promedio</th><th>Respuestas</th></tr></thead><tbody>' + filas + '</tbody></table></div>';
    }).join("");
    cont.innerHTML = bloques;
  },

  /* ---------- Mis evaluaciones ---------- */
  _evaluaciones(cont, codUnidad) {
    const cursos = Academico.cursosDelDocente(Sesion.usuario);
    if (!cursos.length) {
      cont.innerHTML = '<div class="tarjeta vacia">No tienes cursos asignados.</div>';
      return;
    }
    if (!codUnidad) {
      const filas = cursos.map(h => {
        const u = Academico.unidad(h.unidad) || {};
        const evals = Academico.evaluacionesDe(h.unidad, Academico.semCod());
        const tipos = evals.map(e => e.tipo);
        const tiposHTML = ["Parcial 1","Parcial 2","Examen Final","Proyecto Final"].map(t =>
          '<span class="chip ' + (tipos.includes(t) ? "chip-verde" : "chip-gris") + '">' + t + '</span>'
        ).join(" ");
        return '<tr>' +
          '<td>' + UI.esc(u.codigo || h.unidad) + '</td>' +
          '<td>' + UI.esc(u.nombre || h.unidad) + '</td>' +
          '<td>' + tiposHTML + '</td>' +
          '<td class="acciones">' +
          '<a class="btn btn-primario btn-chico" href="#/mis-cursos/evaluaciones/' + h.unidad + '">Gestionar</a>' +
          '</td></tr>';
      }).join("");
      cont.innerHTML =
        '<div class="tarjeta"><h3 class="esp-mt-0">Mis evaluaciones — ' + UI.esc(Academico.semCod()) + '</h3>' +
        '<p>Seleccione un curso para programar o editar las fechas de evaluación.</p>' +
        '<table class="tabla"><thead><tr><th>Código</th><th>Curso</th><th>Estado</th><th>Acciones</th></tr></thead><tbody>' + filas + '</tbody></table></div>';
      return;
    }
    const u = Academico.unidad(codUnidad) || {};
    const sem = Academico.semCod();
    const evaluaciones = Academico.evaluacionesDe(codUnidad, sem);
    const tiposEvaluacion = ["Parcial 1", "Parcial 2", "Examen Final", "Proyecto Final"];
    const hoy = hoyISO();
    const filas = tiposEvaluacion.map(tipo => {
      const ev = evaluaciones.find(e => e.tipo === tipo);
      const tiene = !!ev;
      const fechaVal = tiene ? ev.fecha : "";
      const hIniVal = tiene ? (ev.horaInicio || "") : "";
      const hFinVal = tiene ? (ev.horaFin || "") : "";
      const pesoVal = tiene ? (ev.peso != null ? ev.peso : "") : "";
      const obsVal = tiene ? (ev.observaciones || "") : "";
      let chip = '<span class="chip chip-gris">Sin programar</span>';
      if (tiene) {
        if (ev.fecha < hoy) chip = '<span class="chip chip-gris">Realizada</span>';
        else if (ev.fecha === hoy) chip = '<span class="chip" style="background:#f59e0b;color:#000">HOY</span>';
        else {
          const diff = Math.ceil((new Date(ev.fecha) - new Date(hoy)) / 86400000);
          chip = diff <= 3 ? '<span class="chip chip-azul">Próxima (' + diff + 'd)</span>' : '<span class="chip chip-verde">Programada</span>';
        }
      }
      return '<tr>' +
        '<td><strong>' + UI.esc(tipo) + '</strong></td>' +
        '<td><input type="date" class="eval-fecha" data-tipo="' + UI.esc(tipo) + '" data-cod="' + (ev ? ev.codigo : "") + '" value="' + fechaVal + '"></td>' +
        '<td><input type="time" class="eval-hini" value="' + hIniVal + '" style="width:90px"></td>' +
        '<td><input type="time" class="eval-hfin" value="' + hFinVal + '" style="width:90px"></td>' +
        '<td><input type="number" class="eval-peso" value="' + pesoVal + '" min="0" max="100" style="width:60px"> %</td>' +
        '<td><input type="text" class="eval-obs" value="' + UI.esc(obsVal) + '" placeholder="—" style="width:140px"></td>' +
        '<td>' + chip + '</td>' +
        '<td class="acciones">' +
        (tiene
          ? '<button class="btn btn-chico btn-guardar-eval" data-tipo="' + UI.esc(tipo) + '">Guardar</button> ' +
            '<button class="btn btn-chico btn-fantasma btn-eliminar-eval" data-cod="' + ev.codigo + '">Eliminar</button>'
          : '<button class="btn btn-chico btn-primario btn-guardar-eval" data-tipo="' + UI.esc(tipo) + '">Programar</button>') +
        '</td></tr>';
    }).join("");
    cont.innerHTML =
      '<div class="tarjeta">' +
      '<div class="fila" style="justify-content:space-between;align-items:center">' +
      '<h3 class="esp-mt-0">Evaluaciones — ' + UI.esc(u.nombre || codUnidad) + ' (' + UI.esc(sem) + ')</h3>' +
      '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/evaluaciones">← Volver a cursos</a></div>' +
      '<table class="tabla"><thead><tr><th>Tipo</th><th>Fecha</th><th>Inicio</th><th>Fin</th><th>Peso</th><th>Observaciones</th><th>Estado</th><th>Acciones</th></tr></thead><tbody>' +
      filas + '</tbody></table></div>';
    cont.querySelectorAll(".btn-guardar-eval").forEach(btn => btn.onclick = async () => {
      const tipo = btn.dataset.tipo;
      const row = btn.closest("tr");
      const fecha = row.querySelector(".eval-fecha").value;
      if (!fecha) { UI.toast("Indique la fecha de la evaluación", "error"); return; }
      const hIni = row.querySelector(".eval-hini").value;
      const hFin = row.querySelector(".eval-hfin").value;
      const peso = row.querySelector(".eval-peso").value;
      const obs = row.querySelector(".eval-obs").value;
      const res = await Academico.guardarEvaluacion({
        unidad: codUnidad, semestre: sem, tipo, fecha,
        horaInicio: hIni, horaFin: hFin, peso: peso !== "" ? Number(peso) : null,
        observaciones: obs, creadoPor: Sesion.usuario.codigo
      });
      if (res.ok) {
        UI.toast("Evaluación guardada: " + tipo + " — " + fecha, "ok");
        Router.refrescar();
      } else UI.toast(res.errores.join(" "), "error");
    });
    cont.querySelectorAll(".btn-eliminar-eval").forEach(btn => btn.onclick = async () => {
      const cod = btn.dataset.cod;
      if (!confirm("¿Eliminar esta evaluación?")) return;
      const res = await Academico.eliminarEvaluacion(cod);
      if (res.ok) { UI.toast("Evaluación eliminada", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join(" "), "error");
    });
  }
};
