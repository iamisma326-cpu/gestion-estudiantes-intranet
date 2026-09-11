/* mi-egreso.js — panel del EGRESADO (2026-09-11). Mismo login de siempre
   (usuario = DNI): situación académica del egreso (read-only) + auto-reportar
   seguimiento laboral + historial de reportes propios. */
"use strict";

const VistaMiEgreso = {
  async render(cont) {
    const r = await NegocioRemoto.egresadoMiSituacion();
    if (!r.ok) {
      cont.innerHTML = '<div class="tarjeta"><h3>Mi Egreso</h3><p class="mudo">Este panel es para egresados confirmados por Secretaría.</p></div>';
      return;
    }
    const eg = r.registro || {};

    cont.innerHTML =
      '<div class="tarjeta">' +
      '<div class="fila"><h3>Mi Egreso</h3><span class="lado-derecho chip chip-verde">Egresado ' + UI.esc(eg.codigo) + "</span></div>" +
      '<div class="metricas">' +
      [["Carrera", eg.carreraNombre || eg.carrera], ["Promedio", eg.promedio],
       ["Semestre fin", eg.semestreFin], ["Egresé", eg.fechaEgreso], ["Reportes", eg.totalSeguimientos]]
      .map(([et, v]) => '<div class="metrica"><span class="metrica-valor" style="font-size:1rem">' + UI.esc(String(v ?? "—")) + '</span><span class="metrica-et">' + et + "</span></div>").join("") +
      "</div>" +
      (eg.ultimoSeguimiento
        ? '<p class="mudo">Último reporte (' + UI.esc(eg.ultimoSeguimiento.fecha) + "): " +
          '<span class="chip chip-' + (eg.ultimoSeguimiento.situacion === "Trabajando" ? "verde" : eg.ultimoSeguimiento.situacion === "Buscando" ? "ambar" : "azul") + '">' + UI.esc(eg.ultimoSeguimiento.situacion) + "</span>" +
          (eg.ultimoSeguimiento.empresa ? " en " + UI.esc(eg.ultimoSeguimiento.empresa) : "") + "</p>"
        : '<p class="mudo">Aún no has reportado tu situación laboral.</p>') +
      '<div class="fila" style="justify-content:space-between;align-items:center;margin:.6rem 0">' +
      '<h4>Mis reportes de seguimiento</h4>' +
      '<button class="btn btn-primario" id="btn-reportar">+ Reportar situación</button></div>' +
      '<div id="mi-segs"></div></div>';

    document.getElementById("btn-reportar").onclick = () => this.formReporte();
    await this.cargarSeguimientos();
  },

  async cargarSeguimientos() {
    const r = await NegocioRemoto.egresadosSeguimiento();
    const lista = r.registros || [];
    document.getElementById("mi-segs").innerHTML = UI.tabla({
      columnas: [
        { et: "Fecha", val: f => UI.esc(f.fecha) },
        { et: "Situación", val: f => '<span class="chip chip-' + (f.situacion === "Trabajando" ? "verde" : f.situacion === "Buscando" ? "ambar" : f.situacion === "Estudiando" ? "azul" : "rojo") + '">' + UI.esc(f.situacion) + "</span>" },
        { et: "Empleo", val: f => f.empresa ? UI.esc(f.empresa) + "<br><span class=\"mudo\">" + UI.esc(f.cargo || "") + "</span>" : '<span class="mudo">—</span>' },
        { et: "Ingreso", val: f => UI.esc(f.fechaIngreso || "—") },
        { et: "Rango", val: f => UI.esc(f.rangoSalarial || "—") },
        { et: "Relación", val: f => UI.esc(f.relacionCarrera || "—") },
        { et: "Comentario", val: f => UI.esc((f.comentario || "—").slice(0, 40)) }
      ],
      filas: lista, vacio: "Sin reportes todavía"
    });
  },

  formReporte() {
    /* formulario dinámico: campos según situación elegida (espejo del CHECK de la BD) */
    const dlg = UI.abrirModal(
      '<div class="campo"><label>Situación actual *</label>' +
      '<select id="seg-situacion">' +
      '<option value="">— Seleccione —</option><option>Trabajando</option><option>Buscando</option><option>Estudiando</option><option>Sin definir</option></select></div>' +
      '<div id="seg-dinamico"></div><div id="seg-err"></div>',
      { titulo: "Reportar mi situación", grande: true, acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Enviar reporte", "btn-primario", async () => {
          const datos = { situacion: document.getElementById("seg-situacion").value };
          if (!datos.situacion) { document.getElementById("seg-err").innerHTML = '<div class="alerta alerta-error">Elija su situación</div>'; return; }
          dlg.querySelectorAll("#seg-dinamico [name]").forEach(el => { if (el.value !== "") datos[el.name] = el.value; });
          const res = await NegocioRemoto.reportarSeguimiento(datos);
          if (res.ok) { UI.cerrarModal(); UI.toast("Reporte enviado — gracias por mantenernos al día", "ok"); Router.refrescar(); }
          else document.getElementById("seg-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
        }]
      ]});

    const sel = dlg.querySelector("#seg-situacion");
    const dinamico = dlg.querySelector("#seg-dinamico");
    const hoy = new Date().toISOString().slice(0, 10);
    const pintar = () => {
      const s = sel.value;
      let html = "";
      if (s === "Trabajando") {
        html = '<div class="grilla">' +
          '<div class="campo"><label>Empresa *</label><input type="text" name="empresa"></div>' +
          '<div class="campo"><label>Cargo *</label><input type="text" name="cargo"></div>' +
          '<div class="campo"><label>Fecha de ingreso</label><input type="date" name="fechaIngreso" max="' + hoy + '"></div>' +
          '<div class="campo"><label>Rango salarial</label><select name="rangoSalarial"><option value="">—</option><option>&lt;S/1000</option><option>S/1000-2500</option><option>S/2500-4000</option><option>&gt;S/4000</option></select></div>' +
          '<div class="campo"><label>¿Relación con la carrera?</label><select name="relacionCarrera"><option value="">—</option><option>Sí</option><option>Parcialmente</option><option>No</option></select></div>' +
          "</div>";
      } else if (s === "Buscando") {
        html = '<div class="campo"><label>¿Relación buscada con la carrera?</label><select name="relacionCarrera"><option value="">—</option><option>Sí</option><option>Parcialmente</option><option>No</option></select></div>';
      } else if (s === "Estudiando") {
        html = '<div class="grilla">' +
          '<div class="campo"><label>Nivel de estudios</label><select name="nivelEstudios"><option value="">—</option><option>Ninguno</option><option>Técnico</option><option>Universitario</option><option>Maestría</option><option>Doctorado</option></select></div>' +
          '<div class="campo"><label>¿Qué estudias?</label><input type="text" name="estudiosDesc"></div>' +
          "</div>";
      }
      dinamico.innerHTML = html + '<div class="campo"><label>Comentario</label><textarea name="comentario" rows="2"></textarea></div>';
    };
    sel.onchange = pintar;
    pintar();
  }
};
