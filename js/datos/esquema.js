/* esquema.js — constantes, estados y reglas de validación por entidad */
"use strict";

/* roles del sistema (Portal Matrícula 2.0): Administrador, Estudiante, Tesorería, Secretaría */
const ROLES = ["Administrador", "Estudiante", "Tesorería", "Secretaría"];

/* etapas del flujo documental de matrícula (borrador V2: carga → doble validación → conformidad) */
const ETAPAS_MATRICULA = ["Documentos pendientes", "En validación", "Matriculado"];

/* estados de validación de voucher (Tesorería) y foto (Secretaría) */
const ESTADOS_VALIDACION = ["Pendiente", "Aprobado", "Rechazado"];

const ESQUEMA = {
  usuarios: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, et: "Código" },
      { n: "usuario", req: true, et: "Usuario" },
      { n: "claveHash", req: true, et: "Clave" },
      { n: "rol", req: true, opciones: ROLES, et: "Rol" },
      { n: "nombre", req: true, et: "Nombre" },
      { n: "correo", tipo: "email", et: "Correo electrónico" },
      { n: "forzarCambioClave", tipo: "bool", et: "Forzar cambio de clave (primer acceso)" },
      { n: "primerIngreso", tipo: "bool", et: "Ingresó por DNI (nuevo ingresante)" },
      { n: "estado", req: true, et: "Estado" }
    ]
  },
  ingresantes: {
    id: "codigo",
    campos: [
      { n: "codigo", req: true, pk: true, et: "Código", mayus: true },
      { n: "dni", req: true, patron: /^\d{8}$/, et: "DNI" },
      { n: "apellidos", req: true, et: "Apellidos" },
      { n: "nombres", req: true, et: "Nombres" },
      { n: "carrera", req: true, ref: "carreras", et: "Carrera" },
      { n: "semestre", req: true, ref: "semestres", et: "Semestre" },
      { n: "ciclo", req: true, ref: "ciclos", et: "Ciclo" },
      { n: "estado", req: true, opciones: ["Pendiente", "Cargado"], et: "Estado" }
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
      { n: "tipo", req: true, opciones: ["Ordinaria", "Extemporánea", "Extraordinaria", "Traslado Interno", "Traslado Externo"], et: "Tipo" },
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

function hashSimple(txt) {
  let h = 5381;
  for (let i = 0; i < txt.length; i++) h = ((h << 5) + h + txt.charCodeAt(i)) >>> 0;
  return "h" + h.toString(36);
}
function hoyISO() { return new Date().toISOString().slice(0, 10); }
function ahoraISO() { return new Date().toISOString(); }
function limpiarTexto(v) { return (v == null ? "" : String(v)).trim(); }
