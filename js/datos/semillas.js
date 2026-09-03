/* semillas.js — catálogos iniciales y datos de demostración (Portal Matrícula 2.0) */
"use strict";

function sembrarTodo() {
  if (localStorage.getItem("ia_version") === "2.0.0") return;
  Store.vaciarTodo();

  /* ===== usuarios (4 roles) =====
     U005/U006: nuevos ingresantes, entran con su DNI (clave temporal 12345678)
     y el sistema les fuerza cambio de clave + registro de correo. */
  const usuarios = [
    ["U001", "admin", "admin123", "Administrador", "Carlos Ramírez Soto"],
    ["U002", "secretaria", "sec123", "Secretaría", "Lucía Fernández Rojas"],
    ["U003", "tesoreria", "tes123", "Tesorería", "Marta Quispe Alanoca"],
    ["U004", "estudiante", "est123", "Estudiante", "Jhon Pérez Mamani"],
    ["U005", "79900001", "12345678", "Estudiante", "Pedro García López"],
    ["U006", "79900002", "12345678", "Estudiante", "Ana Vargas Díaz"]
  ];
  Store.escribir("usuarios", usuarios.map(([codigo, usuario, clave, rol, nombre]) => ({
    codigo, usuario, claveHash: hashSimple(clave), rol, nombre,
    correo: "", forzarCambioClave: ["U005", "U006"].includes(codigo),
    primerIngreso: false,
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

  /* ===== ingresantes (carga inicial del Administrador) ===== */
  Store.escribir("ingresantes", [
    { codigo: "I0001", dni: "79900001", apellidos: "García López", nombres: "Pedro", carrera: "CEI", semestre: "2026-I", ciclo: "C1", estado: "Cargado", creado: ahoraISO(), actualizado: ahoraISO() },
    { codigo: "I0002", dni: "79900002", apellidos: "Vargas Díaz", nombres: "Ana", carrera: "CON", semestre: "2026-I", ciclo: "C1", estado: "Cargado", creado: ahoraISO(), actualizado: ahoraISO() }
  ]);

  /* ===== estudiantes demo ===== */
  const demo = [
    ["Quispe Mamani", "Jhon", "71234567", "M", "1998-03-15", "Av. Los Próceres 1250", "San Juan de Lurigancho"],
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
      foto: "", fotoEstado: "Sin foto", motivoRechazoFoto: "", reintentosFoto: 0, fechaAprobacionFoto: "",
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

  /* notificaciones: vacía al inicio */
  Store.escribir("notificaciones", []);

  /* bitácora inicial */
  Store.escribir("bitacora", [{
    id: 1, fecha: ahoraISO(), usuario: "sistema", rol: "—",
    accion: "Instalación", detalle: "Datos iniciales cargados (semillas v2.0.0)"
  }]);

  localStorage.setItem("ia_version", "2.0.0");
}

sembrarTodo();
