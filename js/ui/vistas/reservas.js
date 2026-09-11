/* reservas.js — vista de reservas de equipos (módulo soporte) */
"use strict";

const VistaReservas = {
  async render(cont) {
    const esResolutor = Sesion.puedeResolverReserva();
    const r = await Api.get("reservas" + (esResolutor ? "" : "?mias=1"));
    const lista = (r.registros || []);

    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Equipo", val: f => UI.esc(f.equipoNombre || f.equipo) },
      { et: "Solicitante", val: f => UI.esc(f.solicitanteNombre || f.solicitante) },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Horario", val: f => UI.esc((f.horaInicio || "").slice(0, 5) + " – " + (f.horaFin || "").slice(0, 5)) },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Aprobada" ? "verde" : f.estado === "Pendiente" ? "ambar" : f.estado === "Devuelta" ? "azul" : "rojo") + '">' + UI.esc(f.estado) + "</span>" }
    ];
    if (esResolutor) {
      columnas.push({ et: "Acciones", cls: "acciones", val: f => {
        if (f.estado === "Pendiente")
          return '<button class="btn btn-chico" data-aprobar="' + f.codigo + '">Aprobar</button> ' +
                 '<button class="btn btn-chico btn-peligro" data-rechazar="' + f.codigo + '">Rechazar</button>';
        if (f.estado === "Aprobada")
          return '<button class="btn btn-chico" data-devolver="' + f.codigo + '">Registrar devolución</button>';
        return "";
      }});
    }

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Reservas de equipos</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-nueva-reserva">+ Reservar equipo</button></span></div>' +
      '<p class="mudo">' + (esResolutor ? "Bandeja de reservas (todas)" : "Mis reservas") + "</p>" +
      UI.tabla({ columnas, filas: lista, vacio: "No hay reservas" }) + "</div>";

    document.getElementById("btn-nueva-reserva").onclick = () => this.formulario();
    const luego = res => {
      if (res.ok) { UI.toast("Hecho", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    };
    cont.querySelectorAll("[data-aprobar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.cambiarEstadoReserva(b.dataset.aprobar, "Aprobada")));
    cont.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = () => UI.confirmar("Rechazar reserva", "¿Rechazar esta reserva?", async () => luego(await NegocioRemoto.cambiarEstadoReserva(b.dataset.rechazar, "Rechazada"))));
    cont.querySelectorAll("[data-devolver]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.cambiarEstadoReserva(b.dataset.devolver, "Devuelta")));
  },

  formulario() {
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Fecha</label><input type="date" id="r-fecha" value="' + hoyISO() + '"></div>' +
      '<div class="fila">' +
      '<div class="campo"><label>Desde (hora)</label><input type="time" id="r-hi" value="10:00"></div>' +
      '<div class="campo"><label>Hasta (hora)</label><input type="time" id="r-hf" value="12:00"></div></div>' +
      '<div class="campo"><label>Equipo disponible</label><select id="r-equipo"></select></div>' +
      '<div class="campo"><label>Motivo</label><input type="text" id="r-motivo" placeholder="Práctica, exposición..."></div>' +
      '<div id="r-error"></div>',
      { titulo: "Reservar equipo", acciones: [["Cancelar", "btn-fantasma", () => UI.cerrarModal()], ["Reservar", "btn-primario", () => this.enviar(dlg)]] });

    const cargar = async () => {
      const fecha = document.getElementById("r-fecha").value;
      const hi = document.getElementById("r-hi").value, hf = document.getElementById("r-hf").value;
      const r = await NegocioRemoto.equiposDisponibles(fecha, hi, hf);
      const sel = document.getElementById("r-equipo");
      sel.innerHTML = (r.registros || []).map(e => '<option value="' + UI.esc(e.codigo) + '">' + UI.esc(e.codigo + " — " + e.nombre) + "</option>").join("") || '<option value="">(sin equipos libres en esa franja)</option>';
    };
    ["r-fecha", "r-hi", "r-hf"].forEach(id => document.getElementById(id).onchange = cargar);
    cargar();
  },

  async enviar(dlg) {
    const datos = {
      equipo: document.getElementById("r-equipo").value,
      fecha: document.getElementById("r-fecha").value,
      horaInicio: document.getElementById("r-hi").value,
      horaFin: document.getElementById("r-hf").value,
      motivo: document.getElementById("r-motivo").value
    };
    const res = await NegocioRemoto.crearReserva(datos);
    if (res.ok) { UI.cerrarModal(); UI.toast("Reserva " + res.registro.codigo + " registrada (pendiente de aprobación)", "ok"); Router.refrescar(); }
    else document.getElementById("r-error").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
  }
};
