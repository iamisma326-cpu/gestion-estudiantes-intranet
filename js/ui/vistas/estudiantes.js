/* estudiantes.js — CRUD de estudiantes (Módulo M2) */
"use strict";

const VistaEstudiantes = {
  render(cont, params) {
    const todos = Store.leer("estudiantes");
    const q = (this._q || "").toLowerCase();
    const lista = todos.filter(e =>
      !q || (e.apellidos + " " + e.nombres + " " + e.dni + " " + e.codigo).toLowerCase().includes(q)
    );

    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Apellidos y nombres", val: f => UI.esc(f.apellidos + ", " + f.nombres) },
      { et: "DNI", val: f => UI.esc(f.dni) },
      { et: "Sexo", val: f => UI.chipSexo(f.sexo) },
      { et: "Distrito", val: f => UI.esc(f.distrito) },
      { et: "Teléfono", val: f => UI.esc(f.telefono || "—") },
      { et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico" data-editar="' + f.codigo + '">Editar</button> ' +
        '<button class="btn btn-chico btn-peligro" data-eliminar="' + f.codigo + '">Eliminar</button>' }
    ];

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Estudiantes</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-nuevo-est">+ Nuevo estudiante</button></span></div>' +
      '<div class="filtros"><div class="campo" style="flex:1;min-width:240px"><label>Buscar (apellidos, nombres, DNI, código)</label>' +
      '<input type="search" id="filtro-est" value="' + UI.esc(this._q || "") + '" placeholder="Ej.: Quispe o 71234567"></div></div>' +
      UI.contador(lista, "estudiante(s)") +
      UI.tabla({ columnas, filas: lista, vacio: "No hay estudiantes que coincidan" }) +
      "</div>";

    const input = document.getElementById("filtro-est");
    input.oninput = () => { this._q = input.value; Router.refrescar(); document.getElementById("filtro-est").focus(); };

    document.getElementById("btn-nuevo-est").onclick = () => this.formulario(null);
    cont.querySelectorAll("[data-editar]").forEach(b => b.onclick = () => this.formulario(Store.obtener("estudiantes", b.dataset.editar)));
    cont.querySelectorAll("[data-eliminar]").forEach(b =>
      b.onclick = () => {
        const id = b.dataset.eliminar;
        UI.confirmar("Eliminar estudiante", "¿Confirma eliminar al estudiante? Las matrículas y trámites se conservarán.", () => {
          const res = Store.eliminar("estudiantes", id);
          if (res.ok) { Sesion.registrarAccion("Eliminar estudiante", id); UI.toast("Estudiante eliminado", "ok"); }
          Router.refrescar();
        });
      });
  },

  formulario(registro) {
    const esNuevo = !registro;
    const def = ESQUEMA.estudiantes;
    const dlg = UI.abrirModal(
      /* foto y estado de foto se gestionan en el portal del estudiante (Cero Filas),
         no en el formulario de Secretaría */
      UI.formulario("estudiantes", registro || {}, { ocultar: ["foto", "fotoEstado", "motivoRechazoFoto", "reintentosFoto", "fechaAprobacionFoto"] }),
      {
        titulo: (esNuevo ? "Nuevo" : "Editar") + " estudiante", grande: true,
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Guardar", "btn-primario", () => {
            const datos = UI.leerFormulario(dlg);
            if (esNuevo) {
              /* estado documental inicial del nuevo estudiante */
              datos.fotoEstado = "Sin foto";
              datos.reintentosFoto = 0;
            }
            const res = esNuevo ? Store.insertar("estudiantes", datos) : Store.actualizar("estudiantes", registro[def.id], datos);
            if (UI.errores(res)) {
              Sesion.registrarAccion(esNuevo ? "Crear estudiante" : "Editar estudiante", res.registro.codigo + " — " + res.registro.apellidos);
              UI.cerrarModal(); UI.toast("Estudiante guardado", "ok"); Router.refrescar();
            } else dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }]
        ]
      });
  }
};
