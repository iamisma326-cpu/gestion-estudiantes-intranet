/* dashboard.js — resumen por rol */
"use strict";

const VistaDashboard = {
  render(cont) {
    const rol = Sesion.usuario.rol;
    const sem = Pagos.semestreActivo();
    const es = Store.leer("estudiantes").length;
    const mat = Store.leer("matriculas").filter(m => m.estado === "Matriculado" && m.semestre === (sem ? sem.codigo : "")).length;
    const tram = Store.leer("tramites").filter(t => t.estado === "Pendiente").length;
    const carn = Store.leer("carnes").length;
    let codEst = null; /* ficha del estudiante logueado (alcance de función) */

    let tarjetas = "";
    if (rol !== "Estudiante") {
      tarjetas = '<div class="tarjetas-resumen">' +
        this._tarjeta(es, "Estudiantes registrados") +
        this._tarjeta(mat, "Matriculados " + (sem ? sem.codigo : "")) +
        this._tarjeta(tram, "Trámites pendientes") +
        this._tarjeta(carn, "Carnés de medio pasaje emitidos") +
        "</div>";
    } else {
      codEst = this._estudianteDelUsuario();
      const miMat = codEst ? Matriculas.vigente(codEst, sem ? sem.codigo : "") : null;
      const misTram = codEst ? Tramites.porEstudiante(codEst).length : 0;
      const miCarne = codEst ? Tramites.carnéDe(codEst, sem ? sem.codigo : "") : null;
      tarjetas = '<div class="tarjetas-resumen">' +
        this._tarjeta(miMat ? miMat.estado : "Sin matrícula", "Mi matrícula " + (sem ? sem.codigo : "")) +
        this._tarjeta(miMat ? UI.ref("ciclos", miMat.ciclo) + " / " + UI.ref("turnos", miMat.turno) : "—", "Ciclo / Turno") +
        this._tarjeta(miCarne ? miCarne.estado : "Sin carné", "Mi carné de medio pasaje") +
        this._tarjeta(misTram, "Mis trámites") +
        "</div>";
    }

    const accesos = {
      Administrador: [["catalogos", "Catálogos"], ["bandejas", "Validaciones"], ["estudiantes", "Estudiantes"], ["matriculas", "Matrículas"], ["tramites", "Trámites"], ["pagos", "Pagos"], ["reportes", "Nóminas"]],
      "Secretaría": [["bandejas", "Validaciones"], ["estudiantes", "Estudiantes"], ["matriculas", "Matrículas"], ["tramites", "Trámites"], ["pagos", "Pagos"], ["reportes", "Nóminas"]],
      "Tesorería": [["bandejas", "Validar vouchers"], ["pagos", "Pagos"]],
      "Docente": [["mis-cursos", "Mis cursos"]],
      Estudiante: [["matriculas", "Mi matrícula"], ["academica", "Académica"], ["tramites", "Mis trámites"], ["pagos", "Mis pagos"]]
    }[rol] || [];

    /* paneles exclusivos del estudiante: encuestas pendientes + auto-asistencia */
    let panelesEstudiante = "";
    if (rol === "Estudiante" && codEst) {
      const pendientes = Academico.pendientesDe(codEst);
      if (pendientes.length) {
        panelesEstudiante += '<div class="tarjeta esp-mb" style="border-left:4px solid #d97706"><h3 class="esp-mt-0">Evaluaciones pendientes</h3>' +
          '<p class="mudo">Debes resolver estas encuestas para poder visualizar tus notas definitivas.</p>' +
          pendientes.map(e => '<div class="fila"><span>' + UI.esc(e.titulo) + '</span>' +
            '<button class="btn btn-primario btn-chico" data-resolver="' + e.codigo + '">Resolver</button></div>').join("") +
          '<div id="zona-encuesta"></div></div>';
      }
      /* cursos con ventana activa hoy (por turnos de sus horarios) */
      const unidadesHoy = Store.leer("autoAsistenciaVentanas").filter(v => v.activa && v.fecha === hoyISO()).map(v => v.unidad);
      if (unidadesHoy.length) {
        panelesEstudiante += '<div class="tarjeta esp-mb"><h3 class="esp-mt-0">Auto-asistencia — ' + UI.esc(hoyISO()) + '</h3>' +
          unidadesHoy.map(cod => {
            const u = Academico.unidad(cod) || {};
            const ya = Store.leer("asistencias").some(a => a.estudiante === codEst && a.unidad === cod && a.fecha === hoyISO());
            return '<div class="fila"><span>' + UI.esc(u.nombre || cod) + '</span>' +
              (ya ? '<span class="chip chip-verde">Asistencia registrada</span>'
                  : '<button class="btn btn-primario btn-chico" data-auto-asis="' + cod + '">Confirmar mi asistencia</button>') +
              '</div>';
          }).join("") + '</div>';
      }
    }

    cont.innerHTML =
      '<div class="tarjeta"><h3>Bienvenido(a), ' + UI.esc(Sesion.usuario.nombre) + '</h3>' +
      '<p class="mudo">Rol: <span class="chip chip-azul">' + UI.esc(rol) + "</span> · Semestre activo: <span class=\"chip chip-verde\">" + UI.esc(sem ? sem.nombre : "ninguno") + "</span></p></div>" +
      panelesEstudiante +
      tarjetas +
      '<div class="tarjeta"><h3>Accesos rápidos</h3><div class="fila">' +
      accesos.map(([id, et]) => '<a class="btn btn-primario" href="#/' + id + '">' + UI.esc(et) + "</a>").join("") +
      "</div></div>" +
      '<div class="tarjeta"><h3>Flujo de matrícula (referencia)</h3><ol class="pasos">' +
      "<li>El <strong>estudiante</strong> inicia su trámite y sube el <strong>voucher</strong> de pago y su <strong>foto</strong> (Paso 2: carga documentaria).</li>" +
      "<li><strong>Tesorería</strong> valida el voucher; <strong>Secretaría</strong> revisa la foto (Paso 3: doble validación en paralelo).</li>" +
      "<li>Con ambos documentos aprobados, la matrícula pasa a <strong>Matriculado</strong> y el estudiante descarga su <strong>Ficha PDF</strong> (Paso 4).</li>" +
      "<li>Con matrícula vigente puede <strong>solicitar el carné de medio pasaje</strong>.</li>" +
      "</ol></div>";

    /* acciones de los paneles del estudiante */
    document.querySelectorAll("[data-auto-asis]").forEach(b => b.onclick = async () => {
      const r = await Academico.confirmarAsistencia(codEst, b.dataset.autoAsis);
      UI.toast(r.ok ? "Asistencia registrada" : r.errores[0], r.ok ? "ok" : "error");
      if (r.ok) this.render(cont);
    });
    document.querySelectorAll("[data-resolver]").forEach(b => b.onclick = () => {
      this._formEncuesta(document.getElementById("zona-encuesta"), codEst, b.dataset.resolver, cont);
    });
  },

  _formEncuesta(zona, codEst, codEncuesta, cont) {
    const enc = Store.obtener("encuestas", codEncuesta);
    if (!enc) return;
    zona.innerHTML = '<h4 style="margin:1rem 0 .5rem">' + UI.esc(enc.titulo) + '</h4>' +
      (enc.preguntas || []).map((p, i) =>
        '<div class="esp-mb"><label>' + UI.esc(p) + '</label><div class="fila">' +
        [1, 2, 3, 4, 5].map(n => '<label class="chip-escala"><input type="radio" name="enc-' + i + '" value="' + n + '"> ' + n + '</label>').join("") +
        '</div></div>').join("") +
      '<button class="btn btn-primario" id="btn-enviar-encuesta">Enviar evaluación</button>';
    document.getElementById("btn-enviar-encuesta").onclick = async () => {
      const respuestas = (enc.preguntas || []).map((p, i) => {
        const sel = zona.querySelector('input[name="enc-' + i + '"]:checked');
        return sel ? Number(sel.value) : null;
      });
      const r = await Academico.responderEncuesta(codEst, codEncuesta, respuestas);
      UI.toast(r.ok ? "Gracias por tu evaluación" : r.errores[0], r.ok ? "ok" : "error");
      if (r.ok) this.render(cont);
    };
  },

  _tarjeta(valor, etiqueta) {
    return '<div class="tarjeta centrado-t" style="margin-bottom:0"><div class="resumen-num">' + UI.esc(String(valor)) + '</div><div class="resumen-et">' + UI.esc(etiqueta) + "</div></div>";
  },

  _estudianteDelUsuario() {
    /* mapeo determinista: el usuario del estudiante demo es su DNI (74296138).
       Para otros usuarios con rol Estudiante, asociación por nombre. */
    const u = Sesion.usuario;
    const porDNI = Store.leer("estudiantes").find(x => x.dni === u.usuario);
    if (porDNI) return porDNI.codigo;
    const nombre = u.nombre.replace(/^(Lic\.|Ing\.)\s*/, "").trim();
    const e = Store.leer("estudiantes").find(x => (x.apellidos + " " + x.nombres).includes(nombre.split(" ")[0]));
    return e ? e.codigo : null;
  }
};
