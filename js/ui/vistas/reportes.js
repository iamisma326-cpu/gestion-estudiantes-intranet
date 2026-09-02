/* reportes.js — nóminas de matrícula y estadísticas de vacantes (Módulo M7) */
"use strict";

const VistaReportes = {
  render(cont, params) {
    const pestaña = params[0] || "nominas";
    const semestres = Store.leer("semestres");
    const sem = Pagos.semestreActivo();
    const semSel = this._sem || (sem ? sem.codigo : (semestres[0] || {}).codigo);
    const carreras = Store.leer("carreras");
    const ciclos = Store.leer("ciclos");
    const turnos = Store.leer("turnos");
    const carrera = this._carrera || (Sesion.esRol("Jefe de Departamento Académico") ? Sesion.carreraJefe() : "") || carreras[0]?.codigo || "";
    const ciclo = this._ciclo || ciclos[0]?.codigo || "";
    const turno = this._turno || turnos[0]?.codigo || "";

    const filtros =
      '<div class="filtros">' +
      '<div class="campo"><label>Semestre</label><select id="r-sem">' +
      semestres.map(s => '<option value="' + s.codigo + '"' + (s.codigo === semSel ? " selected" : "") + ">" + UI.esc(s.nombre) + "</option>").join("") +
      '</select></div>' +
      (Sesion.esRol("Jefe de Departamento Académico")
        ? '<div class="campo"><label>Carrera</label><input type="text" value="' + UI.esc(UI.ref("carreras", carrera)) + '" disabled></div>' +
          '<input type="hidden" id="r-car" value="' + UI.esc(carrera) + '">'
        : '<div class="campo"><label>Carrera</label><select id="r-car">' + UI.opciones("carreras", carrera) + "</select></div>") +
      '<div class="campo"><label>Ciclo</label><select id="r-cic">' + UI.opciones("ciclos", ciclo) + "</select></div>" +
      '<div class="campo"><label>Turno</label><select id="r-tur">' + UI.opciones("turnos", turno) + "</select></div>" +
      "</div>";

    let cuerpo = "";
    if (pestaña === "nominas") {
      const filas = Matriculas.nomina(semSel, carrera, ciclo, turno);
      cuerpo = '<div class="tarjeta">' + filtros +
        '<p class="mudo">' + filas.length + " estudiante(s) matriculado(s) con esta combinación</p>" +
        '<div class="fila"><button class="btn btn-primario" id="btn-nomina">Generar Nómina de Matrícula (imprimible)</button>' +
        '<button class="btn" id="btn-fichas-lote">Ficha del primero (verificación)</button></div></div>';
    } else {
      /* vacantes */
      const filas = Store.buscar("vacantes", v => v.semestre === semSel);
      const columnas = [
        { et: "Carrera", val: f => UI.esc(UI.ref("carreras", f.carrera)) },
        { et: "Turno", val: f => UI.esc(UI.ref("turnos", f.turno)) },
        { et: "Total", val: f => UI.esc(f.total) },
        { et: "Ocupadas", val: f => UI.esc(Matriculas.ocupadas(f.carrera, f.turno, semSel)) },
        { et: "Restantes", val: f => "<strong>" + Matriculas.restantes(f.carrera, f.turno, semSel) + "</strong>" },
        { et: "Ocupación", val: f => {
          const total = f.total || 1;
          const oc = Matriculas.ocupadas(f.carrera, f.turno, semSel);
          const pct = Math.min(100, Math.round(oc / total * 100));
          return '<div style="background:#e5e7eb;border-radius:4px;height:14px;width:140px"><div style="background:' + (pct >= 100 ? "#b42318" : "#242424") + ';height:14px;border-radius:4px;width:' + pct + '%"></div></div>';
        } }
      ];
      cuerpo = '<div class="tarjeta">' +
        '<div class="filtros"><div class="campo"><label>Semestre</label><select id="r-sem">' +
        semestres.map(s => '<option value="' + s.codigo + '"' + (s.codigo === semSel ? " selected" : "") + ">" + UI.esc(s.nombre) + "</option>").join("") +
        "</select></div></div>" +
        UI.tabla({ columnas, filas, vacio: "Sin vacantes configuradas" }) + "</div>";
    }

    const pestañas = [["nominas", "Nóminas de matrícula"], ["vacantes", "Estadísticas de vacantes"]]
      .map(([id, et]) => '<a class="btn ' + (id === pestaña ? "btn-primario" : "btn-fantasma") + ' btn-chico" href="#/reportes/' + id + '">' + UI.esc(et) + "</a>").join("");

    cont.innerHTML = '<div class="fila esp-mb">' + pestañas + "</div>" + cuerpo;

    const guardarFiltros = () => {
      this._sem = document.getElementById("r-sem")?.value;
      this._carrera = document.getElementById("r-car")?.value;
      this._ciclo = document.getElementById("r-cic")?.value;
      this._turno = document.getElementById("r-tur")?.value;
    };
    ["r-sem", "r-car", "r-cic", "r-tur"].forEach(id => {
      const el = document.getElementById(id);
      if (el) el.onchange = () => { guardarFiltros(); Router.refrescar(); };
    });

    const btnNomina = document.getElementById("btn-nomina");
    if (btnNomina) btnNomina.onclick = () => Documentos.nominaMatricula(semSel, carrera, ciclo, turno);
    const btnFichas = document.getElementById("btn-fichas-lote");
    if (btnFichas) btnFichas.onclick = () => {
      const primera = Matriculas.nomina(semSel, carrera, ciclo, turno)[0];
      if (primera) Documentos.fichaMatricula(primera.matricula.codigo);
      else UI.toast("No hay estudiantes en esa combinación", "error");
    };
  }
};
