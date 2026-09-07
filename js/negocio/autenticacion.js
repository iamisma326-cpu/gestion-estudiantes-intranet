/* autenticacion.js — sesión contra la API (bcrypt en el servidor) */

"use strict";

const Sesion = {
  usuario: null,

  async entrar(usuarioTxt, claveTxt) {
    const r = await Api.login(usuarioTxt, claveTxt);
    if (!r.ok) return { ok: false, error: r.errores ? r.errores[0] : "Usuario o contraseña incorrectos" };
    this.usuario = r.usuario;
    return { ok: true };
  },

  salir() {
    Api.logout();
    this.usuario = null;
    localStorage.removeItem("ia_sesion");
  },

  guardar() {
    if (this.usuario) localStorage.setItem("ia_sesion", JSON.stringify(this.usuario));
  },

  async restaurar() {
    Api.token = localStorage.getItem("ia_token");
    if (!Api.token) { this.usuario = null; return; }
    const r = await Api.verificarSesion();
    if (r.ok) {
      this.usuario = r.usuario;
      this.estudiante = r.estudiante || null;   /* código E#### del usuario Estudiante */
    } else {
      Api.token = null;
      localStorage.removeItem("ia_token");
      this.usuario = null;
    }
  },

  esRol(...roles) { return !!this.usuario && roles.includes(this.usuario.rol); },

  /* espejo de la matriz del backend (permisos de servidor) */
  puedeEditarMatriculas() { return this.esRol("Administrador", "Secretaría"); },
  puedeGestionarTramites() { return this.esRol("Administrador", "Secretaría"); },
  puedeRegistrarPagos() { return this.esRol("Administrador", "Secretaría", "Tesorería"); },

  /* el código de estudiante del usuario (resuelto por FK en el servidor) */
  estudianteCodigo() { return this.estudiante || null; },

  menuPorRol() {
    const M = [
      { id: "dashboard",     et: "Inicio",                roles: "TODOS" },
      { id: "catalogos",     et: "Catálogos",             roles: ["Administrador", "Secretaría"] },
      { id: "estudiantes",   et: "Estudiantes",           roles: ["Administrador", "Secretaría"] },
      { id: "matriculas",    et: "Matrículas",            roles: ["Administrador", "Secretaría", "Estudiante"] },
      { id: "academica",     et: "Académica",             roles: ["Estudiante"] },
      { id: "recursos",      et: "Recursos académicos",   roles: ["Estudiante"] },
      { id: "bandejas",      et: "Validaciones",          roles: ["Administrador", "Tesorería", "Secretaría"] },
      { id: "mis-cursos",    et: "Mis cursos",            roles: ["Docente"] },
      { id: "tramites",      et: "Trámites",              roles: ["Administrador", "Secretaría", "Estudiante"] },
      { id: "pagos",         et: "Pagos",                 roles: ["Administrador", "Secretaría", "Tesorería", "Estudiante"] },
      { id: "reportes",      et: "Reportes y Nóminas",    roles: ["Administrador", "Secretaría"] },
      { id: "bitacora",      et: "Bitácora",              roles: ["Administrador", "Secretaría"] }
    ];
    return M.filter(m => m.roles === "TODOS" || (Array.isArray(m.roles) && m.roles.includes(this.usuario?.rol)));
  }
};
