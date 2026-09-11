/* proyectos.js — repositorio de proyectos (módulo 2026-09-10) */
"use strict";

const VistaProyectos = {
  filtroCategoria: "",
  filtroQ: "",

  async render(cont) {
    const esCurador = Sesion.puedeAprobarProyecto();
    const q = [];
    if (this.filtroCategoria) q.push("categoria=" + encodeURIComponent(this.filtroCategoria));
    if (this.filtroQ) q.push("q=" + encodeURIComponent(this.filtroQ));
    if (esCurador && this.filtroEstado) q.push("estado=" + encodeURIComponent(this.filtroEstado));
    const r = await Api.get("proyectos" + (q.length ? "?" + q.join("&") : ""));
    const lista = (r.registros || []);

    const columnas = [
      { et: "Título", val: f => "<strong>" + UI.esc(f.titulo) + "</strong>" },
      { et: "Autor", val: f => UI.esc(f.autorNombre || f.autor) },
      { et: "Carrera", val: f => UI.esc(f.carreraNombre || f.carrera || "—") },
      { et: "Categorías", val: f => (f.categorias || []).map(UI.esc).join(", ") },
      { et: "Vistas", val: f => f.vistas },
      { et: "Estado", val: f => '<span class="chip chip-' + (f.estado === "Publicado" ? "verde" : f.estado === "Rechazado" ? "rojo" : "ambar") + '">' + UI.esc(f.estado) + "</span>" }
    ];
    columnas.push({ et: "Acciones", cls: "acciones", val: f => {
      let btns = "";
      if (f.tieneArchivo) btns += '<button class="btn btn-chico" data-desc="' + f.codigo + '">Descargar</button> ';
      if (esCurador && f.estado === "Pendiente")
        btns += '<button class="btn btn-chico" data-aprobar="' + f.codigo + '">Aprobar</button> ' +
                '<button class="btn btn-chico btn-peligro" data-rechazar="' + f.codigo + '">Rechazar</button>';
      if (f.autor === Sesion.usuario.usuario && f.estado !== "Publicado")
        btns += '<button class="btn btn-chico btn-peligro" data-eliminar="' + f.codigo + '">✕</button>';
      return btns;
    }});

    cont.innerHTML =
      '<div class="tarjeta"><div class="fila"><h3>Repositorio de proyectos</h3>' +
      '<span class="lado-derecho"><button class="btn btn-primario" id="btn-publicar">+ Publicar proyecto</button></span></div>' +
      '<div class="filtros">' +
      '<div class="campo"><label>Categoría</label><select id="p-cat"><option value="">Todas</option>' +
      ["IA","Web","Móvil","Redes","Datos","Robótica","Otro"].map(c => '<option' + (c === this.filtroCategoria ? " selected" : "") + ">" + c + "</option>").join("") + "</select></div>" +
      '<div class="campo"><label>Buscar</label><input type="text" id="p-q" value="' + UI.esc(this.filtroQ) + '" placeholder="título, descripción..."></div>' +
      (esCurador ? '<div class="campo"><label>Estado</label><select id="p-est"><option value="">Todos</option>' +
        ["Pendiente","Publicado","Rechazado"].map(e => '<option' + (e === this.filtroEstado ? " selected" : "") + ">" + e + "</option>").join("") + "</select></div>" : "") +
      "</div>" +
      UI.tabla({ columnas, filas: lista, vacio: "No hay proyectos que coincidan" }) + "</div>";

    const refrescar = () => Router.refrescar();
    document.getElementById("p-cat").onchange = e => { this.filtroCategoria = e.target.value; refrescar(); };
    document.getElementById("p-q").onchange = e => { this.filtroQ = e.target.value; refrescar(); };
    if (document.getElementById("p-est")) document.getElementById("p-est").onchange = e => { this.filtroEstado = e.target.value; refrescar(); };
    document.getElementById("btn-publicar").onclick = () => this.formulario();

    const luego = res => { if (res.ok) { UI.toast("Hecho", "ok"); Router.refrescar(); } else UI.toast(res.errores.join("; "), "error"); };
    cont.querySelectorAll("[data-aprobar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.estadoProyecto(b.dataset.aprobar, "Publicado")));
    cont.querySelectorAll("[data-rechazar]").forEach(b => b.onclick = async () => luego(await NegocioRemoto.estadoProyecto(b.dataset.rechazar, "Rechazado", "No cumple los criterios del repositorio")));
    cont.querySelectorAll("[data-eliminar]").forEach(b => b.onclick = () => UI.confirmar("Eliminar proyecto", "¿Eliminar su proyecto definitivamente?", async () => luego(await NegocioRemoto.eliminarProyecto(b.dataset.eliminar))));
    cont.querySelectorAll("[data-desc]").forEach(b => b.onclick = async () => {
      const r2 = await NegocioRemoto.descargarProyecto(b.dataset.desc);
      if (r2.ok) {
        const a = document.createElement("a");
        a.href = r2.dataUrl; a.download = r2.nombre || (b.dataset.desc + ".pdf");
        a.click();
      } else UI.toast(r2.errores.join("; "), "error");
    });
  },

  formulario() {
    const dlg = UI.abrirModal(
      UI.formulario("proyectos", {}, { ocultar: ["codigo"] }) +
      '<div class="campo"><label>Categorías</label><div id="pr-cats">' +
      ["IA","Web","Móvil","Redes","Datos","Robótica","Otro"].map(c =>
        '<label class="check"><input type="checkbox" value="' + c + '"> ' + c + "</label>").join("") + "</div></div>" +
      '<div class="campo"><label>Archivo (PDF, máx 5MB)</label><input type="file" id="pr-file" accept="application/pdf"></div>' +
      '<div id="pr-err"></div>',
      { titulo: "Publicar proyecto", grande: true, acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Enviar a revisión", "btn-primario", () => this.enviar(dlg)]
      ]});
  },

  async enviar(dlg) {
    const datos = UI.leerFormulario(dlg);
    datos.categorias = Array.from(dlg.querySelectorAll("#pr-cats input:checked")).map(x => x.value);
    const file = document.getElementById("pr-file").files[0];
    if (file) {
      if (file.size > 5000000) { document.getElementById("pr-err").innerHTML = '<div class="alerta alerta-error">El archivo excede 5 MB</div>'; return; }
      datos.dataURL = await new Promise(res => { const fr = new FileReader(); fr.onload = () => res(fr.result); fr.readAsDataURL(file); });
      datos.nombreArchivo = file.name;
    }
    const res = await NegocioRemoto.publicarProyecto(datos);
    if (res.ok) { UI.cerrarModal(); UI.toast("Proyecto " + res.registro.codigo + " enviado a revisión", "ok"); Router.refrescar(); }
    else document.getElementById("pr-err").innerHTML = '<div class="alerta alerta-error">' + res.errores.join("<br>") + "</div>";
  }
};
