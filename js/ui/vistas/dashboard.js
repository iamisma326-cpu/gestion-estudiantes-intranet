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

    let tarjetas = "";
    if (rol !== "Estudiante") {
      tarjetas = '<div class="tarjetas-resumen">' +
        this._tarjeta(es, "Estudiantes registrados") +
        this._tarjeta(mat, "Matriculados " + (sem ? sem.codigo : "")) +
        this._tarjeta(tram, "Trámites pendientes") +
        this._tarjeta(carn, "Carnés de medio pasaje emitidos") +
        "</div>";
    } else {
      const codEst = this._estudianteDelUsuario();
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
      Estudiante: [["matriculas", "Mi matrícula"], ["tramites", "Mis trámites"], ["pagos", "Mis pagos"]]
    }[rol] || [];

    cont.innerHTML =
      '<div class="tarjeta"><h3>Bienvenido(a), ' + UI.esc(Sesion.usuario.nombre) + '</h3>' +
      '<p class="mudo">Rol: <span class="chip chip-azul">' + UI.esc(rol) + "</span> · Semestre activo: <span class=\"chip chip-verde\">" + UI.esc(sem ? sem.nombre : "ninguno") + "</span></p></div>" +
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
  },

  _tarjeta(valor, etiqueta) {
    return '<div class="tarjeta centrado-t" style="margin-bottom:0"><div class="resumen-num">' + UI.esc(String(valor)) + '</div><div class="resumen-et">' + UI.esc(etiqueta) + "</div></div>";
  },

  _estudianteDelUsuario() {
    /* usuario demo "estudiante" corresponde a Jhon Pérez Mamani (E0001); asociación por nombre */
    const u = Sesion.usuario.nombre.replace(/^(Lic\.|Ing\.)\s*/, "").trim();
    const e = Store.leer("estudiantes").find(x => (x.apellidos + " " + x.nombres).includes(u.split(" ")[0]));
    return e ? e.codigo : null;
  }
};
