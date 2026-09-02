/* matriculas.js — vista de matrículas (Módulo M3): administración + portal del estudiante */
"use strict";

const VistaMatriculas = {
  render(cont, params) {
    if (Sesion.esRol("Estudiante")) return this.renderEstudiante(cont);
    const soloLectura = Sesion.esJefeLectura();
    const carreraJefe = Sesion.carreraJefe();

    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const semestres = Store.leer("semestres");
    const semSel = this._semestre || semCod || (semestres[0] || {}).codigo;

    const matriculas = Sesion.filtrarPorCarrera(
      Store.buscar("matriculas", m => m.semestre === semSel)
    ).sort((a, b) => b.codigo.localeCompare(a.codigo));

    const columnas = [
      { et: "N° matrícula", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Carrera", val: f => UI.esc(UI.ref("carreras", f.carrera)) },
      { et: "Ciclo", val: f => UI.esc(UI.ref("ciclos", f.ciclo)) },
      { et: "Turno", val: f => UI.esc(UI.ref("turnos", f.turno)) },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Condición", val: f => UI.esc(f.condicion) },
      { et: "Estado", val: f => UI.chipEstado(f.estado) },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico" data-ficha="' + f.codigo + '">Ficha</button> ' +
        (!soloLectura && f.estado !== "Anulada"
          ? '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button> ' +
            (f.estado === "Matriculado" ? '<button class="btn btn-chico" data-reservar="' + f.codigo + '">Reservar</button>' : "") +
            (f.estado !== "Reservada" ? '<button class="btn btn-chico" data-activar="' + f.codigo + '">Activar</button>' : "") +
            '<button class="btn btn-chico btn-peligro" data-anular="' + f.codigo + '">Anular</button>'
          : "") }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Matrículas</h3>' +
      '<span class="lado-derecho">' +
      (soloLectura
        ? '<span class="chip chip-azul">Vista de ' + UI.esc(UI.ref("carreras", carreraJefe) || "su carrera") + '</span>'
        : '<button class="btn btn-primario" id="btn-nueva-mat">+ Nueva matrícula</button>') +
      "</span></div>" +
      (soloLectura ? '<div class="alerta alerta-info">Modo de verificación: puedes consultar las matrículas de tu carrera y generar reportes, pero no modificarlas.</div>' : "") +
      '<div class="filtros">' +
      '<div class="campo"><label>Semestre</label><select id="f-sem">' +
      semestres.map(s => '<option value="' + s.codigo + '"' + (s.codigo === semSel ? " selected" : "") + ">" + UI.esc(s.nombre) + (s.activo ? " (activo)" : "") + "</option>").join("") +
      '</select></div></div>' +
      UI.contador(matriculas, "matrícula(s) en el semestre") +
      UI.tabla({ columnas, filas: matriculas, vacio: "No hay matrículas registradas en el semestre" }) +
      "</div>";

    document.getElementById("f-sem").onchange = e => { this._semestre = e.target.value; Router.refrescar(); };
    const btnNueva = document.getElementById("btn-nueva-mat");
    if (btnNueva) btnNueva.onclick = () => this.formularioNueva();
    cont.querySelectorAll("[data-ficha]").forEach(b => b.onclick = () => Documentos.fichaMatricula(b.dataset.ficha));
    cont.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formularioEditar(Store.obtener("matriculas", b.dataset.editar)));
    cont.querySelectorAll("[data-reservar]").forEach(b => b.onclick = () => {
      const res = Matriculas.reservar(b.dataset.reservar);
      if (res.ok) { UI.toast("Matrícula reservada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-activar]").forEach(b => b.onclick = () => {
      const res = Matriculas.actualizar(b.dataset.activar, { estado: "Matriculado" });
      if (res.ok) { UI.toast("Matrícula activada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-anular]").forEach(b => b.onclick = () => {
      UI.confirmar("Anular matrícula", "¿Confirma anular la matrícula <strong>" + UI.esc(b.dataset.anular) + "</strong>? Se liberará la vacante del turno. Acción irreversible.", () => {
        const res = Matriculas.anular(b.dataset.anular);
        if (res.ok) { UI.toast("Matrícula anulada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
  },

  /* ===== formulario nueva matrícula ===== */
  formularioNueva() {
    const sem = Pagos.semestreActivo();
    if (!sem) { UI.toast("No hay semestre activo. Configúrelo en Catálogos.", "error"); return; }
    const semestres = Store.leer("semestres");
    let html =
      '<div class="solo-escritorio">' +
      '<ol class="pasos"><li>Verifique que el estudiante tenga <strong>pago de matrícula</strong> (si no, regístrelo en Pagos).</li>' +
      "<li>Busque al estudiante; el sistema propondrá ciclo, condición y turno.</li>" +
      "<li>Confirme los datos; el sistema valida vacantes.</li></ol>" +
      "</div>" +
      '<div class="campo"><label>1. Buscar estudiante (apellidos, nombres, DNI o código)</label>' +
      '<input type="search" id="m-buscar" placeholder="Escriba al menos 2 caracteres..." list="m-resultados"><datalist id="m-resultados"></datalist></div>' +
      '<div id="m-estado" class="peq mudo">Semestre: <strong>' + UI.esc(sem.nombre) + "</strong></div>" +
      '<div id="m-formulario"></div>';
    const dlg = UI.abrirModal(html, {
      titulo: "Nueva matrícula", grande: true,
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Matricular", "btn-primario", () => this.guardar(dlg)]
      ]
    });

    const input = dlg.querySelector("#m-buscar");
    const datalist = dlg.querySelector("#m-resultados");
    input.oninput = () => {
      const q = input.value.toLowerCase();
      datalist.innerHTML = Store.leer("estudiantes")
        .filter(e => q.length >= 2 && ((e.apellidos + " " + e.nombres + " " + e.dni + " " + e.codigo).toLowerCase().includes(q)))
        .slice(0, 8)
        .map(e => '<option value="' + UI.esc(e.codigo + " — " + e.apellidos + ", " + e.nombres) + '">')
        .join("");
    };
    input.onchange = () => {
      const codigo = (input.value.split(" — ")[0] || "").trim();
      this._seleccionarEstudiante(dlg, codigo, sem.codigo, semestres);
    };
  },

  _seleccionarEstudiante(dlg, codigo, semCod, semestres) {
    const zona = dlg.querySelector("#m-formulario");
    const pre = Matriculas.validarPrecondiciones(codigo, semCod);
    if (!pre.ok) {
      zona.innerHTML = '<div class="alerta alerta-error">' + pre.errores.join("<br>") +
        '<div class="esp-mt"><a class="btn btn-chico btn-primario" href="#/pagos">Ir a Pagos</a></div></div>';
      return;
    }
    const prop = Matriculas.proponer(codigo);
    const vigente = Matriculas.vigente(codigo, semCod);
    if (vigente) {
      zona.innerHTML = '<div class="alerta alerta-info">El estudiante ya tiene la matrícula <strong>' + UI.esc(vigente.codigo) +
        "</strong> (" + UI.esc(vigente.estado) + ") en " + UI.esc(semCod) + ".</div>";
      return;
    }
    zona.innerHTML =
      '<div class="grilla-3 esp-mt">' +
      '<div class="campo"><label>Semestre</label><select name="semestre" disabled>' +
      semestres.map(s => '<option value="' + s.codigo + '"' + (s.codigo === semCod ? " selected" : "") + ">" + UI.esc(s.nombre) + "</option>").join("") +
      '</select></div>' +
      '<div class="campo"><label>Carrera</label><select name="carrera" id="m-carrera">' + UI.opciones("carreras", prop.carrera) + "</select></div>" +
      '<div class="campo"><label>Ciclo</label><select name="ciclo" id="m-ciclo">' + UI.opciones("ciclos", prop.ciclo) + "</select></div>" +
      '<div class="campo"><label>Turno</label><select name="turno" id="m-turno">' + UI.opciones("turnos", prop.turno) + "</select></div>" +
      '<div class="campo"><label>Tipo de matrícula</label><select name="tipo">' + UI.opcionesLista(["Ordinaria", "Extemporánea", "Extraordinaria", "Traslado Interno", "Traslado Externo"], prop.tipo) + "</select></div>" +
      '<div class="campo"><label>Condición</label><select name="condicion">' + UI.opcionesLista(["Ingresante", "Promovido", "Promovido con curso a cargo", "Repitente", "Reingresante", "Traslado"], prop.condicion) + "</select></div>" +
      '<div class="campo"><label>Estado inicial</label><select name="estado">' + UI.opcionesLista(["Matriculado", "Reservada"], "Matriculado") + "</select></div>" +
      "</div>" +
      '<div id="m-vacantes" class="alerta alerta-info"></div>' +
      '<div class="campo"><label>Observaciones de cursos (opcional — según lo informado por el sistema MINEDU)</label>' +
      '<input type="text" name="observacionesCursos" placeholder="Ej.: lleva Matemática II a cargo"></div>';

    const actualizarVacantes = () => {
      const carrera = dlg.querySelector('[name="carrera"]').value;
      const turno = dlg.querySelector('[name="turno"]').value;
      const restantes = Matriculas.restantes(carrera, turno, semCod);
      const v = Matriculas.vacante(carrera, turno, semCod);
      dlg.querySelector("#m-vacantes").innerHTML =
        "Vacantes en <strong>" + UI.esc(UI.ref("carreras", carrera)) + " — " + UI.esc(UI.ref("turnos", turno)) + "</strong>: " +
        "<strong>" + restantes + "</strong> disponible(s) de " + (v ? v.total : 0) +
        (restantes <= 0 ? " — <strong>sin vacantes (podrá solo dejarla como Reservada)</strong>" : "");
    };
    dlg.querySelector("#m-carrera").onchange = actualizarVacantes;
    dlg.querySelector("#m-turno").onchange = actualizarVacantes;
    actualizarVacantes();
    dlg.dataset.estudiante = codigo;
  },

  guardar(dlg) {
    const codigo = dlg.dataset.estudiante;
    if (!codigo) { UI.toast("Primero seleccione un estudiante", "error"); return; }
    const obs = dlg.querySelector('[name="observacionesCursos"]');
    const datos = {
      semestre: dlg.querySelector('[name="semestre"]').value,
      estudiante: codigo,
      carrera: dlg.querySelector('[name="carrera"]').value,
      ciclo: dlg.querySelector('[name="ciclo"]').value,
      turno: dlg.querySelector('[name="turno"]').value,
      tipo: dlg.querySelector('[name="tipo"]').value,
      condicion: dlg.querySelector('[name="condicion"]').value,
      estado: dlg.querySelector('[name="estado"]').value,
      fecha: hoyISO(),
      observacionesCursos: obs ? obs.value.trim() : ""
    };
    const res = Matriculas.registrar(datos);
    if (res.ok) {
      UI.cerrarModal();
      UI.toast("Matrícula registrada: " + res.registro.codigo, "ok");
      Router.refrescar();
      UI.confirmar("Ficha de matrícula", "Matrícula <strong>" + UI.esc(res.registro.codigo) + "</strong> registrada. ¿Desea ver/imprimir la ficha de matrícula?",
        () => Documentos.fichaMatricula(res.registro.codigo));
    } else {
      UI.toast(res.errores.join(" "), "error");
    }
  },

  formularioEditar(m) {
    const dlg = UI.abrirModal(
      UI.formulario("matriculas", m, { ocultar: ["estudiante", "semestre", "turnoOrigen"], soloLectura: ["codigo", "fecha"] }),
      {
        titulo: "Editar matrícula " + m.codigo, grande: true,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Guardar", "btn-primario", () => {
            const datos = UI.leerFormulario(dlg);
            const res = Matriculas.actualizar(m.codigo, datos);
            if (UI.errores(res)) { UI.cerrarModal(); UI.toast("Matrícula actualizada", "ok"); Router.refrescar(); }
            else dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }]
        ]
      });
    dlg.querySelectorAll('[name="semestre"], [name="estudiante"]').forEach(el => el.closest(".campo")?.remove());
  },

  /* ===== PORTAL DEL ESTUDIANTE ===== */
  renderEstudiante(cont) {
    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const codEst = VistaDashboard._estudianteDelUsuario();
    if (!codEst) {
      cont.innerHTML = '<div class="tarjeta"><p>No se encontró su ficha de estudiante. Contacte a Secretaría.</p></div>';
      return;
    }
    const m = Matriculas.vigente(codEst, semCod);
    const historial = Store.buscar("matriculas", x => x.estudiante === codEst).sort((a, b) => b.codigo.localeCompare(a.codigo));
    const miCarne = Tramites.carnéDe(codEst, semCod);

    cont.innerHTML =
      '<div class="tarjeta"><h3>Mi matrícula ' + UI.esc(semCod) + "</h3>" +
      (m
        ? '<div class="fila esp-mb">' +
          '<span class="chip chip-verde">' + UI.esc(m.estado) + "</span>" +
          "<strong>" + UI.esc(UI.ref("carreras", m.carrera)) + "</strong> · " + UI.esc(UI.ref("ciclos", m.ciclo)) +
          " · Turno " + UI.esc(UI.ref("turnos", m.turno)) + " · " + UI.esc(m.tipo) +
          "</div>" +
          (m.observacionesCursos ? '<p class="peq mudo">Observaciones: ' + UI.esc(m.observacionesCursos) + "</p>" : "") +
          '<div class="fila"><button class="btn btn-primario" id="btn-mi-ficha">Ver Ficha de Matrícula</button>' +
          '<button class="btn" id="btn-mi-constancia">Constancia de Matrícula</button>' +
          (miCarne ? '<button class="btn" id="btn-mi-carne">Mi Carné de Medio Pasaje</button>' : "") +
          "</div>"
        : '<p class="mudo">Aún no tiene matrícula en el semestre activo. Acérquese a Secretaría con su pago de matrícula.</p>') +
      "</div>" +
      '<div class="tarjeta"><h3>Mi historial de matrículas</h3>' +
      UI.tabla({
        columnas: [
          { et: "N°", val: f => UI.esc(f.codigo) },
          { et: "Semestre", val: f => UI.esc(f.semestre) },
          { et: "Carrera", val: f => UI.esc(UI.ref("carreras", f.carrera)) },
          { et: "Ciclo", val: f => UI.esc(UI.ref("ciclos", f.ciclo)) },
          { et: "Turno", val: f => UI.esc(UI.ref("turnos", f.turno)) },
          { et: "Estado", val: f => UI.chipEstado(f.estado) }
        ],
        filas: historial, vacio: "Sin historial"
      }) + "</div>";

    const ficha = document.getElementById("btn-mi-ficha");
    if (ficha) ficha.onclick = () => Documentos.fichaMatricula(m.codigo);
    const cons = document.getElementById("btn-mi-constancia");
    if (cons) cons.onclick = () => Documentos.constanciaMatricula(codEst, semCod);
    const carne = document.getElementById("btn-mi-carne");
    if (carne) carne.onclick = () => Documentos.carne(miCarne.codigo);
  }
};
