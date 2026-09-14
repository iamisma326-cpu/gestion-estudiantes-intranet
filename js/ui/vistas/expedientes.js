/* expedientes.js — EXPEDIENTES DE EGRESADOS (2026-09-14).
   Regla de oro del sistema: un apartado por ROL con permisos distintos.
     * Secretaría/Admin ("Expedientes"): abren expedientes, ven todo, gestionan
       el catálogo de requisitos (pestaña), eliminan.
     * Tesorería ("Evaluación de expedientes"): SOLO la bandeja de requisitos
       de Pagos que le toca evaluar (voucher, no-adeudo) — no abre, no elimina.
     * Estudiante: su propio expediente con el avance de cada requisito. */

const VistaExpedientes = {
  tab: "expedientes",

  async render(cont) {
    const rol = Sesion.usuario.rol;

    if (rol === "Tesorería") {
      return this.renderBandejaTesoreria(cont);
    }
    if (rol === "Estudiante") {
      return this.renderMiExpediente(cont);
    }
    if (!Sesion.esRol("Administrador", "Secretaría")) {
      cont.innerHTML = '<div class="tarjeta"><h3>Expedientes</h3><p class="mudo">Apartado de gestión.</p></div>';
      return;
    }

    /* Secretaría / Administrador */
    const TABS = [["expedientes", "Expedientes"], ["catalogo", "Catálogo de requisitos"]];
    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Expedientes de egresados</h3></div>' +
      '<div class="tabs">' + TABS.map(([id, et]) =>
        '<button class="tab' + (this.tab === id ? " activa" : "") + '" data-tab="' + id + '">' + et + "</button>").join("") + "</div>" +
      '<div id="exp-cont"></div></div>';
    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    const div = document.getElementById("exp-cont");
    if (this.tab === "catalogo") return this.tabCatalogo(div);
    return this.tabExpedientes(div);
  },

  /* ===== Secretaría/Admin: listado de expedientes ===== */
  async tabExpedientes(div) {
    const r = await NegocioRemoto.expedientesLista();
    const lista = (r.registros || []).slice();

    div.innerHTML =
      '<p class="mudo">Cada expediente agrupa los requisitos del egresado. El estado general lo calcula el sistema: ' +
      "completo cuando todos los requisitos están validados, observado si alguno tiene observación.</p>" +
      '<div class="fila esp-mb"><button class="btn btn-primario" id="btn-abrir-exp">+ Abrir expediente</button></div>' +
      '<div id="zona-tabla"></div>';

    document.getElementById("btn-abrir-exp").onclick = () => this.abrirExpediente();

    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(f.nombre) + '<br><span class="mudo">' + UI.esc(f.dni) + " · " + UI.esc(f.carreraNombre) + "</span>" },
      { et: "Avance", val: f => f.validados + " / " + f.totalRequisitos + '<br><span class="mudo">' + f.pendientes + " pendiente(s)</span>" },
      { et: "Estado", val: f => this.chipEstado(f.estadoGeneral) },
      { et: "Apertura", val: f => UI.esc(f.fechaApertura) },
      {
        et: "Acciones", cls: "acciones", val: f =>
          '<button class="btn btn-chico" data-ver="' + UI.esc(f.codigo) + '">Ver</button>' +
          '<button class="btn btn-chico btn-peligro" data-eliminar="' + UI.esc(f.codigo) + '">Eliminar</button>'
      }
    ];
    document.getElementById("zona-tabla").innerHTML =
      UI.tabla({ columnas, filas: lista, vacio: "No hay expedientes. Use + Abrir expediente." });

    div.querySelectorAll("[data-ver]").forEach(b => b.onclick = () => location.hash = "#/expedientes/" + b.dataset.ver);
    div.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = () => {
      const cod = b.dataset.eliminar;
      UI.confirmar("Eliminar expediente", "¿Eliminar el expediente <strong>" + UI.esc(cod) + "</strong> y todos sus requisitos? Esta acción no se puede deshacer.", async () => {
        const res = await NegocioRemoto.eliminarExpediente(cod);
        if (res.ok) { UI.toast("Expediente eliminado", "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      });
    });
  },

  /* ===== Secretaría/Admin: catálogo de requisitos (CRUD genérico) ===== */
  tabCatalogo(div) {
    const lista = Store.leer("requisitosCatalogo");

    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Requisito", val: f => UI.esc(f.nombreRequisito) },
      { et: "Categoría", val: f => UI.esc(f.categoria) },
      { et: "Evalúa", val: f => UI.esc(f.rolAutorizado) },
      { et: "Activo", val: f => f.activo ? '<span class="chip chip-verde">Sí</span>' : '<span class="chip chip-rojo">No</span>' },
      {
        et: "Acciones", cls: "acciones", val: f =>
          '<button class="btn btn-chico" data-editar="' + UI.esc(f.codigo) + '">Editar</button>'
      }
    ];

    div.innerHTML =
      '<p class="mudo">El catálogo define qué evalúa cada rol: Secretaría valida los documentos del alumno; Tesorería los pagos. ' +
      "Un requisito inactivo no se pide en expedientes nuevos, pero el historial no se rompe.</p>" +
      '<div class="fila esp-mb"><button class="btn btn-primario" id="btn-nuevo-req">+ Nuevo requisito</button></div>' +
      UI.tabla({ columnas, filas: lista, vacio: "Catálogo vacío." });

    document.getElementById("btn-nuevo-req").onclick = () => this.formularioCatalogo(null);
    div.querySelectorAll("[data-editar]").forEach(b =>
      b.onclick = () => this.formularioCatalogo(Store.obtener("requisitosCatalogo", b.dataset.editar)));
  },

  formularioCatalogo(registro) {
    const esNuevo = !registro;
    const html =
      UI.formulario("requisitosCatalogo", registro || { activo: true }, { ocultar: [] }) +
      '<div id="req-err"></div>';
    const dlg = UI.abrirModal(html, {
      titulo: (esNuevo ? "Nuevo" : "Editar") + " requisito del catálogo",
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Guardar", "btn-primario", async () => {
          const datos = UI.leerFormulario(dlg);
          const res = esNuevo
            ? await Store.insertar("requisitosCatalogo", datos)
            : await Store.actualizar("requisitosCatalogo", registro.codigo, datos);
          if (UI.errores(res, document.getElementById("req-err"))) {
            UI.cerrarModal(); UI.toast("Requisito guardado", "ok"); Router.refrescar();
          }
        }]
      ]
    });
  },

  /* ===== abrir expediente (Sec/Admin) ===== */
  abrirExpediente() {
    const hoy = new Date().toISOString().slice(0, 10);
    const html =
      UI.formulario("expediente", { fechaApertura: hoy }, {}) +
      '<div id="exp-err"></div>';
    const dlg = UI.abrirModal(html, {
      titulo: "Abrir expediente de egresado",
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Abrir", "btn-primario", async () => {
          const datos = UI.leerFormulario(dlg);
          const res = await NegocioRemoto.abrirExpediente(datos);
          if (UI.errores(res, document.getElementById("exp-err"))) {
            UI.cerrarModal();
            UI.toast("Expediente " + res.registro.codigo + " abierto con " + res.registro.requisitos + " requisitos", "ok");
            Router.refrescar();
          }
        }]
      ]
    });
  },

  /* ===== Tesorería: bandeja de evaluación de Pagos ===== */
  async renderBandejaTesoreria(cont) {
    const r = await NegocioRemoto.expedientesLista();
    const lista = r.registros || [];

    /* requisitos de Pagos con trabajo pendiente para Tesorería (Pendiente u Observado) */
    const bandeja = [];
    for (const exp of lista) {
      const d = await NegocioRemoto.expedienteDetalle(exp.codigo);
      if (!d.ok) continue;
      (d.requisitos || []).forEach(rq => {
        if (rq.rolAutorizado === "Tesorería" && rq.estado !== "Validado") {
          bandeja.push({ ...exp, ...rq });
        }
      });
    }

    const columnas = [
      { et: "Expediente", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(f.nombre) + '<br><span class="mudo">' + UI.esc(f.dni) + "</span>" },
      { et: "Requisito", val: f => UI.esc(f.nombre) + '<br><span class="mudo">' + UI.esc(f.categoria) + "</span>" },
      { et: "Estado", val: f => this.chipEstado(f.estado) },
      { et: "Observación", val: f => f.observacion ? UI.esc(f.observacion) : '<span class="mudo">—</span>' },
      {
        et: "Acción", cls: "acciones", val: f =>
          '<button class="btn btn-chico btn-primario" data-evaluar="' + UI.esc(f.codigo) + '" data-rq="' + UI.esc(f.requisito) + '">Evaluar</button>'
      }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Evaluación de expedientes</h3></div>' +
      '<p class="mudo">Bandeja de pagos de expedientes: el voucher del certificado y la constancia de no adeudo ' +
      "los evalúa Tesorería. Los documentos administrativos los valida Secretaría.</p>" +
      UI.tabla({ columnas, filas: bandeja, vacio: "Sin requisitos de pago pendientes — todo validado." }) +
      "</div>";

    cont.querySelectorAll("[data-evaluar]").forEach(b =>
      b.onclick = () => this.evaluarRequisitoModal(b.dataset.evaluar, b.dataset.rq));
  },

  /* ===== Estudiante: mis expedientes (uno por carrera) ===== */
  async renderMiExpediente(cont) {
    const r = await NegocioRemoto.expedientesLista();
    const mios = r.registros || [];

    if (!mios.length) {
      cont.innerHTML =
        '<div class="tarjeta"><h3>Mi expediente</h3>' +
        '<p class="mudo">Aún no tiene un expediente abierto. Cuando el área correspondiente lo abra, aquí verá el avance de cada requisito.</p></div>';
      return;
    }

    /* tarjeta de avance por expediente */
    let tarjetas = "";
    for (const exp of mios) {
      const d = await NegocioRemoto.expedienteDetalle(exp.codigo);
      const requisitos = (d && d.requisitos) || [];
      const columnas = [
        { et: "Requisito", val: f => UI.esc(f.nombre) + '<br><span class="mudo">' + UI.esc(f.categoria) + "</span>" },
        { et: "Estado", val: f => this.chipEstado(f.estado) },
        { et: "Observación", val: f => f.observacion ? UI.esc(f.observacion) : '<span class="mudo">—</span>' }
      ];
      tarjetas +=
        '<div class="tarjeta esp-mb"><div class="fila"><h4>' + UI.esc(exp.codigo) + " · " + UI.esc(exp.carreraNombre) + "</h4>" +
        '<span class="lado-derecho">' + this.chipEstado(exp.estadoGeneral) + "</span></div>" +
        "<p>Avance: <strong>" + exp.validados + " / " + exp.totalRequisitos + "</strong> validados" +
        (exp.pendientes ? " · " + exp.pendientes + " pendiente(s)" : "") + "</p>" +
        UI.tabla({ columnas, filas: requisitos, vacio: "Sin requisitos." }) +
        "</div>";
    }

    cont.innerHTML = tarjetas;
  },

  /* ===== modal de evaluación (Tesorería / Sec/Admin en detalle) ===== */
  evaluarRequisitoModal(cod, rq) {
    const html =
      '<div class="campo"><label>Decisión *</label>' +
      '<select id="ev-estado"><option value="Validado">Validado — cumple</option><option value="Observado">Observado — falta algo</option></select></div>' +
      '<div class="campo"><label>Observación (obligatoria si observa)</label>' +
      '<textarea id="ev-obs" rows="3" placeholder="Ej.: falta enviar el voucher del último mes por correo"></textarea></div>' +
      '<div id="ev-err"></div>';
    const dlg = UI.abrirModal(html, {
      titulo: "Evaluar " + rq + " del expediente " + cod,
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Guardar evaluación", "btn-primario", async () => {
          const estado = document.getElementById("ev-estado").value;
          const observacion = document.getElementById("ev-obs").value;
          const res = await NegocioRemoto.evaluarRequisito(cod, rq, { estado, observacion });
          if (UI.errores(res, document.getElementById("ev-err"))) {
            UI.cerrarModal();
            UI.toast("Requisito " + estado.toLowerCase() + " — expediente " + (res.registro ? res.registro.estadoGeneral : ""), "ok");
            Router.refrescar();
          }
        }]
      ]
    });
    return dlg;
  },

  chipEstado(e) {
    const mapa = {
      "Pendiente": "chip-ambar", "En revisión": "chip-azul",
      "Observado": "chip-rojo", "Completo": "chip-verde", "Validado": "chip-verde"
    };
    return '<span class="chip ' + (mapa[e] || "chip") + '">' + UI.esc(e) + "</span>";
  }
};

/* ===== detalle por hash #/expedientes/{cod} (Sec/Admin/Tes) ===== */
const VistaExpedienteDetalle = {
  async render(cont, params) {
    const cod = params[0] || "";
    const r = await NegocioRemoto.expedienteDetalle(cod);
    if (!r.ok) {
      cont.innerHTML = '<div class="tarjeta"><h3>Expediente</h3><p class="mudo">' + UI.esc((r.errores || ["No encontrado"]).join("; ")) + "</p></div>";
      return;
    }
    const exp = r.registro;
    const requisitos = r.requisitos || [];
    const puedoEvaluar = rq => Sesion.usuario.rol === "Administrador" || Sesion.usuario.rol === rq.rolAutorizado;

    const columnas = [
      { et: "Requisito", val: f => UI.esc(f.nombre) + '<br><span class="mudo">' + UI.esc(f.categoria) + " · evalúa " + UI.esc(f.rolAutorizado) + "</span>" },
      { et: "Estado", val: f => VistaExpedientes.chipEstado(f.estado) },
      { et: "Observación", val: f => f.observacion ? UI.esc(f.observacion) : '<span class="mudo">—</span>' },
      { et: "Evaluó", val: f => f.evaluador ? UI.esc(f.evaluador) : '<span class="mudo">—</span>' },
      {
        et: "Acciones", cls: "acciones", val: f => {
          if (!puedoEvaluar(f)) return '<span class="mudo">Rol ' + UI.esc(f.rolAutorizado) + "</span>";
          if (f.estado === "Validado") return '<button class="btn btn-chico" data-reabrir="' + UI.esc(f.requisito) + '">Reabrir</button>';
          return '<button class="btn btn-chico btn-primario" data-evaluar="' + UI.esc(f.requisito) + '">Evaluar</button>';
        }
      }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>' + UI.esc(exp.codigo) + " — " + UI.esc(exp.nombre) + "</h3>" +
      '<span class="lado-derecho">' + VistaExpedientes.chipEstado(exp.estadoGeneral) + "</span></div>" +
      '<p class="mudo">' + UI.esc(exp.dni) + " · " + UI.esc(exp.carreraNombre) + " · abierto " + UI.esc(exp.fechaApertura) + "</p>" +
      "<p>Avance: <strong>" + exp.validados + " / " + exp.totalRequisitos + "</strong> validados" +
      (exp.pendientes ? " · " + exp.pendientes + " pendiente(s)" : "") + "</p>" +
      UI.tabla({ columnas, filas: requisitos, vacio: "Sin requisitos." }) +
      "</div>";

    cont.querySelectorAll("[data-evaluar]").forEach(b =>
      b.onclick = () => VistaExpedientes.evaluarRequisitoModal(cod, b.dataset.evaluar));
    cont.querySelectorAll("[data-reabrir]").forEach(b =>
      b.onclick = async () => {
        const res = await NegocioRemoto.reabrirRequisito(cod, b.dataset.reabrir);
        if (res.ok) { UI.toast("Requisito vuelto a Pendiente", "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      });
  }
};
