/* login.js — selección de rol (página previa) e inicio de sesión */
"use strict";

const VistaLogin = {
  rol: null, /* rol elegido en la pantalla de selección de roles */

  init() {
    /* tarjetas de la pantalla de selección de roles */
    document.querySelectorAll("#vista-roles .rol-card").forEach(card => {
      card.addEventListener("click", () => this.elegirRol(card.dataset.rol));
    });
    document.getElementById("btn-cambiar-rol").addEventListener("click", ev => {
      ev.preventDefault();
      this.mostrarRoles();
    });

    /* cuentas demo: clic para autocompletar usuario y contraseña */
    document.querySelectorAll(".login-cuenta").forEach(b => {
      b.addEventListener("click", () => {
        document.getElementById("login-usuario").value = b.dataset.u;
        document.getElementById("login-clave").value = b.dataset.c;
        document.getElementById("login-usuario").focus();
      });
    });

    const form = document.getElementById("form-login");
    form.addEventListener("submit", async ev => {
      ev.preventDefault();
      const usuario = document.getElementById("login-usuario").value;
      const clave = document.getElementById("login-clave").value;
      const err = document.getElementById("login-error");
      const boton = form.querySelector("button[type=submit]");
      boton.disabled = true;
      const res = await Sesion.entrar(usuario, clave);
      boton.disabled = false;
      if (!res.ok) {
        err.textContent = res.error;
        err.classList.remove("oculto");
        return;
      }
      /* el rol de la cuenta debe coincidir con el rol elegido */
      if (Sesion.usuario.rol !== this.rol) {
        Sesion.salir();
        err.textContent = "Esta cuenta corresponde al rol " + Sesion.usuario.rol + ", no a " + this.rol + ".";
        err.classList.remove("oculto");
        return;
      }
      err.classList.add("oculto");
      Sesion.guardar();
      App.entrarApp();
    });
  },

  /* ===== pantalla 1: selección de rol ===== */
  mostrarRoles() {
    this.rol = null;
    document.getElementById("vista-roles").classList.remove("oculto");
    document.getElementById("vista-login").classList.add("oculto");
    document.getElementById("app").classList.add("oculto");
  },

  elegirRol(rol) {
    this.rol = rol;
    document.getElementById("login-rol-elegido").textContent = rol;
    document.getElementById("login-error").classList.add("oculto");
    document.getElementById("vista-roles").classList.add("oculto");
    document.getElementById("vista-login").classList.remove("oculto");
    document.getElementById("login-usuario").focus();
  },

  /* ===== pantalla 2: login (llamada por App cuando no hay sesión) ===== */
  mostrar() {
    this.mostrarRoles();
  },

  ocultar() {
    document.getElementById("vista-roles").classList.add("oculto");
    document.getElementById("vista-login").classList.add("oculto");
  }
};
