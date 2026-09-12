/* egresados.js — SEGUIMIENTO DE EGRESADOS para Secretaría Académica (2026-09-11).
   Tabs: 1) Candidatos (semáforo: detección automática + confirmar egreso; el
   alumno pasa a ESTADO egresado, sin cambio de rol) 2) Egresados (historial de
   egresos) 3) Seguimiento (reportes laborales) 4) Inserción (dashboard de
   métricas). */
"use strict";

const VistaEgresados = {
  tab: "candidatos",

  async render(cont) {
    const esSec = Sesion.esRol("Administrador", "Secretaría");
    if (!esSec) {
      cont.innerHTML = '<div class="tarjeta"><h3>Egresados</h3><p class="mudo">Apartado de Secretaría Académica.</p></div>';
      return;
    }

    const TABS = [["candidatos", "Candidatos a egreso"], ["egresados", "Egresados"], ["seguimiento", "Seguimiento"], ["insercion", "Inserción laboral"]];
    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Seguimiento de Egresados</h3></div>' +
      '<div class="tabs">' + TABS.map(([id, et]) =>
        '<button class="tab' + (this.tab === id ? " activa" : "") + '" data-tab="' + id + '">' + et + "</button>").join("") + "</div>" +
      '<div id="egr-cont"></div></div>';

    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    const div = document.getElementById("egr-cont");
    if (this.tab === "candidatos") return this.tabCandidatos(div);
    if (this.tab === "egresados") return this.tabEgresados(div);
    if (this.tab === "seguimiento") return this.tabSeguimiento(div);
    return this.tabInsercion(div);
  },

  /* ===== 1) CANDIDATOS: el semáforo de la detección automática ===== */
  async tabCandidatos(div) {
    const r = await NegocioRemoto.egresadosCandidatos();
    const lista = r.registros || [];
    const listos = lista.filter(c => c.listo);
    const enProgreso = lista.filter(c => !c.listo);

    const filaCandidato = c =>
      '<tr>' +
      '<td>' + UI.esc(c.estudiante) + "</td>" +
      '<td>' + UI.esc(c.nombre) + "<br><span class=\"mudo\">" + UI.esc(c.dni) + " · " + UI.esc(c.carreraNombre) + "</span></td>" +
      '<td>' + c.aprobadas + " / " + c.unidadesTotal + (c.promedio != null ? '<br><span class="mudo">prom. ' + c.promedio + "</span>" : "") + "</td>" +
      '<td>' + (c.faltan ? '<span class="mudo">' + UI.esc(c.faltan) + "</span>" : '<span class="chip chip-verde">Culminado</span>') + "</td>" +
      '<td>' + (c.listo
        ? '<button class="btn btn-chico btn-primario" data-confirmar="' + c.estudiante + '">Confirmar egreso</button>'
        : '<span class="chip chip-ambar">En progreso</span>') + "</td>" +
      "</tr>";

    div.innerHTML =
      '<p class="mudo">El sistema detecta automáticamente a quienes culminaron TODAS las unidades de su carrera con nota aprobada. ' +
      "La confirmación del egreso es de Secretaría: registra el egreso y el alumno pasa a estado <strong>egresado</strong> (conserva su mismo usuario y rol).</p>" +
      '<h4>Listos para egresar (' + listos.length + ")</h4>" +
      UI.tabla({
        columnas: [
          { et: "Código", val: () => "" }, { et: "Estudiante", val: () => "" }, { et: "Unidades", val: () => "" },
          { et: "Detalle", val: () => "" }, { et: "Acción", val: () => "" }
        ],
        filas: [], vacio: "Sin candidatos que hayan culminado"
      }) +
      '<table class="tabla"><tbody>' + listos.map(filaCandidato).join("") + "</tbody></table>" +
      (enProgreso.length ? '<h4 style="margin-top:1.2rem">En progreso (' + enProgreso.length + ")</h4>" +
        '<table class="tabla"><tbody>' + enProgreso.map(filaCandidato).join("") + "</tbody></table>" : "");

    /* reemplazar las tablas vacías de UI.tabla por las reales (solo si hay listos) */
    div.querySelectorAll("[data-confirmar]").forEach(b => b.onclick = () => this.confirmar(b.dataset.confirmar));
    if (!listos.length) {
      /* sin listos: mostrar solo la tabla de progreso */
      div.querySelectorAll("table.tabla")[0]?.remove();
    }
  },

  confirmar(est) {
    const dlg = UI.abrirModal(
      '<p>Se registrará el egreso de <strong>' + UI.esc(est) + "</strong>. El alumno pasa a estado <strong>egresado</strong> " +
      "(conserva su usuario, clave y portal de estudiante; desbloquea \"Mi Egreso\"). Podrá reportar su situación laboral desde su panel.</p>" +
      '<div class="campo"><label>Observación (opcional)</label><input type="text" id="egr-obs" placeholder="Ej.: culminó todas las unidades"></div><div id="egr-err"></div>',
      { titulo: "Confirmar egreso", acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Confirmar egreso", "btn-primario", async () => {
          const res = await NegocioRemoto.confirmarEgreso(est, { obs: document.getElementById("egr-obs").value });
          if (res.ok) { UI.cerrarModal(); UI.toast("Egreso confirmado — alumno en estado egresado", "ok"); Router.refrescar(); }
          else document.getElementById("egr-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
        }]
      ]});
  },

  /* ===== 2) EGRESADOS: historial de egresos ===== */
  async tabEgresados(div) {
    const r = await NegocioRemoto.egresadosLista();
    const lista = r.registros || [];
    div.innerHTML = UI.tabla({
      columnas: [
        { et: "Egreso", val: f => UI.esc(f.codigo) },
        { et: "Estudiante", val: f => UI.esc(f.nombre) + "<br><span class=\"mudo\">" + UI.esc(f.estudiante) + " · " + UI.esc(f.dni || "") + "</span>" },
        { et: "Carrera", val: f => UI.esc(f.carreraNombre || f.carrera) },
        { et: "Semestre fin", val: f => UI.esc(f.semestreFin) },
        { et: "Promedio", val: f => "<strong>" + UI.esc(String(f.promedio)) + "</strong>" },
        { et: "Fecha egreso", val: f => UI.esc(f.fechaEgreso) },
        { et: "Confirmó", val: f => UI.esc(f.confirmadoPor || "—") }
      ],
      filas: lista, vacio: "Sin egresos registrados"
    });
  },

  /* ===== 3) SEGUIMIENTO: reportes laborales ===== */
  async tabSeguimiento(div) {
    const r = await NegocioRemoto.egresadosSeguimiento();
    const lista = r.registros || [];
    div.innerHTML = UI.tabla({
      columnas: [
        { et: "Código", val: f => UI.esc(f.codigo) },
        { et: "Egresado", val: f => UI.esc(f.nombre) + "<br><span class=\"mudo\">" + UI.esc(f.estudiante) + " · " + UI.esc(f.carrera) + "</span>" },
        { et: "Fecha", val: f => UI.esc(f.fecha) },
        { et: "Situación", val: f => '<span class="chip chip-' + (f.situacion === "Trabajando" ? "verde" : f.situacion === "Buscando" ? "ambar" : f.situacion === "Estudiando" ? "azul" : "rojo") + '">' + UI.esc(f.situacion) + "</span>" },
        { et: "Empleo", val: f => f.empresa ? UI.esc(f.empresa) + "<br><span class=\"mudo\">" + UI.esc(f.cargo || "") + "</span>" : '<span class="mudo">—</span>' },
        { et: "Rango", val: f => UI.esc(f.rangoSalarial || "—") },
        { et: "Relación carrera", val: f => UI.esc(f.relacionCarrera || "—") },
        { et: "Comentario", val: f => UI.esc((f.comentario || "—").slice(0, 40)) }
      ],
      filas: lista, vacio: "Sin reportes de seguimiento"
    });
  },

  /* ===== 4) INSERCIÓN: dashboard ===== */
  async tabInsercion(div) {
    const r = await NegocioRemoto.egresadosPanel();
    const p = r.registro || {};
    const sit = {};
    (p.situacion_actual || []).forEach(s => sit[s.situacion] = s.total);
    const totalSegs = Object.values(sit).reduce((a, b) => a + b, 0) || 1;

    div.innerHTML =
      '<div class="metricas">' +
      [["Egresados", p.egresados_total], ["Con seguimiento", p.con_seguimiento],
       ["Trabajando", p.trabajando], ["Tasa de inserción", (p.tasa_insercion ?? 0) + "%"],
       ["Días → 1er empleo", p.dias_promedio_primer_empleo ?? 0]]
      .map(([et, v]) => '<div class="metrica"><span class="metrica-valor">' + UI.esc(String(v)) + '</span><span class="metrica-et">' + et + "</span></div>").join("") +
      "</div>" +
      '<div class="fila" style="gap:1rem;flex-wrap:wrap">' +
        '<div class="tarjeta" style="flex:1;min-width:260px"><h4>Situación actual (último reporte)</h4>' +
        [["Trabajando", sit.Trabajando || 0, "verde"], ["Buscando", sit.Buscando || 0, "ambar"],
         ["Estudiando", sit.Estudando || sit.Estudando || sit["Estudiando"] || 0, "azul"], ["Sin definir", sit["Sin definir"] || 0, "rojo"]]
        .map(([et, n, cls]) => '<div class="fila" style="justify-content:space-between;margin:.3rem 0"><span><span class="chip chip-' + cls + '">' + et + '</span></span><strong>' + n + "</strong></div>").join("") +
        "</div>" +
        '<div class="tarjeta" style="flex:1;min-width:260px"><h4>Rangos salariales (último empleo)</h4>' +
        ((p.rangos || []).length
          ? (p.rangos).map(x => '<div class="fila" style="justify-content:space-between;margin:.3rem 0"><span>' + UI.esc(x.rango) + "</span><strong>" + x.total + "</strong></div>").join("")
          : '<p class="mudo">Sin datos</p>') +
        "</div>" +
        '<div class="tarjeta" style="flex:1;min-width:260px"><h4>Egresados por carrera</h4>' +
        ((p.por_carrera || []).length
          ? (p.por_carrera).map(x => '<div class="fila" style="justify-content:space-between;margin:.3rem 0"><span>' + UI.esc(x.nombre) + "</span><strong>" + x.total + "</strong></div>").join("")
          : '<p class="mudo">Sin datos</p>') +
        "</div>" +
      "</div>";
  }
};
