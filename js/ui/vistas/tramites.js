/* tramites.js — vista de trámites (Módulo M4): carné medio pasaje, cambio de turno, mesa de partes */
"use strict";

const VistaTramites = {
  render(cont, params) {
    if (Sesion.esRol("Estudiante")) return this.renderEstudiante(cont);
    this.renderMesaPartes(cont);
  },

  /* ===== MESA DE PARTES (personal) ===== */
  renderMesaPartes(cont) {
    const puedeGestionar = Sesion.puedeGestionarTramites();
    const filtroEstado = this._fEstado || "";
    const filtroTipo = this._fTipo || "";
    let lista = Store.leer("tramites").sort((a, b) => (b.fechaSolicitud || "").localeCompare(a.fechaSolicitud || ""));
    lista = Sesion.filtrarPorCarreraTramite(lista);
    if (filtroEstado) lista = lista.filter(t => t.estado === filtroEstado);
    if (filtroTipo) lista = lista.filter(t => t.tipo === filtroTipo);

    const pendientes = Store.leer("tramites").filter(t => t.estado === "Pendiente").length;

    const columnas = [
      { et: "N°", val: f => UI.esc(f.codigo) },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Semestre", val: f => UI.esc(f.semestre) },
      { et: "Detalle", val: f => this.detalleCorto(f) },
      { et: "Fecha", val: f => UI.esc(f.fechaSolicitud) },
      { et: "Estado", val: f => UI.chipEstado(f.estado) },
      { et: "Acciones", cls: "acciones", val: f => this.acciones(f) }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Mesa de Trámites</h3>' +
      '<span class="lado-derecho">' +
      (puedeGestionar ? '<button class="btn btn-primario" id="btn-nuevo-tram">+ Nuevo trámite</button>' : "") +
      "</span></div>" +
      (pendientes ? '<div class="alerta alerta-info">' + pendientes + " trámite(s) pendiente(s) de revisión</div>" : "") +
      '<div class="filtros">' +
      '<div class="campo"><label>Estado</label><select id="f-estado"><option value="">Todos</option>' +
      UI.opcionesLista(Object.keys(ESTADOS_TRAMITE_COLOR), filtroEstado) + "</select></div>" +
      '<div class="campo"><label>Tipo</label><select id="f-tipo"><option value="">Todos</option>' +
      UI.opcionesLista(Object.keys(REQUISITOS_TRAMITE), filtroTipo) + "</select></div>" +
      "</div>" +
      UI.tabla({ columnas, filas: lista, vacio: "No hay trámites registrados" }) +
      "</div>";

    document.getElementById("f-estado").onchange = e => { this._fEstado = e.target.value; Router.refrescar(); };
    document.getElementById("f-tipo").onchange = e => { this._fTipo = e.target.value; Router.refrescar(); };
    const btnTram = document.getElementById("btn-nuevo-tram");
    if (btnTram) btnTram.onclick = () => this.formularioNuevo(null);

    cont.querySelectorAll("[data-ver]").forEach(b => b.onclick = () => this.ver(Store.obtener("tramites", b.dataset.ver)));
    cont.querySelectorAll("[data-carne]").forEach(b => b.onclick = () => Documentos.carne(b.dataset.carne));
    cont.querySelectorAll("[data-avanzar]").forEach(b => b.onclick = () => this.avanzar(Store.obtener("tramites", b.dataset.avanzar)));
    cont.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = () => this.rechazar(Store.obtener("tramites", b.dataset.rechazar)));
    cont.querySelectorAll("[data-doc]").forEach(b => b.onclick = () => this.documento(Store.obtener("tramites", b.dataset.doc)));
    cont.querySelectorAll("[data-entregar]").forEach(b => b.onclick = () => {
      const res = Tramites.actualizarEstado(b.dataset.entregar, "Listo para recojo");
      if (res.ok) { UI.toast("Trámite listo para recojo", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = () => {
      UI.confirmar("Eliminar trámite", "¿Confirma eliminar este trámite?", () => {
        const res = Tramites.eliminar(b.dataset.eliminar);
        if (res.ok) { UI.toast("Trámite eliminado", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
  },

  detalleCorto(t) {
    const d = t.datos || {};
    if (t.tipo === "Cambio de Turno") return UI.ref("turnos", d.turnoActual) + " → " + UI.ref("turnos", d.turnoDeseado);
    if (t.tipo === "Carné de Medio Pasaje") return d.tipoEmision || "Nueva";
    return d.detalle || "—";
  },

  acciones(t) {
    if (!Sesion.puedeGestionarTramites()) {
      /* Jefe de Departamento Académico: solo ver y ver carné emitido */
      let soloVer = '<button class="btn btn-chico" data-ver="' + t.codigo + '">Ver</button> ';
      if (t.tipo === "Carné de Medio Pasaje") {
        const car = Store.buscar("carnes", c => c.tramite === t.codigo)[0];
        if (car) soloVer += '<button class="btn btn-chico" data-carne="' + car.codigo + '">Carné</button>';
      }
      return soloVer;
    }
    let html = '<button class="btn btn-chico" data-ver="' + t.codigo + '">Ver</button> ';
    if (t.estado === "Pendiente") html += '<button class="btn btn-chico" data-avanzar="' + t.codigo + '">Revisar</button> ';
    if (["Pendiente", "En proceso"].includes(t.estado))
      html += '<button class="btn btn-chico btn-exito" data-doc="' + t.codigo + '">Aprobar</button> ' +
              '<button class="btn btn-chico btn-peligro" data-rechazar="' + t.codigo + '">Rechazar</button> ';
    if (t.estado === "Aprobado")
      html += '<button class="btn btn-chico btn-exito" data-entregar="' + t.codigo + '">Listo p/ recojo</button> ';
    if (t.estado === "Aprobado" && t.tipo === "Carné de Medio Pasaje") {
      const car = Store.buscar("carnes", c => c.tramite === t.codigo)[0];
      if (car) html += '<button class="btn btn-chico" data-carne="' + car.codigo + '">Carné</button> ';
    }
    if (!["Aprobado", "Listo para recojo"].includes(t.estado))
      html += '<button class="btn btn-chico btn-peligro" data-eliminar="' + t.codigo + '">✕</button>';
    return html;
  },

  documento(t) {
    /* al pulsar Aprobar: según tipo de trámite */
    if (t.tipo === "Carné de Medio Pasaje") {
      const res = Tramites.actualizarEstado(t.codigo, "Aprobado");
      if (res.ok) {
        const car = Store.buscar("carnes", c => c.tramite === t.codigo)[0];
        UI.toast("Trámite aprobado y carné emitido", "ok");
        Router.refrescar();
        if (car) Documentos.carne(car.codigo);
      } else UI.toast(res.errores.join("; "), "error");
      return;
    }
    if (t.tipo === "Constancia de Matrícula") {
      const res = Tramites.actualizarEstado(t.codigo, "Aprobado");
      if (res.ok) { UI.toast("Trámite aprobado", "ok"); Router.refrescar(); Documentos.constanciaMatricula(t.estudiante, t.semestre); }
      else UI.toast(res.errores.join("; "), "error");
      return;
    }
    const res = Tramites.actualizarEstado(t.codigo, "Aprobado");
    if (res.ok) {
      UI.toast("Trámite aprobado" + (t.tipo === "Cambio de Turno" ? " — turno actualizado en la matrícula" : ""), "ok");
      Router.refrescar();
    } else UI.toast(res.errores.join("; "), "error");
  },

  avanzar(t) {
    const dlg = UI.abrirModal(
      '<p>Requisitos del trámite <strong>' + UI.esc(t.tipo) + '</strong>:</p><ul class="checklist">' +
      (REQUISITOS_TRAMITE[t.tipo] || []).map(r => "<li>☐ " + UI.esc(r) + "</li>").join("") + "</ul>" +
      '<div class="campo"><label>Observaciones de revisión (opcional)</label><textarea name="obs" rows="2"></textarea></div>',
      {
        titulo: "Revisar trámite " + t.codigo,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Marcar En proceso", "btn-primario", () => {
            const obs = dlg.querySelector('[name="obs"]').value;
            const res = Tramites.actualizarEstado(t.codigo, "En proceso", obs);
            if (res.ok) { UI.cerrarModal(); UI.toast("Trámite en proceso", "ok"); Router.refrescar(); }
            else UI.toast(res.errores.join("; "), "error");
          }]
        ]
      });
  },

  rechazar(t) {
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Motivo del rechazo (obligatorio)</label><textarea name="motivo" rows="3" required></textarea></div>',
      {
        titulo: "Rechazar trámite " + t.codigo,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Rechazar", "btn-peligro", () => {
            const motivo = dlg.querySelector('[name="motivo"]').value.trim();
            if (!motivo) { UI.toast("Indique el motivo del rechazo", "error"); return; }
            const res = Tramites.actualizarEstado(t.codigo, "Rechazado", motivo);
            if (res.ok) { UI.cerrarModal(); UI.toast("Trámite rechazado", "ok"); Router.refrescar(); }
            else UI.toast(res.errores.join("; "), "error");
          }]
        ]
      });
  },

  ver(t) {
    const d = t.datos || {};
    UI.abrirModal(
      '<div class="doc-fila"><b>N° trámite:</b><span>' + UI.esc(t.codigo) + "</span></div>" +
      '<div class="doc-fila"><b>Tipo:</b><span>' + UI.esc(t.tipo) + "</span></div>" +
      '<div class="doc-fila"><b>Estudiante:</b><span>' + UI.esc(Documentos.nombreEstudiante(t.estudiante)) + "</span></div>" +
      '<div class="doc-fila"><b>Semestre:</b><span>' + UI.esc(t.semestre) + "</span></div>" +
      '<div class="doc-fila"><b>Solicitud:</b><span>' + UI.esc(t.fechaSolicitud) + "</span></div>" +
      (t.tipo === "Cambio de Turno" ? '<div class="doc-fila"><b>Cambio:</b><span>' + UI.esc(UI.ref("turnos", d.turnoActual) + " → " + UI.ref("turnos", d.turnoDeseado)) + "</span></div>" : "") +
      '<div class="doc-fila"><b>Estado:</b><span>' + UI.chipEstado(t.estado) + "</span></div>" +
      (t.resolucion ? '<div class="doc-fila"><b>Resolución:</b><span>' + UI.esc(t.resolucion) + "</span></div>" : "") +
      (t.fechaResolucion ? '<div class="doc-fila"><b>Fecha resolución:</b><span>' + UI.esc(t.fechaResolucion) + "</span></div>" : "") +
      "<label>Requisitos del trámite</label><ul class=\"checklist\">" +
      (REQUISITOS_TRAMITE[t.tipo] || []).map(r => "<li>☐ " + UI.esc(r) + "</li>").join("") + "</ul>",
      { titulo: "Detalle del trámite", grande: true, acciones: [["Cerrar", "btn-fantasma", () => UI.cerrarModal()]] });
  },

  /* ===== formulario nuevo trámite ===== */
  formularioNuevo(codEstPre) {
    const sem = Pagos.semestreActivo();
    const tipos = Object.keys(REQUISITOS_TRAMITE);
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Tipo de trámite</label><select name="tipo" id="t-tipo">' +
      UI.opcionesLista(tipos, "Carné de Medio Pasaje") + "</select></div>" +
      '<div class="campo"><label>Estudiante</label><select name="estudiante" id="t-est">' + UI.opciones("estudiantes", codEstPre || "", true) + "</select></div>" +
      '<div id="t-extra"></div>' +
      '<div id="t-requisitos" class="alerta alerta-info"></div>',
      {
        titulo: "Nuevo trámite" + (sem ? " — semestre " + sem.nombre : ""), grande: true,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Registrar solicitud", "btn-primario", () => this.guardarNuevo(dlg)]
        ]
      });

    const refrescarExtra = () => {
      const tipo = dlg.querySelector("#t-tipo").value;
      const extra = dlg.querySelector("#t-extra");
      if (tipo === "Cambio de Turno") {
        extra.innerHTML =
          '<div class="grilla-3">' +
          '<div class="campo"><label>Turno actual</label><select name="turnoActual">' + UI.opciones("turnos", "", true) + "</select></div>" +
          '<div class="campo"><label>Turno deseado</label><select name="turnoDeseado">' + UI.opciones("turnos", "", true) + "</select></div>" +
          "</div>";
      } else if (tipo === "Carné de Medio Pasaje") {
        extra.innerHTML = '<p class="peq mudo">El sistema validará que el estudiante tenga matrícula vigente en el semestre activo.</p>';
      } else {
        extra.innerHTML = '<div class="campo"><label>Detalle / observaciones</label><textarea name="detalle" rows="2"></textarea></div>';
      }
      dlg.querySelector("#t-requisitos").innerHTML =
        "<strong>Requisitos:</strong><ul class=\"checklist\">" +
        (REQUISITOS_TRAMITE[tipo] || []).map(r => "<li>☐ " + UI.esc(r) + "</li>").join("") + "</ul>";
    };
    dlg.querySelector("#t-tipo").onchange = refrescarExtra;
    refrescarExtra();
  },

  guardarNuevo(dlg) {
    const tipo = dlg.querySelector("#t-tipo").value;
    const estudiante = dlg.querySelector("#t-est").value;
    if (!estudiante) { UI.toast("Seleccione un estudiante", "error"); return; }
    const datos = { tipo, estudiante, fechaSolicitud: hoyISO() };
    if (tipo === "Cambio de Turno") {
      const ta = dlg.querySelector('[name="turnoActual"]').value;
      const td = dlg.querySelector('[name="turnoDeseado"]').value;
      if (!ta || !td) { UI.toast("Indique turno actual y deseado", "error"); return; }
      datos.datos = { turnoActual: ta, turnoDeseado: td };
    } else {
      const det = dlg.querySelector('[name="detalle"]');
      if (det) datos.datos = { detalle: det.value };
    }
    const res = Tramites.registrar(datos);
    if (res.ok) {
      UI.cerrarModal();
      UI.toast("Trámite registrado: " + res.registro.codigo, "ok");
      Router.refrescar();
    } else UI.toast(res.errores.join(" "), "error");
  },

  /* ===== PORTAL DEL ESTUDIANTE ===== */
  renderEstudiante(cont) {
    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const codEst = VistaDashboard._estudianteDelUsuario();
    const mis = codEst ? Tramites.porEstudiante(codEst) : [];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Mis trámites</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-solicitar">+ Solicitar trámite</button></span></div>' +
      '<div class="alerta alerta-info">Trámites disponibles: <strong>Carné de Medio Pasaje</strong> (requiere matrícula vigente), <strong>Cambio de Turno</strong> (sujeto a vacantes), constancias, certificados y más.</div>' +
      UI.tabla({
        columnas: [
          { et: "N°", val: f => UI.esc(f.codigo) },
          { et: "Tipo", val: f => UI.esc(f.tipo) },
          { et: "Detalle", val: f => this.detalleCorto(f) },
          { et: "Fecha", val: f => UI.esc(f.fechaSolicitud) },
          { et: "Estado", val: f => UI.chipEstado(f.estado) },
          { et: "Resolución", val: f => UI.esc(f.resolucion || "—") },
          { et: "Acciones", cls: "acciones", val: f => {
            let h = "";
            if (f.estado === "Aprobado" && f.tipo === "Carné de Medio Pasaje") {
              const car = Store.buscar("carnes", c => c.tramite === f.codigo)[0];
              if (car) h += '<button class="btn btn-chico" data-mi-carne="' + car.codigo + '">Ver carné</button> ';
            }
            if (f.estado === "Aprobado" && f.tipo === "Constancia de Matrícula")
              h += '<button class="btn btn-chico" data-mi-cons="' + f.codigo + '">Ver constancia</button> ';
            if (!["Aprobado", "En proceso", "Listo para recojo"].includes(f.estado))
              h += '<button class="btn btn-chico btn-peligro" data-mi-del="' + f.codigo + '">Anular</button>';
            return h || "—";
          } }
        ],
        filas: mis, vacio: "Aún no ha solicitado trámites"
      }) + "</div>";

    document.getElementById("btn-solicitar").onclick = () => this.formularioNuevo(codEst);
    cont.querySelectorAll("[data-mi-carne]").forEach(b => b.onclick = () => Documentos.carne(b.dataset.miCarne));
    cont.querySelectorAll("[data-mi-cons]").forEach(b => b.onclick = () => {
      Documentos.constanciaMatricula(codEst, semCod);
    });
    cont.querySelectorAll("[data-mi-del]").forEach(b => b.onclick = () => {
      UI.confirmar("Anular solicitud", "¿Confirma anular esta solicitud?", () => {
        const res = Tramites.eliminar(b.dataset.miDel);
        if (res.ok) { UI.toast("Solicitud anulada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
  }
};
