/* bitacora.js — registro de accesos y operaciones (Administrador) */
"use strict";

const VistaBitacora = {
  render(cont) {
    const lista = Store.leer("bitacora").slice().reverse().slice(0, 200);
    const columnas = [
      { et: "Fecha y hora", val: f => UI.esc(new Date(f.fecha).toLocaleString("es-PE")) },
      { et: "Usuario", val: f => UI.esc(f.usuario) },
      { et: "Rol", val: f => UI.esc(f.rol) },
      { et: "Acción", val: f => UI.esc(f.accion) },
      { et: "Detalle", val: f => UI.esc(f.detalle || "—") }
    ];
    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Bitácora del sistema</h3>' +
      '<span class="lado-derecho"><button class="btn btn-chico btn-peligro" id="btn-limpiar">Vaciar bitácora</button></span></div>' +
      '<p class="mudo">Últimos ' + lista.length + ' movimiento(s). Todas las operaciones relevantes quedan registradas (inicio/cierre de sesión, CRUD, matrículas, trámites, pagos).</p>' +
      UI.tabla({ columnas, filas: lista, vacio: "Bitácora vacía" }) + "</div>";

    document.getElementById("btn-limpiar").onclick = () =>
      UI.confirmar("Vaciar bitácora", "¿Confirma eliminar todo el historial de la bitácora?", () => {
        Store.escribir("bitacora", []);
        Sesion.registrarAccion("Vaciar bitácora", "");
        UI.toast("Bitácora vaciada", "ok");
        Router.refrescar();
      });
  }
};
