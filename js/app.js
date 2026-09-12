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
    await Store.hidratar();            /* caché completa desde MySQL */
    Router.iniciar();
    this.campana();                     /* badge de avisos no leídos */
  },

  /* campana del buzón: conteo de avisos no leídos del usuario en sesión */
  async campana() {
    const badge = document.getElementById("campana-badge");
    if (!badge || !Api.token) return;
    const r = await Api.get("avisos/buzon/no-leidas");
    if (!r.ok) return;
    const n = r.registro ? r.registro.noLeidas : 0;
    badge.textContent = n;
    badge.style.display = n > 0 ? "" : "none";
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
