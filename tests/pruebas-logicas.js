/* pruebas-logicas.js — batería de pruebas de datos y negocio sin navegador */
"use strict";

const fs = require("fs");
const path = require("path");
const base = path.join(__dirname, "..", "js");

const archivos = [
  "datos/esquema.js", "datos/store.js", "datos/semillas.js",
  "negocio/autenticacion.js", "negocio/pagos.js", "negocio/matriculas.js",
  "negocio/estudiantes.js", "negocio/notificaciones.js", "negocio/tramites.js"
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
  afirmar(Store.leer("usuarios").length === 6, "6 usuarios (4 roles + 2 ingresantes)");
  afirmar(Store.leer("carreras").length === 3, "3 carreras");
  afirmar(Store.leer("turnos").length === 2, "2 turnos (Mañana y Noche)");
  afirmar(Store.leer("ciclos").length === 6);
  afirmar(Store.leer("semestres").length === 2);
  afirmar(Store.leer("ingresantes").length === 2, "2 ingresantes demo");
  afirmar(!ESQUEMA.modulos && !ESQUEMA.asignaturas, "sin plan de estudios en el sistema");
});
prueba("Semestre activo es 2026-I", () => {
  iguales(Pagos.semestreActivo().codigo, "2026-I");
});

console.log("== AUTENTICACIÓN Y ACCESO INTELIGENTE ==");
prueba("Login correcto e incorrecto", () => {
  afirmar(Sesion.entrar("admin", "admin123").ok);
  afirmar(Sesion.entrar("secretaria", "sec123").ok);
  afirmar(Sesion.entrar("tesoreria", "tes123").ok);
  afirmar(Sesion.entrar("estudiante", "est123").ok);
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
  Sesion.entrar("estudiante", "est123");
  afirmar(!Sesion.menuPorRol().some(m => m.id === "catalogos"), "Estudiante no ve Catálogos");
  afirmar(Sesion.menuPorRol().some(m => m.id === "matriculas"), "Estudiante ve Matrículas");
  afirmar(Sesion.menuPorRol().some(m => m.id === "pagos"), "Estudiante ve Pagos");
});
prueba("Primer acceso: DNI → cambio de clave → sesión iniciada", () => {
  Sesion.salir(); /* asegurar sesión limpia */
  const r1 = Sesion.entrarDNI("79900001");
  afirmar(r1.ok, "entrarDNI acepta ingresante demo");
  afirmar(r1.nombre === "Pedro García López", "nombre del ingresante: " + r1.nombre);
  afirmar(!Sesion.usuario, "aún no inicia sesión");
  const r2 = Sesion.completarPrimerAcceso("nuevaClave123", "pedro@correo.com");
  afirmar(r2.ok, "primer acceso completado: " + (r2.errores || []).join(";"));
  afirmar(Sesion.usuario.rol === "Estudiante", "sesión iniciada como Estudiante");
  /* ya no puede volver a entrar por DNI */
  const r3 = Sesion.entrarDNI("79900001");
  afirmar(!r3.ok, "rechazo: ya configuró acceso");
  /* login normal con nueva clave */
  afirmar(Sesion.entrar("79900001", "nuevaClave123").ok, "login normal con nueva clave");
});
prueba("DNI inválido rechazado", () => {
  afirmar(!Sesion.entrarDNI("1234").ok, "formato corto");
  afirmar(!Sesion.entrarDNI("00000000").ok, "DNI no registrado");
});
prueba("Login normal con clave temporal NO entra: fuerza primer acceso", () => {
  Sesion.salir(); /* asegurar sesión limpia */
  /* U006 (79900002) aún no completó su primer acceso */
  const r = Sesion.entrar("79900002", "12345678");
  afirmar(r.ok && r.primerAcceso === true, "devuelve primerAcceso=true");
  afirmar(!Sesion.usuario, "no inicia sesión todavía");
  const r2 = Sesion.completarPrimerAcceso("miclave2026", "ana@correo.com");
  afirmar(r2.ok, "primer acceso completado: " + (r2.errores || []).join(";"));
  afirmar(Sesion.entrar("79900002", "miclave2026").ok, "ahora sí entra con la nueva clave");
});

console.log("== PERMISOS: SOLO ADMIN/SECRETARÍA EDITA ==");
prueba("Tesorería y Estudiante NO pueden registrar/editar matrículas", () => {
  Sesion.entrar("tesoreria", "tes123");
  const r1 = Matriculas.registrar({
    semestre: "2026-I", estudiante: "E0005", carrera: "CEI", ciclo: "C1", turno: "M",
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado", fecha: hoyISO(), observacionesCursos: ""
  });
  afirmar(!r1.ok && /rol no permite/.test(r1.errores[0]), "Tesorería bloqueada: " + (r1.errores || []).join(";"));
  Sesion.entrar("estudiante", "est123");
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
  Sesion.entrar("estudiante", "est123");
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
  const foto = EstudiantesNegocio.fotosPendientes()[0];
  afirmar(!!foto, "hay foto pendiente: " + (foto ? foto.codigo : "ninguno"));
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
  Sesion.entrar("estudiante", "est123");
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

console.log("== TRÁMITES ==");
prueba("Carné de medio pasaje exige matrícula vigente", () => {
  Sesion.entrar("secretaria", "sec123");
  /* E0006 no tiene matrícula */
  const res = Tramites.registrar({ tipo: "Carné de Medio Pasaje", estudiante: "E0006", fechaSolicitud: hoyISO() });
  afirmar(!res.ok && /matr(í|i)cula vigente/i.test(res.errores[0]), "rechaza sin matrícula");
});
prueba("Flujo completo de carné: solicitud → aprobación → emisión", () => {
  const res = Tramites.registrar({ tipo: "Carné de Medio Pasaje", estudiante: "E0001", fechaSolicitud: hoyISO() });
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
    apellidos: "Z", nombres: "Z", dni: "71234567", fechaNac: "2000-01-01",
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

console.log("\n===== RESULTADO: " + pasadas + " pasaron, " + fallidas + " fallaron =====");
process.exit(fallidas ? 1 : 0);
