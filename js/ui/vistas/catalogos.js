/* catalogos.js — CRUD de catálogos (Módulo M1) + Ingresantes */
"use strict";

const VistaCatalogos = {
  entidades: [
    ["carreras", "Carreras"], ["turnos", "Turnos"], ["ciclos", "Ciclos"], ["semestres", "Semestres"],
    ["conceptosPago", "Conceptos de pago"],
    ["tiposMatricula", "Tipos de matrícula"],
    ["vacantes", "Vacantes"], ["ingresantes", "Ingresantes"], ["usuarios", "Usuarios"]
  ],

  render(cont, params) {
    const entidad = params[0] || this.entidades[0][0];
    const lista = Store.leer(entidad);
    const def = ESQUEMA[entidad];

    const pestañas = this.entidades.map(([id, et]) =>
      '<a class="btn ' + (id === entidad ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/catalogos/' + id + '">' + UI.esc(et) + "</a>").join("");

    const columnas = def.campos.filter(c => !["creado", "actualizado"].includes(c.n)).map(c => ({
      et: c.et,
      val: f => {
        let v = f[c.n];
        if (c.ref) v = UI.ref(c.ref, v);
        if (c.tipo === "bool") v = v ? "Sí" : "No";
        if (c.n === "claveHash") v = "••••••";
        if (c.n === "semestre") v = UI.ref("semestres", v);
        if (c.n === "carrera") v = UI.ref("carreras", v);
        if (c.n === "turno") v = UI.ref("turnos", v);
        if (c.n === "ciclo") v = UI.ref("ciclos", v);
        if (c.n === "foto" || c.n === "voucher") v = v ? "📎" : "—";
        return UI.esc(v == null ? "—" : v);
      }
    }));
    columnas.push({
      et: "Acciones", cls: "acciones", val: f =>
        '<button class="btn btn-chico" data-editar="' + UI.esc(f[def.id]) + '">Editar</button> ' +
        (!Sesion.puedeGestionarTramites() ? "" : '<button class="btn btn-chico btn-peligro" data-eliminar="' + UI.esc(f[def.id]) + '">Eliminar</button>')
    });

    cont.innerHTML =
      '<div class="fila esp-mb">' + pestañas + "</div>" +
      '<div class="tarjeta"><div class="fila"><h3>' + UI.esc(this.entidades.find(e => e[0] === entidad)[1]) + "</h3>" +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-nuevo">+ Nuevo</button></span></div>' +
      '<div id="zona-errores"></div>' +
      UI.tabla({ columnas, filas: lista, vacio: "No hay registros. Use + Nuevo." }) +
      "</div>";

    document.getElementById("btn-nuevo").onclick = () => this.formulario(entidad, null);
    cont.querySelectorAll("[data-editar]").forEach(b =>
      b.onclick = () => this.formulario(entidad, Store.obtener(entidad, b.dataset.editar)));
    cont.querySelectorAll("[data-eliminar]").forEach(b =>
      b.onclick = () => {
        const id = b.dataset.eliminar;
        UI.confirmar("Eliminar registro", "¿Confirma eliminar este registro de <strong>" + UI.esc(this.entidades.find(e => e[0] === entidad)[1]) + "</strong>? Esta acción no se puede deshacer.", () => {
          const res = Store.eliminar(entidad, id);
          if (res.ok) { Sesion.registrarAccion("Eliminar catálogo", entidad + ": " + id); UI.toast("Registro eliminado", "ok"); }
          else UI.toast(res.errores.join("; "), "error");
          Router.refrescar();
        });
      });
  },

  formulario(entidad, registro) {
    const esNuevo = !registro;
    const def = ESQUEMA[entidad];
    const html = UI.formulario(entidad, registro || {}, { ocultar: ["claveHash", "foto", "voucher", "voucherEstado", "motivoRechazo", "fechaValidacion", "validadoPor", "intentos", "fotoEstado", "motivoRechazoFoto", "reintentosFoto", "fechaAprobacionFoto", "fecha", "fechaSolicitud", "fechaResolucion", "fechaEmision", "vigenciaHasta", "fechaConformidad", "conformidadPor", "voucherOk", "fotoOk", "etapa"] });
    const dlg = UI.abrirModal(html, {
      titulo: (esNuevo ? "Nuevo" : "Editar") + " — " + entidad,
      grande: true,
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Guardar", "btn-primario", () => {
          const datos = UI.leerFormulario(dlg);
          if (entidad === "usuarios") {
            if (esNuevo) {
              const clave = prompt("Contraseña para el nuevo usuario:");
              if (!clave) return;
              datos.claveHash = hashSimple(clave);
            }
            if (!datos.estado) datos.estado = "Activo";
          }
          if (entidad === "vacantes") {
            datos.codigo = (datos.semestre || "") + "-" + (datos.carrera || "") + "-" + (datos.turno || "");
          }
          if (entidad === "ingresantes") {
            if (!datos.estado) datos.estado = "Pendiente";
          }
          const res = esNuevo ? Store.insertar(entidad, datos) : Store.actualizar(entidad, registro[def.id], datos);
          if (UI.errores(res, dlg.querySelector("#zona-errores-modal") || null)) {
            /* al crear un ingresante, crear automáticamente el usuario
               (usuario = DNI, clave temporal = "12345678", forzarCambioClave) */
            if (esNuevo && entidad === "ingresantes" && res.registro) {
              const codUsu = "U" + String(Store.leer("usuarios").length + 1).padStart(3, "0");
              const uRes = Store.insertar("usuarios", {
                codigo: codUsu, usuario: datos.dni || "",
                claveHash: hashSimple("12345678"),
                rol: "Estudiante", nombre: (datos.apellidos || "") + " " + (datos.nombres || ""),
                correo: "", forzarCambioClave: true, primerIngreso: false,
                estado: "Activo"
              });
              if (uRes.ok) {
                Store.actualizar("ingresantes", res.registro.codigo, { estado: "Cargado" });
                Sesion.registrarAccion("Crear ingresante y usuario", res.registro.codigo + " → " + codUsu);
              } else {
                UI.toast("Ingresante guardado pero no se pudo crear el usuario: " + (uRes.errores || []).join("; "), "error");
                return;
              }
            } else {
              Sesion.registrarAccion(esNuevo ? "Crear catálogo" : "Editar catálogo", entidad + ": " + (res.registro ? res.registro[def.id] : ""));
            }
            UI.cerrarModal(); UI.toast("Guardado correctamente", "ok"); Router.refrescar();
          } else {
            dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }
        }]
      ]
    });
  }
};