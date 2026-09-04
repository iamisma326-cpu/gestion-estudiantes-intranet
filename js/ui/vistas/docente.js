/* docente.js — vistas del rol Docente (intranet académica):
   - mis-cursos: unidades didácticas asignadas con horarios.
   - mis-notas: carga de notas por estudiante de sus cursos.
   - mis-asistencias: carga manual + ventanas de auto-asistencia.
   - mis-encuestas: resultados de las encuestas de sus cursos. */
"use strict";

const VistaDocente = {
  render(cont, params) {
    const ruta = params[0] || "cursos";
    const unidad = params[1] || "";
    if (ruta === "notas") return this._notas(cont, unidad);
    if (ruta === "asistencias") return this._asistencias(cont, unidad);
    if (ruta === "encuestas") return this._encuestas(cont);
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
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/asistencias/' + h.unidad + '">Asistencias</a>' +
        '<a class="btn btn-fantasma btn-chico" href="#/mis-cursos/encuestas">Encuestas</a>' +
        '</td></tr>';
    }).join("");
    cont.innerHTML =
      '<div class="tarjeta"><h3 class="esp-mt-0">Mis cursos — ' + UI.esc(Academico.semestreActivo() || "") + '</h3>' +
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

    document.getElementById("btn-guardar-notas").onclick = () => {
      let ok = 0, err = 0;
      document.querySelectorAll("[data-nota-est]").forEach(inp => {
        const valor = inp.value.trim();
        if (valor === "") return; /* vacío = sin nota todavía */
        const r = Academico.guardarNota(inp.dataset.notaEst, actual, Academico.semestreActivo(), valor, 1);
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
    if (abrir) abrir.onclick = () => {
      const r = Academico.abrirVentana(actual, "M", document.getElementById("ventana-inicio").value, document.getElementById("ventana-fin").value, Sesion.usuario ? Sesion.usuario.usuario : "");
      UI.toast(r.ok ? "Ventana abierta" : r.errores[0], r.ok ? "ok" : "error");
      if (r.ok) this.render(cont, ["asistencias"]);
    };
    const cerrar = document.getElementById("btn-cerrar-ventana");
    if (cerrar) cerrar.onclick = () => {
      Academico.cerrarVentana(ventana.codigo);
      UI.toast("Ventana cerrada", "ok");
      this.render(cont, ["asistencias"]);
    };
    document.querySelectorAll("[data-asis]").forEach(b => b.onclick = () => {
      const [est, est2] = b.dataset.asis.split("|");
      const previo = Store.leer("asistencias").find(a => a.estudiante === est && a.unidad === actual && a.fecha === hoy);
      if (previo) Store.eliminar("asistencias", previo.codigo);
      Academico.registrarAsistenciaManual(est, actual, hoy, est2);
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
  }
};
