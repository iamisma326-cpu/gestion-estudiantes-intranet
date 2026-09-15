/* esquema.js — constantes, estados y reglas de validación por entidad */
"use strict";

/* roles del sistema (Portal Matrícula 2.0): Administrador, Estudiante, Tesorería, Secretaría */
const ROLES = ["Administrador", "Estudiante", "Tesorería", "Secretaría", "Docente"];

/* etapas del flujo documental de matrícula (borrador V2: carga → doble validación → conformidad) */
const ETAPAS_MATRICULA = ["Documentos pendientes", "En validación", "Matriculado"];

const ESQUEMA = {
  usuarios: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "usuario", req: true, et: "Usuario" },
      { n: "claveHash", req: true, et: "Clave" },
      { n: "rol", req: true, opciones: ROLES, et: "Rol" },
      { n: "nombre", req: true, et: "Nombre" },
      { n: "estado", req: true, et: "Estado" }
    ]
  },
  carreras: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código", mayus: true },
      { n: "nombre", req: true, et: "Carrera" },
      { n: "descripcion", et: "Descripción" }
    ]
  },
  turnos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código", mayus: true },
      { n: "nombre", req: true, et: "Turno" },
      { n: "horario", req: true, et: "Horario" }
    ]
  },
  ciclos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código", mayus: true },
      { n: "nombre", req: true, et: "Ciclo" }
    ]
  },
  semestres: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código" },
      { n: "nombre", req: true, et: "Semestre" },
      { n: "fechaInicio", req: true, tipo: "date", et: "Inicio" },
      { n: "fechaFin", req: true, tipo: "date", et: "Fin" },
      { n: "activo", req: true, tipo: "bool", et: "Activo" }
    ]
  },
  conceptosPago: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código" },
      { n: "nombre", req: true, et: "Concepto" },
      { n: "monto", req: true, tipo: "number", min: 0, et: "Monto" },
      { n: "tipo", req: true, opciones: ["Matrícula", "Mensual", "Trámite", "Otro"], et: "Tipo" }
    ]
  },
  tiposMatricula: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código" },
      { n: "nombre", req: true, et: "Tipo" },
      { n: "recargo", req: true, tipo: "number", min: 0, et: "Recargo %" }
    ]
  },
  tiposTramite: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código" },
      { n: "tipo", req: true, et: "Procedimiento" },
      { n: "codigoTupa", et: "Cód. TUPA" },
      { n: "categoria", req: true, et: "Categoría" },
      { n: "plazoDias", tipo: "number", min: 0, et: "Plazo (días hábiles)" },
      { n: "conceptoPago", ref: "conceptosPago", et: "Derecho de pago" }
    ]
  },
  estudiantes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "apellidos", req: true, et: "Apellidos" },
      { n: "nombres", req: true, et: "Nombres" },
      { n: "dni", req: true, patron: /^\d{8}$/, et: "DNI" },
      { n: "fechaNac", req: true, tipo: "date", et: "Fecha de nacimiento" },
      { n: "sexo", req: true, opciones: ["M", "F"], et: "Sexo" },
      { n: "direccion", req: true, et: "Dirección" },
      { n: "distrito", req: true, et: "Distrito" },
      { n: "telefono", et: "Teléfono" },
      { n: "correo", tipo: "email", et: "Correo" },
      { n: "estadoCivil", opciones: ["Soltero(a)", "Casado(a)", "Otro"], et: "Estado civil" },
      { n: "ocupacion", et: "Ocupación" },
      { n: "foto", tipo: "json", et: "Fotografía (dataURL)" },
      { n: "fotoEstado", opciones: ["Sin foto", "Pendiente", "Aprobada", "Rechazada"], et: "Estado foto" },
      { n: "motivoRechazoFoto", et: "Motivo rechazo foto" },
      { n: "reintentosFoto", tipo: "number", min: 0, et: "Reintentos foto" },
      { n: "fechaAprobacionFoto", tipo: "date", soloLectura: true, et: "Foto aprobada el" }
    ]
  },
  matriculas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "ciclo", req: true, ref: "ciclos", et: "Ciclo" },
      { n: "turno", req: true, ref: "turnos", et: "Turno" },
      { n: "tipo", req: true, ref: "tiposMatricula", et: "Tipo" },
      { n: "condicion", req: true, opciones: ["Ingresante", "Promovido", "Promovido con curso a cargo", "Repitente", "Reingresante", "Traslado"], et: "Condición" },
      { n: "estado", req: true, opciones: ["En trámite", "Matriculado", "Reservada", "Anulada"], et: "Estado" },
      { n: "etapa", opciones: ETAPAS_MATRICULA, et: "Etapa documental" },
      { n: "voucherOk", tipo: "bool", et: "Voucher aprobado" },
      { n: "fotoOk", tipo: "bool", et: "Foto aprobada" },
      { n: "fechaConformidad", tipo: "date", soloLectura: true, et: "Conformidad final" },
      { n: "conformidadPor", et: "Dio conformidad" },
      { n: "fecha", req: true, tipo: "date", soloLectura: true, et: "Fecha" },
      { n: "observacionesCursos", et: "Observaciones de cursos (según MINEDU)" },
      { n: "turnoOrigen", et: "Turno de origen" }
    ]
  },
  pagos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "concepto", req: true, ref: "conceptosPago", et: "Concepto" },
      { n: "monto", req: true, tipo: "number", min: 0.01, et: "Monto" },
      { n: "fecha", req: true, tipo: "date", soloLectura: true, et: "Fecha" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "tipo", req: true, opciones: ["Matrícula", "Mensual", "Trámite", "Otro"], et: "Tipo" },
      { n: "voucher", tipo: "json", et: "Voucher (dataURL)" },
      { n: "voucherEstado", opciones: ["Sin voucher", "Pendiente", "Aprobado", "Rechazado"], et: "Estado voucher" },
      { n: "motivoRechazo", et: "Motivo rechazo" },
      { n: "fechaValidacion", tipo: "date", soloLectura: true, et: "Validado el" },
      { n: "validadoPor", et: "Validado por" },
      { n: "intentos", tipo: "number", min: 0, et: "Reintentos voucher" }
    ]
  },
  tramites: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "tipo", req: true, opciones: [
        "Carné de Medio Pasaje", "Cambio de Turno", "Constancia de Matrícula", "Duplicado de Carné"
      ], et: "Tipo" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "fechaSolicitud", req: true, tipo: "date", soloLectura: true, et: "Fecha de solicitud" },
      { n: "estado", req: true, opciones: ["Pendiente", "En proceso", "Aprobado", "Rechazado", "Listo para recojo"], et: "Estado" },
      { n: "requisitos", tipo: "array", et: "Requisitos" },
      { n: "datos", tipo: "json", et: "Datos adicionales" },
      { n: "resolucion", et: "Resolución / observaciones" },
      { n: "fechaResolucion", tipo: "date", soloLectura: true, et: "Fecha de resolución" }
    ]
  },
  carnes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "tramite", req: true, ref: "tramites", et: "Trámite" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "tipoEmision", req: true, opciones: ["Nueva", "Renovación"], et: "Emisión" },
      { n: "fechaEmision", req: true, tipo: "date", soloLectura: true, et: "Emisión" },
      { n: "vigenciaHasta", req: true, tipo: "date", soloLectura: true, et: "Vigente hasta" },
      { n: "estado", req: true, opciones: ["Emitido", "Entregado"], et: "Estado" }
    ]
  },
  /* ===== intranet académica (alumno-intranet.pdf) ===== */
  unidadesDidacticas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código", mayus: true },
      { n: "nombre", req: true, et: "Unidad didáctica" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "ciclo", req: true, ref: "ciclos", et: "Ciclo" },
      { n: "creditos", req: true, tipo: "number", min: 0, et: "Créditos" },
      { n: "preRequisitos", tipo: "array", et: "Pre-requisitos (códigos)" },
      { n: "estado", req: true, opciones: ["Activo", "Inactivo"], et: "Estado" }
    ]
  },
  horarios: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "unidad", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "ciclo", req: true, ref: "ciclos", et: "Ciclo" },
      { n: "turno", req: true, ref: "turnos", et: "Turno" },
      { n: "seccion", req: true, et: "Sección" },
      { n: "dia", req: true, opciones: ["LU", "MA", "MI", "JU", "VI", "SA"], et: "Día" },
      { n: "horaInicio", req: true, et: "Inicio" },
      { n: "horaFin", req: true, et: "Fin" },
      { n: "aula", et: "Aula" },
      { n: "docente", ref: "docentes", et: "Docente" },
      { n: "cupoTotal", req: true, tipo: "number", min: 1, et: "Cupo total" }
    ]
  },
  notas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "unidad", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "nota", tipo: "number", min: 0, max: 20, et: "Nota (0-20)" },
      { n: "estado", req: true, opciones: ["Pendiente", "Aprobado", "Desaprobado"], et: "Estado" },
      { n: "veces", req: true, tipo: "number", min: 1, et: "Veces llevado" }
    ]
  },
  asistencias: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "unidad", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "fecha", req: true, tipo: "date", et: "Fecha" },
      { n: "estado", req: true, opciones: ["Presente", "Ausente", "Tardanza"], et: "Estado" }
    ]
  },
  autoAsistenciaVentanas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "unidad", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "turno", req: true, ref: "turnos", et: "Turno" },
      { n: "fecha", req: true, tipo: "date", et: "Fecha" },
      { n: "horaInicio", req: true, et: "Inicio" },
      { n: "horaFin", req: true, et: "Fin" },
      { n: "activa", req: true, tipo: "bool", et: "Activa" },
      { n: "creadoPor", et: "Creada por" }
    ]
  },
  encuestas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "titulo", req: true, et: "Título" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "curso", req: true, ref: "unidadesDidacticas", et: "Curso" },
      { n: "docente", req: true, ref: "docentes", et: "Docente" },
      { n: "preguntas", tipo: "array", et: "Preguntas" },
      { n: "activa", req: true, tipo: "bool", et: "Activa" }
    ]
  },
  encuestasRespuestas: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "encuesta", req: true, ref: "encuestas", et: "Encuesta" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "respuestas", tipo: "array", et: "Respuestas" },
      { n: "fecha", req: true, tipo: "date", soloLectura: true, et: "Fecha" }
    ]
  },
  evaluaciones: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "unidad", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "tipo", req: true, opciones: ["Parcial 1","Parcial 2","Examen Final","Proyecto Final"], et: "Tipo de evaluación" },
      { n: "fecha", req: true, tipo: "date", et: "Fecha" },
      { n: "horaInicio", et: "Hora inicio" },
      { n: "horaFin", et: "Hora fin" },
      { n: "peso", tipo: "number", min: 0, max: 100, et: "Peso (%)" },
      { n: "observaciones", et: "Observaciones" },
      { n: "creadoPor", et: "Creado por" }
    ]
  },
  docentes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "usuario", ref: "usuarios", et: "Usuario" },
      { n: "nombre", req: true, et: "Nombres" },
      { n: "apellido", req: true, et: "Apellidos" },
      { n: "email", et: "Email" },
      { n: "telefono", et: "Teléfono" },
      { n: "especialidad", et: "Especialidad" }
    ]
  },
  silabos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "curso", req: true, ref: "unidadesDidacticas", et: "Unidad didáctica" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "archivo", tipo: "json", et: "Archivo (dataURL)" },
      { n: "nombreArchivo", et: "Nombre del archivo" },
      { n: "subidoPor", et: "Subido por" }
    ]
  },
  cursosExternos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "nombre", req: true, et: "Curso" },
      { n: "entidad", req: true, et: "Entidad" },
      { n: "url", req: true, et: "Enlace" },
      { n: "categoria", req: true, opciones: ["Tecnología", "Ofimática", "Idiomas", "Soft skills", "Emprendimiento", "Otro"], et: "Categoría" },
      { n: "duracion", et: "Duración" },
      { n: "certificado", req: true, tipo: "bool", et: "Emite certificado" },
      { n: "activo", req: true, tipo: "bool", et: "Activo" }
    ]
  },
  certificadosExternos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "curso", req: true, ref: "cursosExternos", et: "Curso" },
      { n: "archivo", tipo: "json", et: "Certificado (dataURL)" },
      { n: "nombreArchivo", et: "Nombre del archivo" },
      { n: "fechaRegistro", req: true, tipo: "date", soloLectura: true, et: "Registrado" },
      { n: "validado", req: true, tipo: "bool", et: "Validado" }
    ]
  },
  vacantes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "turno", req: true, ref: "turnos", et: "Turno" },
      { n: "total", req: true, tipo: "number", min: 0, et: "Vacantes totales" }
    ]
  },
  notificaciones: {
    id: "id",
    campos: [
      { n: "id", req: true, et: "ID" },
      { n: "destinatario", req: true, et: "Destinatario (código usuario/estudiante)" },
      { n: "tipo", req: true, et: "Tipo" },
      { n: "mensaje", req: true, et: "Mensaje" },
      { n: "leida", req: true, tipo: "bool", et: "Leída" },
      { n: "emailSimulado", tipo: "bool", et: "Email enviado (simulado)" },
      { n: "fecha", req: true, et: "Fecha" }
    ]
  },
  bitacora: {
    id: "id",
    campos: [
      { n: "id", req: true, et: "ID" },
      { n: "fecha", req: true, et: "Fecha" },
      { n: "usuario", req: true, et: "Usuario" },
      { n: "rol", et: "Rol" },
      { n: "accion", req: true, et: "Acción" },
      { n: "detalle", et: "Detalle" }
    ]
  },
  /* ===== módulo soporte (2026-09-10) ===== */
  laboratorios: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "nombre", req: true, et: "Laboratorio" },
      { n: "ubicacion", et: "Ubicación" },
      { n: "responsable", ref: "usuarios", et: "Responsable" },
      { n: "activo", req: true, tipo: "bool", et: "Activo" }
    ]
  },
  tiposEquipo: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "nombre", req: true, et: "Tipo de equipo" }
    ]
  },
  equipos: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "tipoEquipo", req: true, ref: "tiposEquipo", et: "Tipo" },
      { n: "laboratorio", ref: "laboratorios", et: "Laboratorio" },
      { n: "nombre", req: true, et: "Nombre del equipo" },
      { n: "marca", et: "Marca" },
      { n: "modelo", et: "Modelo" },
      { n: "serie", et: "Serie" },
      { n: "esPrestable", req: true, tipo: "bool", et: "Prestable" },
      { n: "estado", req: true, opciones: ["Operativo","Mantenimiento","Dañado","Baja"], et: "Estado" }
    ]
  },
  practicantes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, soloLectura: true, et: "Código" },
      { n: "apellidos", req: true, et: "Apellidos" },
      { n: "nombres", req: true, et: "Nombres" },
      { n: "dni", req: true, et: "DNI" },
      { n: "correo", et: "Correo" },
      { n: "telefono", et: "Teléfono" },
      { n: "area", req: true, et: "Área" },
      { n: "horarioEntrada", req: true, et: "Hora entrada" },
      { n: "horarioSalida", req: true, et: "Hora salida" },
      { n: "estado", req: true, opciones: ["Activo","Finalizado","Retirado"], et: "Estado" },
      { n: "supervisor", ref: "usuarios", et: "Supervisor" }
    ]
  },
  mantenimientos: {
    id: "codigo",
    campos: [
      { n: "equipo", req: true, ref: "equipos", et: "Equipo" },
      { n: "fecha", req: true, tipo: "date", et: "Fecha" },
      { n: "tipo", req: true, opciones: ["Preventivo","Correctivo"], et: "Tipo" },
      { n: "descripcion", req: true, et: "Descripción" },
      { n: "costo", tipo: "number", min: 0, et: "Costo (S/)" }
    ]
  },
  reservasEquipos: {
    id: "codigo",
    campos: [
      { n: "equipo", req: true, ref: "equipos", et: "Equipo" },
      { n: "fecha", req: true, tipo: "date", et: "Fecha" },
      { n: "horaInicio", req: true, et: "Hora inicio" },
      { n: "horaFin", req: true, et: "Hora fin" },
      { n: "motivo", et: "Motivo" }
    ]
  },
  incidencias: {
    id: "codigo",
    campos: [
      { n: "equipo", ref: "equipos", et: "Equipo" },
      { n: "laboratorio", ref: "laboratorios", et: "Laboratorio" },
      { n: "tipo", req: true, opciones: ["Hardware","Software","Red","Otro"], et: "Tipo" },
      { n: "gravedad", req: true, opciones: ["Baja","Media","Alta"], et: "Gravedad" },
      { n: "descripcion", req: true, et: "Descripción" }
    ]
  },
  proyectos: {
    id: "codigo",
    campos: [
      { n: "titulo", req: true, et: "Título" },
      { n: "descripcion", req: true, et: "Descripción" },
      { n: "carrera", ref: "carreras", et: "Carrera" },
      { n: "semestre", ref: "semestres", et: "Semestre" },
      { n: "autoresExt", et: "Colaboradores" }
    ]
  },

  /* ===== módulo de prácticas (labcontrol-style) ===== */
  justificaciones: {
    id: "codigo",
    campos: [
      { n: "tipo", req: true, opciones: ["Tardanza", "Inasistencia", "Salida temprana"], et: "Tipo" },
      { n: "fechaFalta", req: true, tipo: "date", et: "Fecha de la falta" },
      { n: "motivo", req: true, tipo: "textarea", et: "Motivo" }
    ]
  },
  prestamosEquipos: {
    id: "codigo",
    campos: [
      { n: "equipo", req: true, ref: "equipos", et: "Equipo" },
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "observaciones", tipo: "textarea", et: "Observaciones" }
    ]
  },

  /* ===== módulo egresados ===== */
  seguimientoEgresado: {
    id: "codigo",
    campos: [
      { n: "fecha", req: true, tipo: "date", et: "Fecha del reporte" },
      { n: "situacion", req: true, opciones: ["Trabajando", "Buscando", "Estudiando", "Sin definir"], et: "Situación actual" },
      { n: "empresa", et: "Empresa (si trabaja)" },
      { n: "cargo", et: "Cargo (si trabaja)" },
      { n: "fechaIngreso", tipo: "date", et: "Fecha de ingreso al trabajo" },
      { n: "rangoSalarial", opciones: ["<S/1000", "S/1000-2500", "S/2500-4000", ">S/4000"], et: "Rango salarial" },
      { n: "relacionCarrera", opciones: ["Sí", "Parcialmente", "No"], et: "¿Relación con la carrera?" },
      { n: "nivelEstudios", opciones: ["Ninguno", "Técnico", "Universitario", "Maestría", "Doctorado"], et: "Nivel de estudios" },
      { n: "estudiosDesc", et: "¿Qué estudia?" },
      { n: "comentario", tipo: "textarea", et: "Comentario" }
    ]
  },

  /* ===== módulo expedientes de egresados (2026-09-14) ===== */
  requisitosCatalogo: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, mayus: true, et: "Código" },
      { n: "categoria", req: true, opciones: ["Documentos administrativos", "Documentos académicos", "Pagos"], et: "Categoría" },
      { n: "nombreRequisito", req: true, et: "Requisito" },
      { n: "rolAutorizado", req: true, opciones: ["Administrador", "Secretaría", "Tesorería", "Estudiante", "Docente", "Soporte", "Practicante"], et: "Rol autorizado" },
      { n: "activo", req: true, tipo: "bool", et: "Activo" }
    ]
  },

  expediente: {
    id: "codigo",
    campos: [
      { n: "estudiante", req: true, ref: "estudiantes", et: "Estudiante" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "fechaApertura", tipo: "date", et: "Fecha de apertura" }
    ]
  }
};

/* ===== constantes de negocio ===== */

const REQUISITOS_TRAMITE = {
  "Carné de Medio Pasaje": ["Copia de DNI", "Foto tamaño carnet", "Ficha de matrícula vigente"],
  "Cambio de Turno": ["Solicitud escrita", "Ficha de matrícula vigente"],
  "Constancia de Matrícula": ["Copia de DNI"],
  "Duplicado de Carné": ["Copia de DNI", "Pago de derecho (recibo)"]
};

const ESTADOS_TRAMITE_COLOR = {
  "Pendiente": "chip-ambar", "En proceso": "chip-azul", "Aprobado": "chip-verde",
  "Rechazado": "chip-rojo", "Listo para recojo": "chip-verde"
};

function limpiarTexto(v) { return (v == null ? "" : String(v)).trim(); }
