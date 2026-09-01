/* login.js — vista de inicio de sesión */
"use strict";

const VistaLogin = {
  init() {
    const form = document.getElementById("form-login");
    form.addEventListener("submit", ev => {
      ev.preventDefault();
      const usuario = document.getElementById("login-usuario").value;
      const clave = document.getElementById("login-clave").value;
      const res = Sesion.entrar(usuario, clave);
      const err = document.getElementById("login-error");
      if (!res.ok) {
        err.textContent = res.error;
        err.classList.remove("oculto");
        return;
      }
      err.classList.add("oculto");
      Sesion.guardar();
      App.entrarApp();
    });
  },

  mostrar() {
    document.getElementById("vista-login").classList.remove("oculto");
    document.getElementById("app").classList.add("oculto");
    document.getElementById("login-usuario").focus();
  },

  ocultar() {
    document.getElementById("vista-login").classList.add("oculto");
  }
};
