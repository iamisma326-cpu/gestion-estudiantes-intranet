/* app.js — arranque de la aplicación */
"use strict";

const App = {
  iniciar() {
    Sesion.restaurar();
    VistaLogin.init();

    document.getElementById("btn-salir")?.addEventListener("click", () => this.salir());

    if (Sesion.usuario) this.entrarApp();
    else VistaLogin.mostrar();
  },

  entrarApp() {
    VistaLogin.ocultar();
    document.getElementById("app").classList.remove("oculto");
    Sesion.guardar();
    Router.iniciar();
  },

  salir() {
    UI.confirmar("Cerrar sesión", "¿Desea salir del sistema?", () => {
      Sesion.salir();
      document.getElementById("app").classList.add("oculto");
      VistaLogin.mostrar();
      location.hash = "";
    });
  }
};

document.addEventListener("DOMContentLoaded", () => App.iniciar());
