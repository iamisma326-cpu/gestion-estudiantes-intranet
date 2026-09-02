# PLAN DETALLADO — Sistema Web de Gestión de Estudiantes
## Instituto Argentina — Instituto Superior Tecnológico (Lima, Perú)

> Referencia: tesis "Implementación de un Sistema de Gestión Académica bajo plataforma Web para mejorar los
> procesos de matrículas y registros de notas del ISTP 'República Federal de Alemania'" (Díaz Vidarte, USS),
> metodología RUP. Se adapta su modelo de negocio/casos de uso/entidades al Instituto Argentina.
>
> Alcance tecnológico actual: **HTML5 + CSS3 + JavaScript vanilla**. Sin PHP, sin base de datos real:
> las operaciones CRUD se **simulan con localStorage** (arquitectura preparada para migrar después a PHP+MySQL).
>
> NOTA / supuesto a confirmar: se interpreta que entre los trámites se incluye la **emisión/renovación del
> Carné de Medio Pasaje** (tarjeta estudiantil de transporte) y el **Cambio de Turno**, además de los trámites
> comunes de mesa de partes.

---

## 1. Alcance funcional

### 1.1 Carreras del Instituto Argentina (especialidades)
| Código | Carrera |
|--------|---------|
| CEI | Computación e Informática |
| CON | Contabilidad |
| ADM | Administración de Empresas |

### 1.2 Estructura académica (según régimen IST)
- **Semestre académico** (ej. 2026-I, 2026-II): agrupa ciclos.
- **Ciclos**: I a VI (3 años, régimen semestral).
- **Turnos**: Mañana, Noche (el sistema registra y controla vacantes por turno).
- (El plan de estudios y las notas se gestionan en el sistema del MINEDU; este sistema no los administra.)

### 1.3 Módulos del sistema

**M0 — Núcleo: autenticación y roles (simulada)**
- Login con usuario/contraseña. Perfiles (del modelo de la tesis + uno nuevo):
  - **Administrador**: mantiene catálogos y usuarios.
  - **Secretaría Docente**: matrículas, trámites, nóminas, fichas.
  - **Tesorería**: registro de pagos (simulado), recibos.
  - **Jefe de Departamento Académico**: SOLO LECTURA y filtrado a su carrera asignada — verifica matrículas, trámites y genera nóminas de su especialidad; no puede crear ni modificar (Opción A).
  - **Estudiante**: portal de consulta y solicitud de trámites.
- Sesión persistente, menú filtrado por rol, bitácora de accesos.

**M1 — Catálogos (CRUD del Administrador)**
- Carreras/Especialidades · Turnos (Mañana y Noche) · Ciclos · Semestres académicos · Tipos de matrícula · Conceptos de pago · Vacantes por carrera/turno.
- Equivalente a los flujos "Registrar/Buscar/Actualizar/Eliminar" del cuadro de componentes de la tesis.

**M2 — Estudiantes (CRUD)**
- Registro con: apellidos, nombres, DNI, fecha nacimiento, sexo, dirección, distrito, teléfono/correo.
- Búsqueda por apellidos o por código; actualización de datos.

**M3 — Matrículas (módulo central, del CU "Gestión de Matrícula")**
- Flujo completo según tesis:
  1. Verificar pago de matrícula (simulado desde M5) — sin pago, no aparece en la búsqueda "a matricular".
  2. Buscar estudiante (por apellidos / especialidad).
  3. Sistema propone **ciclo** y turno anteriores; Secretaría ajusta la **condición** manualmente según lo informado por el sistema MINEDU (ingresante, promovido, repitente, reingresante, traslado).
  5. Elegir **tipo de matrícula**: Ordinaria, Extemporánea (con recargo), Extraordinaria (repitente/reingresante/traslado), Traslado interno/externo.
  6. Elegir **turno** (validando vacantes disponibles) y registrar observaciones de cursos (opcional, según MINEDU).
  7. Estados de matrícula: **Matriculado / Reservada / Anulada** (reservar/anular desde la ficha, como en la tesis).
  8. Generar **Ficha de Matrícula** imprimible (HTML @media print).
- **Nóminas de Matrícula**: reporte por Carrera + Ciclo + Turno + Semestre (formato tipo MINEDU, anexo Nº1 de la tesis), imprimible, con total de alumnos/alumnas, gratuitos/pagantes, V°B° Dirección.

**M4 — Trámites del estudiante (nuevo, adaptado)**
Mesa de trámites con estados: **Pendiente → En proceso → Aprobado/Rechazado → Listo para recojo**.
- **Carné de Medio Pasaje**:
  - Solicitud por el estudiante (o secretaría en su nombre); el sistema valida **matrícula vigente** en el semestre activo.
  - Genera **Constancia de Matrícula / condición de estudiante** imprimible (requisito del trámite de transporte).
  - Registro de emisión o renovación (semestral), nº de carné, fecha, vigencia, estado (emitido/entregado).
- **Cambio de Turno**:
  - Solicitud indicando turno actual → turno deseado y ciclo; el sistema valida **vacantes** del turno destino.
  - Aprobación por Secretaría Docente; al aprobarse actualiza la matrícula y regenera la ficha.
- **Otros trámites comunes** (mesa de partes digital):
  - Constancia de estudios · Constancia de matrícula · Certificado de estudios · Traslado interno (cambio de carrera) · Traslado externo (ingreso) · Reingreso · Reserva de matrícula · Duplicado de carné institucional.
- Cada trámite: tipo, fecha, solicitante, requisitos adjuntos (simulados como checklist), responsable, resolución y observaciones.

**M5 — Pagos (simulado, del CU "Registrar Pagos")**
- Conceptos por modalidad: derecho de matrícula, mensualidades/laboratorio, carné, otros (del MON de la tesis).
- Registro de pago por estudiante/postulante, cálculo de monto, **Recibo de Pago imprimible** con código autogenerado.
- Integración: la matrícula verifica el pago (pre-condición del caso de uso "Matricular Estudiante").

**M6 — Cursos y Notas (FUERA DE ALCANCE)**
- El registro de notas lo realizan los docentes directamente en el sistema del MINEDU (SIGA/SIA), no en este sistema.
- Sin plan de estudios, horarios, evaluaciones, actas ni record de notas. La matrícula solo lleva un campo de texto "observaciones de cursos" llenado manualmente según lo informado por el MINEDU.

**M7 — Reportes y estadísticas**
- Nóminas de matrícula, fichas, constancias, carné y recibos (ya cubiertos arriba).
- Estadísticas de vacantes: asignadas / cubiertas / restantes por carrera, turno y modalidad (CU "Ver Estadísticas de Vacantes").
- Resumen semestral de matrículas por carrera/turno/ciclo.

---

## 2. Actores y permisos (matriz resumida)

| Acción | Admin | Secretaría | Tesorería | Jefe Dpto | Estudiante |
|---|---|---|---|---|---|---|
| Catálogos (CRUD) | ✔ | — | — | — | — | — |
| Estudiantes (CRUD) | ✔ | ✔ | — | ver | — | ver (propio) |
| Matricular / reservar / anular | ✔ | ✔ | — | ver | — | — |
| Registrar pagos | ✔ | — | ✔ | — | — | ver (propios) |
| Trámites: aprobar/resolver | ✔ | ✔ | — | según tipo | — | solicitar |
| Carné medio pasaje: emitir | ✔ | ✔ | — | — | — | solicitar/ver |
| Nóminas / fichas / reportes | ✔ | ✔ | recibos | su carrera | su ficha |

---

## 3. Arquitectura técnica (front-end, 3 capas como el diagrama de componentes de la tesis)

```
gestion-estudiantes/
├── index.html              # login + shell (SPA con router por hash)
├── css/
│   ├── base.css            # reset, variables, tipografía
│   ├── layout.css          # sidebar, header, grillas
│   ├── componentes.css     # botones, formularios, tablas, modales
│   └── print.css           # @media print: ficha, nómina, recibo, constancia
├── js/
│   ├── datos/
│   │   ├── store.js        # capa acceso a datos: localStorage CRUD genérico
│   │   ├── semillas.js     # catálogos + estudiantes demo + usuarios demo
│   │   └── esquema.js      # definición de entidades y validaciones por campo
│   ├── negocio/            # lógica de negocio (validaciones, transiciones)
│   │   ├── matriculas.js   # verificar pago, asignar ciclo/turno, estados
│   │   ├── tramites.js     # carné, cambio de turno, constancias; flujo de estados
│   │   ├── pagos.js
│   │   └── autenticacion.js
│   ├── ui/
│   │   ├── router.js       # navegación por hash según rol
│   │   ├── componentes.js  # tabla, formulario, modal, toast, paginación
│   │   ├── documentos.js   # render imprimible: ficha, nómina, recibo, constancia
│   │   └── vistas/*.js     # una vista por módulo
│   └── app.js              # arranque
└── docs/ (este plan)
```

**Convenciones clave**
- **Capa de datos estilo la tesis**: cada entidad expone `listarTodos()`, `listarPorCodigo()`, `listarPorEstudiante()`, `insertar()`, `actualizar()`, `eliminar()` — mismos nombres que los procedimientos del PDF (listar/insertar/actualizar/eliminar), de modo que la futura migración a PHP+MySQL sea 1:1 con la capa DAL.
- **localStorage** con clave por entidad (`ia_estudiantes`, `ia_matriculas`, ...) y versión de esquema; `semillas.js` pobla catálogos y datos demo al primer arranque.
- **Códigos autogenerados** (estudiante E-0001, matrícula M-2026I-0001, recibo R-0001, carné CMP-2026I-0001), fecha de operaciones no editable.
- **Estados y transiciones centralizados** en la capa negocio (matrícula: Matriculado/Reservada/Anulada; trámite: Pendiente/En proceso/Aprobado/Rechazado/Listo).
- **HTML5 semántico** (`<form>` con validación nativa, `<table>`, `<dialog>`), responsive, sin frameworks.
- **Impresión de documentos** con `@media print` (ficha de matrícula, nómina MINEDU, recibo, constancias, carné).

---

## 4. Modelo de datos (entidades, adaptadas del diagrama de clases del PDF)

| Entidad | Campos principales |
|---|---|
| Usuario | codigo, usuario, password (hash simple), rol, nombre, estado |
| Carrera | codigo (CEI/CON/ADM), nombre, descripcion |
| Turno | codigo, nombre (M/T/N) |
| Ciclo | codigo, descripcion (I..VI) |
| Semestre | codigo (2026-I), nombre, fechaInicio, fechaFin, activo |
| Estudiante | codigo, apellidos, nombres, dni, fechaNac, sexo, direccion, distrito, telefono, correo, estadoCivil, ocupacion |
| Matricula | codigo, semestre, estudiante, carrera, ciclo, turno, tipoMatricula (Ordinaria/Extemporánea/Extraordinaria/Traslado), condicion (Ingresante/Promovido/Repitente/Reingresante/Traslado), estado (Matriculado/Reservada/Anulada), fecha, observacionesCursos (texto según MINEDU), turnoOrigen (si cambio) |
| Pago | codigo, estudiante/postulante, concepto, monto, fecha, semestre, tipo (Matrícula/Mensual/Trámite/Otro) |
| Tramite | codigo, tipo (CarnéMedioPasaje/CambioTurno/ConstanciaEstudios/ConstanciaMatricula/Certificado/TrasladoInt/TrasladoExt/Reingreso/ReservaMatricula/DuplicadoCarné), estudiante, fechaSolicitud, estado, turnoActual/turnoDeseado (cambio turno), requisitosChecklist[], resolucion, fechaResolucion, observaciones |
| CarnéMedioPasaje | codigo, tramite, estudiante, semestre, nroCarné, tipoEmision (Nueva/Renovación), fechaEmision, vigencia, estado (Emitido/Entregado) |
| Vacante | semestre, carrera, turno, ciclo, total, ocupadas |

Relaciones clave: Tramite 1..1 CarnéMedioPasaje; Pago → habilita Matricula; Vacante ← consumo de Matricula/CambioTurno.

---

## 5. Flujos operativos detallados

### 5.1 Matrícula ordinaria (Secretaría)
1. Tesorería registra pago del derecho (M5) → recibo.
2. Secretaría: Matrículas → Buscar estudiante (filtros: apellidos, especialidad; solo con pago).
3. Sistema muestra ciclo y condición sugeridos (editables por Secretaría).
4. Selecciona turno (muestra vacantes restantes) → confirma.
5. Sistema genera código de matrícula, consume vacante, registra fecha (no editable).
6. Vista previa e impresión de **Ficha de Matrícula**.
7. Fin de campaña → generar **Nóminas** por carrera/ciclo/turno → imprimir con resumen (alumnos/alumnas, gratuitos/pagantes, V°B°).

### 5.2 Carné de Medio Pasaje (Estudiante / Secretaría)
1. Estudiante inicia sesión → Trámites → Nuevo trámite → "Carné de Medio Pasaje".
2. Sistema valida matrícula vigente en el semestre activo (bloquea si no la tiene, sugiere matricularse).
3. Checklist de requisitos (constancia adjunta simulada), envía → estado Pendiente.
4. Secretaría revisa → Aprueba → emite constancia imprimible y registra **nº de carné + vigencia semestral** → estado Listo para recojo.
5. Estudiante consulta el estado y descarga/imprime su constancia.

### 5.3 Cambio de Turno (Estudiante / Secretaría)
1. Solicitud con turno actual y deseado + ciclo.
2. Validación automática de vacantes en el turno/ciclo destino.
3. Secretaría aprueba o rechaza (con observación).
4. Al aprobar: se actualiza la matrícula (turno nuevo, turnoOrigen conservado, fecha de cambio) y se libera/consume vacante; la ficha de matrícula se regenera.

### 5.4 Otros trámites (mesa de partes)
Mismo patrón: solicitud → validación → aprobación/rechazo con resolución → documento generado (constancias/certificados imprimibles) → entrega.

---

## 6. Plan de iteraciones (estilo RUP simplificado)

**Iteración 0 — Inicio (esqueleto)**
- Estructura de carpetas, `store.js` (CRUD localStorage), `semillas.js` (catálogos + 20 estudiantes demo + usuarios por rol), login y menú por rol, router, componentes UI base.
- ✅ Criterio: puedo loguearme con cada rol y ver el menú correcto; datos demo persisten tras recargar.

**Iteración 1 — Catálogos y Estudiantes**
- CRUD completo de catálogos (M1) y estudiantes (M2) con búsquedas y validaciones (DNI único, códigos autogenerados).
- ✅ Criterio: alta/edición/baja de estudiante; búsqueda por apellidos y código; paginación.

**Iteración 2 — Matrículas (núcleo del sistema)**
- Flujo 5.1 completo: verificación de pago (con pagos demo), matriculación por tipo/condición/turno, reserva y anulación, ficha y nóminas imprimibles, control de vacantes.
- ✅ Criterio: matricular un estudiante demo de principio a fin; nómina por carrera/ciclo/turno coincide con lo matriculado; sin pago no aparece en búsqueda.

**Iteración 3 — Trámites: Carné de Medio Pasaje y Cambio de Turno**
- Mesa de trámites con estados, flujo 5.2 y 5.3 completos, constancia imprimible, registro de carné emitido, actualización de turno y vacantes.
- ✅ Criterio: solicitar carné como estudiante, aprobarlo como secretaría, ver estado desde ambos roles; cambio de turno respeta vacantes.

**Iteración 4 — Resto de trámites y Pagos completos**
- Constancias/certificados/traslados/reingreso/reserva (checklists por tipo), registro de pagos con recibos (M5), estadísticas de vacantes.
- ✅ Criterio: cada tipo de trámite genera su documento correcto; recibo con código autogenerado.

**Iteración 5 — Pulido final**
- Validaciones cruzadas, manual de uso, revisión de mensajes y estados.
- ✅ Criterio: recorridos completos por rol sin errores.

---

## 7. No funcionales / calidad
- Navegadores modernos (Chrome/Firefox/Edge), responsive básico (escritorio de secretaría + móvil del estudiante).
- Validaciones en formulario (HTML5) + capa negocio (reglas: pago previo, vacantes, transiciones de estado, unicidad de códigos).
- Mensajes claros de confirmación/error (toasts + modales); acciones irreversibles (anular matrícula) con doble confirmación.
- Datos de prueba realistas peruanos (nombres, distritos de Lima, DNI de 8 dígitos).
- Preparado para migración: sin lógica de negocio en la capa de datos; nombres de función compatibles con futuros endpoints PHP.
- Seguridad simulada (aunque sin backend): password no en texto plano visible, sesión de rol, registro de accesos.

## 8. Riesgos y decisiones abiertas
1. Confirmar si "sacada del carnet del medio pasaje" = trámite de carné de medio pasaje (asumido aquí).
2. Turnos reales del Instituto Argentina (¿Mañana/Tarde/Noche?) — ajustable en catálogo.
3. Plan de estudios por carrera: semillas iniciales genéricas por ciclo; se refina con información real.
4. Las notas/actas pertenecen al sistema del MINEDU y quedan fuera de este sistema.
