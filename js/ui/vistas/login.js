/* login.js — inicio de sesión y primer acceso (Portal Matrícula 2.0)
   Dos modos:
   1) Login normal (usuarios regulares).
   2) Acceso inteligente: nuevo ingresante entra con su DNI y completa
      cambio de clave + registro de correo (forzado). */
"use strict";

const VistaLogin = {
  modo: "normal", // normal | dni | primerAcceso

  init() {
    const form = document.getElementById("form-login");
    form.addEventListener("submit", ev => {
      ev.preventDefault();
      this.enviarNormal();
    });
    const formDni = document.getElementById("form-login-dni");
    formDni.addEventListener("submit", ev => {
      ev.preventDefault();
      this.enviarDNI();
    });
    const formPrimero = document.getElementById("form-primer-acceso");
    formPrimero.addEventListener("submit", ev => {
      ev.preventDefault();
      this.enviarPrimerAcceso();
    });
    document.getElementById("btn-volver-login").onclick = () => this.cambiarModo("normal");
    document.getElementById("btn-cancelar-dni").onclick = () => this.cambiarModo("normal");
    document.getElementById("btn-ir-dni").onclick = () => this.cambiarModo("dni");
  },

  cambiarModo(modo) {
    this.modo = modo;
    document.getElementById("form-login").classList.toggle("oculto", modo !== "normal");
    document.getElementById("form-login-dni").classList.toggle("oculto", modo !== "dni");
    document.getElementById("form-primer-acceso").classList.toggle("oculto", modo !== "primerAcceso");
    const err = document.getElementById("login-error");
    err.classList.add("oculto");
    if (modo === "dni") document.getElementById("login-dni").focus();
    if (modo === "normal") document.getElementById("login-usuario").focus();
  },

  mostrar() {
    document.getElementById("vista-login").classList.remove("oculto");
    document.getElementById("app").classList.add("oculto");
    this.cambiarModo("normal");
  },

  ocultar() {
    document.getElementById("vista-login").classList.add("oculto");
  },

  _error(msg) {
    const err = document.getElementById("login-error");
    err.textContent = msg;
    err.classList.remove("oculto");
  },

  enviarNormal() {
    const usuario = document.getElementById("login-usuario").value;
    const clave = document.getElementById("login-clave").value;
    const res = Sesion.entrar(usuario, clave);
    if (!res.ok) { this._error(res.error); return; }
    if (res.primerAcceso) {
      /* ingresante entró por login normal con su clave temporal → forzar cambio */
      document.getElementById("primer-acceso-nombre").textContent = res.nombre || "";
      this.cambiarModo("primerAcceso");
      return;
    }
    document.getElementById("login-error").classList.add("oculto");
    Sesion.guardar();
    App.entrarApp();
  },

  enviarDNI() {
    const dni = document.getElementById("login-dni").value;
    const res = Sesion.entrarDNI(dni);
    if (!res.ok) { this._error(res.error); return; }
    /* primer acceso: mostrar pantalla de cambio de clave + correo */
    document.getElementById("primer-acceso-nombre").textContent = res.nombre || "";
    this.cambiarModo("primerAcceso");
    document.getElementById("login-clave-nueva").focus();
  },

  enviarPrimerAcceso() {
    const clave = document.getElementById("login-clave-nueva").value;
    const correo = document.getElementById("login-correo").value;
    const res = Sesion.completarPrimerAcceso(clave, correo);
    if (!res.ok) { this._error(res.error); return; }
    document.getElementById("login-error").classList.add("oculto");
    Sesion.guardar();
    App.entrarApp();
  }
};
