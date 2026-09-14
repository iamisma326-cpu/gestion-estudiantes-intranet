/* router.js — navegación por hash y menú lateral por rol */
"use strict";

const Router = {
  rutas: {
    dashboard: () => VistaDashboard,
    catalogos: () => VistaCatalogos,
    estudiantes: () => VistaEstudiantes,
    matriculas: () => VistaMatriculas,
    bandejas: () => VistaBandejas,
    tramites: () => VistaTramites,
    pagos: () => VistaPagos,
    reportes: () => VistaReportes,
    bitacora: () => VistaBitacora,
    "mis-cursos": () => VistaDocente,
    reservas: () => VistaReservas,
    incidencias: () => VistaIncidencias,
    proyectos: () => VistaProyectos,
    soporte: () => VistaSoporte,
    practicante: () => VistaPracticante,
    egresados: () => VistaEgresados,
    "mi-egreso": () => VistaMiEgreso,
    "expediente-detalle": () => VistaExpedienteDetalle,
    "academica": () => VistaAcademica,
    "recursos": () => VistaRecursos,
    "buzon": () => VistaBuzon,
    "avisos": () => VistaAvisos,
    "whatsapp": () => VistaWhatsApp,
    "expedientes": () => VistaExpedientes
  },

  iniciado: false,

  iniciar() {
    window.addEventListener("hashchange", () => this.renderizar());
    if (!this.iniciado) {
      this.iniciado = true;
      document.getElementById("btn-salir").onclick = () => App.salir();
      document.getElementById("btn-menu-movil").onclick = () => {
        document.querySelector(".sidebar").classList.toggle("abierto");
      };
      /* overlay: cerrar menú móvil al tocar fuera */
      const fondo = document.createElement("div");
      fondo.className = "menu-fondo";
      fondo.addEventListener("click", () => document.querySelector(".sidebar").classList.remove("abierto"));
      document.body.appendChild(fondo);
    }
    this.renderizar();
  },

  rutaActual() {
    const partes = (location.hash || "#/dashboard").replace(/^#\//, "").split("/").filter(Boolean);
    /* #/expedientes/{cod} → detalle (Sec/Admin/Tesorería); la vista lista usa el mismo id de menú */
    if (partes.length > 1 && partes[0] === "expedientes") return { vista: "expediente-detalle", params: partes.slice(1) };
    const vista = partes[0] || "dashboard";
    return { vista, params: partes.slice(1) };
  },

  renderizar() {
    const { vista, params } = this.rutaActual();
    const permitidas = Sesion.menuPorRol().map(m => m.id);
    /* #/expedientes/{cod}: la vista de detalle comparte el permiso del menú "expedientes" */
    const destino = vista === "expediente-detalle"
      ? (permitidas.includes("expedientes") ? vista : "dashboard")
      : (permitidas.includes(vista) ? vista : "dashboard");
    const V = this.rutas[destino]();
    const cont = document.getElementById("vista-contenido");

    document.getElementById("titulo-vista").textContent =
      (Sesion.menuPorRol().find(m => m.id === destino) || { et: "Inicio" }).et;
    const sem = Pagos.semestreActivo();
    document.getElementById("semestre-activo").textContent = sem ? "Semestre " + sem.nombre : "Sin semestre activo";

    /* menú lateral */
    document.getElementById("menu-lateral").innerHTML = Sesion.menuPorRol()
      .map(m => '<a href="#/' + m.id + '" class="' + (m.id === destino ? "activo" : "") + '">' + UI.esc(m.et) + "</a>")
      .join("");

    document.getElementById("usuario-info").innerHTML =
      "<strong>" + UI.esc(Sesion.usuario.nombre) + "</strong><br>" + UI.esc(Sesion.usuario.rol);

    cont.innerHTML = "";
    V.render(cont, params);
    window.scrollTo(0, 0);
    document.querySelector(".sidebar")?.classList.remove("abierto");
  },

  refrescar() { this.renderizar(); },

  ir(vista) { location.hash = "#/" + vista; }
};
