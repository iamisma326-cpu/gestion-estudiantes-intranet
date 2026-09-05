# PLAN DETALLADO — Intranet Académica del Alumno (alumno-intranet.pdf)

> Fuente: `alumno-intranet.pdf` — Guía de Intranet Alumno del IESTP Argentina
> (Sistema Integrado de Gestión Académica, istpargentina.jedu.pe).
> Base actual: Portal de Matrícula Integrada 2.0 "Cero Filas" (HTML5+CSS3+JS vanilla,
> localStorage, 5 roles (Administrador, Secretaría, Tesorería, Docente, Estudiante),
> flujo voucher+foto+conformidad ya implementado y probado).
> Objetivo: implementar en el sistema los módulos de la intranet real que faltan,
> integrándolos con los roles existentes (Administrador, Secretaría, Tesorería, Docente, Estudiante)
> y el flujo Cero Filas. **Sin migración a C#/ASP.NET**: todo en JS + localStorage,
> simulando lo que requiere backend (notificaciones = email simulado, ya existe).

---

## 0. Qué ya existe vs qué pide la guía

| Módulo de la guía (intranet real) | Estado en el sistema actual | Acción |
|---|---|---|
| Login + cambio de clave obligatorio | Login por roles (página de selección) | ✅ Ya cumple (la clave temporal se descartó antes) |
| Datos personales + cambio de clave + ficha imprimible | No existe (el Estudiante no puede editarse) | **NUEVO — Sprint 1** |
| Menú lateral con módulos por rol | Ya existe (menú por rol) | Extender con los nuevos módulos |
| Inicio con calendario, estado académico, avisos | Dashboard básico | **MEJORAR — Sprint 1** |
| Matrícula (cursos, créditos, cupos por turno) | Matrícula por carrera/ciclo/turno con vacantes, flujo Cero Filas completo | ✅ Base lista; se integra con el nuevo módulo académico |
| Boleta de matrícula imprimible | Ficha de Matrícula imprimible | ✅ Ya cumple (renombrar/ajustar formato si se desea) |
| Récord académico (creditaje, promedios, convalidaciones) | No existe | **NUEVO — Sprint 2** |
| Avance curricular (plan de estudios, pre-requisitos, veces llevado) | No existe | **NUEVO — Sprint 2** |
| Notas del periodo (bloqueadas por encuesta) | No existe | **NUEVO — Sprint 3** |
| Asistencias por curso (% por curso) | No existe | **NUEVO — Sprint 3** |
| Auto-asistencia (ventana de tiempo del docente) | No existe | **NUEVO — Sprint 3** (Docente abre la ventana) |
| Trámites con subida de requisitos + estados | Trámites con flujo de estados ✅ pero SIN subida de archivos por requisito | **AMPLIAR — Sprint 4** |
| Estado del fólder (requisitos validados por el área) | No existe | **NUEVO — Sprint 4** |
| Estado de mis pagos (realizados/pendientes) | Mis pagos existe | **AMPLIAR — Sprint 4** (agregar pendientes) |
| Mis documentos (constancias/certificados/diplomas en PDF) | Constancias generables bajo demanda | **NUEVO — Sprint 4** (bandeja de documentos emitidos) |
| Encuestas (por docente/curso; bloquean notas) | No existe | **NUEVO — Sprint 5** (Docente ve resultados de sus encuestas) |
| Aula virtual Moodle / SIGA / Pagos en línea | Fuera de alcance (servicios externos) | Solo enlace simulado en Inicio |
| Dashboard estadístico para Administrador | No existe (plan V2.0 lo pedía, aún no implementado) | **NUEVO — Sprint 5** |

**Principio de diseño:** la guía pertenece a un sistema con rol DOCENTE, y nuestro sistema
lo incluye. Cada docente tiene asignadas unidades didácticas en `horarios` y gestiona
**notas**, **asistencias** y **ventanas de auto-asistencia** de sus cursos. Las **encuestas**
son por docente/curso (como la guía), configuradas por Secretaría/Admin, respondidas por
estudiantes y visibles al docente como reporte. Secretaría/Admin mantienen la vista general
de notas y asistencias (consulta/override), pero la carga principal es del docente. El
resto es 1:1 con la guía.

---

## 1. Modelo de datos (entidades nuevas y ampliadas)

### 1.1 `unidadesDidacticas` (nueva — catálogo del plan de estudios)
`codigo (pk), nombre, ciclo (ref ciclos), carrera (ref carreras), creditos (number), preRequisitos (array de códigos), estado (Activo/Inactivo)`
- Equivale a las tablas de cursos de la guía (CFCO1 "Cultura Física y Deportes", etc.).
- La carga Secretaría/Administrador en **Catálogos** (nueva pestaña "Unidades Didácticas").

### 1.2 `matriculas` (ampliada — detalle de cursos)
- Campo nuevo `cursos (array json)`: lista de `[{ unidad, turnoSeccion, estado: "M"/"R" }]`
  (M=Matriculado, R=Retiro, como la boleta de la guía).
- La ficha/boleta suma créditos y muestra el horario.

### 1.3 `horarios` (nueva — horario de clases)
`codigo (pk), unidad (ref), carrera, ciclo, turno, seccion (AB/M1...), dia (LU..SA), horaInicio, horaFin, aula, docente (ref usuarios.codigo del rol Docente)`
- Alimenta el "Horario de clases" del alumno y el "Inscribirse" por turno/sección.

### 1.4 `notas` (nueva — récord académico)
`codigo (pk), estudiante, unidad, semestre, nota (number 0-20), estado (Aprobado/Desaprobado/Pendiente), veces (number)`
- Récord académico = consulta agrupada por unidad (nota final, veces llevado).
- Avance curricular = cruce plan de estudios vs notas vs pre-requisitos.
- **La carga la hace el Docente** de cada curso (módulo "Mis Notas" del rol Docente).
- Secretaría/Admin pueden consultar y editar notas de cualquier curso (override).

### 1.5 `asistencias` (nueva)
`codigo (pk), estudiante, unidad, semestre, fecha, estado (Presente/Ausente/Tardanza)`
- % de asistencia por curso = calculado. Auto-asistencia = registro self-service
  dentro de una ventana habilitada por el **Docente** del curso.

### 1.6 `autoAsistenciaVentanas` (nueva)
`codigo (pk), unidad, carrera, ciclo, turno, fecha, horaInicio, horaFin, activa (bool), creadoPor (ref usuarios.codigo)`
- **Docente** crea la ventana para su curso; el estudiante ve el botón "Confirmar mi asistencia"
  solo si la ventana está activa y está dentro del rango horario.
- Secretaría/Admin también puede crear ventanas (override administrativo).

### 1.7 `tramites` (ampliada — fólder de requisitos)
- Campo `requisitos` (ya existe como array) pasa a objetos:
  `[{ nombre, archivo (dataURL), entregado (bool), validado (bool) }]`.
- El estudiante sube el archivo de cada requisito → `entregado=SI`.
- Secretaría valida → `validado=SI` (el estado del trámite sigue su flujo actual).

### 1.8 `encuestas` + `encuestasRespuestas` (nuevas)
- `encuestas`: `codigo, titulo, semestre, curso (ref unidadesDidacticas), docente (ref usuarios.codigo), preguntas (array json), activa`
- `encuestasRespuestas`: `codigo, encuesta, estudiante, respuestas (array json), fecha`
- La encuesta es **por docente y curso** (como la intranet real: el alumno evalúa a su
  docente en cada unidad didáctica del semestre).
- **Secretaría/Admin** crea las encuestas y las activa; el **Docente** ve el reporte
  de resultados de sus encuestas (promedio por pregunta, participación %).
- Regla: si el estudiante tiene una encuesta activa sin responder, **sus notas del
  periodo quedan bloqueadas** hasta responderla.

### 1.9 `documentosEmitidos` (nueva — Mis Documentos)
`codigo (pk), estudiante, tipo (Constancia de Matrícula/Constancia de Estudios/Certificado/...), semestre, fechaEmision, generadoPor (vista/trámite)`
- Registro de todo documento emitido; el alumno lo re-descarga cuando quiera.

### 1.10 `pagos` (ampliada — estado de mis pagos)
- Campo `vencimiento (date)` y estado derivado `Pagado/Pendiente/Vencido` para la vista
  "Estado de mis pagos" (realizados y pendientes de la guía).

### 1.11 `docentes` (nueva — perfil del docente)
`codigo (pk), usuario (ref usuarios.codigo con rol=Docente), nombre, apellido,
email, telefono, especialidad`
- Cada registro de `horarios.docente` referencia el `usuario.codigo` del docente.
- El docente solo ve/edita datos de sus cursos asignados (filtro por `horarios.docente`).
- Los usuarios de rol Docente se crean desde Catálogos → Usuarios (como los demás roles).
- Semillas: 2-3 docentes de ejemplo asignados a las unidades didácticas demo.

---

## 2. Flujo por módulo y afectación de roles

### M1 — Datos personales (Estudiante / Secretaría)
1. Estudiante → Menú **Personal → Mis datos**: ve sus datos; puede editar teléfono,
   correo, dirección, distrito (DNI/nombres/apellidos solo lectura).
2. **Cambio de clave** desde Personal (clave actual + nueva + confirmación).
3. Botón **"Imprimir ficha de datos personales"** (vista imprimible, como la guía).
4. Regla de la guía: si nunca ha actualizado sus datos → banner "IMPORTANTE: actualice
   sus datos para navegar" (flag `datosActualizados` en el estudiante; Secretaría también
   puede editar los datos de un estudiante desde su vista actual).
- **Secretaría**: mantiene el CRUD de Estudiantes que ya existe (fuente de verdad).

### M2 — Inicio del alumno (Estudiante)
- Panel con: semestre activo, **calendario** del mes (eventos = ventanas de auto-asistencia
  y vencimientos de pagos), **estado académico** (promedio del último semestre, % asistencia
  global), accesos a módulos, y "avisos" (últimas notificaciones).
- Enlaces simulados "Mi Aula Virtual (Moodle)" y "SIGA" (abren un modal "servicio externo
  no disponible en la demo"), como en la guía.

### M3 — Matrícula con unidades didácticas (Estudiante / Secretaría / Tesorería)
1. Tras iniciar el trámite Cero Filas (voucher + foto, ya implementado), cuando la matrícula
   está "En trámite", el estudiante ve en el mismo panel la lista de **unidades didácticas
   disponibles de su ciclo/carrera** (nuevo) con: código (rojo si la tiene desaprobada
   según `notas` → matrícula obligatoria, como la guía), créditos, pre-requisitos cumplidos.
2. **"Inscribirse"** por curso → elige horario/sección de `horarios` (muestra cupos
   ocupados/total por sección, como 30/30 y 42/50 de la guía) → "Confirmar pre-matrícula".
3. **"Confirmar matrícula"** → guarda `cursos` en la matrícula → sigue el flujo documental
   (voucher/foto/conformidad) → boleta de matrícula imprimible con cursos + créditos + horario.
4. **Secretaría** mantiene `unidadesDidacticas` y `horarios` en Catálogos, y puede matricular
   manualmente (flujo actual) seleccionando cursos.
5. **Tesorería** sigue validando el voucher (sin cambios).
- Regla de negocio: un curso con pre-requisito desaprobado no se puede llevar si aún no
  se aprobó su pre-requisito; los "rojos" (desaprobados) son de inscripción obligatoria.

### M4 — Récord académico y avance curricular (Estudiante / Docente / Secretaría)
1. **Récord**: tabla por unidad didáctica (todas las que tiene en `notas`): nota final,
   crédito, veces llevado, estado. Totales: creditaje acumulado, promedio ponderado.
2. **Avance curricular**: agrupado por ciclos (1ER CICLO, 2DO CICLO... como la guía):
   cada curso del plan con nota, veces, pre-requisito y observación (Aprobado/Pendiente/
   Desaprobado). Resumen de avance % del plan.
3. **Docente** carga/edita notas de **sus cursos** asignados (módulo "Mis Notas").
   **Secretaría/Admin** pueden consultar y editar notas de cualquier curso (override).
   El **Administrador** lo consulta.
- Nota: las notas de un semestre quedan **bloqueadas para el estudiante** mientras tenga
  encuestas activas sin responder (ver M6).

### M5 — Asistencias y auto-asistencia (Estudiante / Docente / Secretaría)
1. **Mis asistencias**: % de asistencia por curso del semestre (tabla como la guía).
2. **Auto-asistencia**: cuando el **Docente** abre una ventana (unidad didáctica + fecha +
   rango horario), el estudiante ve en su Inicio/Matrícula el botón **"Confirmar mi
   asistencia"** (con cuenta regresiva). Al presionarlo se registra `Presente` con hora.
   Fuera de ventana no aparece (la guía advierte "REVISAR INICIO-FIN").
3. **Docente**: CRUD de ventanas de auto-asistencia + carga manual de asistencias
   (Presente/Ausente/Tardanza) por curso y fecha. Solo ve **sus cursos**.
4. **Secretaría/Admin**: vista general de asistencias de todos los cursos (solo lectura
   o override).

### M6 — Encuestas (Estudiante / Docente / Secretaría / Administrador)
1. **Secretaría/Admin** crea encuestas (título, semestre, curso, docente, preguntas
   de escala 1-5 + comentario) y las activa.
2. **Docente** ve el reporte de sus encuestas: promedio de calificación por pregunta,
   participación (% de alumnos que respondieron), comentarios. Solo ve sus cursos.
3. El estudiante ve "Mis encuestas" con **RESOLVER** (como la guía); al terminar ve
   confirmación y queda registrada (anónima en el reporte).
4. **Bloqueo de notas**: si hay encuesta activa del semestre sin responder por el alumno,
   la vista de notas muestra el aviso de la guía ("debe resolver la encuesta para poder
   visualizar la nota definitiva") y oculta las notas.
5. **Administrador** ve el reporte agregado global (promedio general, participación
   institucional).

### M7 — Trámites y fólder (Estudiante / Secretaría) — ampliación
1. El formulario de solicitud actual suma el flujo de la guía: tras registrar el trámite,
   el estudiante ve sus **requisitos** con botón **"Subir archivo"** por requisito
   (dataURL; mismo mecanismo del voucher) → `entregado=SI` con confirmación.
2. **Secretaría** ve el archivo, lo **valida** (`validado=SI`) o lo observa → notificación.
3. El estado del trámite sigue siendo el flujo actual (Pendiente → En proceso → Aprobado/
   Rechazado → Listo para recojo) + los estados de requisitos visibles para ambos.
4. **Estado de mi fólder**: los requisitos obligatorios de expediente (ficha, DNI, etc.
   sembrados por Secretaría) con entregado/validado por cada uno.
5. **Estado de mis pagos**: tabla con pagos **realizados** y **pendientes** (con vencimiento
   y semáforo Vencido) — los pendientes los genera Tesorería/Secretaría como cargo.

### M8 — Mis documentos (Estudiante / Secretaría)
- Todo documento generado (constancia de matrícula, constancia de estudios, carné,
  ficha de datos) se registra en `documentosEmitidos` y aparece en "Mis documentos"
  con botón de re-descarga/impresión (regenera la vista imprimible del tipo).
- Secretaría ve los documentos emitidos de cualquier estudiante.

### M9 — Dashboard estadístico (Administrador)
- Gráficos (canvas vanilla, sin dependencias): matrículas por estado, por carrera y
  turno; documentos pendientes de validación; promedio de encuestas; avance de matrícula
  del semestre. Datos de `js/negocio/estadisticas.js`.

---

## 3. Sprints (orden de implementación)

### Sprint 1 — Personal: datos, clave e Inicio del alumno (base de todo)
- Vista "Mi perfil" (datos + edición limitada + cambio de clave + imprimir ficha).
- Flag `datosActualizados` + banner de la guía.
- Nuevo Inicio del estudiante: calendario del mes, resumen académico, avisos, enlaces
  simulados (Moodle/SIGA).
- Menú del estudiante: **Personal, Inicio, Matrícula, Académica (placeholder), Trámites,
  Cerrar sesión** (estructura de la guía).
- Tests: edición de datos, cambio de clave (valida clave actual), ficha imprime datos.
- **Criterio:** el estudiante actualiza sus datos, cambia su clave e imprime su ficha.

### Sprint 2 — Plan de estudios: unidades didácticas, horarios, matrícula por cursos
- Catálogos: pestañas "Unidades Didácticas" y "Horarios" (Secretaría/Admin).
- Semillas: ~10 unidades didácticas (CEI ciclo I-II con pre-requisitos) + horarios
  con secciones y cupos (30/30, 42/50 como la guía) + docentes de ejemplo.
- Matrícula del estudiante: lista de cursos con código rojo/verde según notas,
  "Inscribirse" por sección con cupos, confirmar pre-matrícula → confirmar matrícula
  → `matriculas.cursos`.
- Ficha/Boleta de matrícula: agrega tabla de cursos + créditos + horario (formato guía).
- Tests: pre-requisitos bloquean, cupos por sección, códigos rojos obligatorios,
  boleta suma créditos.
- **Criterio:** el estudiante arma su matrícula por cursos con horarios y la confirma.

### Sprint 3 — Académica: notas, récord, avance curricular, asistencias
- **Docente** (nuevo rol): módulo "Mis Notas" (carga por curso asignado/estudiante) y
  "Mis Asistencias" (carga por fecha + CRUD de ventanas de auto-asistencia).
- Secretaría/Admin: vista general de notas y asistencias de todos los cursos (consulta
  + override).
- Estudiante: Récord académico (créditos, promedio ponderado, veces), Avance curricular
  por ciclos con observaciones, Mis asistencias (% por curso).
- Auto-asistencia self-service dentro de la ventana (botón + confirmación).
- Tests: cálculo de promedio ponderado, % de asistencia, pre-requisito según nota,
  ventana de auto-asistencia (dentro/fuera de rango), docente solo ve sus cursos.
- **Criterio:** el estudiante ve récord, avance y asistencias; el docente carga notas
  y abre ventanas de auto-asistencia de sus cursos; la auto-asistencia funciona solo
  dentro de la ventana.

### Sprint 4 — Encuestas + bloqueo de notas + fólder de requisitos + pagos pendientes
- Encuestas: CRUD (Secretaría/Admin), resolver (Estudiante), reporte del docente
  (resultados de sus encuestas) + reporte global (Administrador).
- Bloqueo de notas por encuesta pendiente (aviso de la guía).
- Trámites: subida de archivo por requisito + validación de Secretaría + estados
  entregado/validado visibles.
- "Estado de mi fólder" (requisitos de expediente) y "Estado de mis pagos"
  (realizados + pendientes con vencimiento).
- Tests: encuesta bloquea notas, requisito entregado/validado, pago vencido.
- **Criterio:** flujo de trámite con requisitos adjuntos completo; notas bloqueadas
  hasta resolver encuesta.

### Sprint 5 — Mis documentos + Dashboard estadístico + pulido
- `documentosEmitidos`: registro automático al emitir constancias/fichas/carné +
  vista "Mis documentos" (Estudiante) y consulta (Secretaría).
- Dashboard del Administrador con gráficos canvas.
- Vista "Recursos académicos" (Estudiante): silabos por curso descargables,
  directorio de cursos gratuitos con certificado (referencia: capacitacionlaboral.trabajo.gob.pe/cursos)
  y guía "¿Qué puedes hacer con tu cuenta institucional?" (Drive, correo, licencias).
- Menús finales por rol alineados a la guía; pulido de estilos; data demo completa
  (notas, asistencias, encuesta activa, pagos pendientes) en todos los módulos.
- Pruebas integrales de todos los flujos + actualización README/PLAN.
- **Criterio:** recorrido completo de la guía con los 5 roles sin errores.

---

## 4. Menús finales por rol (objetivo)

| Rol | Menú |
|---|---|
| **Estudiante** | Inicio · Personal (Mis datos, Cambio de clave) · Mi matrícula (cursos, boleta) · Académica (Récord, Avance curricular, Mis notas, Mis asistencias) · Recursos académicos (Silabos, Cursos gratuitos, Cuenta institucional) · Trámites y Folder (Mis trámites, Estado de mi fólder, Estado de mis pagos, Mis documentos) · Mis encuestas |
| **Secretaría** | Inicio · Validaciones (vouchers/fotos) · Estudiantes · Matrículas · Unidades didácticas · Horarios · Encuestas (config) · Trámites · Pagos · Reportes/Nóminas · Bitácora · (consulta general de Notas y Asistencias) |
| **Docente** | Inicio · Mis cursos (lista de unidades asignadas con horarios) · Mis notas (carga por estudiante/curso) · Mis asistencias (carga + ventanas de auto-asistencia) · Mis encuestas (resultados de sus encuestas) |
| **Tesorería** | Inicio · Validaciones (vouchers) · Pagos (cargos y pagos) |
| **Administrador** | Inicio (dashboard estadístico) · Catálogos · Usuarios · Encuestas (reporte) · Bitácora · (consulta de todos los módulos) |

---

## 5. Riesgos y decisiones

1. **Espacio en localStorage**: notas/asistencias/archivos crecen. Mitigación: dataURL
   comprimido (ya aplicado a foto/voucher) y datos académicos son texto plano (livianos).
   Vigilar con `JSON.stringify(localStorage).length` en pruebas.
2. **Credenciales del docente demo**: usuario `docente` / clave `doc123` (o DNI del
   docente demo). El docente ve solo sus cursos asignados (filtro por `horarios.docente`).
   Secretaría/Admin mantiene acceso general de consulta y override.
3. **Encuestas anónimas**: el reporte del docente no muestra al respondedor; solo flag
   "respondió" por estudiante para el bloqueo de notas.
4. **Pagos pendientes**: los genera Tesorería/Secretaría como "cargos" (sin recibo);
   al pagar se registra el pago normal. Simplificación válida de la intranet real.
5. **Calendario del Inicio**: render propio en canvas/DOM (sin librerías), con eventos
   de ventanas de auto-asistencia y vencimientos.
6. **Moodle/SIGA/Pagos en línea**: solo enlaces con modal "servicio externo no
   disponible en esta demo" (la guía los documenta como integraciones externas).
7. **Recursos académicos**: los silabos se guardan como dataURL (PDF) que sube
   Secretaría/Admin por curso (entidad `silabos`); los cursos gratuitos son una lista
   sembrada con enlace externo real (capacitacionlaboral.trabajo.gob.pe) que abre en
   pestaña nueva; la cuenta institucional es una página informativa estática. En Fase B
   los silabos migran a archivos reales del servidor.
