/* autenticacion.js — sesión, roles, menú por rol y bitácora */
"use strict";

const Sesion = {
  usuario: null,

  entrar(usuarioTxt, claveTxt) {
    const u = Store.leer("usuarios").find(
      x => x.usuario === limpiarTexto(usuarioTxt) && x.claveHash === hashSimple(claveTxt)
    );
    if (!u) return { ok: false, error: "Usuario o contraseña incorrectos" };
    if (u.estado !== "Activo") return { ok: false, error: "Usuario inactivo" };
    this.usuario = { codigo: u.codigo, usuario: u.usuario, rol: u.rol, nombre: u.nombre };
    this.registrarAccion("Iniciar sesión", "Rol: " + u.rol);
    return { ok: true };
  },

  salir() {
    if (this.usuario) this.registrarAccion("Cerrar sesión", "");
    this.usuario = null;
    localStorage.removeItem("ia_sesion");
  },

  guardar() {
    if (this.usuario) localStorage.setItem("ia_sesion", JSON.stringify(this.usuario));
  },

  restaurar() {
    try {
      const s = localStorage.getItem("ia_sesion");
      if (s) this.usuario = JSON.parse(s);
    } catch (e) { this.usuario = null; }
  },

  esRol(...roles) { return !!this.usuario && roles.includes(this.usuario.rol); },

  /* pueden registrar/modificar matrículas y estudiantes: Administrador y Secretaría */
  puedeEditarMatriculas() { return this.esRol("Administrador", "Secretaría"); },

  /* pueden administrar trámites (avanzar estado/aprobar/rechazar/eliminar) */
  puedeGestionarTramites() { return this.esRol("Administrador", "Secretaría"); },

  /* Tesorería valida vouchers (Sprint 3); Secretaría/Administrador registran pagos directos */
  puedeRegistrarPagos() { return this.esRol("Administrador", "Secretaría", "Tesorería"); },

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
  },

  registrarAccion(accion, detalle) {
    const lista = Store.leer("bitacora");
    const anterior = lista.length ? lista[lista.length - 1] : null;
    const id = anterior ? (Number(anterior.id) || 0) + 1 : 1;
    lista.push({
      id, fecha: ahoraISO(),
      usuario: this.usuario ? this.usuario.usuario : "anónimo",
      rol: this.usuario ? this.usuario.rol : "—",
      accion, detalle: detalle || ""
    });
    Store.escribir("bitacora", lista);
  }
};
