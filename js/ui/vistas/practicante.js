/* practicante.js — Módulo de prácticas del PRACTICANTE (labcontrol-style, 2026-09-11).
   Apartados como labcontrol/modulos/practicante:
   - Mis Datos (datos_personales)      - Justificaciones (justificaciones)
   - Horarios y Asistencia (horarios_asistencia + marcar entrada/salida)
   - Registrar Préstamo (registrar_prestamo) - Historial de Préstamos (historial_prestamos)
   - Asistencia de Emergencia (asistencia_emergencia) */
"use strict";

const VistaPracticante = {
  tab: "perfil",

  async render(cont) {
    const esPracticante = Sesion.esRol("Practicante");
    if (!esPracticante) {
      cont.innerHTML = '<div class="tarjeta"><h3>Mis Prácticas</h3><p class="mudo">Este apartado es solo para practicantes de soporte.</p></div>';
      return;
    }

    const panelR = await NegocioRemoto.practicasPanel();
    const panel = panelR.ok ? panelR.registro : {};

    const TABS = [
      ["perfil", "Mis Datos"], ["asistencia", "Horarios y Asistencia"], ["justificaciones", "Justificaciones"],
      ["prestamo", "Registrar Préstamo"], ["emergencia", "Asistencia de Emergencia"], ["historial", "Historial de Préstamos"]
    ];

    cont.innerHTML =
      '<div class="tarjeta">' +
      '<div class="fila"><h3>Mis Prácticas</h3><span class="lado-derecho chip chip-azul">' + UI.esc(Sesion.usuario.nombre) + "</span></div>" +
      '<div class="metricas">' +
        [["Horas acumuladas", (panel.mis_horas ?? 0).toFixed(1)], ["Asistencias", panel.mis_asistencias ?? 0],
         ["Justif. pendientes", panel.mis_justificaciones_pendientes ?? 0], ["Hoy", panel.mi_asistencia_hoy ? ("Entrada " + (panel.mi_asistencia_hoy.hora_entrada || "").slice(0,5) + (panel.mi_asistencia_hoy.hora_salida ? " · Salida " + panel.mi_asistencia_hoy.hora_salida.slice(0,5) : " · sin salida")) : "Sin marcar"]]
        .map(([et, v]) => '<div class="metrica"><span class="metrica-valor">' + UI.esc(String(v)) + '</span><span class="metrica-et">' + et + "</span></div>").join("") +
      "</div>" +
      '<div class="tabs">' + TABS.map(([id, et]) => '<button class="tab' + (this.tab === id ? " activa" : "") + '" data-tab="' + id + '">' + et + "</button>").join("") + "</div>" +
      '<div id="prac-cont"></div></div>';

    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    const div = document.getElementById("prac-cont");
    if (this.tab === "perfil") return this.tabPerfil(div);
    if (this.tab === "asistencia") return this.tabAsistencia(div, panel);
    if (this.tab === "justificaciones") return this.tabJustificaciones(div);
    if (this.tab === "prestamo") return this.tabPrestamo(div);
    if (this.tab === "emergencia") return this.tabEmergencia(div);
    return this.tabHistorial(div);
  },

  /* ===== Mis Datos (como datos_personales.php) ===== */
  async tabPerfil(div) {
    const r = await NegocioRemoto.practicasMiPerfil();
    const p = r.registro || {};
    div.innerHTML =
      '<div class="tarjeta-fila">' +
      [["Código", p.codigo], ["Apellidos", p.apellidos], ["Nombres", p.nombres], ["DNI", p.dni],
       ["Correo", p.correo || "—"], ["Teléfono", p.telefono || "—"], ["Área", p.area],
       ["Horario", (p.horarioEntrada || "").slice(0,5) + " – " + (p.horarioSalida || "").slice(0,5)],
       ["Estado", p.estado], ["Supervisor", p.supervisor || "—"]]
      .map(([et, v]) => '<div class="dato"><span class="dato-et">' + et + '</span><span class="dato-valor">' + UI.esc(String(v ?? "—")) + "</span></div>").join("") +
      "</div>";
  },

  /* ===== Horarios y Asistencia + marcar (como horarios_asistencia.php + asistencia_facial) ===== */
  async tabAsistencia(div, panel) {
    const r = await NegocioRemoto.practicasAsistencias();
    const lista = r.registros || [];
    const hoy = panel.mi_asistencia_hoy || null;
    const ahora = new Date();
    const horasHoy = hoy && hoy.hora_entrada && hoy.hora_salida
      ? ((new Date("2000-01-01T" + hoy.hora_salida) - new Date("2000-01-01T" + hoy.hora_entrada)) / 3600000).toFixed(2)
      : null;

    div.innerHTML =
      '<div class="fila" style="gap:.6rem;flex-wrap:wrap;margin-bottom:1rem">' +
      (hoy
        ? '<span class="chip chip-verde">Entrada registrada ' + (hoy.hora_entrada || "").slice(0,5) + "</span>" +
          (hoy.hora_salida ? '<span class="chip chip-verde">Salida ' + hoy.hora_salida.slice(0,5) + "</span>" : '<button class="btn btn-primario" id="btn-marcar-salida">Marcar salida ahora</button>')
        : '<button class="btn btn-primario" id="btn-marcar-entrada">Marcar entrada ahora</button>') +
      "</div>" +
      UI.tabla({
        columnas: [
          { et: "Fecha", val: f => UI.esc(f.fecha) },
          { et: "Entrada", val: f => UI.esc((f.horaEntrada || "").slice(0,5)) },
          { et: "Salida", val: f => f.horaSalida ? UI.esc(f.horaSalida.slice(0,5)) : '<span class="mudo">—</span>' },
          { et: "Horas", val: f => f.horas != null ? f.horas.toFixed(2) + " h" : '<span class="mudo">—</span>' },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Completa" ? "verde" : f.estado === "Tardanza" ? "ambar" : f.estado === "Salida" ? "rojo" : "azul") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Observaciones", val: f => UI.esc(f.observaciones || "—") }
        ],
        filas: lista, vacio: "Sin asistencias registradas"
      });

    const luego = res => {
      if (res.ok) { UI.toast(res.registro ? ("Registrado: " + (res.registro.estado || "")) : "Hecho", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join("; "), "error");
    };
    const be = document.getElementById("btn-marcar-entrada");
    if (be) be.onclick = async () => luego(await NegocioRemoto.practicasMarcar("entrada"));
    const bs = document.getElementById("btn-marcar-salida");
    if (bs) bs.onclick = async () => luego(await NegocioRemoto.practicasMarcar("salida"));
  },

  /* ===== Justificaciones (como justificaciones.php) ===== */
  async tabJustificaciones(div) {
    const r = await NegocioRemoto.practicasJustificaciones();
    const lista = r.registros || [];
    div.innerHTML =
      '<div class="fila"><p class="mudo">Justifica tus tardanzas, inasistencias o salidas anticipadas. El jefe las revisa.</p>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-justificar">+ Nueva justificación</button></span></div>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Fecha falta", val: f => UI.esc(f.fechaFalta) },
          { et: "Tipo", val: f => UI.esc(f.tipo) },
          { et: "Motivo", val: f => UI.esc((f.motivo || "").slice(0, 60)) + ((f.motivo || "").length > 60 ? "…" : "") },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Aprobada" ? "verde" : f.estado === "Rechazada" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Revisada", val: f => f.revisadoEn ? UI.esc(String(f.revisadoEn).slice(0, 10)) : '<span class="mudo">—</span>' }
        ],
        filas: lista, vacio: "Sin justificaciones"
      });
    document.getElementById("btn-justificar").onclick = () => {
      const dlg = UI.abrirModal(
        UI.formulario("justificaciones", {}, {}) + '<div id="j-err"></div>',
        { titulo: "Nueva justificación", grande: true, acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Enviar", "btn-primario", async () => {
            const datos = UI.leerFormulario(dlg);
            const res = await NegocioRemoto.crearJustificacion(datos);
            if (res.ok) { UI.cerrarModal(); UI.toast("Justificación enviada", "ok"); Router.refrescar(); }
            else document.getElementById("j-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
          }]
        ]});
    };
  },

  /* ===== Registrar Préstamo (como registrar_prestamo.php) ===== */
  async tabPrestamo(div) {
    const rEquipos = await NegocioRemoto.soporteLista("equipos");
    const prestables = (rEquipos.registros || []).filter(e => e.esPrestable && e.estado === "Operativo");
    const rPrestamos = await NegocioRemoto.practicasPrestamos();
    const activos = new Set((rPrestamos.registros || []).filter(p => p.estado === "Prestado").map(p => p.equipo));
    const libres = prestables.filter(e => !activos.has(e.codigo));

    div.innerHTML =
      '<div class="fila"><p class="mudo">Registra el préstamo de una laptop/proyector a un alumno. El equipo queda bloqueado hasta su devolución.</p>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-prestar"' + (libres.length ? "" : " disabled") + '>+ Registrar préstamo</button></span></div>' +
      '<p class="mudo">Equipos prestables libres ahora: <strong>' + libres.length + "</strong>" +
      (libres.length ? " (" + libres.map(e => UI.esc(e.codigo)).join(", ") + ")" : "") + "</p>";

    document.getElementById("btn-prestar").onclick = () => {
      const dlg = UI.abrirModal(
        UI.formulario("prestamosEquipos", {}, {}) + '<div id="p-err"></div>',
        { titulo: "Registrar préstamo a alumno", grande: true, acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Prestar", "btn-primario", async () => {
            const datos = UI.leerFormulario(dlg);
            const res = await NegocioRemoto.registrarPrestamo(datos);
            if (res.ok) { UI.cerrarModal(); UI.toast("Préstamo " + (res.registro?.codigo || "") + " registrado", "ok"); Router.refrescar(); }
            else document.getElementById("p-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
          }]
        ]});
    };
  },

  /* ===== Asistencia de Emergencia (como asistencia_emergencia.php) ===== */
  async tabEmergencia(div) {
    const r = await NegocioRemoto.practicasEmergencias();
    const lista = r.registros || [];
    const panelR = await NegocioRemoto.practicasPanel();
    const yaHoy = panelR.ok && panelR.registro.mi_emergencia_hoy;

    div.innerHTML =
      '<div class="fila"><p class="mudo">Úsalo cuando el jefe no esté disponible y no puedas marcar tu asistencia normal.</p>' +
      '<span class="lado-derecho"><button class="btn btn-peligro" id="btn-emergencia"' + (yaHoy ? " disabled" : "") + '> Registrar emergencia</button></span></div>' +
      (yaHoy ? '<p class="mudo">Hoy ya registraste una emergencia (' + UI.esc(yaHoy.estado) + ").</p>" : "") +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Fecha", val: f => UI.esc(f.fecha) },
          { et: "Hora", val: f => UI.esc((f.hora || "").slice(0,5)) },
          { et: "Motivo", val: f => UI.esc((f.motivo || "").slice(0, 60)) + ((f.motivo || "").length > 60 ? "…" : "") },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Validada" ? "verde" : f.estado === "Rechazada" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Validada", val: f => f.validadoEn ? UI.esc(String(f.validadoEn).slice(0, 10)) : '<span class="mudo">—</span>' }
        ],
        filas: lista, vacio: "Sin emergencias registradas"
      });

    const b = document.getElementById("btn-emergencia");
    if (b) b.onclick = () => {
      const dlg = UI.abrirModal(
        '<div class="campo"><label>Motivo de la emergencia</label><textarea id="e-motivo" rows="3" placeholder="Ej.: el jefe no llegó a tiempo, marqué entrada manual"></textarea></div><div id="e-err"></div>',
        { titulo: "Asistencia de emergencia", acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Registrar", "btn-primario", async () => {
            const res = await NegocioRemoto.registrarEmergencia({ motivo: document.getElementById("e-motivo").value });
            if (res.ok) { UI.cerrarModal(); UI.toast("Emergencia registrada", "ok"); Router.refrescar(); }
            else document.getElementById("e-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
          }]
        ]});
    };
  },

  /* ===== Historial de Préstamos (como historial_prestamos.php) ===== */
  async tabHistorial(div) {
    const r = await NegocioRemoto.practicasPrestamos();
    const lista = r.registros || [];
    const esGestor = Sesion.puedeGestionarIncidencias();
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Equipo", val: f => UI.esc((f.equipoNombre || f.equipo) + " (" + f.equipo + ")") },
      { et: "Alumno", val: f => UI.esc(f.estudianteNombre || f.estudiante) },
      { et: "Préstamo", val: f => UI.esc(f.fechaPrestamo + " " + (f.horaPrestamo || "").slice(0,5)) },
      { et: "Devolución", val: f => f.fechaDevolucion ? UI.esc(f.fechaDevolucion + " " + (f.horaDevolucion || "").slice(0,5)) : '<span class="mudo">—</span>' },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Devuelto" ? "verde" : f.estado === "Vencido" ? "rojo" : "azul") + '">' + UI.esc(f.estado) + "</span>" },
      { et: "Registró", val: f => UI.esc(f.registradoPor || f.registradoPor || "—") }
    ];
    if (esGestor) columnas.push({ et: "Acciones", cls: "acciones", val: f =>
      f.estado === "Prestado" ? '<button class="btn btn-chico" data-devolver="' + f.codigo + '">Devolver</button>' : "" });

    div.innerHTML = UI.tabla({ columnas, filas: lista, vacio: "Sin préstamos registrados" });
    div.querySelectorAll("[data-devolver]").forEach(b => b.onclick = () =>
      UI.confirmar("Devolver préstamo", "¿Registrar la devolución de " + b.dataset.devolver + "?", async () => {
        const res = await NegocioRemoto.devolverPrestamo(b.dataset.devolver);
        if (res.ok) { UI.toast("Devolución registrada", "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      }));
  }
};
