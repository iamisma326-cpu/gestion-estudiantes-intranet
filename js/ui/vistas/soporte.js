/* soporte.js — CENTRO DE CONTROL del Jefe de Soporte (labcontrol-style, 2026-09-11).
   Apartados como labcontrol/modulos/soporte:
   - Tomar Asistencia (asistencia_facial)      - Validar Emergencias (validar_emergencia)
   - Gestión de Practicantes (gestion_practicantes) - Justificaciones (revisar las del practicante)
   - Inventario (gestion_laboratorios + equipos) - Préstamos (registrar + historial)
   Hereda del módulo 2026-09-10: inventario, laboratorios, mantenimientos (tabs al final). */
"use strict";

const VistaSoporte = {
  tab: "asistencia",

  async render(cont) {
    const esSoporte = Sesion.puedeGestionarSoporte();
    if (!esSoporte) {
      /* el practicante ya tiene SU vista (#/practicante); esta es del jefe */
      cont.innerHTML = '<div class="tarjeta"><h3>Soporte Técnico</h3><p class="mudo">Vista del jefe de soporte. Los practicantes usan <a href="#/practicante">Mis Prácticas</a>.</p></div>';
      return;
    }

    const r = await NegocioRemoto.practicasPanel();
    const p = r.ok ? r.registro : {};

    const TABS = [
      ["asistencia", "Tomar Asistencia"], ["practicantes", "Practicantes"], ["emergencias", "Emergencias"],
      ["justificaciones", "Justificaciones"], ["prestamos", "Préstamos"],
      ["equipos", "Inventario"], ["laboratorios", "Laboratorios"], ["mantenimientos", "Mantenimientos"]
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Soporte Técnico — Centro de Control</h3>' +
      '<span class="lado-derecho chip chip-azul">Jefe: ' + UI.esc(Sesion.usuario.nombre) + "</span></div>" +
      '<div class="metricas">' +
      [["Practicantes activos", p.practicantes_activos ?? 0], ["Presentes hoy", p.asistencias_hoy_presentes ?? 0],
       ["Emergencias pend.", p.emergencias_pendientes ?? 0], ["Justif. pend.", p.justificaciones_pendientes ?? 0],
       ["Préstamos activos", p.prestamos_activos ?? 0],
       ["Equipos", (await NegocioRemoto.soportePanel()).registro?.equipos_total ?? "—"]]
      .map(([et, v]) => '<div class="metrica"><span class="metrica-valor">' + UI.esc(String(v)) + '</span><span class="metrica-et">' + et + "</span></div>").join("") +
      "</div>" +
      '<div class="tabs">' + TABS.map(([id, et]) =>
        '<button class="tab' + (this.tab === id ? " activa" : "") + '" data-tab="' + id + '">' + et + "</button>").join("") + "</div>" +
      '<div id="soporte-cont"></div></div>';

    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    const div = document.getElementById("soporte-cont");
    if (this.tab === "asistencia") return this.tabAsistencia(div);
    if (this.tab === "practicantes") return this.tabPracticantes(div);
    if (this.tab === "emergencias") return this.tabEmergencias(div);
    if (this.tab === "justificaciones") return this.tabJustificaciones(div);
    if (this.tab === "prestamos") return this.tabPrestamos(div);
    if (this.tab === "laboratorios") return this.tabLabs(div);
    if (this.tab === "mantenimientos") return this.tabManttos(div);
    return this.tabEquipos(div);
  },

  /* ===== Tomar Asistencia (como asistencia_facial.php): marcar por practicante ===== */
  async tabAsistencia(div) {
    const [rPracs, rAsist] = await Promise.all([NegocioRemoto.soporteLista("practicantes"), NegocioRemoto.practicasAsistencias()]);
    const pracs = (rPracs.registros || []).filter(p => p.estado === "Activo");
    const hoy = new Date().toISOString().slice(0, 10);
    const asistHoy = new Map((rAsist.registros || []).filter(a => a.fecha === hoy).map(a => [a.practicante, a]));

    div.innerHTML =
      '<p class="mudo">Marca la entrada o salida de cada practicante (hoy ' + hoy + ").</p>" +
      UI.tabla({
        columnas: [
          { et: "Practicante", val: f => UI.esc((f.apellidos || "") + ", " + (f.nombres || "")) },
          { et: "Horario", val: f => UI.esc((f.horarioEntrada || "").slice(0,5) + " – " + (f.horarioSalida || "").slice(0,5)) },
          { et: "Entrada hoy", val: f => { const a = asistHoy.get(f.codigo); return a ? '<span class="chip chip-verde">' + (a.horaEntrada || "").slice(0,5) + "</span>" : '<span class="chip chip-rojo">Sin marcar</span>'; } },
          { et: "Salida hoy", val: f => { const a = asistHoy.get(f.codigo); return a && a.horaSalida ? '<span class="chip chip-verde">' + a.horaSalida.slice(0,5) + "</span>" : '<span class="mudo">—</span>'; } },
          { et: "Acciones", cls: "acciones", val: f => {
            const a = asistHoy.get(f.codigo);
            if (!a) return '<button class="btn btn-chico" data-entrada="' + f.codigo + '">Marcar entrada</button>';
            if (!a.horaSalida) return '<button class="btn btn-chico" data-salida="' + f.codigo + '">Marcar salida</button>';
            return '<span class="mudo">Completo</span>';
          }}
        ],
        filas: pracs, vacio: "No hay practicantes activos"
      });

    const marcar = async (cod, accion) => {
      /* el jefe marca EN NOMBRE del practicante: usamos la API de registro manual */
      const res = accion === "entrada"
        ? await Api.post("practicas/asistencias", { practicante: cod, fecha: hoy, horaEntrada: new Date().toTimeString().slice(0,5), estado: "Presente" })
        : await Api.post("practicas/asistencias", { practicante: cod, fecha: hoy, horaEntrada: asistHoy.get(cod).horaEntrada.slice(0,5), horaSalida: new Date().toTimeString().slice(0,5), estado: "Completa" });
      if (res.ok) { UI.toast("Asistencia registrada", "ok"); Router.refrescar(); }
      else UI.toast(res.errores.join("; "), "error");
    };
    div.querySelectorAll("[data-entrada]").forEach(b => b.onclick = () => marcar(b.dataset.entrada, "entrada"));
    div.querySelectorAll("[data-salida]").forEach(b => b.onclick = () => marcar(b.dataset.salida, "salida"));
  },

  /* ===== Practicantes: gestión (heredado del módulo 2026-09-10) ===== */
  async tabPracticantes(div) {
    const r = await NegocioRemoto.soporteLista("practicantes");
    const lista = r.registros || [];
    div.innerHTML =
      '<button class="btn btn-primario" id="btn-nuevo-prac">+ Nuevo practicante</button>' +
      '<p class="mudo">El practicante se crea con persona + usuario; su clave inicial es su DNI.</p>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Practicante", val: f => UI.esc((f.apellidos || "") + ", " + (f.nombres || "")) },
          { et: "DNI", val: f => UI.esc(f.dni) },
          { et: "Horario", val: f => UI.esc((f.horarioEntrada || "").slice(0,5) + " – " + (f.horarioSalida || "").slice(0,5)) },
          { et: "Supervisor", val: f => UI.esc(f.supervisor || "—") },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Activo" ? "verde" : "rojo") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Acciones", cls: "acciones", val: f => '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button>' }
        ],
        filas: lista, vacio: "Sin practicantes"
      });
    document.getElementById("btn-nuevo-prac").onclick = () => this.formEntidad("practicantes");
    div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("practicantes", b.dataset.editar));
  },

  /* ===== Emergencias: validar/rechazar (como validar_emergencia.php) ===== */
  async tabEmergencias(div) {
    const r = await NegocioRemoto.practicasEmergencias();
    const lista = r.registros || [];
    div.innerHTML = UI.tabla({
      columnas: [
        { et: "Código", val: f => UI.esc(f.codigo) },
        { et: "Practicante", val: f => UI.esc(f.practicanteNombre || f.practicante) },
        { et: "Fecha", val: f => UI.esc(f.fecha + " " + (f.hora || "").slice(0,5)) },
        { et: "Motivo", val: f => UI.esc((f.motivo || "").slice(0, 50)) + ((f.motivo || "").length > 50 ? "…" : "") },
        { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Validada" ? "verde" : f.estado === "Rechazada" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" },
        { et: "Acciones", cls: "acciones", val: f => f.estado === "Pendiente"
          ? '<button class="btn btn-chico" data-validar="' + f.codigo + '">Validar</button> <button class="btn btn-chico btn-peligro" data-rechazar="' + f.codigo + '">Rechazar</button>'
          : (f.validadoPor ? UI.esc(f.validadoPor) : "") }
      ],
      filas: lista, vacio: "Sin emergencias"
    });
    const luego = res => { if (res.ok) { UI.toast("Hecho", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error"); };
    div.querySelectorAll("[data-validar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.validarEmergencia(b.dataset.validar, "Validada")));
    div.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = () =>
      UI.confirmar("Rechazar", "¿Rechazar la emergencia " + b.dataset.rechazar + "?", async () => luego(await NegocioRemoto.validarEmergencia(b.dataset.rechazar, "Rechazada"))));
  },

  /* ===== Justificaciones: revisar (aprobar/rechazar) ===== */
  async tabJustificaciones(div) {
    const r = await NegocioRemoto.practicasJustificaciones();
    const lista = r.registros || [];
    div.innerHTML = UI.tabla({
      columnas: [
        { et: "Código", val: f => UI.esc(f.codigo) },
        { et: "Practicante", val: f => UI.esc(f.practicanteNombre || f.practicante) },
        { et: "Falta", val: f => UI.esc(f.fechaFalta) },
        { et: "Tipo", val: f => UI.esc(f.tipo) },
        { et: "Motivo", val: f => UI.esc((f.motivo || "").slice(0, 50)) + ((f.motivo || "").length > 50 ? "…" : "") },
        { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Aprobada" ? "verde" : f.estado === "Rechazada" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" },
        { et: "Acciones", cls: "acciones", val: f => f.estado === "Pendiente"
          ? '<button class="btn btn-chico" data-aprobar="' + f.codigo + '">Aprobar</button> <button class="btn btn-chico btn-peligro" data-rechazar="' + f.codigo + '">Rechazar</button>'
          : "" }
      ],
      filas: lista, vacio: "Sin justificaciones"
    });
    const luego = res => { if (res.ok) { UI.toast("Hecho", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error"); };
    div.querySelectorAll("[data-aprobar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.revisarJustificacion(b.dataset.aprobar, "Aprobada")));
    div.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.revisarJustificacion(b.dataset.rechazar, "Rechazada")));
  },

  /* ===== Préstamos: registrar + historial (registrar_prestamo + historial soporte) ===== */
  async tabPrestamos(div) {
    const r = await NegocioRemoto.practicasPrestamos();
    const lista = r.registros || [];
    div.innerHTML =
      '<div class="fila"><p class="mudo">Préstamos de equipos a alumnos registrados por ti o tus practicantes.</p>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-prestar-jefe">+ Registrar préstamo</button></span></div>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Equipo", val: f => UI.esc((f.equipoNombre || f.equipo)) },
          { et: "Alumno", val: f => UI.esc(f.estudianteNombre || f.estudiante) },
          { et: "Préstamo", val: f => UI.esc(f.fechaPrestamo + " " + (f.horaPrestamo || "").slice(0,5)) },
          { et: "Devolución", val: f => f.fechaDevolucion ? UI.esc(f.fechaDevolucion + " " + (f.horaDevolucion || "").slice(0,5)) : '<span class="mudo">—</span>' },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Devuelto" ? "verde" : f.estado === "Vencido" ? "rojo" : "azul") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Acciones", cls: "acciones", val: f => f.estado === "Prestado"
            ? '<button class="btn btn-chico" data-devolver="' + f.codigo + '">Devolver</button>' : "" }
        ],
        filas: lista, vacio: "Sin préstamos"
      });
    document.getElementById("btn-prestar-jefe").onclick = () => {
      const dlg = UI.abrirModal(
        UI.formulario("prestamosEquipos", {}, {}) + '<div id="pj-err"></div>',
        { titulo: "Registrar préstamo a alumno", grande: true, acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Prestar", "btn-primario", async () => {
            const datos = UI.leerFormulario(dlg);
            const res = await NegocioRemoto.registrarPrestamo(datos);
            if (res.ok) { UI.cerrarModal(); UI.toast("Préstamo registrado", "ok"); Router.refrescar(); }
            else document.getElementById("pj-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
          }]
        ]});
    };
    div.querySelectorAll("[data-devolver]").forEach(b => b.onclick = () =>
      UI.confirmar("Devolver préstamo", "¿Registrar la devolución de " + b.dataset.devolver + "?", async () => {
        const res = await NegocioRemoto.devolverPrestamo(b.dataset.devolver);
        if (res.ok) { UI.toast("Devolución registrada", "ok"); Router.refrescar(); }
        else UI.toast(res.errores.join("; "), "error");
      }));
  },

  /* ===== Inventario / Laboratorios / Mantenimientos (heredados 2026-09-10) ===== */

  async tabEquipos(div) {
    const r = await NegocioRemoto.soporteLista("equipos");
    const lista = r.registros || [];
    div.innerHTML =
      '<button class="btn btn-primario" id="btn-nuevo-equipo">+ Registrar equipo</button>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Equipo", val: f => UI.esc(f.nombre) },
          { et: "Tipo", val: f => UI.esc(f.tipoNombre || f.tipoEquipo) },
          { et: "Laboratorio", val: f => UI.esc(f.labNombre || "Itinerante") },
          { et: "Prestable", val: f => f.esPrestable ? "✓" : "—" },
          { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Operativo" ? "verde" : f.estado === "Mantenimiento" ? "ambar" : "rojo") + '">' + UI.esc(f.estado) + "</span>" },
          { et: "Acciones", cls: "acciones", val: f =>
            '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button> ' +
            '<button class="btn btn-chico btn-peligro" data-eliminar="' + f.codigo + '">✕</button>' }
        ],
        filas: lista, vacio: "No hay equipos"
      });
    document.getElementById("btn-nuevo-equipo").onclick = () => this.formEntidad("equipos");
    div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("equipos", b.dataset.editar));
    div.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = () => UI.confirmar("Eliminar equipo", "¿Eliminar el equipo " + b.dataset.eliminar + "?", async () => {
      const res = await NegocioRemoto.soporteEliminar("equipos", b.dataset.eliminar);
      if (res.ok) { UI.toast("Eliminado", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
    }));
  },

  async tabLabs(div) {
    const r = await NegocioRemoto.soporteLista("laboratorios");
    const lista = r.registros || [];
    div.innerHTML =
      '<button class="btn btn-primario" id="btn-nuevo-lab">+ Nuevo laboratorio</button>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Laboratorio", val: f => UI.esc(f.nombre) },
          { et: "Ubicación", val: f => UI.esc(f.ubicacion || "—") },
          { et: "Responsable", val: f => UI.esc(f.responsable || "—") },
          { et: "Activo", val: f => f.activo ? "✓" : "—" }
        ],
        filas: lista, vacio: "No hay laboratorios"
      });
    document.getElementById("btn-nuevo-lab").onclick = () => this.formEntidad("laboratorios");
    div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("laboratorios", b.dataset.editar));
  },

  async tabManttos(div) {
    const r = await NegocioRemoto.soporteLista("mantenimientos");
    const lista = r.registros || [];
    div.innerHTML =
      '<button class="btn btn-primario" id="btn-nuevo-mt">+ Registrar mantenimiento</button>' +
      UI.tabla({
        columnas: [
          { et: "Código", val: f => UI.esc(f.codigo) },
          { et: "Equipo", val: f => UI.esc(f.equipoNombre || f.equipo) },
          { et: "Fecha", val: f => UI.esc(f.fecha) },
          { et: "Tipo", val: f => UI.esc(f.tipo) },
          { et: "Realizó", val: f => UI.esc(f.realizadoPor || "—") },
          { et: "Costo", val: f => f.costo != null ? "S/ " + Number(f.costo).toFixed(2) : "—" }
        ],
        filas: lista, vacio: "Sin mantenimientos"
      });
    document.getElementById("btn-nuevo-mt").onclick = () => this.formEntidad("mantenimientos");
  },

  formEntidad(ent, cod) {
    const defs = { equipos: "equipos", laboratorios: "laboratorios", mantenimientos: "mantenimientos", practicantes: "practicantes" };
    const reg = cod ? (Store.obtener(defs[ent], cod) || {}) : {};
    const dlg = UI.abrirModal(
      UI.formulario(defs[ent], reg, cod ? { ocultar: ["codigo"] } : { ocultar: ["codigo"] }) + '<div id="f-err"></div>',
      { titulo: (cod ? "Editar " : "Nuevo ") + ({equipos:"equipo",laboratorios:"laboratorio",mantenimientos:"mantenimiento",practicantes:"practicante"})[ent], grande: true, acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Guardar", "btn-primario", async () => {
          const datos = UI.leerFormulario(dlg);
          const res = cod
            ? await NegocioRemoto.soporteActualizar(ent, cod, datos)
            : await NegocioRemoto.soporteCrear(ent, datos);
          if (res.ok) { UI.cerrarModal(); UI.toast("Guardado", "ok"); Router.refrescar(); }
          else document.getElementById("f-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
        }]
      ]});
  }
};
