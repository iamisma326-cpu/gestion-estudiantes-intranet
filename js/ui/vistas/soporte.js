/* soporte.js — apartado de Soporte Técnico: panel + inventario + practicantes (módulo 2026-09-10) */
"use strict";

const VistaSoporte = {
  tab: "equipos",

  async render(cont) {
    const esSoporte = Sesion.puedeGestionarSoporte();
    const esPracticante = Sesion.esRol("Practicante");

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Soporte Técnico</h3></div>' +
      '<div id="soporte-panel"></div>' +
      '<div class="tabs">' +
      ["equipos", "laboratorios", "mantenimientos", "practicantes"]
        .filter(t => esSoporte || t !== "practicantes")
        .map(t => '<button class="tab' + (this.tab === t ? " activa" : "") + '" data-tab="' + t + '">' +
          ({equipos: "Inventario", laboratorios: "Laboratorios", mantenimientos: "Mantenimientos", practicantes: "Practicantes"})[t] + "</button>").join("") +
      "</div><div id='soporte-cont'></div></div>";

    cont.querySelectorAll("[data-tab]").forEach(b => b.onclick = () => { this.tab = b.dataset.tab; Router.refrescar(); });

    /* panel de métricas */
    const r = await NegocioRemoto.soportePanel();
    if (r.ok) {
      const p = r.registro;
      document.getElementById("soporte-panel").innerHTML =
        '<div class="metricas">' +
        [["Equipos", p.equipos_total], ["Operativos", p.equipos_operativos], ["Laptops disp.", p.laptops_disponibles],
         ["Reservas pend.", p.reservas_pendientes], ["Incidencias abiertas", p.incidencias_abiertas],
         ...(p.mis_incidencias !== undefined ? [["Mías", p.mis_incidencias]] : []),
         ["Proyectos pend.", p.proyectos_pendientes]]
        .map(([et, v]) => '<div class="metrica"><span class="metrica-valor">' + v + '</span><span class="metrica-et">' + et + "</span></div>").join("") +
        "</div>";
    }

    if (this.tab === "equipos") return this.tabEquipos(cont, esSoporte);
    if (this.tab === "laboratorios") return this.tabLabs(cont, esSoporte);
    if (this.tab === "mantenimientos") return this.tabManttos(cont, esSoporte);
    return this.tabPracticantes(cont);
  },

  async tabEquipos(cont, esSoporte) {
    const r = await NegocioRemoto.soporteLista("equipos");
    const lista = r.registros || [];
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Equipo", val: f => UI.esc(f.nombre) },
      { et: "Tipo", val: f => UI.esc(f.tipoNombre || f.tipoEquipo) },
      { et: "Laboratorio", val: f => UI.esc(f.labNombre || "Itinerante") },
      { et: "Prestable", val: f => f.esPrestable ? "✓" : "—" },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Operativo" ? "verde" : f.estado === "Mantenimiento" ? "ambar" : "rojo") + '">' + UI.esc(f.estado) + "</span>" }
    ];
    if (esSoporte) columnas.push({ et: "Acciones", cls: "acciones", val: f =>
      '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button> ' +
      '<button class="btn btn-chico btn-peligro" data-eliminar="' + f.codigo + '">✕</button>' });

    const div = document.getElementById("soporte-cont");
    div.innerHTML =
      (esSoporte ? '<button class="btn btn-primario" id="btn-nuevo-equipo">+ Registrar equipo</button>' : '<p class="mudo">Inventario de solo lectura</p>') +
      UI.tabla({ columnas, filas: lista, vacio: "No hay equipos" });

    if (esSoporte) {
      document.getElementById("btn-nuevo-equipo").onclick = () => this.formEntidad("equipos");
      div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("equipos", b.dataset.editar));
      div.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = () => UI.confirmar("Eliminar equipo", "¿Eliminar el equipo " + b.dataset.eliminar + "?", async () => {
        const res = await NegocioRemoto.soporteEliminar("equipos", b.dataset.eliminar);
        if (res.ok) { UI.toast("Eliminado", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error");
      }));
    }
  },

  async tabLabs(cont, esSoporte) {
    const r = await NegocioRemoto.soporteLista("laboratorios");
    const lista = r.registros || [];
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Laboratorio", val: f => UI.esc(f.nombre) },
      { et: "Ubicación", val: f => UI.esc(f.ubicacion || "—") },
      { et: "Responsable", val: f => UI.esc(f.responsable || "—") },
      { et: "Activo", val: f => f.activo ? "✓" : "—" }
    ];
    if (esSoporte) columnas.push({ et: "Acciones", cls: "acciones", val: f =>
      '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button>' });

    const div = document.getElementById("soporte-cont");
    div.innerHTML =
      (esSoporte ? '<button class="btn btn-primario" id="btn-nuevo-lab">+ Nuevo laboratorio</button>' : "") +
      UI.tabla({ columnas, filas: lista, vacio: "No hay laboratorios" });
    if (esSoporte) {
      document.getElementById("btn-nuevo-lab").onclick = () => this.formEntidad("laboratorios");
      div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("laboratorios", b.dataset.editar));
    }
  },

  async tabManttos(cont, esSoporte) {
    const r = await NegocioRemoto.soporteLista("mantenimientos");
    const lista = r.registros || [];
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Equipo", val: f => UI.esc(f.equipoNombre || f.equipo) },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Tipo", val: f => UI.esc(f.tipo) },
      { et: "Realizó", val: f => UI.esc(f.realizadoPor || "—") },
      { et: "Costo", val: f => f.costo != null ? "S/ " + Number(f.costo).toFixed(2) : "—" }
    ];
    const div = document.getElementById("soporte-cont");
    div.innerHTML =
      (esSoporte ? '<button class="btn btn-primario" id="btn-nuevo-mt">+ Registrar mantenimiento</button>' : "") +
      UI.tabla({ columnas, filas: lista, vacio: "Sin mantenimientos" });
    if (esSoporte) document.getElementById("btn-nuevo-mt").onclick = () => this.formEntidad("mantenimientos");
  },

  async tabPracticantes(cont) {
    const r = await NegocioRemoto.soporteLista("practicantes");
    const lista = r.registros || [];
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Practicante", val: f => UI.esc((f.apellidos || "") + ", " + (f.nombres || "")) },
      { et: "DNI", val: f => UI.esc(f.dni) },
      { et: "Horario", val: f => UI.esc((f.horarioEntrada || "").slice(0,5) + " – " + (f.horarioSalida || "").slice(0,5)) },
      { et: "Supervisor", val: f => UI.esc(f.supervisor || "—") },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Activo" ? "verde" : "rojo") + '">' + UI.esc(f.estado) + "</span>" },
      { et: "Acciones", cls: "acciones", val: f => '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button>' }
    ];
    const div = document.getElementById("soporte-cont");
    div.innerHTML =
      '<button class="btn btn-primario" id="btn-nuevo-prac">+ Nuevo practicante</button>' +
      '<p class="mudo">El practicante se crea con persona + usuario; su clave inicial es su DNI.</p>' +
      UI.tabla({ columnas, filas: lista, vacio: "Sin practicantes" });
    document.getElementById("btn-nuevo-prac").onclick = () => this.formEntidad("practicantes");
    div.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formEntidad("practicantes", b.dataset.editar));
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
