/* app.js — arranque de la aplicación (backend PHP + MySQL) */

"use strict";

const App = {
  async iniciar() {
    await Sesion.restaurar();          /* verifica token contra la API */
    VistaLogin.init();

    document.getElementById("btn-salir")?.addEventListener("click", () => this.salir());

    if (Sesion.usuario) await this.entrarApp();
    else VistaLogin.mostrar();
  },

  async entrarApp() {
    VistaLogin.ocultar();
    document.getElementById("app").classList.remove("oculto");
    Sesion.guardar();
    await Store.hidratar();            /* caché completa desde MySQL */
    Router.iniciar();
  },

  salir() {
    UI.confirmar("Cerrar sesión", "¿Desea salir del sistema?", () => {
      Sesion.salir();
      Store.vaciarTodo();
      document.getElementById("app").classList.add("oculto");
      VistaLogin.mostrar();
      location.hash = "";
    });
  }
};

document.addEventListener("DOMContentLoaded", () => App.iniciar());
