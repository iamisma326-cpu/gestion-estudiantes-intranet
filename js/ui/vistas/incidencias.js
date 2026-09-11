/* incidencias.js — vista de incidencias de equipos/laboratorios (módulo soporte) */
"use strict";

const VistaIncidencias = {
  async render(cont) {
    const esGestor = Sesion.puedeGestionarIncidencias();
    const r = await Api.get("incidencias" + (esGestor ? "" : "?mias=1"));
    const lista = (r.registros || []);

    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Referencia", val: f => UI.esc(f.equipoNombre || f.labNombre || f.equipo || f.laboratorio || "—") },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Gravedad", val: f => '<span class="chip chip-' + (f.gravedad === "Alta" ? "rojo" : f.gravedad === "Media" ? "ambar" : "azul") + '">' + UI.esc(f.gravedad) + "</span>" },
      { et: "Reportó", val: f => UI.esc(f.reportadoPor || "") },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Resuelta" ? "verde" : f.estado === "En atención" ? "azul" : f.estado === "Rechazada" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" },
      { et: "Descripción", val: f => UI.esc((f.descripcion || "").slice(0, 60)) + ((f.descripcion || "").length > 60 ? "…" : "") }
    ];
    if (esGestor) {
      columnas.push({ et: "Acciones", cls: "acciones", val: f => {
        if (f.estado === "Reportada")
          return '<button class="btn btn-chico" data-tomar="' + f.codigo + '">Tomar</button>';
        if (f.estado === "En atención")
          return '<button class="btn btn-chico" data-resolver="' + f.codigo + '">Resolver</button> ' +
                 '<button class="btn btn-chico btn-peligro" data-rechazar="' + f.codigo + '">Rechazar</button>';
        return "";
      }});
    }

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Incidencias</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-reportar">+ Reportar incidencia</button></span></div>' +
      '<p class="mudo">' + (esGestor ? "Bandeja de soporte (todas las incidencias)" : "Mis incidencias reportadas") + "</p>" +
      UI.tabla({ columnas, filas: lista, vacio: "No hay incidencias" }) + "</div>";

    document.getElementById("btn-reportar").onclick = () => this.formulario();
    const luego = res => { if (res.ok) { UI.toast("Hecho", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error"); };
    cont.querySelectorAll("[data-tomar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.asignarIncidencia(b.dataset.tomar)));
    cont.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = () => UI.confirmar("Rechazar", "¿Rechazar esta incidencia?", async () => luego(await NegocioRemoto.rechazarIncidencia(b.dataset.rechazar, "No corresponde al área"))));
    cont.querySelectorAll("[data-resolver]").forEach(b => b.onclick = () => {
      const dlg = UI.abrirModal(
        '<div class="campo"><label>Solución aplicada</label><textarea id="i-sol" rows="3"></textarea></div><div id="i-err"></div>',
        { titulo: "Resolver " + b.dataset.resolver, acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Marcar resuelta", "btn-primario", async () => {
            const res = await NegocioRemoto.resolverIncidencia(b.dataset.resolver, document.getElementById("i-sol").value);
            if (res.ok) { UI.cerrarModal(); UI.toast("Incidencia resuelta", "ok"); Router.refrescar(); }
            else document.getElementById("i-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
          }]
        ]});
    });
  },

  formulario() {
    const equipos = Store.leer("equipos"), labs = Store.leer("laboratorios");
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Equipo afectado</label><select id="n-eq"><option value="">(ninguno — aula/general)</option>' +
      equipos.map(e => '<option value="' + UI.esc(e.codigo) + '">' + UI.esc(e.codigo + " — " + e.nombre) + "</option>").join("") + "</select></div>" +
      '<div class="campo"><label>Laboratorio (si no es un equipo)</label><select id="n-lab"><option value="">(ninguno)</option>' +
      labs.map(l => '<option value="' + UI.esc(l.codigo) + '">' + UI.esc(l.nombre) + "</option>").join("") + "</select></div>" +
      '<div class="fila">' +
      '<div class="campo"><label>Tipo</label><select id="n-tipo"><option>Hardware</option><option>Software</option><option>Red</option><option>Otro</option></select></div>' +
      '<div class="campo"><label>Gravedad</label><select id="n-grav"><option>Baja</option><option selected>Media</option><option>Alta</option></select></div></div>' +
      '<div class="campo"><label>Descripción</label><textarea id="n-desc" rows="3" placeholder="Describa el problema"></textarea></div>' +
      '<div id="n-err"></div>',
      { titulo: "Reportar incidencia", acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Reportar", "btn-primario", async () => {
          const res = await NegocioRemoto.reportarIncidencia({
            equipo: document.getElementById("n-eq").value || null,
            laboratorio: document.getElementById("n-lab").value || null,
            tipo: document.getElementById("n-tipo").value,
            gravedad: document.getElementById("n-grav").value,
            descripcion: document.getElementById("n-desc").value
          });
          if (res.ok) { UI.cerrarModal(); UI.toast("Incidencia " + res.registro.codigo + " reportada", "ok"); Router.refrescar(); }
          else document.getElementById("n-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
        }]
      ]});
  }
};
