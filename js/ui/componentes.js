/* componentes.js — helpers de UI reutilizables (tablas, formularios, modales, toasts) */
"use strict";

const UI = {
  esc(v) {
    return String(v ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  },

  toast(msg, tipo) {
    const cont = document.getElementById("toasts");
    const div = document.createElement("div");
    div.className = "toast" + (tipo ? " toast-" + tipo : "");
    div.textContent = msg;
    cont.appendChild(div);
    setTimeout(() => div.remove(), 3500);
  },

  abrirModal(html, { titulo = "", grande = false, acciones = [] } = {}) {
    const dlg = document.getElementById("modal-generico");
    dlg.className = grande ? "grande" : "";
    dlg.innerHTML = (titulo ? "<h3>" + UI.esc(titulo) + "</h3>" : "") + html +
      '<div class="esp-mt fila" style="justify-content:flex-end" id="modal-acciones"></div>';
    const cont = dlg.querySelector("#modal-acciones");
    acciones.forEach(([texto, clase, fn]) => {
      const b = document.createElement("button");
      b.className = "btn " + (clase || "");
      b.textContent = texto;
      b.onclick = fn;
      cont.appendChild(b);
    });
    dlg.showModal();
    return dlg;
  },

  cerrarModal() {
    const dlg = document.getElementById("modal-generico");
    if (dlg.open) dlg.close();
  },

  confirmar(titulo, mensaje, alAceptar) {
    this.abrirModal("<p>" + mensaje + "</p>", {
      titulo,
      acciones: [
        ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
        ["Confirmar", "btn-peligro", () => { UI.cerrarModal(); alAceptar(); }]
      ]
    });
  },

  /* ===== etiquetas de referencia ===== */
  ref(entidad, codigo) {
    const r = Store.obtener(entidad, codigo);
    if (!r) return codigo || "—";
    if (entidad === "estudiantes") return r.apellidos + ", " + r.nombres;
    if (entidad === "conceptosPago") return r.nombre;
    return r.nombre || r.apellidos || codigo;
  },

  chipEstado(estado) {
    const mapa = {
      "Matriculado": "chip-verde", "En trámite": "chip-ambar", "Reservada": "chip-ambar", "Anulada": "chip-rojo",
      "Activo": "chip-verde", "Inactivo": "chip-rojo",
      "Emitido": "chip-azul", "Entregado": "chip-verde",
      "Editable": "chip-ambar", "Registrado": "chip-verde", "Aplazado registrado": "chip-azul"
    };
    const cls = mapa[estado] || ESTADOS_TRAMITE_COLOR[estado] || "";
    return '<span class="chip ' + cls + '">' + UI.esc(estado) + "</span>";
  },

  chipSexo(s) { return '<span class="chip">' + UI.esc(s) + "</span>"; },

  /* ===== select ===== */
  opciones(entidad, valorSel, conVacio) {
    const lista = Store.leer(entidad);
    let html = conVacio ? '<option value="">— Seleccione —</option>' : "";
    for (const item of lista) {
      const v = item[ESQUEMA[entidad].id];
      const et = this.ref(entidad, v);
      html += '<option value="' + UI.esc(v) + '"' + (String(v) === String(valorSel) ? " selected" : "") + ">" + UI.esc(et) + "</option>";
    }
    return html;
  },

  opcionesLista(valores, valorSel, conVacio) {
    let html = conVacio ? '<option value="">— Seleccione —</option>' : "";
    for (const v of valores)
      html += '<option value="' + UI.esc(v) + '"' + (v === valorSel ? " selected" : "") + ">" + UI.esc(v) + "</option>";
    return html;
  },

  /* ===== formulario a partir del esquema ===== */
  formulario(entidad, datos = {}, { soloLectura = [], ocultar = [] } = {}) {
    const def = ESQUEMA[entidad];
    let html = '<div class="grilla">';
    for (const c of def.campos) {
      if (ocultar.includes(c.n)) continue;
      const ro = soloLectura.includes(c.n) || c.soloLectura;
      const v = datos[c.n] ?? "";
      const req = c.req ? " required" : "";
      const dis = ro ? " disabled" : "";
      html += '<div class="campo"><label>' + UI.esc(c.et) + (c.req ? " *" : "") + "</label>";
      if (ro) {
        html += '<input type="text" value="' + UI.esc(v) + '" disabled>';
      } else if (c.opciones) {
        html += '<select name="' + c.n + '"' + req + ">" + this.opcionesLista(c.opciones, v, true) + "</select>";
      } else if (c.ref) {
        html += '<select name="' + c.n + '"' + req + ">" + this.opciones(c.ref, v, true) + "</select>";
      } else if (c.tipo === "textarea") {
        html += '<textarea name="' + c.n + '" rows="3"' + req + ">" + UI.esc(v) + "</textarea>";
      } else {
        const tipo = c.tipo === "number" ? "number" : c.tipo === "date" ? "date" : c.tipo === "time" ? "time" : c.tipo === "email" ? "email" : "text";
        html += '<input type="' + tipo + '" name="' + c.n + '" value="' + UI.esc(v) + '"' + req + (c.min != null ? " min=\"" + c.min + "\"" : "") + (c.max != null ? " max=\"" + c.max + "\"" : "") + ">";
      }
      html += "</div>";
    }
    html += "</div>";
    return html;
  },

  leerFormulario(contenedor) {
    const datos = {};
    contenedor.querySelectorAll("input[name], select[name], textarea[name]").forEach(el => {
      if (el.disabled) return;
      datos[el.name] = el.type === "number" ? (el.value === "" ? "" : Number(el.value)) : el.value;
    });
    return datos;
  },

  errores(res, contenedor) {
    if (res.ok) return true;
    const msg = res.errores.join("<br>");
    if (contenedor) contenedor.innerHTML = '<div class="alerta alerta-error">' + msg + "</div>";
    else UI.toast(msg.replace(/<br>/g, " "), "error");
    return false;
  },

  /* ===== tabla genérica ===== */
  tabla({ columnas, filas, vacio = "Sin registros" }) {
    if (!filas.length) return '<p class="mudo">' + UI.esc(vacio) + "</p>";
    let html = '<div class="tabla-envuelta"><table><thead><tr>';
    columnas.forEach(c => { html += "<th>" + UI.esc(c.et) + "</th>"; });
    html += "</tr></thead><tbody>";
    filas.forEach(f => {
      html += "<tr>";
      columnas.forEach(c => { html += "<td" + (c.cls ? ' class="' + c.cls + '"' : "") + ">" + c.val(f) + "</td>"; });
      html += "</tr>";
    });
    html += "</tbody></table></div>";
    return html;
  },

  contador(lista, texto) {
    return '<p class="mudo">' + lista.length + " " + UI.esc(texto || "registro(s)") + "</p>";
  }
};
