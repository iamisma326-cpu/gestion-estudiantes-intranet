/* catalogos.js — CRUD de catálogos (Módulo M1) + Ingresantes */
"use strict";

const VistaCatalogos = {
  entidades: [
    ["carreras", "Carreras"], ["turnos", "Turnos"], ["ciclos", "Ciclos"], ["semestres", "Semestres"],
    ["conceptosPago", "Conceptos de pago"],
    ["tiposMatricula", "Tipos de matrícula"],
    ["vacantes", "Vacantes"], ["usuarios", "Usuarios"],
    ["cursosExternos", "Cursos externos"]
  ],

  render(cont, params) {
    const entidad = params[0] || this.entidades[0][0];
    if (entidad === "silabos") return this.renderSilabos(cont);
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
      b.onclick = async () => {
        const id = b.dataset.eliminar;
        UI.confirmar("Eliminar registro", "¿Confirma eliminar este registro de <strong>" + UI.esc(this.entidades.find(e => e[0] === entidad)[1]) + "</strong>? Esta acción no se puede deshacer.", async () => {
          const res = await Store.eliminar(entidad, id);
          if (res.ok) { UI.toast("Registro eliminado", "ok"); }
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
        ["Guardar", "btn-primario", async () => {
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
          if (entidad === "cursosExternos" && esNuevo) datos.codigo = undefined; /* autogenerado */
          const res = esNuevo ? await Store.insertar(entidad, datos) : await Store.actualizar(entidad, registro[def.id], datos);
          if (UI.errores(res, dlg.querySelector("#zona-errores-modal") || null)) {
            Sesion.registrarAccion(esNuevo ? "Crear catálogo" : "Editar catálogo", entidad + ": " + (res.registro ? res.registro[def.id] : ""));
            UI.cerrarModal(); UI.toast("Guardado correctamente", "ok"); Router.refrescar();
          } else {
            dlg.insertAdjacentHTML("afterbegin", '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>");
          }
        }]
      ]
    });
  },

  /* ===== SILABOS: pestaña especial con subida de PDF ===== */
  renderSilabos(cont) {
    const pestañas = this.entidades.map(([id, et]) =>
      '<a class="btn ' + (id === "silabos" ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/catalogos/' + id + '">' + UI.esc(et) + "</a>").join("");
    const silabos = Store.leer("silabos");
    const unidades = Store.leer("unidadesDidacticas");
    const semCod = Academico.semCod();

    const filas = silabos.map(s => {
      const u = Store.obtener("unidadesDidacticas", s.curso) || {};
      return "<tr>" +
        "<td>" + UI.esc(u.codigo || s.curso) + "</td>" +
        "<td>" + UI.esc(u.nombre || s.curso) + "</td>" +
        "<td>" + UI.esc(s.semestre) + "</td>" +
        "<td>" + UI.esc(s.nombreArchivo || "silabo.pdf") + "</td>" +
        '<td class="acciones">' +
        '<button class="btn btn-chico" data-sil-ver="' + s.codigo + '">Ver</button> ' +
        '<button class="btn btn-chico" data-sil-nuevo="' + s.curso + '">Reemplazar</button> ' +
        '<button class="btn btn-chico btn-peligro" data-sil-del="' + s.codigo + '">Eliminar</button>' +
        "</td></tr>";
    }).join("");

    const sinSilabo = unidades.filter(u => !silabos.some(s => s.curso === u.codigo && s.semestre === semCod));

    cont.innerHTML =
      '<div class="fila esp-mb">' + pestañas + '<a class="btn btn-fantasma btn-chico" href="#/catalogos/silabos">Silabos</a>' + "</div>" +
      '<div class="tarjeta esp-mb"><div class="fila"><h3>Subir silabo — semestre ' + UI.esc(semCod) + "</h3></div>" +
      '<div class="fila"><select id="sil-curso">' +
      sinSilabo.map(u => '<option value="' + u.codigo + '">' + UI.esc(u.codigo + " — " + u.nombre) + "</option>").join("") +
      '</select><button class="btn btn-primario" id="btn-sil-subir">Subir silabo (PDF)</button>' +
      '<input type="file" id="sil-file" accept="application/pdf" class="oculto"></div>' +
      (sinSilabo.length ? "" : '<p class="peq mudo">Todos los cursos del plan ya tienen silabo para ' + UI.esc(semCod) + ". Use «Reemplazar» en la tabla.</p>") +
      "</div>" +
      '<div class="tarjeta"><h3 class="esp-mt-0">Silabos publicados</h3>' +
      (silabos.length
        ? '<table class="tabla"><thead><tr><th>Código</th><th>Curso</th><th>Semestre</th><th>Archivo</th><th>Acciones</th></tr></thead><tbody>' + filas + "</tbody></table>"
        : '<p class="mudo">Aún no hay silabos publicados.</p>') + "</div>";

    /* subir nuevo */
    let cursoSel = null;
    document.getElementById("btn-sil-subir").onclick = () => {
      cursoSel = document.getElementById("sil-curso").value;
      if (!cursoSel) { UI.toast("No hay cursos pendientes de silabo", "error"); return; }
      document.getElementById("sil-file").click();
    };
    document.getElementById("sil-file").onchange = async e => {
      const archivo = e.target.files && e.target.files[0];
      if (!archivo || !cursoSel) return;
      if (archivo.size > Recursos.MAX_MB * 1024 * 1024) { UI.toast("El PDF excede " + Recursos.MAX_MB + " MB", "error"); return; }
      const lector = new FileReader();
      lector.onload = async ev => {
        const r = await Recursos.subirSilabo(cursoSel, semCod, ev.target.result, archivo.name, Sesion.usuario ? Sesion.usuario.usuario : "");
        UI.toast(r.ok ? "Silabo publicado" : r.errores.join("; "), r.ok ? "ok" : "error");
        if (r.ok) Router.refrescar();
      };
      lector.readAsDataURL(archivo);
    };
    /* reemplazar */
    document.querySelectorAll("[data-sil-nuevo]").forEach(b => b.onclick = async () => {
      const input = document.createElement("input");
      input.type = "file"; input.accept = "application/pdf";
      input.onchange = () => {
        const archivo = input.files && input.files[0];
        if (!archivo) return;
        const lector = new FileReader();
        lector.onload = async ev => {
          const r = await Recursos.subirSilabo(b.dataset.silNuevo, semCod, ev.target.result, archivo.name, Sesion.usuario ? Sesion.usuario.usuario : "");
          UI.toast(r.ok ? "Silabo actualizado" : r.errores.join("; "), r.ok ? "ok" : "error");
          if (r.ok) Router.refrescar();
        };
        lector.readAsDataURL(archivo);
      };
      input.click();
    });
    /* eliminar */
    document.querySelectorAll("[data-sil-del]").forEach(b => b.onclick = async () => {
      UI.confirmar("Eliminar silabo", "¿Confirma eliminar este silabo? Los estudiantes dejarán de verlo.", async () => {
        await Recursos.eliminarSilabo(b.dataset.silDel);
        UI.toast("Silabo eliminado", "ok");
        Router.refrescar();
      });
    });
    /* ver (abre en pestaña nueva vía blob) */
    document.querySelectorAll("[data-sil-ver]").forEach(b => b.onclick = () => {
      const s = Store.obtener("silabos", b.dataset.silVer);
      if (!s || !s.archivo) return;
      const a = document.createElement("a");
      a.href = s.archivo;
      a.download = s.nombreArchivo || ("silabo_" + s.curso + ".pdf");
      document.body.appendChild(a); a.click(); a.remove();
    });
  }
};