/* recursos.js — negocio de "Recursos académicos" (Estudiante):
   - Silabos por curso (PDF que sube Secretaría/Admin).
   - Cursos externos gratuitos con certificado (enlace real, p. ej. MTPE).
   - Certificados externos: el estudiante registra el PDF del certificado obtenido;
     Secretaría lo valida. */
"use strict";

const Recursos = {
  MAX_MB: 2,

  /* ---------- silabos ---------- */
  silaboDe(codCurso) {
    return Store.leer("silabos").find(s => s.curso === codCurso && s.archivo) || null;
  },

  subirSilabo(codCurso, semestre, dataURL, nombreArchivo, subidoPor) {
    if (!codCurso) return { ok: false, errores: ["Seleccione un curso"] };
    if (!dataURL || !dataURL.startsWith("data:application/pdf"))
      return { ok: false, errores: ["El silabo debe ser un archivo PDF"] };
    const lista = Store.leer("silabos");
    const previo = lista.find(s => s.curso === codCurso && s.semestre === semestre);
    if (previo) {
      previo.archivo = dataURL;
      previo.nombreArchivo = nombreArchivo || "";
      previo.subidoPor = subidoPor || "";
      previo.actualizado = ahoraISO();
      Store.escribir("silabos", lista);
      Sesion.registrarAccion("Actualizar silabo", codCurso);
      return { ok: true, registro: previo };
    }
    const res = Store.insertar("silabos", {
      codigo: "SIL" + String(lista.length + 1).padStart(3, "0"),
      curso: codCurso, semestre, archivo: dataURL, nombreArchivo: nombreArchivo || "",
      subidoPor: subidoPor || "", creado: ahoraISO(), actualizado: ahoraISO()
    });
    if (res.ok) Sesion.registrarAccion("Subir silabo", codCurso);
    return res;
  },

  eliminarSilabo(codigo) {
    const res = Store.eliminar("silabos", codigo);
    if (res) Sesion.registrarAccion("Eliminar silabo", codigo);
    return { ok: !!res };
  },

  /* ---------- cursos externos ---------- */
  cursosExternosActivos() {
    return Store.leer("cursosExternos").filter(c => c.activo);
  },

  cursoExterno(codigo) { return Store.obtener("cursosExternos", codigo); },

  guardarCursoExterno(datos) {
    if (!datos.nombre || !datos.entidad || !datos.url)
      return { ok: false, errores: ["Nombre, entidad y enlace son obligatorios"] };
    if (!/^https?:\/\//.test(datos.url))
      return { ok: false, errores: ["El enlace debe iniciar con http:// o https://"] };
    if (datos.codigo) {
      const r = Store.actualizar("cursosExternos", datos.codigo, Object.assign(datos, { actualizado: ahoraISO() }));
      Sesion.registrarAccion("Actualizar curso externo", datos.nombre);
      return { ok: true, registro: r };
    }
    const res = Store.insertar("cursosExternos", Object.assign({
      codigo: "CE" + String(Store.leer("cursosExternos").length + 1).padStart(3, "0"),
      certificado: true, activo: true
    }, datos, { creado: ahoraISO(), actualizado: ahoraISO() }));
    if (res.ok) Sesion.registrarAccion("Registrar curso externo", datos.nombre);
    return res;
  },

  eliminarCursoExterno(codigo) {
    const res = Store.eliminar("cursosExternos", codigo);
    if (res) Sesion.registrarAccion("Eliminar curso externo", codigo);
    return { ok: !!res };
  },

  /* ---------- certificados externos (registro del estudiante) ---------- */
  certificadosDe(codEstudiante) {
    return Store.leer("certificadosExternos")
      .filter(c => c.estudiante === codEstudiante)
      .map(c => Object.assign({}, c, { cursoDatos: this.cursoExterno(c.curso) || {} }));
  },

  registrarCertificado(codEstudiante, codCurso, dataURL, nombreArchivo) {
    const curso = this.cursoExterno(codCurso);
    if (!curso) return { ok: false, errores: ["Curso externo no encontrado"] };
    if (!dataURL || !dataURL.startsWith("data:application/pdf"))
      return { ok: false, errores: ["El certificado debe ser un archivo PDF"] };
    const ya = Store.leer("certificadosExternos")
      .some(c => c.estudiante === codEstudiante && c.curso === codCurso);
    if (ya) return { ok: false, errores: ["Ya registraste un certificado para este curso"] };
    const res = Store.insertar("certificadosExternos", {
      codigo: "CX" + String(Store.leer("certificadosExternos").length + 1).padStart(3, "0"),
      estudiante: codEstudiante, curso: codCurso, archivo: dataURL,
      nombreArchivo: nombreArchivo || "", fechaRegistro: hoyISO(),
      validado: false, creado: ahoraISO(), actualizado: ahoraISO()
    });
    if (res.ok) {
      Sesion.registrarAccion("Registrar certificado externo", curso.nombre);
      Notificaciones.crear(codEstudiante, "Certificado registrado",
        "Tu certificado de «" + curso.nombre + "» quedó registrado y será validado por Secretaría.");
    }
    return res;
  },

  validarCertificado(codigo, ok) {
    const c = Store.obtener("certificadosExternos", codigo);
    if (!c) return { ok: false, errores: ["Certificado no encontrado"] };
    c.validado = !!ok;
    c.actualizado = ahoraISO();
    Store.actualizar("certificadosExternos", codigo, c);
    Sesion.registrarAccion(ok ? "Validar certificado externo" : "Rechazar certificado externo",
      codigo + " — " + (this.cursoExterno(c.curso) || {}).nombre);
    Notificaciones.crear(c.estudiante, ok ? "Certificado validado" : "Certificado no validado",
      ok ? "Tu certificado fue validado por Secretaría." : "Tu certificado no pudo validarse. Acércate a Secretaría.");
    return { ok: true };
  },

  /* ---------- cuenta institucional (contenido informativo) ---------- */
  beneficiosCuenta: [
    { icono: "📁", titulo: "Google Drive ilimitado", desc: "Almacenamiento ilimitado para trabajos, proyectos y backups con tu cuenta institucional. Ya no perderás un archivo por falta de espacio." },
    { icono: "✉️", titulo: "Correo institucional", desc: "Cuenta Gmail oficial del instituto (@istpargentina.edu.pe) con la que te comunicas con docentes y administración." },
    { icono: "🎥", titulo: "Google Meet y Classroom", desc: "Clases virtuales, aulas digitales y entrega de tareas desde tu misma cuenta, sincronizadas con tu horario." },
    { icono: "📝", titulo: "Office en la nube", desc: "Word, Excel y PowerPoint online sin instalar nada, con guardado automático en tu drive institucional." },
    { icono: "🎓", titulo: "GitHub Student Developer Pack", desc: "Herramientas profesionales de desarrollo gratis para estudiantes: GitHub Copilot, dominios, hosting y más." },
    { icono: "🎨", titulo: "Canva para Educación", desc: "Diseño profesional gratis: presentaciones, informes y pósters con plantillas premium educativas." },
    { icono: "📚", titulo: "Aula Virtual (Moodle)", desc: "Acceso al aula virtual del instituto con tu misma clave institucional: material de clases, quizzes y entregas." },
    { icono: "🆓", titulo: "Cursos gratuitos certificados", desc: "Directorio de cursos externos gratuitos con certificado (MTPE y más) en la pestaña Cursos gratuitos." }
  ]
};
