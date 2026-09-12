/* documentos.js — documentos imprimibles: ficha, nómina, recibo, constancias, carné */
"use strict";

const Documentos = {
  /* abre overlay con el documento y botones imprimir/cerrar */
  mostrar(htmlInterno, titulo) {
    const previo = document.getElementById("doc-envuelta");
    if (previo) previo.remove();
    const env = document.createElement("div");
    env.id = "doc-envuelta";
    env.className = "doc-envuelta";
    env.innerHTML =
      '<div class="doc-acciones">' +
      '<button class="btn btn-primario" onclick="window.print()">Imprimir / Guardar PDF</button>' +
      '<button class="btn btn-fantasma" onclick="this.closest(\'#doc-envuelta\').remove()">Cerrar</button>' +
      "</div>" +
      '<div class="doc-hoja" id="area-documento">' + htmlInterno + "</div>";
    document.body.appendChild(env);
  },

  cabecera(titulo, subtitulo) {
    return '<div class="doc-cabecera"><span class="doc-logo">IA</span><div class="doc-titulo">INSTITUTO ARGENTINA — INSTITUTO SUPERIOR TECNOLÓGICO<small>Lima — Perú · Sistema de Gestión de Estudiantes</small></div></div>' +
      '<h3 class="centrado-t">' + UI.esc(titulo) + "</h3>" +
      (subtitulo ? '<p class="centrado-t doc-sub">' + UI.esc(subtitulo) + "</p>" : "");
  },

  pie(firmas) {
    const firmasHtml = (firmas || ["Secretaría General", "V°B° Dirección"]).map(f =>
      '<div class="doc-firma">' + UI.esc(f) + "</div>").join("");
    return '<div class="doc-pie">' + firmasHtml + "</div>" +
      '<p class="doc-num">Documento generado electrónicamente — ' + new Date().toLocaleString("es-PE") + "</p>";
  },

  nombreEstudiante(cod) {
    const e = Store.obtener("estudiantes", cod);
    return e ? e.apellidos + ", " + e.nombres : cod;
  },

  /* ===== FICHA DE MATRÍCULA ===== */
  fichaMatricula(codigo) {
    const m = Store.obtener("matriculas", codigo);
    if (!m) return;
    const e = Store.obtener("estudiantes", m.estudiante);
    const sem = Store.obtener("semestres", m.semestre);
    const html = this.cabecera("FICHA DE MATRÍCULA SEMESTRAL", sem ? sem.nombre : m.semestre) +
      '<div class="doc-fila"><b>N° de matrícula:</b><span>' + UI.esc(m.codigo) + "</span></div>" +
      '<div class="doc-fila"><b>Fecha de matrícula:</b><span>' + UI.esc(m.fecha) + "</span></div>" +
      '<div class="doc-fila"><b>Tipo de matrícula:</b><span>' + UI.esc(UI.ref("tiposMatricula", m.tipo)) + "</span></div>" +
      '<div class="doc-fila"><b>Condición:</b><span>' + UI.esc(m.condicion) + "</span></div>" +
      '<div class="doc-fila"><b>Estado:</b><span>' + UI.esc(m.estado) + "</span></div>" +
      (m.turnoOrigen ? '<div class="doc-fila"><b>Turno de origen (cambio):</b><span>' + UI.esc(this._turnoNombre(m.turnoOrigen)) + " → " + UI.esc(this._turnoNombre(m.turno)) + "</span></div>" : "") +
      '<h3 class="esp-mt">Datos personales</h3>' +
      '<div class="doc-fila"><b>Apellidos y nombres:</b><span>' + UI.esc(e ? e.apellidos + ", " + e.nombres : "—") + "</span></div>" +
      '<div class="doc-fila"><b>DNI:</b><span>' + UI.esc(e ? e.dni : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Fecha de nacimiento:</b><span>' + UI.esc(e ? e.fechaNac : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Sexo:</b><span>' + UI.esc(e ? e.sexo : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Domicilio:</b><span>' + UI.esc(e ? e.direccion + ", " + e.distrito : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Teléfono / Correo:</b><span>' + UI.esc(e ? (e.telefono || "—") + " / " + (e.correo || "—") : "—") + "</span></div>" +
      '<h3 class="esp-mt">Datos académicos</h3>' +
      '<div class="doc-fila"><b>Carrera:</b><span>' + UI.esc(UI.ref("carreras", m.carrera)) + "</span></div>" +
      '<div class="doc-fila"><b>Ciclo:</b><span>' + UI.esc(UI.ref("ciclos", m.ciclo)) + "</span></div>" +
      '<div class="doc-fila"><b>Turno:</b><span>' + UI.esc(this._turnoNombre(m.turno)) + "</span></div>" +
      (m.observacionesCursos ? '<div class="doc-fila"><b>Cursos a cargo / observaciones:</b><span>' + UI.esc(m.observacionesCursos) + "</span></div>" : "") +
      '<p class="peq esp-mt">La matrícula es efectiva con la firma del estudiante y el V°B° de la Secretaría General.</p>' +
      this.pie(["Firma del estudiante", "Secretaría General"]);
    this.mostrar(html, "Ficha de matrícula");
  },

  /* ===== NÓMINA DE MATRÍCULA (formato MINEDU) ===== */
  nominaMatricula(semestre, carrera, ciclo, turno) {
    const filas = Matriculas.nomina(semestre, carrera, ciclo, turno);
    const sem = Store.obtener("semestres", semestre);
    const cuerpo = filas.map((x, i) => {
      const e = x.estudiante;
      return "<tr><td>" + (i + 1) + "</td><td>" + UI.esc(x.matricula.codigo) + "</td><td>" +
        UI.esc(e.apellidos + ", " + e.nombres) + "</td><td>" + UI.esc(e.sexo) + "</td><td>" +
        UI.esc(this.edad(e.fechaNac)) + "</td><td>P</td><td>" + UI.esc(x.matricula.condicion) + "</td></tr>";
    }).join("");
    const varones = filas.filter(x => x.estudiante.sexo === "M").length;
    const mujeres = filas.filter(x => x.estudiante.sexo === "F").length;
    const html = this.cabecera("NÓMINA DE MATRÍCULA", "Semestre " + (sem ? sem.nombre : semestre)) +
      '<div class="doc-fila"><b>Carrera profesional:</b><span>' + UI.esc(UI.ref("carreras", carrera)) + "</span></div>" +
      '<div class="doc-fila"><b>Ciclo:</b><span>' + UI.esc(UI.ref("ciclos", ciclo)) + "</span></div>" +
      '<div class="doc-fila"><b>Turno:</b><span>' + UI.esc(this._turnoNombre(turno)) + "</span></div>" +
      '<div class="doc-fila"><b>Sección:</b><span>Única</span></div>' +
      '<table class="doc-tabla"><thead><tr><th>N° orden</th><th>N° matrícula</th><th>Apellidos y nombres (orden alfabético)</th><th>Sexo</th><th>Edad</th><th>G/P</th><th>Condición</th></tr></thead><tbody>' +
      (cuerpo || '<tr><td colspan="7">Sin estudiantes matriculados</td></tr>') + "</tbody></table>" +
      '<div class="doc-fila esp-mt"><b>ALUMNOS:</b><span>' + varones + '</span></div>' +
      '<div class="doc-fila"><b>ALUMNAS:</b><span>' + mujeres + '</span></div>' +
      '<div class="doc-fila"><b>TOTAL:</b><span>' + filas.length + '</span></div>' +
      this.pie(["Secretaría General", "V°B° Dirección"]);
    this.mostrar(html, "Nómina de matrícula");
  },

  /* ===== RECIBO DE PAGO ===== */
  recibo(codigo) {
    const p = Store.obtener("pagos", codigo);
    if (!p) return;
    const c = Store.obtener("conceptosPago", p.concepto);
    const html = this.cabecera("RECIBO DE PAGO", "N° " + p.codigo) +
      '<div class="doc-fila"><b>Fecha:</b><span>' + UI.esc(p.fecha) + "</span></div>" +
      '<div class="doc-fila"><b>Semestre:</b><span>' + UI.esc(p.semestre) + "</span></div>" +
      '<div class="doc-fila"><b>Recibido de:</b><span>' + UI.esc(this.nombreEstudiante(p.estudiante)) + "</span></div>" +
      '<div class="doc-fila"><b>Concepto:</b><span>' + UI.esc(c ? c.nombre : p.concepto) + "</span></div>" +
      '<div class="doc-fila"><b>Tipo:</b><span>' + UI.esc(p.tipo) + "</span></div>" +
      '<div class="doc-fila"><b>Importe pagado:</b><span><strong>S/ ' + Number(p.monto).toFixed(2) + "</strong></span></div>" +
      this.pie(["Secretaría", "Conforme del pagante"]);
    this.mostrar(html, "Recibo de pago");
  },

  /* ===== CONSTANCIA DE MATRÍCULA ===== */
  constanciaMatricula(codEstudiante, semestre) {
    const m = Matriculas.vigente(codEstudiante, semestre);
    if (!m) { UI.toast("El estudiante no tiene matrícula vigente", "error"); return; }
    const e = Store.obtener("estudiantes", codEstudiante);
    const sem = Store.obtener("semestres", semestre);
    const html = this.cabecera("CONSTANCIA DE MATRÍCULA", "") +
      '<p style="text-align:justify;line-height:1.9">La Secretaría General del <strong>Instituto Argentina — Instituto Superior Tecnológico</strong> hace constar que:</p>' +
      '<p style="text-align:center;font-size:1.05rem"><strong>' + UI.esc(e.apellidos + ", " + e.nombres) + "</strong><br>" +
      '<span class="peq">identificado(a) con DNI N° ' + UI.esc(e.dni) + "</span></p>" +
      '<p style="text-align:justify;line-height:1.9">se encuentra <strong>MATRICULADO(A)</strong> en la carrera profesional de <strong>' + UI.esc(UI.ref("carreras", m.carrera)) + '</strong>, ' +
      UI.esc(UI.ref("ciclos", m.ciclo)) + ', turno ' + UI.esc(this._turnoNombre(m.turno)) +
      ', correspondiente al semestre académico <strong>' + UI.esc(sem ? sem.nombre : semestre) + "</strong>.</p>" +
      '<p style="text-align:justify;line-height:1.9">Se expide la presente constancia a solicitud del interesado(a), para los trámites que estime conveniente, especialmente para el beneficio del <strong>Medio Pasaje</strong> ante las empresas de transporte.</p>' +
      this.pie(["Secretaría General"]);
    this.mostrar(html, "Constancia de matrícula");
  },

  /* ===== CARNÉ DE MEDIO PASAJE ===== */
  carne(codigo) {
    const c = Store.obtener("carnes", codigo);
    if (!c) return;
    const e = Store.obtener("estudiantes", c.estudiante);
    const m = Matriculas.vigente(c.estudiante, c.semestre);
    const sem = Store.obtener("semestres", c.semestre);
    const html = this.cabecera("CARNÉ DE MEDIO PASAJE UNIVERSITARIO", "Registro " + c.codigo) +
      '<div class="doc-fila"><b>Estudiante:</b><span>' + UI.esc(e.apellidos + ", " + e.nombres) + "</span></div>" +
      '<div class="doc-fila"><b>DNI:</b><span>' + UI.esc(e.dni) + "</span></div>" +
      '<div class="doc-fila"><b>Carrera:</b><span>' + UI.esc(m ? UI.ref("carreras", m.carrera) : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Ciclo / Turno:</b><span>' + UI.esc(m ? UI.ref("ciclos", m.ciclo) + " — " + this._turnoNombre(m.turno) : "—") + "</span></div>" +
      '<div class="doc-fila"><b>Semestre:</b><span>' + UI.esc(sem ? sem.nombre : c.semestre) + "</span></div>" +
      '<div class="doc-fila"><b>Tipo de emisión:</b><span>' + UI.esc(c.tipoEmision) + "</span></div>" +
      '<div class="doc-fila"><b>Fecha de emisión:</b><span>' + UI.esc(c.fechaEmision) + "</span></div>" +
      '<div class="doc-fila"><b>Vigente hasta:</b><span>' + UI.esc(c.vigenciaHasta) + "</span></div>" +
      '<div class="doc-fila"><b>Estado:</b><span>' + UI.esc(c.estado) + "</span></div>" +
      '<p class="peq esp-mt">Presentar este carné junto con el DNI. El beneficio del medio pasaje es personal e intransferible. Válido por el semestre académico indicado, previa verificación de matrícula vigente.</p>' +
      this.pie(["Secretaría General", "V°B° Dirección"]);
    this.mostrar(html, "Carné de medio pasaje");
  },

  /* ===== helpers ===== */
  edad(fechaNac) {
    if (!fechaNac) return "—";
    const n = new Date(fechaNac), h = new Date();
    let edad = h.getFullYear() - n.getFullYear();
    const m = h.getMonth() - n.getMonth();
    if (m < 0 || (m === 0 && h.getDate() < n.getDate())) edad--;
    return edad;
  },

  _turnoNombre(cod) {
    const t = Store.obtener("turnos", cod);
    return t ? t.nombre : cod;
  }
};
