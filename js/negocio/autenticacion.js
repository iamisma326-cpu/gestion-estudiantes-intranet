/* autenticacion.js — sesión contra la API (bcrypt en el servidor) */

"use strict";

const Sesion = {
  usuario: null,
  estudiante: null,   /* código E#### del usuario con rol Estudiante (resuelto por el backend) */

  async entrar(usuarioTxt, claveTxt) {
    const r = await Api.login(usuarioTxt, claveTxt);
    if (!r.ok) return { ok: false, error: r.errores ? r.errores[0] : "Usuario o contraseña incorrectos" };
    this.usuario = r.usuario;
    return { ok: true };
  },

  salir() {
    Api.logout();
    this.usuario = null;
    this.estudiante = null;
  },

  async restaurar() {
    Api.token = localStorage.getItem("ia_token");
    if (!Api.token) { this.usuario = null; return; }
    const r = await Api.verificarSesion();
    if (r.ok) {
      this.usuario = r.usuario;
      this.estudiante = r.estudiante || null;
    } else {
      Api.token = null;
      localStorage.removeItem("ia_token");
      this.usuario = null;
      this.estudiante = null;
    }
  },

  esRol(...roles) { return !!this.usuario && roles.includes(this.usuario.rol); },

  /* espejo de la matriz del backend (el servidor la aplica en cada endpoint) */
  puedeEditarMatriculas() { return this.esRol("Administrador", "Secretaría"); },
  puedeGestionarTramites() { return this.esRol("Administrador", "Secretaría"); },
  puedeRegistrarPagos() { return this.esRol("Administrador", "Secretaría", "Tesorería"); },
  puedeGestionarSoporte() { return this.esRol("Administrador", "Soporte"); },
  puedeResolverReserva() { return this.esRol("Administrador", "Soporte", "Practicante"); },
  puedeGestionarIncidencias() { return this.esRol("Administrador", "Soporte", "Practicante"); },
  puedeAprobarProyecto() { return this.esRol("Administrador", "Secretaría"); },

  /* el código de estudiante del usuario (resuelto por FK en el servidor) */
  estudianteCodigo() { return this.estudiante || null; },

  menuPorRol() {
    const M = [
      { id: "dashboard",     et: "Inicio",                roles: "TODOS" },
      { id: "buzon",        et: "Mi Buzón",              roles: "TODOS" },
      { id: "catalogos",     et: "Catálogos",             roles: ["Administrador", "Secretaría"] },
      { id: "estudiantes",   et: "Estudiantes",           roles: ["Administrador", "Secretaría"] },
      { id: "matriculas",    et: "Matrículas",            roles: ["Administrador", "Secretaría", "Estudiante"] },
      { id: "academica",     et: "Académica",             roles: ["Estudiante"] },
      { id: "recursos",      et: "Recursos académicos",   roles: ["Estudiante"] },
      { id: "bandejas",      et: "Validaciones",          roles: ["Administrador", "Tesorería", "Secretaría"] },
      { id: "whatsapp",      et: "WhatsApp",              roles: ["Administrador", "Secretaría", "Tesorería"] },
      { id: "mis-cursos",    et: "Mis cursos",            roles: ["Docente"] },
      { id: "tramites",      et: "Trámites",              roles: ["Administrador", "Secretaría", "Estudiante"] },
      { id: "pagos",         et: "Pagos",                 roles: ["Administrador", "Secretaría", "Tesorería", "Estudiante"] },
      { id: "reportes",      et: "Reportes y Nóminas",    roles: ["Administrador", "Secretaría"] },
      { id: "bitacora",      et: "Bitácora",              roles: ["Administrador", "Secretaría"] },
      { id: "reservas",      et: "Reservas de equipos",   roles: "TODOS" },
      { id: "incidencias",   et: "Incidencias",           roles: "TODOS" },
      { id: "proyectos",     et: "Repositorio de proyectos", roles: "TODOS" },
      { id: "practicante",   et: "Mis Prácticas",         roles: ["Practicante"] },
      { id: "soporte",       et: "Soporte Técnico",       roles: ["Administrador", "Soporte"] },
      { id: "egresados",     et: "Egresados",             roles: ["Administrador", "Secretaría"] },
      { id: "avisos",        et: "Avisos",                roles: ["Administrador", "Secretaría"] },
      { id: "expedientes",   et: "Expedientes",           roles: ["Administrador", "Secretaría", "Tesorería", "Estudiante"] },
      { id: "mi-egreso",     et: "Mi Egreso",             roles: ["Estudiante"], soloEgresado: true }
    ];
    /* "Mi Egreso" se desbloquea por ESTADO (usuario.egresado), no por rol:
       el alumno confirmado como egresado conserva su portal de estudiante
       y gana esta entrada. */
    return M
      .filter(m => m.roles === "TODOS" || (Array.isArray(m.roles) && m.roles.includes(this.usuario?.rol)))
      .filter(m => !m.soloEgresado || !!this.usuario?.egresado);
  }
};
