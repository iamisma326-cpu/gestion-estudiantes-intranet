/* pagos.js — vista de pagos (Módulo M5) */
"use strict";

const VistaPagos = {
  render(cont, params) {
    if (Sesion.esRol("Estudiante")) return this.renderEstudiante(cont);

    const filtroEst = this._fEst || "";
    let lista = Store.leer("pagos").sort((a, b) => b.codigo.localeCompare(a.codigo));
    if (filtroEst) lista = lista.filter(p => p.estudiante === filtroEst);

    const columnas = [
      { et: "N° recibo", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Concepto", val: f => UI.esc(UI.ref("conceptosPago", f.concepto)) },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Monto", val: f => "S/ " + Number(f.monto).toFixed(2) },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Semestre", val: f => UI.esc(f.semestre) },
      { et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico" data-recibo="' + f.codigo + '">Recibo</button> ' +
        '<button class="btn btn-chico btn-peligro" data-eliminar="' + f.codigo + '">✕</button>' }
    ];

    const total = lista.reduce((s, p) => s + Number(p.monto), 0);
    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Pagos y Recibos</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-nuevo-pago">+ Registrar pago</button></span></div>' +
      '<div class="filtros"><div class="campo"><label>Estudiante</label><select id="f-est"><option value="">Todos</option>' +
      UI.opciones("estudiantes", filtroEst) + "</select></div></div>" +
      '<p class="mudo">' + lista.length + " recibo(s) — Total: <strong>S/ " + total.toFixed(2) + "</strong></p>" +
      UI.tabla({ columnas, filas: lista, vacio: "No hay pagos registrados" }) +
      "</div>";

    document.getElementById("f-est").onchange = e => { this._fEst = e.target.value; Router.refrescar(); };
    document.getElementById("btn-nuevo-pago").onclick = () => this.formulario();
    cont.querySelectorAll("[data-recibo]").forEach(b => b.onclick = () => Documentos.recibo(b.dataset.recibo));
    cont.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = async () => {
      UI.confirmar("Eliminar pago", "¿Confirma eliminar este pago? Si era el requisito de matrícula, el estudiante dejará de aparecer en la búsqueda.", async () => {
        const res = await Pagos.eliminar(b.dataset.eliminar);
        if (res.ok) { UI.toast("Pago eliminado", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      });
    });
  },

  formulario() {
    const sem = Pagos.semestreActivo();
    const dlg = UI.abrirModal(
      /* ocultar los campos del flujo Cero Filas (voucher), que se gestionan
         desde el portal del estudiante y las bandejas de validación */
      UI.formulario("pagos", { fecha: hoyISO(), semestre: sem ? sem.codigo : "" },
        { ocultar: ["semestre", "voucher", "voucherEstado", "motivoRechazo", "fechaValidacion", "validadoPor", "intentos"], soloLectura: ["fecha"] }),
      {
        titulo: "Registrar pago" + (sem ? " — " + sem.nombre : ""), grande: true,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Registrar e imprimir recibo", "btn-primario", async () => {
            const datos = UI.leerFormulario(dlg);
            datos.semestre = sem ? sem.codigo : "";
            /* un pago registrado directamente por Secretaría/Administrador
               queda como Aprobado (ya cobrado en ventanilla) */
            datos.voucherEstado = "Aprobado";
            datos.validadoPor = Sesion.usuario ? Sesion.usuario.usuario : "secretaria";
            datos.fechaValidacion = hoyISO();
            const res = await Pagos.registrar(datos);
            if (UI.errores(res)) {
              UI.cerrarModal();
              UI.toast("Pago registrado: " + res.registro.codigo, "ok");
              Router.refrescar();
              Documentos.recibo(res.registro.codigo);
            } else dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }]
        ]
      });
    /* quitar el campo semestre (se asigna automático) */
    dlg.querySelectorAll('[name="semestre"]').forEach(el => el.closest(".campo")?.remove());
  },

  renderEstudiante(cont) {
    const codEst = VistaDashboard._estudianteDelUsuario();
    const sem = Pagos.semestreActivo();
    const mis = codEst ? Pagos.porEstudiante(codEst) : [];
    const tienePagoMatricula = codEst ? Pagos.tienePagoMatricula(codEst, sem ? sem.codigo : "") : false;

    cont.innerHTML =
      '<div class="tarjeta"><h3>Mis pagos</h3>' +
      '<div class="alerta ' + (tienePagoMatricula ? "alerta-ok" : "alerta-error") + '">' +
      (tienePagoMatricula
        ? "✓ Su pago de matrícula del semestre está registrado. Puede ser matriculado por Secretaría."
        : "✗ No consta su pago de matrícula del semestre activo. Acérquese a Secretaría.") +
      "</div>" +
      UI.tabla({
        columnas: [
          { et: "N° recibo", val: f => UI.esc(f.codigo) },
          { et: "Concepto", val: f => UI.esc(UI.ref("conceptosPago", f.concepto)) },
          { et: "Tipo", val: f => UI.esc(f.tipo) },
          { et: "Monto", val: f => "S/ " + Number(f.monto).toFixed(2) },
          { et: "Fecha", val: f => UI.esc(f.fecha) },
          { et: "Acciones", cls: "acciones", val: f => '<button class="btn btn-chico" data-recibo="' + f.codigo + '">Ver recibo</button>' }
        ],
        filas: mis, vacio: "Sin pagos registrados"
      }) + "</div>";

    cont.querySelectorAll("[data-recibo]").forEach(b => b.onclick = () => Documentos.recibo(b.dataset.recibo));
  }
};
