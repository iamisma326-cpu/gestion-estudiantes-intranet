/* pruebas-logicas.js — batería de pruebas de datos y negocio sin navegador */
"use strict";

const fs = require("fs");
const path = require("path");
const base = path.join(__dirname, "..", "js");

const archivos = [
  "datos/esquema.js", "datos/store.js", "datos/semillas.js",
  "negocio/autenticacion.js", "negocio/pagos.js", "negocio/matriculas.js",
  "negocio/estudiantes.js", "negocio/notificaciones.js", "negocio/tramites.js",
  "negocio/academico.js", "negocio/requisitoDocs.js", "negocio/recursos.js"
];
const fuente = archivos.map(a => fs.readFileSync(path.join(base, a), "utf8")).join("\n");
const MARCADOR = "/*==" + "CORTE==*/";
const partes = fs.readFileSync(__filename, "utf8").split(MARCADOR);
const cuerpo = partes[partes.length - 1];
/* ejecuta fuentes + pruebas en un único alcance, con localStorage funcional */
const shim =
  'const __almacen = {};\n' +
  'globalThis.localStorage = new Proxy({}, {\n' +
  '  get: (t, k) => {\n' +
  '    if (k === "getItem") return key => (key in __almacen ? __almacen[key] : null);\n' +
  '    if (k === "setItem") return (key, v) => { __almacen[key] = String(v); };\n' +
  '    if (k === "removeItem") return key => { delete __almacen[key]; };\n' +
  '    if (k === "key") return i => Object.keys(__almacen)[i];\n' +
  '    if (k === "length") return Object.keys(__almacen).length;\n' +
  '    return __almacen[k];\n' +
  '  },\n' +
  '  set: (t, k, v) => { __almacen[k] = String(v); return true; },\n' +
  '  deleteProperty: (t, k) => { delete __almacen[k]; return true; },\n' +
  '  has: (t, k) => k in __almacen,\n' +
  '  ownKeys: () => Object.keys(__almacen),\n' +
  '  getOwnPropertyDescriptor: (t, k) => (k in __almacen ? { enumerable: true, configurable: true, writable: true, value: __almacen[k] } : undefined)\n' +
  '});\n';
new Function("require", "console", "process", "globalThis",
  '"use strict";\n' + shim + fuente + "\n" + cuerpo
)(require, console, process, globalThis);
return;

/*==CORTE==*/
/* ===== mini framework ===== */
let pasadas = 0, fallidas = 0;
function prueba(nombre, fn) {
  try { fn(); pasadas++; console.log("  ✓ " + nombre); }
  catch (e) { fallidas++; console.log("  ✗ " + nombre + " → " + e.message); }
}
function afirmar(cond, msg) { if (!cond) throw new Error(msg || "afirmación fallida"); }
function iguales(a, b, msg) { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error((msg || "no iguales") + " | " + JSON.stringify(a) + " vs " + JSON.stringify(b)); }

console.log("== SEMILLAS Y CATÁLOGOS ==");
prueba("Semillas cargadas: usuarios, carreras, turnos, semestres", () => {
  afirmar(Store.leer("usuarios").length === 5, "5 usuarios (Administrador, Secretaría, Tesorería, Estudiante, Docente)");
  afirmar(Store.leer("carreras").length === 3, "3 carreras");
  afirmar(Store.leer("turnos").length === 2, "2 turnos (Mañana y Noche)");
  afirmar(Store.leer("ciclos").length === 6);
  afirmar(Store.leer("semestres").length === 2);
  afirmar(!ESQUEMA.modulos && !ESQUEMA.asignaturas, "sin plan de estudios en el sistema");
});
prueba("Semestre activo es 2026-I", () => {
  iguales(Pagos.semestreActivo().codigo, "2026-I");
});

console.log("== AUTENTICACIÓN ==");
prueba("Login correcto e incorrecto", () => {
  afirmar(Sesion.entrar("admin", "admin123").ok);
  afirmar(Sesion.entrar("secretaria", "sec123").ok);
  afirmar(Sesion.entrar("tesoreria", "tes123").ok);
  afirmar(Sesion.entrar("74296138", "74296138").ok, "estudiante entra con DNI como usuario y clave");
  afirmar(!Sesion.entrar("admin", "malaclave").ok, "clave incorrecta");
  afirmar(!Sesion.entrar("jefe", "jefe123").ok, "jefe ya no existe");
});
prueba("Roles filtran menú", () => {
  Sesion.entrar("admin", "admin123");
  afirmar(Sesion.menuPorRol().some(m => m.id === "catalogos"), "Admin ve Catálogos");
  afirmar(Sesion.menuPorRol().some(m => m.id === "bitacora"), "Admin ve Bitácora");
  Sesion.entrar("tesoreria", "tes123");
  afirmar(!Sesion.menuPorRol().some(m => m.id === "catalogos"), "Tesorería NO ve Catálogos");
  afirmar(Sesion.menuPorRol().some(m => m.id === "pagos"), "Tesorería ve Pagos");
  Sesion.entrar("74296138", "74296138");
  afirmar(!Sesion.menuPorRol().some(m => m.id === "catalogos"), "Estudiante no ve Catálogos");
  afirmar(Sesion.menuPorRol().some(m => m.id === "matriculas"), "Estudiante ve Matrículas");
  afirmar(Sesion.menuPorRol().some(m => m.id === "pagos"), "Estudiante ve Pagos");
});

console.log("== PERMISOS: SOLO ADMIN/SECRETARÍA EDITA ==");
prueba("Tesorería y Estudiante NO pueden registrar/editar matrículas", () => {
  Sesion.entrar("tesoreria", "tes123");
  const r1 = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0005", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(!r1.ok && /rol no permite/.test(r1.errores[0]), "Tesorería bloqueada: " + (r1.errores || []).join(";"));
  Sesion.entrar("74296138", "74296138");
  const r2 = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0005", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(!r2.ok && /rol no permite/.test(r2.errores[0]), "Estudiante bloqueado: " + (r2.errores || []).join(";"));
});
prueba("Tesorería y Estudiante NO pueden gestionar trámites", () => {
  Sesion.entrar("tesoreria", "tes123");
  const t = Tramites.registrar({ tipo: "Constancia de Matrícula", estudiante: "E0001", fechaSolicitud: hoyISO() });
  const r3 = Tramites.actualizarEstado(t.registro.codigo, "Aprobado");
  afirmar(!r3.ok && /rol no permite/.test(r3.errores[0]), "Tesorería bloqueada en trámites");
});

console.log("== PAGOS Y MATRÍCULAS ==");
prueba("Precondición: sin pago no se puede matricular", () => {
  Sesion.entrar("secretaria", "sec123");
  const res = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0004", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(!res.ok && /pago/i.test(res.errores[0]), "debe rechazar por falta de pago");
});
prueba("Registrar pago de matrícula y luego matricular con éxito", () => {
  const p = Pagos.registrar({ estudiante: "E0004", concepto: "CP01", monto: 80, fecha: hoyISO(), tipo: "Matrícula" });
  afirmar(p.ok, "pago registrado");
  const res = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0004", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(res.ok, "matrícula registrada: " + (res.errores || []).join(";"));
  afirmar(/^MAT-2026I-\d{3}$/.test(res.registro.codigo), "código con formato: " + res.registro.codigo);
});
prueba("No admite segunda matrícula vigente en el mismo semestre", () => {
  const res = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0004", carrera: "CEI", ciclo: "C1", turno: "N",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(!res.ok && /vigente/i.test(res.errores[0]));
});
prueba("Pago sin estudiante es rechazado (no existe 'postulante')", () => {
  const r = Store.insertar("pagos", { concepto: "CP01", monto: 80, fecha: hoyISO(), semestre: "2026-I", tipo: "Matrícula" });
  afirmar(!r.ok && /Estudiante es obligatorio/.test(r.errores[0]), "pago requiere estudiante");
});
prueba("Reservar / activar / anular con liberación de vacantes", () => {
  const antes = Matriculas.ocupadas("CEI", "M", "2026-I");
  const m = Matriculas.vigente("E0004", "2026-I");
  afirmar(Matriculas.reservar(m.codigo).ok);
  afirmar(Matriculas.ocupadas("CEI", "M", "2026-I") === antes - 1, "reserva libera vacante");
  afirmar(Matriculas.actualizar(m.codigo, { estado: "Matriculado" }).ok);
  afirmar(Matriculas.ocupadas("CEI", "M", "2026-I") === antes, "activación consume vacante");
  afirmar(Matriculas.anular(m.codigo).ok);
  afirmar(Matriculas.ocupadas("CEI", "M", "2026-I") === antes - 1, "anulación libera vacante");
});
prueba("Nómina orden alfabético y conteo por sexo", () => {
  const nomina = Matriculas.nomina("2026-I", "CEI", "C1", "M");
  afirmar(nomina.length >= 1);
  for (let i = 1; i < nomina.length; i++)
    afirmar(nomina[i - 1].estudiante.apellidos.localeCompare(nomina[i].estudiante.apellidos, "es") <= 0, "orden alfabético");
});
prueba("Vacantes agotadas bloquean matriculación", () => {
  /* matricular hasta llenar CON turno M (30 vacantes) con pagos automáticos */
  let ultimasErrores = null;
  for (let i = 1; i <= 31; i++) {
    const cod = "TEST" + String(i).padStart(4, "0");
    Store.insertar("estudiantes", {
      codigo: cod, apellidos: "Prueba" + i, nombres: "X", dni: String(10000000 + i),
      fechaNac: "2000-01-01", sexo: "M", direccion: "s", distrito: "s"
    });
    Pagos.registrar({ estudiante: cod, concepto: "CP01", monto: 80, fecha: hoyISO(), tipo: "Matrícula" });
    const res = Matriculas.registrar({
      semestre: "2026-I", estudiante: cod, carrera: "CON", ciclo: "C1", turno: "M",
      tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
    });
    ultimasErrores = res.ok ? null : res.errores;
    if (!res.ok) break;
  }
  afirmar(ultimasErrores && /vacantes/i.test(ultimasErrores[0]), "bloquea al agotar vacantes");
});

console.log("== PORTAL MATRÍCULA 2.0 (SOLICITUD ESTUDIANTE, VOUCHER, FOTO) ==");
prueba("Estudiante inicia trámite de matrícula (Paso 2)", () => {
  Sesion.entrar("74296138", "74296138");
  const codEst = "E0005";
  const r = Matriculas.iniciarTramite(codEst, { carrera: "CEI", ciclo: "C1", turno: "M", tipo: "Ordinaria" });
  afirmar(r.ok, "trámite iniciado: " + (r.errores || []).join(";"));
  afirmar(r.registro.estado === "En trámite", "estado = En trámite");
  afirmar(r.registro.etapa === "Documentos pendientes", "etapa = Documentos pendientes");
  /* duplicado bloqueado */
  const r2 = Matriculas.iniciarTramite(codEst, { carrera: "CEI", ciclo: "C1", turno: "M", tipo: "Ordinaria" });
  afirmar(!r2.ok && /tiene un trámite/i.test(r2.errores[0]), "duplicado bloqueado");
});
prueba("Subir voucher (Paso 2) → estado Pendiente", () => {
  const codEst = "E0005";
  const data = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAE="; /* tiny PNG */
  const r = Pagos.subirVoucher(codEst, data);
  afirmar(r.ok, "voucher aceptado: " + (r.errores || []).join(";"));
  afirmar(r.registro.voucherEstado === "Pendiente", "estado Pendiente");
  afirmar(r.registro.intentos === 1, "intento #1");
});
prueba("Subir foto (Paso 2) → estado Pendiente", () => {
  const codEst = "E0005";
  const data = "data:image/jpeg;base64,/9j/4AAQSkZJRg=="; /* tiny JPEG */
  const r = EstudiantesNegocio.subirFoto(codEst, data);
  afirmar(r.ok, "foto aceptada: " + (r.errores || []).join(";"));
  afirmar(r.registro.fotoEstado === "Pendiente", "estado Pendiente");
});
prueba("Formatos inválidos son rechazados", () => {
  const r1 = Pagos.subirVoucher("E0005", "data:text/plain,hola");
  afirmar(!r1.ok, "voucher texto rechazado");
  const r2 = EstudiantesNegocio.subirFoto("E0005", "data:image/gif;base64,R0lGODlhAQABAIAAAAAA");
  afirmar(!r2.ok, "foto GIF rechazada");
  const r3 = EstudiantesNegocio.subirFoto("E0005", "");
  afirmar(!r3.ok, "foto vacía rechazada");
});
prueba("Tesorería valida voucher (Paso 3) → Aprobado", () => {
  Sesion.entrar("tesoreria", "tes123");
  const pago = Pagos.vouchersPendientes()[0];
  afirmar(!!pago, "hay voucher pendiente: " + (pago ? pago.codigo : "ninguno"));
  const r = Pagos.validarVoucher(pago.codigo, true, "");
  afirmar(r.ok, "voucher aprobado: " + (r.errores || []).join(";"));
  afirmar(r.registro.voucherEstado === "Aprobado", "estado Aprobado");
  /* sincroniza matrícula */
  const m = Matriculas.enTramite(pago.estudiante, pago.semestre);
  afirmar(m && m.voucherOk === true, "matrícula actualizada: voucherOk=" + (m ? m.voucherOk : "?"));
});
prueba("Secretaría valida foto (Paso 3) → Aprobada", () => {
  Sesion.entrar("secretaria", "sec123");
  /* solo la foto del trámite de prueba (E0005), no las fotos de la data demo */
  const foto = EstudiantesNegocio.fotosPendientes().find(x => x.codigo === "E0005");
  afirmar(!!foto, "hay foto pendiente de E0005");
  const r = EstudiantesNegocio.aprobarFoto(foto.codigo);
  afirmar(r.ok, "foto aprobada: " + (r.errores || []).join(";"));
  afirmar(r.registro.fotoEstado === "Aprobada", "estado Aprobada");
  const m = Matriculas.enTramite(foto.codigo, "2026-I");
  afirmar(m && m.fotoOk === true, "matrícula actualizada: fotoOk=" + (m ? m.fotoOk : "?"));
});
prueba("Conformidad final (Paso 4) → Matriculado", () => {
  const m = Matriculas.enTramite("E0005", "2026-I");
  afirmar(!!m, "matrícula en trámite existe");
  afirmar(m.voucherOk && m.fotoOk, "ambos documentos aprobados");
  const r = Matriculas.darConformidad(m.codigo);
  afirmar(r.ok, "conformidad: " + (r.errores || []).join(";"));
  afirmar(r.registro.estado === "Matriculado", "estado = Matriculado");
  afirmar(r.registro.etapa === "Matriculado", "etapa = Matriculado");
  afirmar(!!r.registro.fechaConformidad, "fecha de conformidad registrada");
});
prueba("Rol inválido no puede validar voucher ni aprobar foto", () => {
  Sesion.entrar("74296138", "74296138");
  const p = Pagos.vouchersPendientes()[0];
  if (p) {
    const r = Pagos.validarVoucher(p.codigo, true, "");
    afirmar(!r.ok && /rol no permite/.test(r.errores[0]), "estudiante no puede validar voucher");
  }
  const foto = EstudiantesNegocio.fotosPendientes()[0];
  if (foto) {
    const r2 = EstudiantesNegocio.aprobarFoto(foto.codigo);
    afirmar(!r2.ok && /rol no permite/.test(r2.errores[0]), "estudiante no puede aprobar foto");
  }
});
prueba("Notificaciones se crean correctamente", () => {
  const r = Notificaciones.crear("E0005", "Voucher aprobado", "Tu voucher de matrícula fue aprobado por Tesorería.");
  afirmar(r.ok, "notificación creada");
  const noLeidas = Notificaciones.noLeidas("E0005");
  afirmar(noLeidas.length >= 1, "hay notificaciones no leídas: " + noLeidas.length);
  afirmar(noLeidas[0].emailSimulado === true, "tiene marca de email simulado");
});
prueba("deEstudiante prefiere el trámite activo sobre una matrícula anulada", () => {
  Sesion.entrar("secretaria", "sec123");
  const m = Matriculas.deEstudiante("E0005", "2026-I");
  afirmar(m && m.estado !== "Anulada", "devuelve el trámite/matrícula activa, no la anulada: " + (m ? m.estado : "null"));
});
prueba("Subir voucher avanza etapa a 'En validación' y genera notificaciones del flujo", () => {
  Sesion.entrar("secretaria", "sec123");
  const m = Matriculas.deEstudiante("E0006", "2026-I");
  if (m && m.estado !== "Anulada") Matriculas.anular(m.codigo);
  Sesion.entrar("74296138", "74296138");
  const t = Matriculas.iniciarTramite("E0006", { carrera: "ADM", ciclo: "C1", turno: "M", tipo: "Ordinaria" });
  afirmar(t.ok, "trámite E0006: " + (t.errores || []).join(";"));
  afirmar(/^MAT-2026I-\d{3}$/.test(t.registro.codigo), "código con formato: " + t.registro.codigo);
  Pagos.subirVoucher("E0006", "data:image/png;base64,iVBORw0KGgo=");
  const m2 = Matriculas.enTramite("E0006", "2026-I");
  afirmar(m2 && m2.etapa === "En validación", "etapa = En validación");
  afirmar(Notificaciones.delEstudiante("E0006").length >= 1, "notificación de voucher recibido");
});

console.log("== TRÁMITES ==");
prueba("Carné de medio pasaje exige matrícula vigente", () => {
  Sesion.entrar("secretaria", "sec123");
  /* E0006 no tiene matrícula */
  const res = Tramites.registrar({ tipo: "Carné de Medio Pasaje", estudiante: "E0006", fechaSolicitud: hoyISO() });
  afirmar(!res.ok && /matr(í|i)cula vigente/i.test(res.errores[0]), "rechaza sin matrícula");
});
prueba("Flujo completo de carné: solicitud → aprobación → emisión", () => {
  const res = Tramites.registrar({ tipo: "Carné de Medio Pasaje", estudiante: "E0002", fechaSolicitud: hoyISO() });
  afirmar(res.ok, "solicitud: " + (res.errores || []).join(";"));
  afirmar(res.registro.estado === "Pendiente");
  const emitir = Tramites.actualizarEstado(res.registro.codigo, "Aprobado");
  afirmar(emitir.ok, "aprobación: " + (emitir.errores || []).join(";"));
  const carnes = Store.buscar("carnes", c => c.tramite === res.registro.codigo);
  afirmar(carnes.length === 1 && carnes[0].estado === "Emitido", "carné emitido");
  afirmar(carnes[0].tipoEmision === "Nueva", "primera vez = Nueva");
  afirmar(carnes[0].vigenciaHasta === "2026-08-28", "vigencia = fin del semestre");
});
prueba("Renovación de carné en segundo semestre", () => {
  /* activar 2026-II y matricular a E0001 ahí (con vacante creada para ese semestre) */
  Store.actualizar("semestres", "2026-II", { activo: true });
  Store.actualizar("semestres", "2026-I", { activo: false });
  Store.insertar("vacantes", { codigo: "2026-II-CEI-M", semestre: "2026-II", carrera: "CEI", turno: "M", total: 30 });
  Pagos.registrar({ estudiante: "E0001", concepto: "CP01", monto: 80, fecha: hoyISO(), semestre: "2026-II", tipo: "Matrícula" });
  const m = Matriculas.registrar({
    semestre: "2026-II", estudiante: "E0001", carrera: "CEI", ciclo: "C2", turno: "M",
    tipo: "Ordinaria", condicion: "Promovido", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(m.ok, "matrícula 2026-II: " + (m.errores || []).join(";"));
  const t = Tramites.registrar({ tipo: "Carné de Medio Pasaje", estudiante: "E0001", fechaSolicitud: hoyISO() });
  afirmar(t.ok);
  Tramites.actualizarEstado(t.registro.codigo, "Aprobado");
  const carne = Store.buscar("carnes", c => c.semestre === "2026-II" && c.estudiante === "E0001")[0];
  afirmar(carne && carne.tipoEmision === "Renovación", "segunda vez = Renovación");
  /* restaurar semestre activo */
  Store.actualizar("semestres", "2026-I", { activo: true });
  Store.actualizar("semestres", "2026-II", { activo: false });
});
prueba("Cambio de turno: valida vacantes y actualiza matrícula al aprobar", () => {
  Sesion.entrar("secretaria", "sec123");
  const m = Matriculas.vigente("E0002", "2026-I");
  afirmar(m && m.turno === "N", "E0002 matriculado turno N");
  const rechazo = Tramites.registrar({
    tipo: "Cambio de Turno", estudiante: "E0002", fechaSolicitud: hoyISO(),
    datos: { turnoActual: "N", turnoDeseado: "M" }
  });
  afirmar(!rechazo.ok, "rechaza cambio a turno sin vacantes (M de CON está lleno: 30/30)");
  const t = Tramites.registrar({
    tipo: "Cambio de Turno", estudiante: "E0001", fechaSolicitud: hoyISO(),
    datos: { turnoActual: "M", turnoDeseado: "N" }
  });
  afirmar(t.ok, "solicitud de cambio: " + (t.errores || []).join(";"));
  const aprobar = Tramites.actualizarEstado(t.registro.codigo, "Aprobado");
  afirmar(aprobar.ok, "aprobación: " + (aprobar.errores || []).join(";"));
  const m2 = Store.obtener("matriculas", Matriculas.vigente("E0001", "2026-I").codigo);
  afirmar(m2.turno === "N" && m2.turnoOrigen === "M", "turno actualizado con origen M");
});
prueba("Flujo de estados: no se puede saltar etapas", () => {
  const t = Tramites.registrar({ tipo: "Constancia de Matrícula", estudiante: "E0001", fechaSolicitud: hoyISO() });
  const salto = Tramites.actualizarEstado(t.registro.codigo, "Listo para recojo");
  afirmar(!salto.ok, "Pendiente → Listo no permitido");
  afirmar(Tramites.actualizarEstado(t.registro.codigo, "Rechazado", "falta DNI").ok);
  const trasRechazo = Tramites.actualizarEstado(t.registro.codigo, "Aprobado");
  afirmar(!trasRechazo.ok, "Rechazado es terminal");
});

console.log("== STORE / VALIDACIONES ==");
prueba("Validaciones de esquema: DNI duplicado, campos obligatorios, códigos pk", () => {
  const dup = Store.insertar("estudiantes", {
    apellidos: "Z", nombres: "Z", dni: "74296138", fechaNac: "2000-01-01",
    sexo: "M", direccion: "x", distrito: "y"
  });
  afirmar(!dup.ok && /DNI ya/.test(dup.errores[0]), "DNI duplicado rechazado");
  const faltan = Store.insertar("estudiantes", { apellidos: "Solo" });
  afirmar(!faltan.ok && faltan.errores.length >= 3, "campos obligatorios");
  const dupPk = Store.insertar("carreras", { codigo: "CEI", nombre: "Otra" });
  afirmar(!dupPk.ok, "código pk duplicado rechazado");
});
prueba("Bitácora registra operaciones", () => {
  const bit = Store.leer("bitacora");
  afirmar(bit.length > 5, "hay registros");
  afirmar(bit.some(b => b.accion === "Registrar matrícula"));
  afirmar(bit.some(b => b.accion === "Emitir carné de medio pasaje"));
  afirmar(bit.some(b => b.accion === "Cambio de turno aplicado"));
});

/* ===== INTRANET ACADÉMICA (rol Docente) ===== */

prueba("Semillas académicas cargadas (docentes, unidades, horarios, notas, encuestas)", () => {
  afirmar(Store.leer("docentes").length >= 2, "hay docentes");
  afirmar(Store.leer("unidadesDidacticas").length >= 7, "hay unidades didácticas");
  afirmar(Store.leer("horarios").length >= 7, "hay horarios");
  afirmar(Store.leer("notas").length >= 7, "hay notas");
  afirmar(Store.leer("encuestas").length === 1, "hay 1 encuesta activa");
  afirmar(Store.leer("usuarios").some(u => u.rol === "Docente"), "usuario Docente existe");
});

prueba("Menú del Docente: solo Inicio + Mis cursos", () => {
  Sesion.entrar("docente", "doc123");
  const ids = Sesion.menuPorRol().map(m => m.id);
  afirmar(ids.includes("mis-cursos"), "tiene Mis cursos: " + ids.join(","));
  afirmar(!ids.includes("bandejas") && !ids.includes("catalogos"), "sin vistas administrativas");
  Sesion.salir();
});

prueba("Docente ve solo sus cursos (ADS01), no los de otros docentes", () => {
  Sesion.entrar("docente", "doc123");
  const cursos = Academico.cursosDelDocente(Sesion.usuario);
  afirmar(cursos.length === 2, "2 horarios de ADS01: " + cursos.length);
  afirmar(cursos.every(h => h.unidad === "ADS01"), "todos son ADS01");
  Sesion.salir();
});

prueba("guardarNota: aprueba con >=10.5, desaprueba con <10.5, rechaza fuera de rango", () => {
  const r1 = Academico.guardarNota("E0004", "ADS01", "2026-I", 15, 1);
  afirmar(r1.ok && r1.registro.estado === "Aprobado", "15 → Aprobado");
  const r2 = Academico.guardarNota("E0004", "ADS01", "2026-I", 8, 1);
  afirmar(r2.ok && r2.registro.estado === "Desaprobado", "8 → Desaprobado");
  const r3 = Academico.guardarNota("E0004", "ADS01", "2026-I", 25, 1);
  afirmar(!r3.ok, "25 → rechazado");
  /* upsert: no duplica */
  const total = Store.leer("notas").filter(n => n.estudiante === "E0004" && n.unidad === "ADS01").length;
  afirmar(total === 1, "un solo registro (upsert): " + total);
});

prueba("Promedio ponderado por créditos", () => {
  /* E0001: MAT01(3cr)=16, COM01(3cr)=15, ING01(2cr)=11, CFD01(2cr)=10 → (48+45+22+20)/10 = 13.5 */
  const p = Academico.promedioPonderado("E0001", "2025-II");
  afirmar(Math.abs(p - 13.5) < 0.01, "promedio 13.5: " + p);
});

prueba("Código rojo (desaprobado) y pre-requisitos", () => {
  afirmar(Academico.esDesaprobado("E0002", "MAT01"), "E0002 tiene MAT01 desaprobado");
  afirmar(!Academico.esDesaprobado("E0001", "MAT01"), "E0001 no tiene rojos");
  /* PR02 exige ADS01 aprobado: nadie lo tiene aún → bloqueado */
  afirmar(!Academico.preRequisitosOk("E0001", "PR02"), "PR02 bloqueado sin ADS01");
  /* ADS01 exige MAT01 aprobado: E0001 sí → ok */
  afirmar(Academico.preRequisitosOk("E0001", "ADS01"), "ADS01 ok con MAT01 aprobado");
});

prueba("Ventana de auto-asistencia: abrir, confirmar dentro, duplicado bloqueado", () => {
  Sesion.entrar("docente", "doc123");
  const r = Academico.abrirVentana("ADS01", "M", "00:00", "23:59", "docente");
  afirmar(r.ok, "ventana abierta: " + (r.errores || []).join(";"));
  Sesion.salir();
  const rAsis = Academico.confirmarAsistencia("E0001", "ADS01");
  afirmar(rAsis.ok, "asistencia confirmada: " + (rAsis.errores || []).join(";"));
  const rDup = Academico.confirmarAsistencia("E0001", "ADS01");
  afirmar(!rDup.ok, "duplicado bloqueado");
  const fuera = Academico.confirmarAsistencia("E0004", "ADS01");
  afirmar(fuera.ok, "otro estudiante también puede confirmar");
  /* cerrar todas las ventanas y verificar bloqueo */
  Store.leer("autoAsistenciaVentanas").filter(v => v.activa).forEach(v => Academico.cerrarVentana(v.codigo));
  const rCerrada = Academico.confirmarAsistencia("E0005", "ADS01");
  afirmar(!rCerrada.ok, "sin ventana activa → bloqueado");
});

prueba("Encuestas: pendientes bloquean notas, al responder se desbloquean", () => {
  afirmar(Academico.notasBloqueadas("E0001"), "notas de E0001 bloqueadas (encuesta sin responder)");
  const enc = Academico.pendientesDe("E0001")[0];
  afirmar(!!enc, "hay encuesta pendiente");
  const r = Academico.responderEncuesta("E0001", enc.codigo, [5, 4, 5, 4, 5]);
  afirmar(r.ok, "respuestas aceptadas: " + (r.errores || []).join(";"));
  afirmar(!Academico.notasBloqueadas("E0001"), "notas desbloqueadas");
  const rDup = Academico.responderEncuesta("E0001", enc.codigo, [5, 4, 5, 4, 5]);
  afirmar(!rDup.ok, "duplicado bloqueado");
  const rInc = Academico.responderEncuesta("E0002", enc.codigo, [5, 4]);
  afirmar(!rInc.ok, "respuestas incompletas rechazadas");
});

prueba("Reporte de encuesta del docente: promedios y participación", () => {
  const rep = Academico.reporteDeEncuesta("ENC01");
  afirmar(rep.totalRespuestas === 1, "1 respuesta");
  afirmar(rep.resumen.length === 5, "5 preguntas");
  afirmar(Math.abs(rep.resumen[0].promedio - 5) < 0.01, "primera pregunta promedio 5: " + rep.resumen[0].promedio);
  const encDocente = Academico.encuestasDelDocente(Sesion.usuario || { codigo: "U005" });
  afirmar(encDocente.some(e => e.codigo === "ENC01"), "la encuesta aparece para el docente D001");
});

prueba("Porcentaje de asistencia por curso", () => {
  const p = Academico.porcentajePorCurso("E0001", "2026-I");
  afirmar(p.length >= 1 && p[0].codigo === "ADS01", "ADS01 presente en el cálculo");
  /* semilla 4 registros (75%) + 1 auto-asistencia del test previo (Presente) → 4/5 = 80%... 
     el test de ventana inserta 1 más para E0001 → 5 asistidas / 6 total ≈ 83% */
  afirmar(p[0].porcentaje === 83, "83% de asistencia: " + p[0].porcentaje);
});

/* ===== MÓDULO ACADÉMICA DEL ESTUDIANTE ===== */

prueba("Horario de clases del estudiante (cruce matrícula × horarios)", () => {
  /* matrícula limpia para el test: CEI, C1, turno M (los demo quedaron alterados
     por los tests previos: E0001 cambió a turno N y E0004 quedó Anulada) */
  const reg = Pagos.registrar({ estudiante: "E0009", concepto: "CP01", monto: 80, fecha: hoyISO(), tipo: "Matrícula" });
  const m = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0009", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(m.ok, "matrícula de prueba E0009: " + (m.errores || []).join(";"));
  const h = Academico.horarioDeEstudiante("E0009", "2026-I");
  afirmar(h.length === 4, "4 cursos C1 turno mañana para E0009: " + h.length);
  afirmar(h.every(x => x.nombre), "cada fila tiene nombre de unidad");
  afirmar(h.some(x => x.docente === "D002"), "MAT01 con docente asignado");
  /* sin matrícula → vacío */
  afirmar(Academico.horarioDeEstudiante("E0010", "2026-I").length === 0, "sin matrícula → sin horario");
});

prueba("Notas del periodo: bloqueadas por encuesta y desbloqueadas al responder", () => {
  /* en este punto del test E0001 ya respondió la encuesta (test previo) → desbloqueado */
  const r = Academico.notasDelPeriodo("E0001", "2025-II");
  afirmar(!r.bloqueado, "desbloqueado tras responder");
  afirmar(r.filas.length === 4, "4 notas de 2025-II: " + r.filas.length);
  afirmar(Math.abs(r.promedio - 13.5) < 0.01, "promedio 13.5 incluido: " + r.promedio);
  /* E0003 no respondió → bloqueado */
  afirmar(Academico.notasDelPeriodo("E0003", "2025-II").bloqueado, "E0003 bloqueado sin responder");
});

prueba("Récord académico y resumen de avance", () => {
  const rec = Academico.recordAcademico("E0001");
  afirmar(rec.length === 4, "4 registros históricos: " + rec.length);
  afirmar(rec[0].semestre === "2025-II", "ordenados por semestre");
  const res = Academico.resumenAvance("E0001");
  /* plan CEI tiene 7 unidades activas (ADS01, PR02, MAT01, COM01, ING01, CFD01 + CON01? no: CON01 es de CON).
     Semillas: ADS01, PR02, MAT01, COM01, ING01, CFD01 = 6 de CEI... CON01 es carrera CON.
     Pero resumenAvance usa avanceCurricular que filtra por carrera del estudiante (CEI) → 6 */
  afirmar(res.aprobados === 4, "4 aprobados: " + res.aprobados);
  afirmar(res.porcentaje === 57, "57% de avance (4/7): " + res.porcentaje);
});

prueba("Menú del estudiante incluye Académica y las 5 pestañas existen", () => {
  Sesion.entrar("74296138", "74296138");
  const ids = Sesion.menuPorRol().map(m => m.id);
  afirmar(ids.includes("academica"), "Académica en el menú: " + ids.join(","));
  Sesion.salir();
});

/* ===== REQUISITOS DE TRÁMITES (subida de archivos) ===== */

prueba("Trámite nuevo se crea con requisitos inicializados", () => {
  Sesion.entrar("secretaria", "sec123");
  const res = Tramites.registrar({ tipo: "Constancia de Matrícula", estudiante: "E0001", fechaSolicitud: hoyISO() });
  afirmar(res.ok, "trámite creado: " + (res.errores || []).join(";"));
  const t = Store.obtener("tramites", res.registro.codigo);
  afirmar(Array.isArray(t.requisitos) && t.requisitos.length === 1, "requisitos inicializados: " + t.requisitos.length);
  afirmar(t.requisitos[0].nombre === "Copia de DNI" && t.requisitos[0].entregado === false, "Copia de DNI sin entregar");
});

prueba("Copia de DNI solo acepta PDF (regla obligatoria)", () => {
  const t = Store.buscar("tramites", x => x.tipo === "Constancia de Matrícula" && x.estudiante === "E0001")[0];
  /* imagen → rechazado */
  const rImg = RequisitoDocs.subir(t.codigo, 0, "data:image/png;base64,iVBORw0KGgo=", "image/png", "dni.png");
  afirmar(!rImg.ok && /PDF/.test(rImg.errores[0]), "imagen rechazada: " + rImg.errores[0]);
  /* pdf → aceptado */
  const rPdf = RequisitoDocs.subir(t.codigo, 0, "data:application/pdf;base64,JVBERi0xLjQ=", "application/pdf", "dni.pdf");
  afirmar(rPdf.ok, "PDF aceptado: " + (rPdf.errores || []).join(";"));
  const t2 = Store.obtener("tramites", t.codigo);
  afirmar(t2.requisitos[0].entregado === true && t2.requisitos[0].nombreArchivo === "dni.pdf", "entregado con nombre");
  /* notificación al estudiante */
  afirmar(Notificaciones.delEstudiante("E0001").some(n => /Copia de DNI/.test(n.mensaje)), "notificación de requisito recibido");
});

prueba("Validación de requisito por Secretaría (validar/observar)", () => {
  const t = Store.buscar("tramites", x => x.tipo === "Constancia de Matrícula" && x.estudiante === "E0001")[0];
  const rObs = RequisitoDocs.validar(t.codigo, 0, false, "PDF ilegible");
  afirmar(rObs.ok && !Store.obtener("tramites", t.codigo).requisitos[0].validado, "observado con motivo");
  const rOk = RequisitoDocs.validar(t.codigo, 0, true);
  afirmar(rOk.ok && Store.obtener("tramites", t.codigo).requisitos[0].validado === true, "validado");
  /* trámite distinto de Pendiente/En proceso no acepta subidas */
  const tListo = Store.buscar("tramites", x => x.estado === "Listo para recojo")[0];
  if (tListo) {
    const r = RequisitoDocs.subir(tListo.codigo, 0, "data:application/pdf;base64,JVBERi0=", "application/pdf", "x.pdf");
    afirmar(!r.ok, "sin subida en estado terminal");
  }
});

/* ===== RECURSOS ACADÉMICOS ===== */

prueba("Semillas de recursos: silabos y cursos externos con enlace real", () => {
  afirmar(Store.leer("silabos").length >= 2, "hay silabos demo");
  afirmar(Recursos.silaboDe("MAT01") !== null, "MAT01 tiene silabo");
  afirmar(Recursos.silaboDe("ADS01") === null, "ADS01 sin silabo aún");
  const ext = Recursos.cursosExternosActivos();
  afirmar(ext.length === 8, "8 plataformas externas (una por portal): " + ext.length);
  const urls = ext.map(c => c.url);
  afirmar(new Set(urls).size === urls.length, "sin enlaces duplicados");
  afirmar(ext.some(c => c.url === "https://capacitacionlaboral.trabajo.gob.pe/cursos/"), "enlace MTPE real presente");
  afirmar(ext.some(c => c.url === "https://www.becasgruporomero.pe"), "enlace Becas Grupo Romero presente");
  afirmar(!ext.some(c => /fundaciontelefonica/.test(c.url)), "Aula Telefónica retirada");
  afirmar(ext.every(c => /^https:\/\//.test(c.url)), "todos los enlaces son https");
});

prueba("subirSilabo: solo PDF, upsert por curso+semestre", () => {
  Sesion.entrar("secretaria", "sec123");
  const rImg = Recursos.subirSilabo("ADS01", "2026-I", "data:image/png;base64,iVBORw0KGgo=", "x.png", "secretaria");
  afirmar(!rImg.ok, "imagen rechazada");
  const r = Recursos.subirSilabo("ADS01", "2026-I", "data:application/pdf;base64,JVBERi0xLjQ=", "silabo_ads01.pdf", "secretaria");
  afirmar(r.ok, "PDF aceptado: " + (r.errores || []).join(";"));
  const r2 = Recursos.subirSilabo("ADS01", "2026-I", "data:application/pdf;base64,JVBERi0yLjA=", "silabo_ads01_v2.pdf", "secretaria");
  afirmar(r2.ok && Store.leer("silabos").filter(s => s.curso === "ADS01").length === 1, "reemplazo sin duplicar");
  afirmar(Store.obtener("silabos", "SIL001") !== null, "otro silabo intacto");
});

prueba("Certificados externos: registrar, duplicado bloqueado, validar", () => {
  Sesion.entrar("74296138", "74296138");
  const rPdf = Recursos.registrarCertificado("E0001", "CE001", "data:application/pdf;base64,JVBERi0xLjQ=", "certificado_mtpe.pdf");
  afirmar(rPdf.ok, "certificado registrado: " + (rPdf.errores || []).join(";"));
  const rImg = Recursos.registrarCertificado("E0001", "CE002", "data:image/jpeg;base64,/9j/4AAQ", "c.jpg");
  afirmar(!rImg.ok && /PDF/.test(rImg.errores[0]), "solo PDF");
  const rDup = Recursos.registrarCertificado("E0001", "CE001", "data:application/pdf;base64,JVBERi0=", "otro.pdf");
  afirmar(!rDup.ok && /Ya registraste/.test(rDup.errores[0]), "duplicado bloqueado");
  const mios = Recursos.certificadosDe("E0001");
  afirmar(mios.length === 1 && mios[0].validado === false, "1 certificado por validar");
  Sesion.entrar("secretaria", "sec123");
  const rVal = Recursos.validarCertificado(mios[0].codigo, true);
  afirmar(rVal.ok && Recursos.certificadosDe("E0001")[0].validado === true, "validado por Secretaría");
  afirmar(Notificaciones.delEstudiante("E0001").some(n => /validado por Secretaría/.test(n.mensaje)), "notificación de validación");
});

prueba("guardarCursoExterno: valida URL y crea con código autogenerado", () => {
  Sesion.entrar("admin", "admin123");
  const rBad = Recursos.guardarCursoExterno({ nombre: "X", entidad: "Y", url: "javascript:alert(1)", categoria: "Otro" });
  afirmar(!rBad.ok, "URL sin http rechazada");
  const r = Recursos.guardarCursoExterno({ nombre: "Curso de prueba", entidad: "Entidad de prueba", url: "https://ejemplo.pe/cursos", categoria: "Tecnología" });
  afirmar(r.ok && r.registro.codigo.startsWith("CE"), "creado: " + (r.registro.codigo || r.errores));
});

/* ========== EVALUACIONES (Calendario de evaluaciones) ========== */

prueba("Semillas de evaluaciones: 8 evaluaciones demo para ADS01 y COM01", () => {
  const evals = Store.leer("evaluaciones");
  afirmar(evals.length === 8, "8 evaluaciones demo: " + evals.length);
  const ads = evals.filter(e => e.unidad === "ADS01");
  afirmar(ads.length === 4, "4 evaluaciones para ADS01: " + ads.length);
  afirmar(ads.every(e => e.peso > 0), "todas con peso asignado");
  afirmar(ads.some(e => e.tipo === "Parcial 1" && e.fecha === "2026-05-15"), "Parcial 1 ADS01 el 15/05");
});

prueba("guardarEvaluacion: crea nueva evaluación", () => {
  Sesion.entrar("docente", "doc123");
  const r = Academico.guardarEvaluacion({
    unidad: "MAT01", semestre: "2026-I", tipo: "Parcial 1",
    fecha: "2026-05-20", peso: 25, creadoPor: "D001"
  });
  afirmar(r.ok, "creada: " + (r.registro ? r.registro.codigo : r.errores));
  afirmar(r.registro && r.registro.codigo.startsWith("EV"), "código EV: " + (r.registro && r.registro.codigo));
});

prueba("guardarEvaluacion: upsert no duplica (misma unidad+semestre+tipo)", () => {
  Sesion.entrar("docente", "doc123");
  const antes = Store.leer("evaluaciones").filter(e => e.unidad === "MAT01").length;
  const r = Academico.guardarEvaluacion({
    unidad: "MAT01", semestre: "2026-I", tipo: "Parcial 1",
    fecha: "2026-05-25", peso: 30, creadoPor: "D001"
  });
  afirmar(r.ok, "upsert ok");
  const despues = Store.leer("evaluaciones").filter(e => e.unidad === "MAT01").length;
  afirmar(despues === antes, "no duplicó: " + antes + " → " + despues);
  const ev = Store.leer("evaluaciones").find(e => e.unidad === "MAT01" && e.tipo === "Parcial 1");
  afirmar(ev && ev.fecha === "2026-05-25", "fecha actualizada a 25/05: " + (ev && ev.fecha));
});

prueba("evaluacionesDe: filtra por curso y semestre", () => {
  const ads = Academico.evaluacionesDe("ADS01", "2026-I");
  afirmar(ads.length === 4, "4 evaluaciones de ADS01: " + ads.length);
  const com = Academico.evaluacionesDe("COM01", "2026-I");
  afirmar(com.length === 4, "4 evaluaciones de COM01: " + com.length);
  const vacio = Academico.evaluacionesDe("ADS01", "2099-I");
  afirmar(vacio.length === 0, "semestre inexistente: 0");
});

prueba("evaluacionesDelEstudiante: devuelve evaluaciones de cursos matriculados", () => {
  /* tests previos mutan matrículas → insertar una limpia para E0001 */
  const mats = Store.leer("matriculas");
  const limpia = mats.find(m => m.estudiante === "E0001" && m.codigo === "MAT-EVAL-TEST");
  if (!limpia) {
    mats.push({
      codigo: "MAT-EVAL-TEST", estudiante: "E0001", semestre: "2026-I",
      turno: "M", estado: "Matriculado",
      cursos: [{ unidad: "ADS01" }, { unidad: "COM01" }],
      creado: ahoraISO(), actualizado: ahoraISO()
    });
    Store.escribir("matriculas", mats);
  }
  const evals = Academico.evaluacionesDelEstudiante("E0001", "2026-I");
  afirmar(evals.length === 8, "8 evaluaciones (ADS01+COM01): " + evals.length);
  for (let i = 1; i < evals.length; i++) {
    afirmar(evals[i].fecha >= evals[i-1].fecha, "orden: " + evals[i-1].fecha + " ≤ " + evals[i].fecha);
  }
});

prueba("eliminarEvaluacion: elimina por código", () => {
  Sesion.entrar("docente", "doc123");
  const evals = Store.leer("evaluaciones");
  const ultima = evals[evals.length - 1];
  const cod = ultima.codigo;
  const r = Academico.eliminarEvaluacion(cod);
  afirmar(r.ok, "eliminada: " + cod);
  afirmar(!Store.obtener("evaluaciones", cod), "ya no existe en store");
  const lista = Store.leer("evaluaciones");
  lista.push(ultima);
  Store.escribir("evaluaciones", lista);
});

prueba("guardarEvaluacion: campos obligatorios validados", () => {
  Sesion.entrar("docente", "doc123");
  const r = Academico.guardarEvaluacion({ unidad: "ADS01", semestre: "2026-I" });
  afirmar(!r.ok, "sin tipo ni fecha → rechazado");
  afirmar(r.errores && r.errores.length > 0, "tiene errores");
});

prueba("Eliminar evaluación inexistente devuelve error", () => {
  const r = Academico.eliminarEvaluacion("EV9999");
  afirmar(!r.ok, "no existe");
});

console.log("\n===== RESULTADO: " + pasadas + " pasaron, " + fallidas + " fallaron =====");
process.exit(fallidas ? 1 : 0);
