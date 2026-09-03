/* semillas.js — catálogos iniciales y datos de demostración (Portal Matrícula 2.0) */
"use strict";

function sembrarTodo() {
  if (localStorage.getItem("ia_version") === "2.2.0") return;
  Store.vaciarTodo();

  /* ===== usuarios (4 roles) =====
     El estudiante demo entra con su DNI como usuario y contraseña (74296138). */
  const usuarios = [
    ["U001", "admin", "admin123", "Administrador", "Carlos Ramírez Soto"],
    ["U002", "secretaria", "sec123", "Secretaría", "Lucía Fernández Rojas"],
    ["U003", "tesoreria", "tes123", "Tesorería", "Marta Quispe Alanoca"],
    ["U004", "74296138", "74296138", "Estudiante", "Carlos Ismael Espinoza"]
  ];
  Store.escribir("usuarios", usuarios.map(([codigo, usuario, clave, rol, nombre]) => ({
    codigo, usuario, claveHash: hashSimple(clave), rol, nombre,
    estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO()
  })));

  /* ===== catálogos ===== */
  Store.escribir("carreras", [
    { codigo: "CEI", nombre: "Computación e Informática", descripcion: "Carrera tecnológica de sistemas y software", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CON", nombre: "Contabilidad", descripcion: "Carrera de contabilidad y finanzas", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "ADM", nombre: "Administración de Empresas", descripcion: "Carrera de gestión y negocios", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("turnos", [
    { codigo: "M", nombre: "Mañana", horario: "08:00 - 12:30", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "N", nombre: "Noche", horario: "18:00 - 22:30", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("ciclos", [1, 2, 3, 4, 5, 6].map(n => ({
    codigo: "C" + n, nombre: n + "° ciclo", creado: ahoraISO(), actualizado: ahoraISO()
  })));

  Store.escribir("semestres", [
    { codigo: "2026-I", nombre: "2026 - I", fechaInicio: "2026-04-06", fechaFin: "2026-08-28", activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "2026-II", nombre: "2026 - II", fechaInicio: "2026-09-14", fechaFin: "2027-02-05", activo: false, creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("conceptosPago", [
    { codigo: "CP01", nombre: "Derecho de matrícula", monto: 80, tipo: "Matrícula", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CP02", nombre: "Mensualidad laboratorio", monto: 50, tipo: "Mensual", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CP03", nombre: "Carné de medio pasaje", monto: 15, tipo: "Trámite", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CP04", nombre: "Duplicado de carné", monto: 10, tipo: "Trámite", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CP05", nombre: "Cargo por matrícula extemporánea", monto: 20, tipo: "Matrícula", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("tiposMatricula", [
    { codigo: "TM1", nombre: "Ordinaria", recargo: 0, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "TM2", nombre: "Extemporánea", recargo: 25, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "TM3", nombre: "Extraordinaria", recargo: 0, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "TM4", nombre: "Traslado Interno", recargo: 0, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "TM5", nombre: "Traslado Externo", recargo: 0, creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  /* vacantes por carrera y turno */
  const vacantes = [];
  for (const c of ["CEI", "CON", "ADM"])
    for (const t of ["M", "N"])
      vacantes.push({
        codigo: "2026-I-" + c + "-" + t, semestre: "2026-I", carrera: c, turno: t,
        total: 30, creado: ahoraISO(), actualizado: ahoraISO()
      });
  Store.escribir("vacantes", vacantes);

  /* ===== estudiantes demo ===== */
  const demo = [
    ["Espinoza", "Carlos Ismael", "74296138", "M", "1998-03-15", "Av. Los Próceres 1250", "San Juan de Lurigancho"],
    ["Flores Soto", "María", "71893456", "F", "1999-07-22", "Jr. Lima 455", "Cercado de Lima"],
    ["Rojas Vega", "Carlos", "70456123", "M", "2000-11-02", "Av. Brasil 2100", "Magdalena del Mar"],
    ["Huamán Ccahuana", "Rosa", "73451209", "F", "1997-01-30", "Calle Las Begonias 320", "Jesús María"],
    ["Torres Apaza", "Luis", "74567890", "M", "2001-05-18", "Av. Aviación 3500", "San Borja"],
    ["Mendoza Ríos", "Ana", "75678901", "F", "2000-09-09", "Jr. Huancavelica 210", "Cercado de Lima"],
    ["Cruz Ramos", "Diego", "76789012", "M", "1999-12-25", "Av. Túpac Amaru 890", "Comas"],
    ["Paredes Linares", "Gabriela", "77890123", "F", "2002-02-14", "Av. Universitaria 1500", "San Miguel"],
    ["Salazar Choque", "Pedro", "78901234", "M", "1998-08-08", "Av. Del Aire 445", "San Luis"],
    ["Ramírez Nina", "Sofía", "79012345", "F", "2001-06-21", "Jr. Lampa 780", "Cercado de Lima"],
    ["Castillo Tello", "Marco", "70123456", "M", "2000-04-03", "Av. Sucre 560", "Los Olivos"],
    ["Espinoza Cueto", "Valeria", "71234590", "F", "2002-10-17", "Av. Bolívar 1215", "Pueblo Libre"]
  ];
  const estudiantes = demo.map(([apellidos, nombres, dni, sexo, fechaNac, direccion, distrito], i) => {
    const cod = "E" + String(i + 1).padStart(4, "0");
    return {
      codigo: cod, apellidos, nombres, dni, fechaNac, sexo, direccion, distrito,
      telefono: "9" + dni.slice(0, 8),
      correo: nombres.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z]/g, "") +
              "." + apellidos.split(" ")[0].toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z]/g, "") +
              "@gmail.com",
      estadoCivil: "Soltero(a)", ocupacion: i % 3 === 0 ? "Estudiante" : "Trabaja",
      foto: "", fotoEstado: i === 3 ? "Pendiente" : "Sin foto", motivoRechazoFoto: "", reintentosFoto: 0, fechaAprobacionFoto: "",
      creado: ahoraISO(), actualizado: ahoraISO()
    };
  });
  Store.escribir("estudiantes", estudiantes);

  /* matrículas demo: E0001..E0003 en 2026-I (flujo V2 completado: documentos OK) */
  const mBase = [
    ["E0001", "CEI", "C1", "M"],
    ["E0002", "CON", "C1", "N"],
    ["E0003", "CEI", "C1", "N"]
  ];
  const matriculas = mBase.map(([est, carrera, ciclo, turno], i) => ({
    codigo: "MAT-2026I-" + String(i + 1).padStart(3, "0"),
    semestre: "2026-I", estudiante: est, carrera, ciclo, turno,
    tipo: "Ordinaria", condicion: "Ingresante", estado: "Matriculado",
    etapa: "Matriculado", voucherOk: true, fotoOk: true,
    fechaConformidad: "2026-03-1" + (i + 1), conformidadPor: "secretaria",
    fecha: "2026-03-1" + (i + 1), observacionesCursos: "",
    creado: ahoraISO(), actualizado: ahoraISO()
  }));
  Store.escribir("matriculas", matriculas);

  /* pagos demo: derechos de matrícula de E0001..E0003 con voucher aprobado */
  Store.escribir("pagos", matriculas.map((m, i) => ({
    codigo: "R" + String(i + 1).padStart(4, "0"),
    estudiante: m.estudiante, concepto: "CP01", monto: 80,
    fecha: m.fecha, semestre: "2026-I", tipo: "Matrícula",
    voucher: "", voucherEstado: "Aprobado", motivoRechazo: "",
    fechaValidacion: m.fecha, validadoPor: "tesoreria", intentos: 0,
    creado: ahoraISO(), actualizado: ahoraISO()
  })));

  /* trámites demo (mesa de partes): carné listo, constancias, cambio de turno */
  Store.escribir("tramites", [
    {
      codigo: "T0001", tipo: "Carné de Medio Pasaje", estudiante: "E0001", semestre: "2026-I",
      fechaSolicitud: "2026-03-20", estado: "Listo para recojo", requisitos: [], datos: { tipoEmision: "Nueva" },
      resolucion: "Carné emitido. Recojar en Secretaría con DNI.", fechaResolucion: "2026-03-22",
      creado: ahoraISO(), actualizado: ahoraISO()
    },
    {
      codigo: "T0002", tipo: "Constancia de Matrícula", estudiante: "E0002", semestre: "2026-I",
      fechaSolicitud: "2026-03-25", estado: "Aprobado", requisitos: [], datos: { detalle: "Para trámite de transporte" },
      resolucion: "Constancia generada.", fechaResolucion: "2026-03-26",
      creado: ahoraISO(), actualizado: ahoraISO()
    },
    {
      codigo: "T0003", tipo: "Cambio de Turno", estudiante: "E0003", semestre: "2026-I",
      fechaSolicitud: "2026-04-02", estado: "Pendiente", requisitos: [], datos: { turnoActual: "N", turnoDeseado: "M", carrera: "CEI", ciclo: "C1" },
      resolucion: "", fechaResolucion: "",
      creado: ahoraISO(), actualizado: ahoraISO()
    },
    {
      codigo: "T0004", tipo: "Duplicado de Carné", estudiante: "E0004", semestre: "2026-I",
      fechaSolicitud: "2026-04-05", estado: "En proceso", requisitos: [], datos: { detalle: "Carné extraviado" },
      resolucion: "", fechaResolucion: "",
      creado: ahoraISO(), actualizado: ahoraISO()
    },
    {
      codigo: "T0005", tipo: "Carné de Medio Pasaje", estudiante: "E0005", semestre: "2026-I",
      fechaSolicitud: "2026-04-08", estado: "Rechazado", requisitos: [], datos: { tipoEmision: "Nueva" },
      resolucion: "Sin matrícula vigente al momento de la solicitud.", fechaResolucion: "2026-04-09",
      creado: ahoraISO(), actualizado: ahoraISO()
    }
  ]);

  /* carné demo asociado a T0001 (emitido y entregable) */
  Store.escribir("carnes", [
    {
      codigo: "CMP-2026I-001", tramite: "T0001", estudiante: "E0001", semestre: "2026-I",
      tipoEmision: "Nueva", fechaEmision: "2026-03-22", vigenciaHasta: "2026-08-28", estado: "Emitido",
      creado: ahoraISO(), actualizado: ahoraISO()
    }
  ]);

  /* pagos demo adicionales: mensualidades y trámites de otros estudiantes */
  const pagosExtra = [
    ["R0004", "E0002", "CP02", 50, "2026-04-10", "Mensual"],
    ["R0005", "E0003", "CP03", 15, "2026-04-12", "Trámite"],
    ["R0006", "E0004", "CP02", 50, "2026-04-14", "Mensual"]
  ].map(([codigo, estudiante, concepto, monto, fecha, tipo]) => ({
    codigo, estudiante, concepto, monto, fecha, semestre: "2026-I", tipo,
    voucher: "", voucherEstado: "Aprobado", motivoRechazo: "",
    fechaValidacion: fecha, validadoPor: "tesoreria", intentos: 0,
    creado: ahoraISO(), actualizado: ahoraISO()
  }));
  const pagosActuales = Store.leer("pagos");
  Store.escribir("pagos", pagosActuales.concat(pagosExtra));

  /* notificaciones demo (bandeja del estudiante demo) */
  Store.escribir("notificaciones", [
    { id: 1, destinatario: "E0001", tipo: "Bienvenida", mensaje: "Bienvenido(a) al Portal de Matrícula Integrada. Su matrícula 2026-I está confirmada.", leida: false, emailSimulado: true, fecha: ahoraISO() },
    { id: 2, destinatario: "E0001", tipo: "Carné listo", mensaje: "Su Carné de Medio Pasaje está listo para recojo en Secretaría.", leida: false, emailSimulado: true, fecha: ahoraISO() }
  ]);

  /* bitácora inicial */
  Store.escribir("bitacora", [{
    id: 1, fecha: ahoraISO(), usuario: "sistema", rol: "—",
    accion: "Instalación", detalle: "Datos iniciales cargados (semillas v2.2.0)"
  }]);

  localStorage.setItem("ia_version", "2.2.0");
}

sembrarTodo();
