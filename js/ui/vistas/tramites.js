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
    if (filtroEstado === "Vencidos") lista = lista.filter(t => t.vencido);
    else if (filtroEstado) lista = lista.filter(t => t.estado === filtroEstado);
    if (filtroTipo) lista = lista.filter(t => t.tipo === filtroTipo);

    const pendientes = Store.leer("tramites").filter(t => t.estado === "Pendiente").length;

    const columnas = [
      { et: "N°", val: f => UI.esc(f.codigo) },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Semestre", val: f => UI.esc(f.semestre) },
      { et: "Detalle", val: f => this.detalleCorto(f) },
      { et: "TUPA", val: f => this.fichaCorta(f) },
      { et: "Fecha", val: f => UI.esc(f.fechaSolicitud) },
      { et: "Plazo", val: f => this.plazoChip(f) },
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
      UI.opcionesLista(Object.keys(ESTADOS_TRAMITE_COLOR).concat(filtroEstado === "Vencidos" ? ["Vencidos"] : []), filtroEstado === "Vencidos" ? "Vencidos" : filtroEstado) + "</select></div>" +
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
    cont.querySelectorAll("[data-entregar]").forEach(b => b.onclick = async () => {
      const res = await Tramites.actualizarEstado(b.dataset.entregar, "Listo para recojo");
      if (res.ok) { UI.toast("Trámite listo para recojo", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    });
    cont.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = async () => {
      UI.confirmar("Eliminar trámite", "¿Confirma eliminar este trámite?", async () => {
        const res = await Tramites.eliminar(b.dataset.eliminar);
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

  /* ficha TUPA compacta: código TUPA + precio del derecho de pago */
  fichaCorta(t) {
    const parts = [];
    if (t.codigoTupa) parts.push(UI.esc(t.codigoTupa));
    if (t.precio != null) parts.push("S/ " + Number(t.precio).toFixed(2));
    return parts.length ? parts.join(" · ") : "—";
  },

  /* ficha TUPA completa para el modal de detalle */
  fichaTUPA(t) {
    const filas = [];
    if (t.codigoTupa) filas.push("Cód. TUPA " + UI.esc(t.codigoTupa));
    if (t.categoria) filas.push(UI.esc(t.categoria));
    if (t.precio != null) filas.push("<strong>S/ " + Number(t.precio).toFixed(2) + "</strong>" + (t.precioNombre ? " — " + UI.esc(t.precioNombre) : ""));
    if (t.plazoDias) filas.push(UI.esc(t.plazoDias + " días hábiles"));
    if (t.autoridad) filas.push(UI.esc(t.autoridad));
    if (t.fechaLimite) filas.push("Límite " + UI.esc(t.fechaLimite));
    return filas.length ? filas.join(" · ") : "—";
  },

  /* plazo TUPA: fecha límite con días hábiles restantes; rojo si venció */
  plazoChip(t) {
    if (!t.fechaLimite) return t.plazoDias ? UI.esc(t.plazoDias + " días") : "—";
    const vencio = t.vencido;
    const dias = t.diasRestantes;
    const texto = vencio
      ? "Venció hace " + Math.abs(dias || 0) + " d"
      : (dias === 0 ? "Vence hoy" : "Quedan " + dias + " d");
    const chip = vencio ? "chip-rojo" : (dias !== null && dias <= 5 ? "chip-ambar" : "chip-azul");
    return '<span class="chip ' + chip + '">' + UI.esc(UI.esc(t.fechaLimite) + " · " + texto) + "</span>";
  },

  acciones(t) {
    if (!Sesion.puedeGestionarTramites()) return "—";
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

  async documento(t) {
    /* al pulsar Aprobar: según tipo de trámite */
    if (t.tipo === "Carné de Medio Pasaje") {
      const res = await Tramites.actualizarEstado(t.codigo, "Aprobado");
      if (res.ok) {
        const car = Store.buscar("carnes", c => c.tramite === t.codigo)[0];
        UI.toast("Trámite aprobado y carné emitido", "ok");
        Router.refrescar();
        if (car) Documentos.carne(car.codigo);
      } else UI.toast(res.errores.join("; "), "error");
      return;
    }
    if (t.tipo === "Constancia de Matrícula") {
      const res = await Tramites.actualizarEstado(t.codigo, "Aprobado");
      if (res.ok) { UI.toast("Trámite aprobado", "ok"); Router.refrescar(); Documentos.constanciaMatricula(t.estudiante, t.semestre); }
      else UI.toast(res.errores.join("; "), "error");
      return;
    }
    const res = await Tramites.actualizarEstado(t.codigo, "Aprobado");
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
          ["Marcar En proceso", "btn-primario", async () => {
            const obs = dlg.querySelector('[name="obs"]').value;
            const res = await Tramites.actualizarEstado(t.codigo, "En proceso", obs);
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
          ["Rechazar", "btn-peligro", async () => {
            const motivo = dlg.querySelector('[name="motivo"]').value.trim();
            if (!motivo) { UI.toast("Indique el motivo del rechazo", "error"); return; }
            const res = await Tramites.actualizarEstado(t.codigo, "Rechazado", motivo);
            if (res.ok) { UI.cerrarModal(); UI.toast("Trámite rechazado", "ok"); Router.refrescar(); }
            else UI.toast(res.errores.join("; "), "error");
          }]
        ]
      });
  },

  ver(t) {
    const d = t.datos || {};
    const reqs = t.requisitos || [];
    const filasReq = reqs.map((r, i) => {
      const estado = !r.entregado ? '<span class="chip chip-ambar">Sin entregar</span>'
        : r.validado ? '<span class="chip chip-verde">Validado</span>'
        : '<span class="chip chip-azul">Por validar</span>' + (r.observacion ? '<p class="peq alerta alerta-error">' + UI.esc(r.observacion) + "</p>" : "");
      const vista = r.archivo
        ? (r.tipoArchivo === "application/pdf"
            ? '<span class="peq">📄 ' + UI.esc(r.nombreArchivo || "documento.pdf") + "</span>"
            : '<img class="doc-mini" src="' + r.archivo + '" alt="requisito">')
        : "—";
      const acciones = r.entregado && ["Pendiente", "En proceso"].includes(t.estado)
        ? '<button class="btn btn-chico" data-req-ok="' + i + '">Validar</button> ' +
          '<button class="btn btn-chico btn-peligro" data-req-obs="' + i + '">Observar</button>'
        : "—";
      return "<tr><td>" + UI.esc(r.nombre) + "</td><td>" + vista + "</td><td>" + estado + "</td><td class=\"acciones\">" + acciones + "</td></tr>";
    }).join("");
    const tablaReq = reqs.length
      ? '<label>Requisitos del trámite</label><table class="tabla"><thead><tr><th>Requisito</th><th>Archivo</th><th>Estado</th><th>Acciones</th></tr></thead><tbody>' + filasReq + "</tbody></table>"
      : "<label>Requisitos del trámite</label><ul class=\"checklist\">" +
        (REQUISITOS_TRAMITE[t.tipo] || []).map(r => "<li>☐ " + UI.esc(r) + "</li>").join("") + "</ul>";

    UI.abrirModal(
      '<div class="doc-fila"><b>N° trámite:</b><span>' + UI.esc(t.codigo) + "</span></div>" +
      '<div class="doc-fila"><b>Tipo:</b><span>' + UI.esc(t.tipo) + "</span></div>" +
      '<div class="doc-fila"><b>Estudiante:</b><span>' + UI.esc(Documentos.nombreEstudiante(t.estudiante)) + "</span></div>" +
      '<div class="doc-fila"><b>Semestre:</b><span>' + UI.esc(t.semestre) + "</span></div>" +
      '<div class="doc-fila"><b>Solicitud:</b><span>' + UI.esc(t.fechaSolicitud) + "</span></div>" +
      (t.tipo === "Cambio de Turno" ? '<div class="doc-fila"><b>Cambio:</b><span>' + UI.esc(UI.ref("turnos", d.turnoActual) + " → " + UI.ref("turnos", d.turnoDeseado)) + "</span></div>" : "") +
      '<div class="doc-fila"><b>Estado:</b><span>' + UI.chipEstado(t.estado) + "</span></div>" +
      '<div class="doc-fila"><b>Ficha TUPA:</b><span>' + this.fichaTUPA(t) + "</span></div>" +
      (t.resolucion ? '<div class="doc-fila"><b>Resolución:</b><span>' + UI.esc(t.resolucion) + "</span></div>" : "") +
      (t.fechaResolucion ? '<div class="doc-fila"><b>Fecha resolución:</b><span>' + UI.esc(t.fechaResolucion) + "</span></div>" : "") +
      tablaReq,
      { titulo: "Detalle del trámite", grande: true, acciones: [["Cerrar", "btn-fantasma", () => UI.cerrarModal()]] });

    /* validación/observación de requisitos por Secretaría */
    const pedirObservacion = async (i, req) => {
      const texto = prompt("Observación del requisito «" + req.nombre + "»:", "Documento ilegible");
      if (texto === null) return;
      const res = await RequisitoDocs.validar(t.codigo, i, false, texto);
      if (res.ok) { UI.toast("Requisito observado", "ok"); UI.cerrarModal(); this.ver(Store.obtener("tramites", t.codigo)); }
      else UI.toast(res.errores.join("; "), "error");
    };
    document.querySelectorAll("[data-req-ok]").forEach(b => b.onclick = async () => {
      const res = await RequisitoDocs.validar(t.codigo, Number(b.dataset.reqOk), true);
      if (res.ok) { UI.toast("Requisito validado", "ok"); UI.cerrarModal(); this.ver(Store.obtener("tramites", t.codigo)); }
    });
    document.querySelectorAll("[data-req-obs]").forEach(b => b.onclick = () => {
      pedirObservacion(Number(b.dataset.reqObs), (t.requisitos || [])[Number(b.dataset.reqObs)]);
    });
  },

  /* ===== formulario nuevo trámite ===== */
  formularioNuevo(codEstPre) {
    const sem = Pagos.semestreActivo();
    const esEstudiante = Sesion.esRol("Estudiante");
    /* para el estudiante logueado, el trámite es siempre suyo (sin selector) */
    const campoEstudiante = esEstudiante
      ? '<div class="campo"><label>Solicitante</label><input type="text" value="' +
        UI.esc(Sesion.usuario.nombre + " (" + (codEstPre || "—") + ")") + '" disabled></div>'
      : '<div class="campo"><label>Estudiante</label><select name="estudiante" id="t-est">' + UI.opciones("estudiantes", codEstPre || "", true) + "</select></div>";
    const tipos = Object.keys(REQUISITOS_TRAMITE);
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Tipo de trámite</label><select name="tipo" id="t-tipo">' +
      UI.opcionesLista(tipos, "Carné de Medio Pasaje") + "</select></div>" +
      campoEstudiante +
      '<div id="t-extra"></div>' +
      '<div id="t-requisitos"></div>',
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
      const requisitos = dlg.querySelector("#t-requisitos");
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
      /* requisitos con botón de subida directo en el formulario (según el tipo) */
      const reqs = (REQUISITOS_TRAMITE[tipo] || []);
      requisitos.innerHTML =
        "<strong>Requisitos (adjunte los archivos):</strong>" +
        reqs.map((r, i) => {
          const regla = RequisitoDocs.reglas[r] || {};
          const nota = regla.pdfObligatorio ? ' <span class="chip chip-rojo">PDF obligatorio</span>' : "";
          const acepta = regla.pdfObligatorio ? "application/pdf" : "image/png,image/jpeg,application/pdf";
          return '<div class="fila esp-mb" style="align-items:center">' +
            '<span style="min-width:220px">' + UI.esc(r) + nota + "</span>" +
            '<input type="file" id="t-req-file-' + i + '" accept="' + acepta + '" class="oculto" data-req-idx="' + i + '">' +
            '<button type="button" class="btn btn-chico" data-t-req="' + i + '">Adjuntar</button>' +
            '<span class="peq mudo" id="t-req-nombre-' + i + '">Sin archivo</span>' +
            "</div>";
        }).join("") +
        '<p class="peq mudo">Formatos: PDF' + (regla_pdf(tipo) ? "" : " o imagen (JPG/PNG)") + " · máx. 2 MB por archivo.</p>";

      /* bind de cada botón Adjuntar */
      dlg.querySelectorAll("[data-t-req]").forEach(b => b.onclick = () => {
        const i = Number(b.dataset.tReq);
        const input = dlg.querySelector("#t-req-file-" + i);
        input.onchange = () => {
          const archivo = input.files && input.files[0];
          if (!archivo) return;
          dlg.querySelector("#t-req-nombre-" + i).textContent = "📎 " + archivo.name;
          input.dataset.nombre = archivo.name;
        };
        input.click();
      });
    };
    dlg.querySelector("#t-tipo").onchange = refrescarExtra;
    refrescarExtra();

    function regla_pdf(tipo) {
      /* ¿algún requisito de este tipo exige PDF? (para el texto de formatos) */
      return (REQUISITOS_TRAMITE[tipo] || []).some(r => (RequisitoDocs.reglas[r] || {}).pdfObligatorio);
    }
  },

  async guardarNuevo(dlg) {
    const tipo = dlg.querySelector("#t-tipo").value;
    /* estudiante logueado: siempre él mismo; personal: por selector */
    const esEstudiante = Sesion.esRol("Estudiante");
    const estudiante = esEstudiante ? VistaDashboard._estudianteDelUsuario() : dlg.querySelector("#t-est").value;
    if (!estudiante) { UI.toast(esEstudiante ? "No se encontró su ficha de estudiante" : "Seleccione un estudiante", "error"); return; }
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
    /* archivos adjuntados en el formulario (para inyectarlos tras crear el trámite) */
    const adjuntos = [];
    dlg.querySelectorAll("input[type=file][data-req-idx]").forEach(input => {
      if (input.files && input.files[0]) {
        adjuntos.push({ idx: Number(input.dataset.reqIdx), file: input.files[0] });
      }
    });
    if (adjuntos.length) {
      /* validar formato ANTES de registrar (no crear trámite si un PDF obligatorio viene como imagen) */
      for (const a of adjuntos) {
        const reqs = REQUISITOS_TRAMITE[tipo] || [];
        const v = RequisitoDocs.valida(reqs[a.idx], a.file.type || "application/pdf");
        if (!v.ok) { UI.toast(v.error, "error"); return; }
      }
    }
    const res = await Tramites.registrar(datos);
    if (res.ok) {
      /* inyectar los adjuntos en los requisitos del trámite recién creado */
      let pend = adjuntos.length;
      const terminar = () => {
        UI.cerrarModal();
        UI.toast("Trámite registrado: " + res.registro.codigo + (adjuntos.length ? " con " + adjuntos.length + " archivo(s)" : ""), "ok");
        Router.refrescar();
      };
      if (!pend) return terminar();
      adjuntos.forEach(async a => {
        const lector = new FileReader();
        lector.onload = async ev => {
          await RequisitoDocs.subir(res.registro.codigo, a.idx, ev.target.result, a.file.type || "application/pdf", a.file.name);
          pend--;
          if (!pend) terminar();
        };
        lector.readAsDataURL(a.file);
      });
    } else UI.toast(res.errores.join(" "), "error");
  },

  /* ===== PORTAL DEL ESTUDIANTE ===== */
  renderEstudiante(cont) {
    const sem = Pagos.semestreActivo();
    const semCod = sem ? sem.codigo : "";
    const codEst = VistaDashboard._estudianteDelUsuario();
    const mis = codEst ? Tramites.porEstudiante(codEst) : [];
    const vencidos = mis.filter(t => t.vencido && ["Pendiente", "En proceso"].includes(t.estado));

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Mis trámites</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-solicitar">+ Solicitar trámite</button></span></div>' +
      '<div class="alerta alerta-info">Trámites disponibles: <strong>Carné de Medio Pasaje</strong> (requiere matrícula vigente), <strong>Cambio de Turno</strong> (sujeto a vacantes), <strong>Constancia de Matrícula</strong> y <strong>Duplicado de Carné</strong>.</div>' +
      (vencidos.length
        ? '<div class="alerta alerta-error">Tiene ' + vencidos.length + " trámite(s) con plazo TUPA vencido: " +
          vencidos.map(v => UI.esc(v.codigo)).join(", ") + ". Acérquese a Secretaría Académica.</div>"
        : "") +
      UI.tabla({
        columnas: [
          { et: "N°", val: f => UI.esc(f.codigo) },
          { et: "Tipo", val: f => UI.esc(f.tipo) },
          { et: "Detalle", val: f => this.detalleCorto(f) },
          { et: "Costo (TUPA)", val: f => f.precio != null ? "S/ " + Number(f.precio).toFixed(2) : "—" },
          { et: "Fecha", val: f => UI.esc(f.fechaSolicitud) },
          { et: "Plazo", val: f => this.plazoChip(f) },
          { et: "Estado", val: f => UI.chipEstado(f.estado) },
          { et: "Resolución", val: f => UI.esc(f.resolucion || "—") },
          { et: "Acciones", cls: "acciones", val: f => {
            let h = "";
            if (["Pendiente", "En proceso", "Aprobado", "Listo para recojo"].includes(f.estado))
              h += '<button class="btn btn-chico" data-mi-requisitos="' + f.codigo + '">Requisitos</button> ';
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
    cont.querySelectorAll("[data-mi-del]").forEach(b => b.onclick = async () => {
      UI.confirmar("Anular solicitud", "¿Confirma anular esta solicitud?", async () => {
        const res = await Tramites.eliminar(b.dataset.miDel);
        if (res.ok) { UI.toast("Solicitud anulada", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
    cont.querySelectorAll("[data-mi-requisitos]").forEach(b => b.onclick = () => this.panelRequisitosEstudiante(b.dataset.miRequisitos, codEst));
  },

  /* panel de entrega de requisitos del estudiante (subida por requisito) */
  panelRequisitosEstudiante(codTramite, codEst) {
    const t = Store.obtener("tramites", codTramite);
    if (!t) return;
    const editable = ["Pendiente", "En proceso"].includes(t.estado);
    const reqs = t.requisitos && t.requisitos.length ? t.requisitos : RequisitoDocs.inicializar(t.tipo);
    const filas = reqs.map((r, i) => {
      const regla = RequisitoDocs.reglas[r.nombre] || {};
      const acepta = regla.pdfObligatorio ? "Solo PDF" : "Imagen o PDF";
      const estado = !r.entregado ? '<span class="chip chip-ambar">Pendiente de entrega</span>'
        : r.validado ? '<span class="chip chip-verde">Validado</span>'
        : '<span class="chip chip-azul">Entregado — por validar</span>' + (r.observacion ? '<p class="peq alerta alerta-error">' + UI.esc(r.observacion) + "</p>" : "");
      const vista = r.archivo
        ? (r.tipoArchivo === "application/pdf"
            ? '<span class="peq">📄 ' + UI.esc(r.nombreArchivo || "documento.pdf") + "</span>"
            : '<img class="doc-mini" src="' + r.archivo + '" alt="requisito">')
        : "";
      return "<tr><td>" + UI.esc(r.nombre) +
        (regla.pdfObligatorio ? ' <span class="chip chip-rojo">PDF obligatorio</span>' : "") +
        "</td><td>" + acepta + "</td><td>" + vista + "</td><td>" + estado + "</td>" +
        '<td class="acciones">' +
        '<input type="file" id="req-file-' + i + '" accept="' + (regla.pdfObligatorio ? "application/pdf" : "image/png,image/jpeg,application/pdf") + '" class="oculto">' +
        (editable ? '<button class="btn btn-chico btn-primario" data-req-subir="' + i + '">' + (r.entregado ? "Reemplazar" : "Subir archivo") + "</button>" : "—") +
        "</td></tr>";
    }).join("");

    const dlg = UI.abrirModal(
      '<p class="peq mudo">Entregue los archivos de cada requisito. ' +
      (t.tipo === "Carné de Medio Pasaje" || REQUISITOS_TRAMITE[t.tipo].includes("Copia de DNI")
        ? "La <strong>Copia de DNI</strong> debe ser un archivo <strong>PDF</strong> (obligatorio)."
        : "") + "</p>" +
      '<table class="tabla"><thead><tr><th>Requisito</th><th>Formato</th><th>Archivo</th><th>Estado</th><th>Acción</th></tr></thead><tbody>' + filas + "</tbody></table>",
      {
        titulo: "Requisitos — " + t.tipo + " (" + t.codigo + ")", grande: true,
        acciones: [["Cerrar", "btn-fantasma", () => UI.cerrarModal()]]
      });

    dlg.querySelectorAll("[data-req-subir]").forEach(b => b.onclick = async () => {
      const i = Number(b.dataset.reqSubir);
      const input = dlg.querySelector("#req-file-" + i);
      input.onchange = () => {
        const archivo = input.files && input.files[0];
        if (!archivo) return;
        const regla = RequisitoDocs.reglas[reqs[i].nombre] || { maxMB: 2 };
        if (archivo.size > regla.maxMB * 1024 * 1024) { UI.toast("El archivo excede " + regla.maxMB + " MB", "error"); return; }
        const lector = new FileReader();
        lector.onload = async ev => {
          const res = await RequisitoDocs.subir(codTramite, i, ev.target.result, archivo.type || "application/pdf", archivo.name);
          if (res.ok) { UI.toast("Archivo entregado — pendiente de validación", "ok"); UI.cerrarModal(); this.panelRequisitosEstudiante(codTramite, codEst); }
          else UI.toast(res.errores.join("; "), "error");
        };
        lector.readAsDataURL(archivo);
      };
      input.click();
    });
  }
};
