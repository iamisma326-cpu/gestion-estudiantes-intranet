/* login.js — vista de inicio de sesión con selector de rol */
"use strict";

const VistaLogin = {
  init() {
    const form = document.getElementById("form-login");
    form.addEventListener("submit", ev => {
      ev.preventDefault();
      const rolSel = document.getElementById("login-rol").value;
      const usuario = document.getElementById("login-usuario").value;
      const clave = document.getElementById("login-clave").value;
      const err = document.getElementById("login-error");
      if (!rolSel) {
        err.textContent = "Seleccione su rol para ingresar.";
        err.classList.remove("oculto");
        return;
      }
      const res = Sesion.entrar(usuario, clave);
      if (!res.ok) {
        err.textContent = res.error;
        err.classList.remove("oculto");
        return;
      }
      /* el rol seleccionado debe coincidir con el rol de la cuenta */
      if (Sesion.usuario.rol !== rolSel) {
        Sesion.salir();
        err.textContent = "La cuenta ingresada no corresponde al rol seleccionado (" + rolSel + ").";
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
