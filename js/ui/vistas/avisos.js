/* avisos.js — envío de avisos de Secretaría Académica (Administrador/Secretaría):
   crear aviso (a un ROL completo o a usuarios específicos) + tabla de enviados
   con % leídos + retirar aviso del buzón de todos. */
"use strict";

const VistaAvisos = {
  render(cont) {
    cont.innerHTML =
      '<div class="fila esp-mb">' +
      '<button class="btn btn-primario" id="btn-nuevo-aviso">Nuevo aviso</button>' +
      "</div>" +
      '<div id="avisos-zona"></div>';
    document.getElementById("btn-nuevo-aviso").onclick = () => this._formulario();
    this._listar();
  },

  async _listar() {
    const zona = document.getElementById("avisos-zona");
    if (!zona) return;
    const r = await Api.get("avisos");
    const avisos = r.ok ? (r.registros || []) : [];

    const chipPorCategoria = {
      "Informativo": "chip-azul", "Urgente": "chip-rojo", "Fechas": "chip-ambar",
      "Académico": "chip-verde", "Pagos": "chip-ambar", "Prácticas": "chip-azul"
    };
    const columnas = [
      { et: "Código", val: f => UI.esc(f.codigo) },
      { et: "Título", val: f => "<strong>" + UI.esc(f.titulo) + "</strong><br><span class=\"peq mudo\">" + UI.esc(f.mensaje).slice(0, 80) + (f.mensaje.length > 80 ? "…" : "") + "</span>" },
      { et: "Categoría", val: f => '<span class="chip ' + (chipPorCategoria[f.categoria] || "chip-azul") + '">' + UI.esc(f.categoria) + "</span>" },
      { et: "Enviado a", val: f => UI.esc(f.rolDestino || "Individual") },
      { et: "Vigencia", val: f => UI.esc(f.vigenciaHasta || "—") },
      { et: "Fecha", val: f => UI.esc(f.fecha) },
      { et: "Lecturas", val: f => f.leidas + " de " + f.entregas + ' <span class="chip chip-azul">' + f.porcentajeLeidos + "%</span>" },
      { et: "Acciones", cls: "acciones", val: f => '<button class="btn btn-chico btn-peligro" data-retirar="' + UI.esc(f.codigo) + '">Retirar</button>' }
    ];

    zona.innerHTML =
      '<div class="tarjeta"><h3>Avisos enviados</h3>' +
      '<p class="mudo">Los avisos llegan al buzón de cada destinatario ("Mi Buzón"). Retirar un aviso lo elimina de todos los buzones.</p>' +
      UI.tabla({ columnas, filas: avisos, vacio: "Aún no se han enviado avisos" }) +
      "</div>";

    zona.querySelectorAll("[data-retirar]").forEach(btn => {
      btn.onclick = async () => {
        if (!confirm("¿Retirar este aviso de todos los buzones?")) return;
        const r2 = await Api.del("avisos/" + btn.dataset.retirar);
        if (r2.ok) { UI.toast("Aviso retirado", "ok"); this._listar(); }
        else UI.toast((r2.errores || ["No se pudo retirar"])[0], "mal");
      };
    });
  },

  _formulario() {
    const roles = ["TODOS", "Estudiante", "Docente", "Practicante", "Egresado", "Administrador", "Secretaría", "Tesorería", "Soporte"];
    const categorias = ["Informativo", "Urgente", "Fechas", "Académico", "Pagos", "Prácticas"];
    const usuarios = Store.leer("usuarios");
    const optRol = roles.map(r => '<option value="' + r + '">' + (r === "TODOS" ? "— Todos los usuarios —" : r) + "</option>").join("");
    const optCat = categorias.map(c => "<option>" + c + "</option>").join("");

    UI.abrirModal(
      '<div class="campo"><label>Título</label><input type="text" name="titulo" maxlength="150" placeholder="Ej.: Cierre de matrícula 2026-II"></div>' +
      '<div class="campo"><label>Categoría</label><select name="categoria">' + optCat + "</select></div>" +
      '<div class="campo"><label>Mensaje</label><textarea name="mensaje" rows="5" maxlength="1000" placeholder="Detalle del aviso…"></textarea></div>' +
      '<div class="campo"><label>Destino</label><select name="modo" id="av-modo">' +
      '<option value="rol">A un rol completo</option><option value="individual">A usuarios específicos</option></select></div>' +
      '<div class="campo" id="av-zona-rol"><label>Rol destino</label><select name="rolDestino">' + optRol + "</select></div>" +
      '<div class="campo" id="av-zona-ind" style="display:none"><label>Destinatarios (Ctrl para varios)</label>' +
      '<select name="destinatarios" multiple size="6">' +
      usuarios.map(u => '<option value="' + UI.esc(u.codigo) + '">' + UI.esc(u.nombre) + " (" + UI.esc(u.rol) + ")</option>").join("") +
      "</select></div>" +
      '<div class="campo"><label>Vigencia hasta (opcional)</label><input type="date" name="vigenciaHasta"></div>',
      {
        titulo: "Nuevo aviso de Secretaría Académica",
        acciones: [
          ["Cancelar", "btn-fantasma", () => UI.cerrarModal()],
          ["Enviar aviso", "btn-primario", async () => {
            const dlg = document.getElementById("modal-generico");
            const modo = dlg.querySelector('[name="modo"]').value;
            const cuerpo = {
              titulo: dlg.querySelector('[name="titulo"]').value.trim(),
              mensaje: dlg.querySelector('[name="mensaje"]').value.trim(),
              categoria: dlg.querySelector('[name="categoria"]').value,
              vigenciaHasta: dlg.querySelector('[name="vigenciaHasta"]').value || null
            };
            if (modo === "rol") {
              const rol = dlg.querySelector('[name="rolDestino"]').value;
              if (rol === "TODOS") cuerpo.rolDestino = "TODOS"; else cuerpo.rolDestino = rol;
            } else {
              cuerpo.destinatarios = [...dlg.querySelector('[name="destinatarios"]').selectedOptions].map(o => o.value);
            }
            const r = await Api.post("avisos", cuerpo);
            if (r.ok) {
              UI.cerrarModal();
              UI.toast("Aviso enviado a " + r.registro.entregas + " destinatario(s)", "ok");
              this._listar();
            } else {
              UI.toast((r.errores || ["No se pudo enviar"])[0], "mal");
            }
          }]
        ]
      }
    );

    /* alternar rol/individual */
    dlg.querySelector('[name="modo"]').onchange = e => {
      dlg.querySelector("#av-zona-rol").style.display = e.target.value === "rol" ? "" : "none";
      dlg.querySelector("#av-zona-ind").style.display = e.target.value === "individual" ? "" : "none";
    };
  }
};
