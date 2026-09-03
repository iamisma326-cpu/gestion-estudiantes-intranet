/* autenticacion.js — sesión, roles, menú por rol, acceso inteligente y bitácora */
"use strict";

const Sesion = {
  usuario: null,
  pendientePrimerAcceso: null,

  /* login normal (usuarios regulares) */
  entrar(usuarioTxt, claveTxt) {
    const u = Store.leer("usuarios").find(
      x => x.usuario === limpiarTexto(usuarioTxt) && x.claveHash === hashSimple(claveTxt)
    );
    if (!u) return { ok: false, error: "Usuario o contraseña incorrectos" };
    if (u.estado !== "Activo") return { ok: false, error: "Usuario inactivo" };
    /* un ingresante que aún no completó su primer acceso NO puede entrar por el
       login normal: se le redirige a la pantalla de cambio de clave + correo */
    if (u.forzarCambioClave) {
      this.pendientePrimerAcceso = u;
      return { ok: true, primerAcceso: true, nombre: u.nombre };
    }
    this.usuario = { codigo: u.codigo, usuario: u.usuario, rol: u.rol, nombre: u.nombre };
    this.registrarAccion("Iniciar sesión", "Rol: " + u.rol);
    return { ok: true };
  },

  /* Paso 1 del borrador: nuevos ingresantes entran con su DNI (clave temporal).
     Si el usuario aún tiene forzarCambioClave, no inicia sesión: deja al estudiante
     en la pantalla de cambio de clave + registro de correo. */
  entrarDNI(dniTxt) {
    const dni = limpiarTexto(dniTxt);
    if (!/^\d{8}$/.test(dni)) return { ok: false, error: "DNI inválido (8 dígitos)" };
    const u = Store.leer("usuarios").find(x => x.usuario === dni);
    if (!u) return { ok: false, error: "DNI no registrado como nuevo ingresante" };
    if (!u.forzarCambioClave)
      return { ok: false, error: "Este usuario ya configuró su acceso. Use el inicio de sesión normal." };
    this.pendientePrimerAcceso = u;
    return { ok: true, nombre: u.nombre };
  },

  /* completa el primer acceso: nueva clave + correo obligatorio */
  completarPrimerAcceso(claveNueva, correo) {
    const u = this.pendientePrimerAcceso;
    if (!u) return { ok: false, error: "No hay un primer acceso pendiente" };
    if (!claveNueva || claveNueva.length < 6)
      return { ok: false, error: "La clave debe tener al menos 6 caracteres" };
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo || ""))
      return { ok: false, error: "Indique un correo electrónico válido" };
    const res = Store.actualizar("usuarios", u.codigo, {
      claveHash: hashSimple(claveNueva),
      correo: limpiarTexto(correo),
      forzarCambioClave: false,
      primerIngreso: true
    });
    if (!res.ok) return res;
    const actualizado = Store.obtener("usuarios", u.codigo);
    this.pendientePrimerAcceso = null;
    this.usuario = { codigo: actualizado.codigo, usuario: actualizado.usuario, rol: actualizado.rol, nombre: actualizado.nombre };
    this.registrarAccion("Primer acceso completado", u.usuario + " — correo registrado");
    return { ok: true };
  },

  salir() {
    if (this.usuario) this.registrarAccion("Cerrar sesión", "");
    this.usuario = null;
    this.pendientePrimerAcceso = null;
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
      { id: "dashboard",   et: "Inicio",                roles: "TODOS" },
      { id: "catalogos",   et: "Catálogos",             roles: ["Administrador", "Secretaría"] },
      { id: "estudiantes", et: "Estudiantes",           roles: ["Administrador", "Secretaría"] },
      { id: "matriculas",  et: "Matrículas",            roles: "TODOS" },
      { id: "bandejas",    et: "Validaciones",          roles: ["Administrador", "Tesorería", "Secretaría"] },
      { id: "tramites",    et: "Trámites",              roles: "TODOS" },
      { id: "pagos",       et: "Pagos",                 roles: "TODOS" },
      { id: "reportes",    et: "Reportes y Nóminas",    roles: ["Administrador", "Secretaría"] },
      { id: "bitacora",    et: "Bitácora",              roles: ["Administrador", "Secretaría"] }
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
