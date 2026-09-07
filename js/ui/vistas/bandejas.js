/* bandejas.js — bandejas de validación del Portal Matrícula 2.0:
   - Tesorería: aprueba/rechaza vouchers de pago (Paso 3).
   - Secretaría: aprueba/rechaza fotos y da conformidad final (Pasos 3-4). */
"use strict";

const VistaBandejas = {
  render(cont, params) {
    const pestana = params[0] || "vouchers";
    const pestanas = [
      ["vouchers", "Vouchers (Tesorería)"],
      ["fotos", "Fotos (Secretaría)"]
    ].map(([id, et]) => '<a class="btn ' + (id === pestana ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/bandejas/' + id + '">' + UI.esc(et) + "</a>").join("");

    let cuerpo = "";
    if (pestana === "vouchers") cuerpo = this._vouchers();
    else cuerpo = this._fotos();

    cont.innerHTML = '<div class="fila esp-mb">' + pestanas + "</div>" + cuerpo;
    this._bind();
  },

  _vouchers() {
    const pendientes = Pagos.vouchersPendientes();
    const columnas = [
      { et: "Recibo", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(Documentos.nombreEstudiante(f.estudiante)) },
      { et: "Concepto", val: f => UI.esc(UI.ref("conceptosPago", f.concepto)) },
      { et: "Monto", val: f => "S/ " + Number(f.monto).toFixed(2) },
      { et: "Subido", val: f => UI.esc(f.fecha) },
      { et: "Acciones", cls: "acciones", val: f => {
        const hayVoucher = f.voucher && f.voucher.length > 0;
        return (hayVoucher ? '<button class="btn btn-chico" data-ver-voucher="' + f.codigo + '">Ver voucher</button> ' : '<span class="mudo">sin voucher</span> ') +
          '<button class="btn btn-chico btn-exito" data-ok-voucher="' + f.codigo + '">Aprobar</button> ' +
          '<button class="btn btn-chico btn-peligro" data-no-voucher="' + f.codigo + '">Rechazar</button>';
      } }
    ];
    return '<div class="tarjeta"><h3>Bandeja de vouchers</h3>' +
      '<p class="mudo">Valide el aspecto financiero de los vouchers subidos por los estudiantes (Paso 3 del flujo).</p>' +
      UI.tabla({ columnas, filas: pendientes, vacio: "No hay vouchers pendientes de validación" }) +
      "</div>";
  },

  _fotos() {
    const pendientes = EstudiantesNegocio.fotosPendientes();
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Estudiante", val: f => UI.esc(f.apellidos + ", " + f.nombres) },
      { et: "DNI", val: f => UI.esc(f.dni) },
      { et: "Foto", val: f => f.foto ? '<img src="' + f.foto + '" class="foto-mini" alt="foto">' : "<span class=\"mudo\">sin foto</span>" },
      { et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico btn-exito" data-ok-foto="' + f.codigo + '">Aprobar</button> ' +
        '<button class="btn btn-chico btn-peligro" data-no-foto="' + f.codigo + '">Rechazar</button>' }
    ];
    return '<div class="tarjeta"><h3>Bandeja de fotos</h3>' +
      '<p class="mudo">Revise la calidad de la fotografía (fondo blanco, rostro visible). Si la rechaza, el estudiante podrá reintentar (máx. 3).</p>' +
      UI.tabla({ columnas, filas: pendientes, vacio: "No hay fotos pendientes de revisión" }) +
      "</div>";
  },

  _bind() {
    /* voucher */
    document.querySelectorAll("[data-ver-voucher]").forEach(b => b.onclick = () => {
      const p = Store.obtener("pagos", b.dataset.verVoucher);
      if (!p || !p.voucher) { UI.toast("No hay voucher adjunto", "error"); return; }
      if (p.voucher.startsWith("data:image")) {
        UI.abrirModal('<div style="text-align:center"><img src="' + p.voucher + '" style="max-width:100%"></div>',
          { titulo: "Voucher " + p.codigo, grande: true, acciones: [["Cerrar", "btn-fantasma", () => UI.cerrarModal()]] });
      } else {
        UI.abrirModal('<p>Voucher adjunto en formato PDF. <a class="btn btn-primario" href="' + p.voucher + '" download="voucher-' + p.codigo + '.pdf">Descargar PDF</a></p>',
          { titulo: "Voucher " + p.codigo, acciones: [["Cerrar", "btn-fantasma", () => UI.cerrarModal()]] });
      }
    });
    document.querySelectorAll("[data-ok-voucher]").forEach(b => b.onclick = async () => {
      const p = Store.obtener("pagos", b.dataset.okVoucher);
      if (!p) { UI.toast("Pago no encontrado", "error"); return; }
      if (!p.voucher) { UI.toast("Este pago no tiene voucher adjunto: no se puede aprobar", "error"); return; }
      const res = await Pagos.validarVoucher(b.dataset.okVoucher, true, "");
      if (res.ok) { UI.toast("Voucher aprobado", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join("; "), "error");
    });
    document.querySelectorAll("[data-no-voucher]").forEach(b => b.onclick = async () => {
      const dlg = UI.abrirModal(
        '<div class="campo"><label>Motivo del rechazo (obligatorio)</label><textarea name="motivo" rows="3" required></textarea></div>',
        {
          titulo: "Rechazar voucher " + b.dataset.noVoucher,
          acciones: [
            ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
            ["Rechazar", "btn-peligro", async () => {
              const motivo = dlg.querySelector('[name="motivo"]').value.trim();
              if (!motivo) { UI.toast("Indique el motivo", "error"); return; }
              const res = await Pagos.validarVoucher(b.dataset.noVoucher, false, motivo);
              if (res.ok) { UI.cerrarModal(); UI.toast("Voucher rechazado", "ok"); Router.refrescar(); }
              else UI.toast(res.errores.join("; "), "error");
            }]
          ]
        });
    });
    /* foto */
    document.querySelectorAll("[data-ok-foto]").forEach(b => b.onclick = async () => {
      const res = await EstudiantesNegocio.aprobarFoto(b.dataset.okFoto);
      if (res.ok) { UI.toast("Foto aprobada", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join("; "), "error");
    });
    document.querySelectorAll("[data-no-foto]").forEach(b => b.onclick = async () => {
      const dlg = UI.abrirModal(
        '<div class="campo"><label>Motivo del rechazo (obligatorio)</label><textarea name="motivo" rows="3" required></textarea></div>',
        {
          titulo: "Rechazar foto de " + b.dataset.noFoto,
          acciones: [
            ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
            ["Rechazar", "btn-peligro", async () => {
              const motivo = dlg.querySelector('[name="motivo"]').value.trim();
              if (!motivo) { UI.toast("Indique el motivo", "error"); return; }
              const res = await EstudiantesNegocio.rechazarFoto(b.dataset.noFoto, motivo);
              if (res.ok) { UI.cerrarModal(); UI.toast("Foto rechazada — se notificará al estudiante", "ok"); Router.refrescar(); }
              else UI.toast(res.errores.join("; "), "error");
            }]
          ]
        });
    });
  }
};