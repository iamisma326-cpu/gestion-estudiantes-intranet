/* matriculas.js — vista de matrículas (Módulo M3): administración + portal del estudiante */
"use strict";

const VistaMatriculas = {
  render(cont, params) {
    if (Sesion.esRol("Estudiante")) return this.renderEstudiante(cont);

    const puedeEditar = Sesion.puedeEditarMatriculas(); /* solo Admin/Secretaría editan */
    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const semestres = Store.leer("semestres");
    const semSel = this._semestre || semCod || (semestres[0] || {}).codigo;

    const matriculas = Store.buscar("matriculas", m => m.semestre === semSel)
      .sort((a, b) => b.codigo.localeCompare(a.codigo));

    const columnas = [
      { et: "N° matrícula", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Carrera", val: f => UI.esc(UI.ref("carreras", f.carrera)) },
      { et: "Ciclo", val: f => UI.esc(UI.ref("ciclos", f.ciclo)) },
      { et: "Turno", val: f => UI.esc(UI.ref("turnos", f.turno)) },
      { et: "Tipo", val: f => f.tipo === "TM6" ? UI.esc(UI.ref("tiposMatricula", f.tipo)) + ' <span class="chip chip-ambar">Reserva ' + this.reservasConsecutivas(f) + "/4</span>" : UI.esc(UI.ref("tiposMatricula", f.tipo)) },
      { et: "Condición", val: f => UI.esc(f.condicion) },
      { et: "Estado", val: f => UI.chipEstado(f.estado) },
      { et: "Etapa", val: f => UI.esc(f.etapa || "—") },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico" data-ficha="' + f.codigo + '">Ficha</button> ' +
        (f.estado === "En trámite" && f.voucherOk && f.fotoOk && Sesion.puedeGestionarTramites()
          ? '<button class="btn btn-chico btn-exito" data-conformidad="' + f.codigo + '">Dar conformidad</button> '
          : "") +
        (puedeEditar && f.estado !== "Anulada"
          ? '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button> ' +
            (f.estado === "Matriculado" ? '<button class="btn btn-chico" data-reservar="' + f.codigo + '">Reservar</button>' : "") +
            (f.estado !== "Reservada" ? '<button class="btn btn-chico" data-activar="' + f.codigo + '">Activar</button>' : "") +
            '<button class="btn btn-chico btn-peligro" data-anular="' + f.codigo + '">Anular</button>'
          : "") }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Matrículas</h3>' +
      '<span class="lado-derecho">' +
      (puedeEditar ? '<button class="btn btn-primario" id="btn-nueva-mat">+ Nueva matrícula</button>' : "") +
      "</span></div>" +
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
    cont.querySelectorAll("[data-reservar]").forEach(b => b.onclick = async () => {
      const res = await Matriculas.reservar(b.dataset.reservar);
      if (res.ok) { UI.toast("Matrícula reservada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-activar]").forEach(b => b.onclick = async () => {
      const res = await Matriculas.actualizar(b.dataset.activar, { estado: "Matriculado" });
      if (res.ok) { UI.toast("Matrícula activada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-anular]").forEach(b => b.onclick = async () => {
      UI.confirmar("Anular matrícula", "¿Confirma anular la matrícula <strong>" + UI.esc(b.dataset.anular) + "</strong>? Se liberará la vacante del turno. Acción irreversible.", async () => {
        const res = await Matriculas.anular(b.dataset.anular);
        if (res.ok) { UI.toast("Matrícula anulada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
    cont.querySelectorAll("[data-conformidad]").forEach(b => b.onclick = async () => {
      UI.confirmar("Conformidad final", "Voucher y foto aprobados. ¿Confirmar la matrícula <strong>" + UI.esc(b.dataset.conformidad) + "</strong>? Pasará a estado Matriculado (Paso 4).", async () => {
        const res = await Matriculas.darConformidad(b.dataset.conformidad);
        if (res.ok) { UI.toast("Matrícula confirmada: " + b.dataset.conformidad, "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      });
    });
  },

  /* ===== formulario nueva matrícula ===== */

  /* RI Art. 38: reservas/licencias consecutivas que arrastra el estudiante
     (misma lógica que el backend — informativo, el gate real está en /reservar) */
  reservasConsecutivas(m) {
    const todas = Store.buscar("matriculas", x => x.estudiante === m.estudiante);
    const ordenadas = todas.sort((a, b) => (a.semestre || "").localeCompare(b.semestre || ""));
    let n = 0;
    for (let i = ordenadas.length - 1; i >= 0; i--) {
      const x = ordenadas[i];
      if (x.estado === "Reservada") n++;
      else if (x.estado === "Matriculado" || x.estado === "Anulada") break;
    }
    return n;
  },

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
      '<div class="campo"><label>Tipo de matrícula</label><select name="tipo">' + UI.opciones("tiposMatricula", prop.tipo) + "</select></div>" +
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

  async guardar(dlg) {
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
    const res = await Matriculas.registrar(datos);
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
          ["Guardar", "btn-primario", async () => {
            const datos = UI.leerFormulario(dlg);
            const res = await Matriculas.actualizar(m.codigo, datos);
            if (UI.errores(res)) { UI.cerrarModal(); UI.toast("Matrícula actualizada", "ok"); Router.refrescar(); }
            else dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }]
        ]
      });
    dlg.querySelectorAll('[name="semestre"], [name="estudiante"]').forEach(el => el.closest(".campo")?.remove());
  },

  /* ===== PORTAL DEL ESTUDIANTE (Portal Matrícula 2.0 — Cero Filas) ===== */
  renderEstudiante(cont) {
    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const codEst = VistaDashboard._estudianteDelUsuario();
    if (!codEst) {
      cont.innerHTML = '<div class="tarjeta"><p>No se encontró su ficha de estudiante. Contacte a Secretaría.</p></div>';
      return;
    }
    const m = Matriculas.deEstudiante(codEst, semCod);
    const enTramite = m && m.estado === "En trámite";
    const historial = Store.buscar("matriculas", x => x.estudiante === codEst).sort((a, b) => b.codigo.localeCompare(a.codigo));
    const miCarne = Tramites.carnéDe(codEst, semCod);

    let cuerpo = "";
    /* el panel de documentos (voucher + foto) SIEMPRE está disponible,
       incluso con matrícula ya confirmada (reemplace de voucher/foto en cualquier etapa) */
    const panelDocs = this._panelDocumentos(codEst, semCod);
    if (!m) {
      /* Paso 2 (inicio): sin trámite ni matrícula → botón para iniciar */
      cuerpo =
        '<div class="tarjeta"><h3>Mi matrícula ' + UI.esc(semCod) + "</h3>" +
        '<p class="mudo">Aún no tiene matrícula en el semestre activo. Inicie su trámite de matrícula desde aquí; luego suba su voucher de pago y su fotografía.</p>' +
        '<button class="btn btn-primario" id="btn-iniciar-tramite">+ Iniciar trámite de matrícula</button></div>';
    } else if (enTramite) {
      /* Paso 2/3: trámite en curso → panel de documentos */
      cuerpo =
        '<div class="tarjeta"><h3>Mi trámite de matrícula ' + UI.esc(semCod) + "</h3>" +
        '<div class="fila esp-mb">' +
        '<span class="chip chip-ambar">' + UI.esc(m.estado) + "</span>" +
        "<strong>" + UI.esc(UI.ref("carreras", m.carrera)) + "</strong> · " + UI.esc(UI.ref("ciclos", m.ciclo)) +
        " · Turno " + UI.esc(UI.ref("turnos", m.turno)) + " · " + UI.esc(UI.ref("tiposMatricula", m.tipo)) +
        "</div>" +
        '<p class="mudo">Suba sus documentos y espere la validación: <strong>Tesorería</strong> valida el voucher y <strong>Secretaría</strong> la foto. Con ambos aprobados se generará su Ficha de Matrícula.</p>' +
        panelDocs +
        "</div>";
    } else {
      /* Paso 4: matriculado / reservada — ficha + documentos reemplazables */
      cuerpo =
        '<div class="tarjeta"><h3>Mi matrícula ' + UI.esc(semCod) + "</h3>" +
        '<div class="fila esp-mb">' +
        '<span class="chip chip-verde">' + UI.esc(m.estado) + "</span>" +
        "<strong>" + UI.esc(UI.ref("carreras", m.carrera)) + "</strong> · " + UI.esc(UI.ref("ciclos", m.ciclo)) +
        " · Turno " + UI.esc(UI.ref("turnos", m.turno)) + " · " + UI.esc(UI.ref("tiposMatricula", m.tipo)) +
        "</div>" +
        (m.observacionesCursos ? '<p class="peq mudo">Observaciones: ' + UI.esc(m.observacionesCursos) + "</p>" : "") +
        '<div class="fila"><button class="btn btn-primario" id="btn-mi-ficha">Ver Ficha de Matrícula</button>' +
        '<button class="btn" id="btn-mi-constancia">Constancia de Matrícula</button>' +
        (miCarne ? '<button class="btn" id="btn-mi-carne">Mi Carné de Medio Pasaje</button>' : "") +
        "</div></div>";
    }

    cont.innerHTML =
      cuerpo +
      /* panel de documentos SIEMPRE al final, también cuando no hay matrícula
         (foto del carné puede cargarse antes de iniciar el trámite) */
      '<div class="tarjeta"><h3>Mis documentos</h3>' +
      '<p class="peq mudo">Voucher de matrícula y fotografía para el carné. Secretaría revisa la foto; Tesorería el voucher.</p>' +
      panelDocs +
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

    const btnIniciar = document.getElementById("btn-iniciar-tramite");
    if (btnIniciar) btnIniciar.onclick = () => this.formularioIniciarTramite(codEst, semCod);

    const btnVoucher = document.getElementById("btn-subir-voucher");
    if (btnVoucher) btnVoucher.onclick = () => document.getElementById("file-voucher").click();
    const fileVoucher = document.getElementById("file-voucher");
    if (fileVoucher) fileVoucher.onchange = e => this._leerVoucher(e.target, codEst);

    const btnFoto = document.getElementById("btn-subir-foto");
    if (btnFoto) btnFoto.onclick = () => document.getElementById("file-foto").click();
    const fileFoto = document.getElementById("file-foto");
    if (fileFoto) fileFoto.onchange = e => this._leerFoto(e.target, codEst);
  },

  /* panel de documentos (voucher + foto): compartido por todas las etapas */
  _panelDocumentos(codEst, semCod) {
    const m = Matriculas.deEstudiante(codEst, semCod);
    const pago = Pagos.pagoMatricula(codEst, semCod);
    return '<div class="grilla-2">' +
      /* voucher */
      '<div class="tarjeta tarjeta-doc">' +
      "<h4>Voucher de pago</h4>" +
      this._chipDocumento(pago ? pago.voucherEstado : "Sin voucher", pago ? pago.motivoRechazo : "") +
      (pago && pago.voucher ? '<div class="doc-preview">' + (pago.voucher.startsWith("data:image") ? '<img src="' + pago.voucher + '" alt="voucher">' : '<span class="peq">📄 PDF adjunto</span>') + "</div>" : "") +
      (pago && pago.voucherEstado === "Aprobado" ? '<p class="peq mudo">✓ Validado por ' + UI.esc(pago.validadoPor || "—") + " el " + UI.esc(pago.fechaValidacion || "") + "</p>" : "") +
      '<input type="file" id="file-voucher" accept="image/png,image/jpeg,application/pdf" class="oculto">' +
      '<button class="btn btn-chico" id="btn-subir-voucher">' + (pago && pago.voucher ? "Volver a subir" : "Subir voucher") + "</button>" +
      "</div>" +
      /* foto */
      '<div class="tarjeta tarjeta-doc">' +
      "<h4>Fotografía (fondo blanco)</h4>" +
      this._chipDocumento(m ? (m.fotoEstado || "Sin foto") : "Sin foto", m ? (m.motivoRechazoFoto || "") : "") +
      '<div class="doc-preview">' + (m && m.foto ? '<img src="' + m.foto + '" alt="foto">' : "") + "</div>" +
      '<input type="file" id="file-foto" accept="image/png,image/jpeg" class="oculto">' +
      '<button class="btn btn-chico" id="btn-subir-foto">' + (m && m.foto ? "Volver a subir" : "Subir foto") + "</button>" +
      (m && m.fotoEstado === "Rechazada" ? '<p class="peq alerta alerta-error">Rechazada: ' + UI.esc(m.motivoRechazoFoto || "") + ". Intentos: " + (m.reintentosFoto || 0) + "/3</p>" : "") +
      "</div>" +
      "</div>";
  },

  _chipDocumento(estado, motivo) {
    const clase = estado === "Aprobado" ? "chip-verde" : estado === "Rechazado" ? "chip-rojo" : "chip-ambar";
    return '<span class="chip ' + clase + '">' + UI.esc(estado) + "</span>" +
      (motivo ? '<p class="peq alerta alerta-error">' + UI.esc(motivo) + "</p>" : "");
  },

  /* lee el voucher (imagen o PDF) como dataURL y lo guarda */
  _leerVoucher(input, codEst) {
    const archivo = input.files && input.files[0];
    if (!archivo) return;
    if (archivo.size > 2 * 1024 * 1024) { UI.toast("El voucher excede 2 MB", "error"); return; }
    const lector = new FileReader();
    lector.onload = async ev => {
      const res = await Pagos.subirVoucher(codEst, ev.target.result);
      if (res.ok) { UI.toast("Voucher enviado a validación de Tesorería", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join("; "), "error");
    };
    lector.readAsDataURL(archivo);
  },

  /* lee la foto, la comprime a 400px y la guarda */
  _leerFoto(input, codEst) {
    const archivo = input.files && input.files[0];
    if (!archivo) return;
    const lector = new FileReader();
    lector.onload = async ev => {
      const img = new Image();
      img.onload = async () => {
        const lienzo = document.createElement("canvas");
        const ancho = 400;
        const alto = Math.round(img.height * (ancho / img.width));
        lienzo.width = ancho; lienzo.height = alto;
        const ctx = lienzo.getContext("2d");
        ctx.fillStyle = "#ffffff";
        ctx.fillRect(0, 0, ancho, alto);
        ctx.drawImage(img, 0, 0, ancho, alto);
        const res = await EstudiantesNegocio.subirFoto(codEst, lienzo.toDataURL("image/jpeg", 0.85));
        if (res.ok) { UI.toast("Foto enviada a revisión de Secretaría", "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      };
      img.onerror = () => UI.toast("No se pudo leer la imagen", "error");
      img.src = ev.target.result;
    };
    lector.readAsDataURL(archivo);
  },

  /* modal para iniciar el trámite de matrícula (Paso 2) */
  formularioIniciarTramite(codEst, semCod) {
    const prop = Matriculas.proponer(codEst);
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Semestre</label><input type="text" value="' + UI.esc(semCod) + '" disabled></div>' +
      '<div class="campo"><label>Carrera</label><select name="carrera" id="it-carrera">' + UI.opciones("carreras", prop.carrera) + "</select></div>" +
      '<div class="campo"><label>Ciclo</label><select name="ciclo" id="it-ciclo">' + UI.opciones("ciclos", prop.ciclo) + "</select></div>" +
      '<div class="campo"><label>Turno</label><select name="turno" id="it-turno">' + UI.opciones("turnos", prop.turno) + "</select></div>" +
      '<div class="campo"><label>Tipo de matrícula</label><select name="tipo">' + UI.opciones("tiposMatricula", prop.tipo) + "</select></div>" +
      '<div id="it-vacantes" class="alerta alerta-info"></div>',
      {
        titulo: "Iniciar trámite de matrícula — " + semCod,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Iniciar trámite", "btn-primario", async () => {
            const datos = {
              carrera: dlg.querySelector('[name="carrera"]').value,
              ciclo: dlg.querySelector('[name="ciclo"]').value,
              turno: dlg.querySelector('[name="turno"]').value,
              tipo: dlg.querySelector('[name="tipo"]').value
            };
            const res = await Matriculas.iniciarTramite(codEst, datos);
            if (res.ok) { UI.cerrarModal(); UI.toast("Trámite iniciado: " + res.registro.codigo, "ok"); Router.refrescar(); }
            else UI.toast(res.errores.join("; "), "error");
          }]
        ]
      });
    const actualizarVacantes = () => {
      const carrera = dlg.querySelector('[name="carrera"]').value;
      const turno = dlg.querySelector('[name="turno"]').value;
      dlg.querySelector("#it-vacantes").innerHTML =
        "Vacantes en <strong>" + UI.esc(UI.ref("carreras", carrera)) + " — " + UI.esc(UI.ref("turnos", turno)) + "</strong>: " +
        "<strong>" + Matriculas.restantes(carrera, turno, semCod) + "</strong> disponibles";
    };
    dlg.querySelector("#it-carrera").onchange = actualizarVacantes;
    dlg.querySelector("#it-turno").onchange = actualizarVacantes;
    actualizarVacantes();
  }
};
