/* semillas.js — catálogos iniciales y datos de demostración (Portal Matrícula 2.0) */
"use strict";

function sembrarTodo() {
  if (localStorage.getItem("ia_version") === "2.8.0") return;
  Store.vaciarTodo();

  /* ===== usuarios (5 roles) =====
     admin/admin123 — secretaria/sec123 — tesoreria/tes123 — docente/doc123 — 74296138/74296138 */
  const usuarios = [
    ["U001", "admin", "admin123", "Administrador", "Carlos Ramírez Soto"],
    ["U002", "secretaria", "sec123", "Secretaría", "Lucía Fernández Rojas"],
    ["U003", "tesoreria", "tes123", "Tesorería", "Marta Quispe Alanoca"],
    ["U004", "74296138", "74296138", "Estudiante", "Carlos Ismael Espinoza"],
    ["U005", "docente", "doc123", "Docente", "Roberto Quispe Mamani"]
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

  /* ===== intranet académica: docentes, unidades didácticas, horarios, notas, asistencias, encuestas ===== */
  Store.escribir("docentes", [
    { codigo: "D001", usuario: "U005", nombre: "Roberto", apellido: "Quispe Mamani", email: "rquispe@istpargentina.edu.pe", telefono: "987654321", especialidad: "Desarrollo de Software", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "D002", usuario: "", nombre: "Elena", apellido: "Vargas Ccama", email: "evargas@istpargentina.edu.pe", telefono: "987654322", especialidad: "Matemática", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("unidadesDidacticas", [
    { codigo: "ADS01", nombre: "Algorítmica y Estructura de Datos", carrera: "CEI", ciclo: "C2", creditos: 4, preRequisitos: ["MAT01"], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "PR02", nombre: "Programación II", carrera: "CEI", ciclo: "C2", creditos: 4, preRequisitos: ["ADS01"], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "MAT01", nombre: "Matemática Básica", carrera: "CEI", ciclo: "C1", creditos: 3, preRequisitos: [], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "COM01", nombre: "Comunicación", carrera: "CEI", ciclo: "C1", creditos: 3, preRequisitos: [], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "ING01", nombre: "Inglés I", carrera: "CEI", ciclo: "C1", creditos: 2, preRequisitos: [], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CFD01", nombre: "Cultura Física y Deportes", carrera: "CEI", ciclo: "C1", creditos: 2, preRequisitos: [], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CON01", nombre: "Contabilidad General", carrera: "CON", ciclo: "C1", creditos: 4, preRequisitos: [], estado: "Activo", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("horarios", [
    { codigo: "H0001", unidad: "ADS01", carrera: "CEI", ciclo: "C2", turno: "M", seccion: "AB", dia: "LU", horaInicio: "08:00", horaFin: "10:30", aula: "A-201", docente: "D001", cupoTotal: 30, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0002", unidad: "ADS01", carrera: "CEI", ciclo: "C2", turno: "M", seccion: "AB", dia: "JU", horaInicio: "08:00", horaFin: "10:30", aula: "A-201", docente: "D001", cupoTotal: 30, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0003", unidad: "MAT01", carrera: "CEI", ciclo: "C1", turno: "M", seccion: "AB", dia: "MA", horaInicio: "10:45", horaFin: "13:15", aula: "A-102", docente: "D002", cupoTotal: 42, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0004", unidad: "COM01", carrera: "CEI", ciclo: "C1", turno: "M", seccion: "AB", dia: "MI", horaInicio: "08:00", horaFin: "10:30", aula: "A-103", docente: "", cupoTotal: 35, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0005", unidad: "ING01", carrera: "CEI", ciclo: "C1", turno: "M", seccion: "AB", dia: "VI", horaInicio: "14:00", horaFin: "16:00", aula: "A-104", docente: "", cupoTotal: 30, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0006", unidad: "CFD01", carrera: "CEI", ciclo: "C1", turno: "M", seccion: "AB", dia: "SA", horaInicio: "08:00", horaFin: "10:00", aula: "Cancha", docente: "", cupoTotal: 50, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "H0007", unidad: "CON01", carrera: "CON", ciclo: "C1", turno: "T", seccion: "AB", dia: "LU", horaInicio: "18:00", horaFin: "21:00", aula: "B-101", docente: "D002", cupoTotal: 40, creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  /* notas demo: récord de E0001 (Carlos Ismael) ciclo I aprobado + un desaprobado */
  const nNotas = [
    ["N0001", "E0001", "MAT01", "2025-II", 16, "Aprobado", 1],
    ["N0002", "E0001", "COM01", "2025-II", 15, "Aprobado", 1],
    ["N0003", "E0001", "ING01", "2025-II", 11, "Aprobado", 1],
    ["N0004", "E0001", "CFD01", "2025-II", 10, "Aprobado", 1],
    ["N0005", "E0002", "MAT01", "2025-II", 9, "Desaprobado", 2],
    ["N0006", "E0002", "COM01", "2025-II", 14, "Aprobado", 1],
    ["N0007", "E0003", "MAT01", "2025-II", 13, "Aprobado", 1]
  ];
  Store.escribir("notas", nNotas.map(([codigo, estudiante, unidad, semestre, nota, estado, veces]) => ({
    codigo, estudiante, unidad, semestre, nota, estado, veces,
    creado: ahoraISO(), actualizado: ahoraISO()
  })));

  /* asistencias demo del semestre activo */
  const nAsis = [
    ["A0001", "E0001", "ADS01", "2026-I", "2026-03-09", "Presente"],
    ["A0002", "E0001", "ADS01", "2026-I", "2026-03-12", "Presente"],
    ["A0003", "E0001", "ADS01", "2026-I", "2026-03-16", "Tardanza"],
    ["A0004", "E0001", "ADS01", "2026-I", "2026-03-19", "Ausente"],
    ["A0005", "E0001", "ADS01", "2026-I", "2026-03-23", "Presente"],
    ["A0006", "E0002", "ADS01", "2026-I", "2026-03-09", "Presente"],
    ["A0007", "E0002", "ADS01", "2026-I", "2026-03-12", "Ausente"],
    ["A0008", "E0002", "ADS01", "2026-I", "2026-03-16", "Presente"]
  ];
  Store.escribir("asistencias", nAsis.map(([codigo, estudiante, unidad, semestre, fecha, estado]) => ({
    codigo, estudiante, unidad, semestre, fecha, estado,
    creado: ahoraISO(), actualizado: ahoraISO()
  })));

  /* ventana de auto-asistencia activa (clase de hoy del curso del docente demo) */
  Store.escribir("autoAsistenciaVentanas", [
    { codigo: "V0001", unidad: "ADS01", turno: "M", fecha: hoyISO(), horaInicio: "00:00", horaFin: "23:59", activa: true, creadoPor: "docente", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  /* encuesta docente/curso activa (bloquea notas hasta que el alumno responda) */
  Store.escribir("encuestas", [
    { codigo: "ENC01", titulo: "Evaluación docente — Algorítmica y Estructura de Datos", semestre: "2026-I", curso: "ADS01", docente: "D001",
      preguntas: [
        "Domina el tema que enseña",
        "Explica con claridad",
        "Cumple el horario de clases",
        "Evalúa conforme a lo enseñado",
        "Fomenta la participación"
      ],
      activa: true, creado: ahoraISO(), actualizado: ahoraISO() }
  ]);
  Store.escribir("encuestasRespuestas", []);

  /* ===== evaluaciones programadas por el docente (Calendario de evaluaciones) ===== */
  Store.escribir("evaluaciones", [
    { codigo: "EV0001", unidad: "ADS01", semestre: "2026-I", tipo: "Parcial 1", fecha: "2026-05-15", horaInicio: "08:00", horaFin: "10:00", peso: 20, observaciones: "Tema 1-4", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0002", unidad: "ADS01", semestre: "2026-I", tipo: "Parcial 2", fecha: "2026-06-20", horaInicio: "08:00", horaFin: "10:00", peso: 20, observaciones: "Tema 5-8", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0003", unidad: "ADS01", semestre: "2026-I", tipo: "Examen Final", fecha: "2026-07-15", horaInicio: "08:00", horaFin: "11:00", peso: 30, observaciones: "", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0004", unidad: "ADS01", semestre: "2026-I", tipo: "Proyecto Final", fecha: "2026-07-10", peso: 30, observaciones: "Entrega en grupo de 3", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0005", unidad: "COM01", semestre: "2026-I", tipo: "Parcial 1", fecha: "2026-05-16", horaInicio: "10:00", horaFin: "12:00", peso: 20, observaciones: "", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0006", unidad: "COM01", semestre: "2026-I", tipo: "Parcial 2", fecha: "2026-06-21", horaInicio: "10:00", horaFin: "12:00", peso: 20, observaciones: "", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0007", unidad: "COM01", semestre: "2026-I", tipo: "Examen Final", fecha: "2026-07-16", horaInicio: "10:00", horaFin: "13:00", peso: 30, observaciones: "", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "EV0008", unidad: "COM01", semestre: "2026-I", tipo: "Proyecto Final", fecha: "2026-07-11", peso: 30, observaciones: "Ensayo argumentativo", creadoPor: "D001", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  /* ===== recursos académicos: silabos demo + cursos externos certificados ===== */
  /* silabo demo: PDF mínimo válido (1 página con texto) para MAT01 */
  const pdfSilabo = "data:application/pdf;base64," + btoa(
    "%PDF-1.4 1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj " +
    "3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj " +
    "4 0 obj<</Length 90>>stream BT /F1 14 Tf 72 720 Td (SILABO - Matematica Basica - IESTP Argentina - 2026-I) Tj ET endstream endobj " +
    "5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj trailer<</Root 1 0 R>>");
  Store.escribir("silabos", [
    { codigo: "SIL001", curso: "MAT01", semestre: "2026-I", archivo: pdfSilabo, nombreArchivo: "silabo_matematica_basica.pdf", subidoPor: "secretaria", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "SIL002", curso: "COM01", semestre: "2026-I", archivo: pdfSilabo.replace("Matematica Basica", "Comunicacion"), nombreArchivo: "silabo_comunicacion.pdf", subidoPor: "secretaria", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  Store.escribir("cursosExternos", [
    { codigo: "CE001", nombre: "Portal de Capacitación Laboral (200+ cursos: Excel, Python, marketing, ofimática y más)", entidad: "MTPE — Ministerio de Trabajo", url: "https://capacitacionlaboral.trabajo.gob.pe/cursos/", categoria: "Otro", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE002", nombre: "Becas Grupo Romero — emprendimiento y empleabilidad", entidad: "Fundación Romero", url: "https://www.becasgruporomero.pe", categoria: "Emprendimiento", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE003", nombre: "Cursos MOOC del Estado (ENAP)", entidad: "SERVIR — Plataforma del Estado Peruano", url: "https://www.gob.pe/cursosmooc", categoria: "Otro", duracion: "4-8 sem", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE004", nombre: "Formación digital de Google (ex Actívate)", entidad: "Grow with Google", url: "https://grow.google/intl/es_la/", categoria: "Tecnología", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE005", nombre: "Ciberseguridad, redes y programación", entidad: "Cisco Networking Academy", url: "https://www.netacad.com/es", categoria: "Tecnología", duracion: "15-30 h", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE006", nombre: "IA, nube y datos (rutas con insignias)", entidad: "Microsoft Learn", url: "https://learn.microsoft.com/es-es/training/", categoria: "Tecnología", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE007", nombre: "Habilidades digitales y datos con credenciales", entidad: "IBM SkillsBuild", url: "https://skillsbuild.org/", categoria: "Tecnología", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "CE008", nombre: "Agregador de cursos, becas y voluntariados", entidad: "Formate.pe", url: "https://www.formate.pe/", categoria: "Otro", duracion: "Variada", certificado: true, activo: true, creado: ahoraISO(), actualizado: ahoraISO() }
  ]);
  Store.escribir("certificadosExternos", []);

  /* bitácora inicial */
  Store.escribir("bitacora", [{
    id: 1, fecha: ahoraISO(), usuario: "sistema", rol: "—",
    accion: "Instalación", detalle: "Datos iniciales cargados (semillas v2.8.0 — calendario de evaluaciones)"
  }]);

  localStorage.setItem("ia_version", "2.8.0");
}

sembrarTodo();
