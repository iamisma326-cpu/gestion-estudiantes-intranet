/* recursos.js — recursos académicos contra la API */

"use strict";

const Recursos = {
  MAX_MB: 2,

  /* ---------- silabos ---------- */
  silaboDe(codCurso) {
    return Store.leer("silabos").find(s => s.curso === codCurso && s.archivo) || null;
  },

  async subirSilabo(codCurso, semestre, dataURL, nombreArchivo, subidoPor) {
    if (!codCurso) return { ok: false, errores: ["Seleccione un curso"] };
    if (!dataURL || !dataURL.startsWith("data:application/pdf"))
      return { ok: false, errores: ["El silabo debe ser un archivo PDF"] };
    const r = await NegocioRemoto.subirSilabo({ curso: codCurso, semestre, dataURL, nombreArchivo });
    if (r.ok) await Store.recargar(["silabos", "bitacora"]);
    return r;
  },

  async eliminarSilabo(codigo) {
    const r = await NegocioRemoto.eliminarSilabo(codigo);
    if (r.ok) await Store.recargar(["silabos", "bitacora"]);
    return r;
  },

  /* ---------- cursos externos ---------- */
  cursosExternosActivos() {
    return Store.leer("cursosExternos").filter(c => c.activo);
  },

  cursoExterno(codigo) { return Store.obtener("cursosExternos", codigo); },

  async guardarCursoExterno(datos) {
    if (!datos.nombre || !datos.entidad || !datos.url)
      return { ok: false, errores: ["Nombre, entidad y enlace son obligatorios"] };
    if (!/^https?:\/\//.test(datos.url))
      return { ok: false, errores: ["El enlace debe iniciar con http:// o https://"] };
    const r = datos.codigo
      ? await NegocioRemoto.actualizarCursoExterno(datos.codigo, datos)
      : await NegocioRemoto.guardarCursoExterno(datos);
    if (r.ok) await Store.recargar(["cursosExternos", "bitacora"]);
    return r;
  },

  async eliminarCursoExterno(codigo) {
    const r = await NegocioRemoto.eliminarCursoExterno(codigo);
    if (r.ok) await Store.recargar(["cursosExternos", "bitacora"]);
    return r;
  },

  /* ---------- certificados externos (registro del estudiante) ---------- */
  certificadosDe(codEstudiante) {
    return Store.leer("certificadosExternos")
      .filter(c => c.estudiante === codEstudiante)
      .map(c => Object.assign({}, c, { cursoDatos: this.cursoExterno(c.curso) || {} }));
  },

  async registrarCertificado(codEstudiante, codCurso, dataURL, nombreArchivo) {
    const curso = this.cursoExterno(codCurso);
    if (!curso) return { ok: false, errores: ["Curso externo no encontrado"] };
    if (!dataURL || !dataURL.startsWith("data:application/pdf"))
      return { ok: false, errores: ["El certificado debe ser un archivo PDF"] };
    const r = await NegocioRemoto.registrarCertificado({ estudiante: codEstudiante, curso: codCurso, dataURL, nombreArchivo });
    if (r.ok) await Store.recargar(["certificadosExternos", "notificaciones", "bitacora"]);
    return r;
  },

  async validarCertificado(codigo, ok) {
    const r = await NegocioRemoto.validarCertificado(codigo, ok);
    if (r.ok) await Store.recargar(["certificadosExternos", "notificaciones", "bitacora"]);
    return r;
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
