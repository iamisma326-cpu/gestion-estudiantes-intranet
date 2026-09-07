/* recursos.js — vista "Recursos académicos" del Estudiante:
   - Silabos: descarga el PDF de cada curso.
   - Cursos gratuitos: directorio de cursos externos certificados (enlace real).
   - Cuenta institucional: guía de beneficios (Drive, correo, licencias). */
"use strict";

const VistaRecursos = {
  render(cont, params) {
    const pestana = params[0] || "silabos";
    const pestanas = [
      ["silabos", "Silabos"],
      ["cursos", "Cursos gratuitos"],
      ["cuenta", "¿Qué puedes hacer con tu cuenta institucional?"]
    ].map(([id, et]) => '<a class="btn ' + (id === pestana ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/recursos/' + id + '">' + UI.esc(et) + "</a>").join("");

    let cuerpo = "";
    if (pestana === "cursos") cuerpo = this._cursos();
    else if (pestana === "cuenta") cuerpo = this._cuenta();
    else cuerpo = this._silabos();

    cont.innerHTML = '<div class="fila esp-mb">' + pestanas + "</div>" + cuerpo;
    this._bind();
  },

  _codEstudiante() { return VistaDashboard._estudianteDelUsuario(); },

  /* ---------- Silabos ---------- */
  _silabos() {
    const codEst = this._codEstudiante();
    const est = codEst ? Store.obtener("estudiantes", codEst) : null;
    const semCod = Academico.semCod();
    const unidades = est ? Academico.unidades(est.carrera) : [];
    if (!unidades.length) return '<div class="tarjeta"><p class="mudo">No hay cursos de tu carrera registrados.</p></div>';
    const filas = unidades.map(u => {
      const sil = Recursos.silaboDe(u.codigo);
      return "<tr>" +
        '<td style="font-weight:600">' + UI.esc(u.codigo) + "</td>" +
        "<td>" + UI.esc(u.nombre) + "</td>" +
        "<td>" + u.creditos + "</td>" +
        "<td>" + (sil
          ? '<button class="btn btn-chico btn-primario" data-descargar="' + sil.codigo + '">Descargar PDF</button>' +
            '<span class="peq mudo"> ' + UI.esc(sil.nombreArchivo || "silabo.pdf") + "</span>"
          : '<span class="chip chip-ambar">Aún no disponible</span>') + "</td>" +
        "</tr>";
    }).join("");
    return '<div class="tarjeta"><h3 class="esp-mt-0">Silabos de mis cursos — ' + UI.esc(UI.ref("carreras", est.carrera)) + "</h3>" +
      '<table class="tabla"><thead><tr><th>Código</th><th>Unidad didáctica</th><th>Créd.</th><th>Silabo</th></tr></thead><tbody>' + filas + "</tbody></table>" +
      '<p class="peq mudo">Los silabos son publicados por Secretaría Académica al inicio del semestre.</p></div>';
  },

  _descargarSilabo(codigo) {
    const sil = Store.obtener("silabos", codigo);
    if (!sil || !sil.archivo) { UI.toast("Silabo no disponible", "error"); return; }
    const a = document.createElement("a");
    a.href = sil.archivo;
    a.download = sil.nombreArchivo || ("silabo_" + sil.curso + ".pdf");
    document.body.appendChild(a);
    a.click();
    a.remove();
    UI.toast("Descargando silabo…", "ok");
  },

  /* ---------- Cursos gratuitos ---------- */
  _cursos() {
    const codEst = this._codEstudiante();
    const cursos = Recursos.cursosExternosActivos();
    const mis = codEst ? Recursos.certificadosDe(codEst) : [];
    const yaRegistrados = mis.map(c => c.curso);

    const tarjetas = cursos.map(c => {
      const registrado = yaRegistrados.includes(c.codigo);
      const reg = mis.find(x => x.curso === c.codigo);
      return '<div class="tarjeta tarjeta-curso">' +
        '<div class="fila"><h4 class="esp-mt-0">' + UI.esc(c.nombre) + "</h4>" +
        (c.certificado ? '<span class="chip chip-verde">Certificado gratis</span>' : "") + "</div>" +
        '<p class="peq mudo">' + UI.esc(c.entidad) + (c.duracion ? " · " + UI.esc(c.duracion) : "") + "</p>" +
        '<div class="fila">' +
        '<a class="btn btn-chico btn-primario" href="' + UI.esc(c.url) + '" target="_blank" rel="noopener noreferrer">Ir al curso ↗</a>' +
        (!registrado
          ? '<button class="btn btn-chico" data-cert="' + c.codigo + '">Registré mi certificado</button>'
          : (reg.validado
              ? '<span class="chip chip-verde">✓ Certificado validado</span>'
              : '<span class="chip chip-azul">Certificado por validar</span> ' +
                '<button class="btn btn-chico btn-peligro" data-cert-del="' + reg.codigo + '">Quitar</button>')) +
        "</div></div>";
    }).join("");

    const mios = mis.length
      ? '<div class="tarjeta esp-mb"><h3 class="esp-mt-0">Mis certificados registrados</h3><table class="tabla"><thead><tr><th>Curso</th><th>Entidad</th><th>Archivo</th><th>Estado</th></tr></thead><tbody>' +
        mis.map(x => "<tr><td>" + UI.esc(x.cursoDatos.nombre || x.curso) + "</td><td>" + UI.esc(x.cursoDatos.entidad || "—") + "</td>" +
          "<td>" + UI.esc(x.nombreArchivo || "certificado.pdf") + "</td><td>" +
          (x.validado ? '<span class="chip chip-verde">Validado</span>' : '<span class="chip chip-azul">Por validar</span>') + "</td></tr>").join("") +
        "</tbody></table></div>"
      : "";

    return mios +
      '<div class="tarjeta"><h3 class="esp-mt-0">Cursos gratuitos con certificado</h3>' +
      '<p class="peq mudo">Capacítate en paralelo con cursos gratuitos de entidades públicas y privadas. ' +
      "Termina el curso, descarga tu certificado y regístralo aquí para que Secretaría lo incorpore a tu expediente.</p>" +
      '<div class="grilla-2">' + tarjetas + "</div></div>";
  },

  /* ---------- Cuenta institucional ---------- */
  _cuenta() {
    const tarjetas = Recursos.beneficiosCuenta.map(b =>
      '<div class="tarjeta tarjeta-beneficio">' +
      '<div class="beneficio-icono">' + b.icono + "</div>" +
      "<h4>" + UI.esc(b.titulo) + "</h4>" +
      '<p class="peq">' + UI.esc(b.desc) + "</p></div>").join("");
    return '<div class="tarjeta esp-mb"><h3 class="esp-mt-0">¿Qué puedes hacer con tu cuenta institucional?</h3>' +
      '<p class="mudo">Tu cuenta @istpargentina.edu.pe (entregada por Coordinación Académica) te da acceso a un paquete de herramientas profesionales sin costo mientras seas estudiante.</p></div>' +
      '<div class="grilla-2">' + tarjetas + "</div>" +
      '<div class="tarjeta"><p class="peq mudo">El usuario y clave de estos servicios es tu correo institucional completo y la clave entregada por Coordinación Académica. Si perdiste tu clave, solicita el reinicio en mesa de partes.</p></div>';
  },

  /* ---------- acciones ---------- */
  _bind() {
    document.querySelectorAll("[data-descargar]").forEach(b => b.onclick = () => this._descargarSilabo(b.dataset.descargar));

    document.querySelectorAll("[data-cert]").forEach(b => b.onclick = async () => {
      const codEst = this._codEstudiante();
      const codCurso = b.dataset.cert;
      const input = document.createElement("input");
      input.type = "file";
      input.accept = "application/pdf";
      input.onchange = () => {
        const archivo = input.files && input.files[0];
        if (!archivo) return;
        if (archivo.size > Recursos.MAX_MB * 1024 * 1024) { UI.toast("El PDF excede " + Recursos.MAX_MB + " MB", "error"); return; }
        const lector = new FileReader();
        lector.onload = async ev => {
          const res = await Recursos.registrarCertificado(codEst, codCurso, ev.target.result, archivo.name);
          UI.toast(res.ok ? "Certificado registrado — por validar" : res.errores.join("; "), res.ok ? "ok" : "error");
          if (res.ok) Router.refrescar();
        };
        lector.readAsDataURL(archivo);
      };
      input.click();
    });

    document.querySelectorAll("[data-cert-del]").forEach(b => b.onclick = async () => {
      UI.confirmar("Quitar certificado", "¿Confirma quitar este certificado registrado?", async () => {
        await Store.eliminar("certificadosExternos", b.dataset.certDel);
        UI.toast("Certificado quitado", "ok");
        Router.refrescar();
      });
    });
  }
};
