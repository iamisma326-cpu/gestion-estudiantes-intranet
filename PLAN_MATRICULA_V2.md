# PLAN DETALLADO — Portal Web de Matrícula Integrada 2.0 (Cero Filas)

> Fuente: `borrador_proyecto_matricula_v2.pdf` (Taller de Programación Web, V2.0).
> Base: sistema actual del Instituto Argentina (HTML5 + CSS3 + JS vanilla, localStorage).
> Objetivo: que el sistema **cumpla los roles, funcionalidades y flujo del borrador V2.0**,
> conservando el alcance ya acordado (matrícula + carné de medio pasaje).

---

## 0. Decisión técnica (leer primero)

El borrador declara C# / ASP.NET MVC / SQL Server / SMTP / iText7. El sistema actual es
JavaScript vanilla con localStorage y está preparado para migrar (PLAN.md, capa de datos
desacoplada tipo DAL).

**Recomendación — implementar en dos fases:**

- **Fase A (este proyecto):** cumplir roles, funcionalidad y flujo del borrador sobre la
  base actual, simulando fielmente lo que requiere backend:
  - SMTP → **bandeja de notificaciones interna** + registro de "email enviado (simulado)".
  - Archivos (voucher, foto) → **dataURL comprimido** guardado con el registro
    (IndexedDB si el almacenamiento lo exige).
  - PDF → **jsPDF** (descarga real de archivo .pdf) reutilizando la vista imprimible actual.
- **Fase B (opcional, futura):** migración 1:1 a ASP.NET MVC + SQL Server + MailKit + iText7
  (la capa de datos actual ya está pensada para eso: `listarTodos/insertar/actualizar/eliminar`).

Cada sección del plan anota su **equivalente C#** para la sustentación.

---

## 1. Roles del sistema (alineados al borrador V2)

| Rol (borrador) | Responsabilidades en el sistema | Menú |
|---|---|---|
| **Administrador** | Carga data inicial de **ingresantes**; visualiza **Dashboard estadístico**; mantiene catálogos, usuarios y bitácora | Dashboard, Ingresantes, Catálogos, Usuarios, Bitácora |
| **Estudiante** | Inicia trámite de matrícula, **sube voucher y foto**, descarga **Ficha PDF**, solicita **Carné de Medio Pasaje** | Inicio, Mi matrícula, Mis trámites, Mis pagos, Mis notificaciones |
| **Tesorería** | **Valida el voucher** (aspecto financiero): aprueba o rechaza con motivo | Inicio, Bandeja de vouchers, Pagos |
| **Secretaría Académica** | **Aprueba/rechaza la foto**, da **conformidad final** de matrícula, emite carné, nóminas, trámites | Inicio, Bandeja de fotos, Matrículas, Trámites, Pagos, Reportes, Bitácora |

Notas de alineación:
- El rol **Jefe de Departamento Académico no existe en el borrador** → no se restaura.
- El **carné de medio pasaje se conserva** (decisión previa del usuario): queda como trámite
  posterior a la matrícula, gestionado por Secretaría; no contradice el borrador (que no lo menciona).
- **Catálogos**: el borrador no los menciona; se mantienen como tarea de Administrador
  (carga inicial) con operación diaria en Secretaría, tal como el sistema actual.

### Equivalente C# (sustentación)
- `Roles.cs` (enum) + `Authorize(Roles="...")` en controladores; ASP.NET Identity o
  FormsAuthentication para sesión; tabla `Usuarios(Rol)` en SQL Server.

---

## 2. Modelo de datos (cambios sobre el esquema actual)

### 2.1 Entidad `usuarios` (ampliada — Paso 1 del borrador)
| Campo nuevo | Tipo | Uso |
|---|---|---|
| `correo` | string | Obligatorio tras primer acceso (registro de correo) |
| `forzarCambioClave` | bool | Nuevos ingresantes: al entrar con DNI se fuerza cambio de clave |
| `primerIngreso` | bool | Marca el ingreso vía DNI antes de completar el registro |
| `usuario` | string | Regulares: credenciales habituales. Nuevos: **DNI** |

### 2.2 Entidad `ingresantes` (nueva — carga inicial del Administrador)
`codigo, dni, apellidos, nombres, carrera, semestre, ciclo, estado (Pendiente/Cargado)`
- Administrador carga el listado (CSV manual o formulario).
- Al cargar un ingresante se crea su `usuario` (usuario = DNI, clave temporal, `forzarCambioClave=true`)
  y un `estudiante` pendiente de primer acceso.

### 2.3 Entidad `pagos` (ampliada — voucher del Paso 2)
| Campo nuevo | Tipo | Uso |
|---|---|---|
| `voucher` | dataURL | Imagen/PDF del voucher subido por el estudiante |
| `voucherEstado` | `Pendiente/Aprobado/Rechazado` | Validación de Tesorería |
| `motivoRechazo` | string | Obligatorio al rechazar |
| `fechaValidacion` | date | Cuándo validó Tesorería |
| `validadoPor` | string | Usuario de Tesorería |
| `intentos` | number | Reintentos de subida (límite configurable, ej. 3) |

### 2.4 Entidad `estudiantes` (ampliada — foto del Paso 2)
| Campo nuevo | Tipo | Uso |
|---|---|---|
| `foto` | dataURL | Fotografía digital recortada, fondo blanco |
| `fotoEstado` | `Sin foto/Pendiente/Aprobada/Rechazada` | Revisión de Secretaría |
| `motivoRechazoFoto` | string | Motivo para el correo/notificación |
| `reintentosFoto` | number | Intentos disponibles |
| `fechaAprobacionFoto` | date | Conformidad de Secretaría |

### 2.5 Entidad `matriculas` (ampliada — Paso 3 y 4)
| Campo nuevo | Tipo | Uso |
|---|---|---|
| `etapa` | `Documentos pendientes / En validación / Matriculado` | Avance del flujo |
| `voucherOk` | bool | Derivado de `pagos.voucherEstado` |
| `fotoOk` | bool | Derivado de `estudiantes.fotoEstado` |
| `fechaConformidad` | date | Paso 4: conformidad final (Secretaría) |
| `conformidadPor` | string | Usuario que dio conformidad |

> El estado global de matrícula (`Matriculado/Reservada/Anulada`) se conserva; `etapa`
> describe el sub-flujo documental del borrador.

### 2.6 Entidad `notificaciones` (nueva — reemplaza SMTP en Fase A)
`id, destinatario (código usuario/estudiante), tipo (Pago aprobado / Foto rechazada / Matrícula finalizada / Carné listo / Otro), mensaje, leida, fecha, emailSimulado (bool)`
- Cada evento transaccional crea una notificación **y** un registro de email simulado.
- Campana de notificaciones en el header para ambos roles; el Estudiante también ve su bandeja.

### Equivalente C# (sustentación)
- Tablas SQL Server: `Ingresantes`, `Usuarios`, `Pagos (VoucherPath, Estado)`, `Estudiantes (FotoPath, Estado)`, `Matriculas (Etapa)`, `Notificaciones`.
- Archivos guardados en `~/Archivos/<DNI>/voucher.<ext>` y `~/Archivos/<DNI>/foto.<ext>` (manipulación de archivos por DNI, punto 4 del borrador).

---

## 3. Flujo del proceso (mapeo borrador → sistema)

### Paso 1 — Acceso Inteligente
**Borrador:** Regulares con credenciales habituales. Nuevos ingresan con DNI, se fuerza cambio de clave y registro de correo.

**Implementación:**
1. Login normal (sistema actual) para usuarios existentes.
2. En la pantalla de login, opción **"¿Nuevo ingresante? Entra con tu DNI"**.
3. El sistema busca el `usuario` creado desde `ingresantes` (usuario = DNI, clave temporal
   inicial, ej. primer ingreso = `dni` repetido o generada).
4. Si `forzarCambioClave=true`: pantalla obligatoria de **cambio de clave + registro de correo**
   (no se puede salir sin completarla; se registra en bitácora).
5. Tras completar, redirige a **Mi matrícula** (Paso 2).

**Equivalente C#:** `AccountController` con doble flujo (`Login`, `PrimerAccesoDNI`, `CambiarClave`); ASP.NET Identity con `MustChangePassword`.

### Paso 2 — Carga Documentaria
**Borrador:** El estudiante sube voucher (foto/PDF) y fotografía digital (recortada, fondo blanco) desde su panel.

**Implementación (módulo Estudiante → "Mi matrícula"):**
1. Estudiante pulsa **"Iniciar trámite de matrícula"** (si no tiene matrícula vigente).
2. Se crea la matrícula con `etapa=Documentos pendientes` (carrera/ciclo/turno propuestos por
   el sistema, como hoy; tipo Ordinaria/Extemporánea; condiciones actuales).
3. Panel de documentos con dos tarjetas:
   - **Voucher de pago** (input file, imagen o PDF): se guarda como dataURL en `pagos.voucher`,
     `voucherEstado=Pendiente`. Validación: tamaño ≤ 2MB, formatos jpg/png/pdf.
   - **Fotografía** (input file con vista previa y recorte básico en canvas):
     se guarda en `estudiantes.foto`, `fotoEstado=Pendiente`.
4. Ambos subidos → `etapa=En validación` → notificación a Tesorería y Secretaría.

**Equivalente C#:** `HttpPostedFileBase` + `File.SaveAs("~/Archivos/" + dni + "/...")`; AJAX para vista previa; recorte con canvas/JS (punto 4 del borrador).

### Paso 3 — Doble Validación en Paralelo
**Borrador:** Tesorería aprueba voucher; Secretaría revisa foto. Si la foto es rechazada, correo automático al alumno para reintento.

**Implementación:**
1. **Tesorería → Bandeja de vouchers:** lista de pagos con `voucherEstado=Pendiente`
   (ver voucher en modal/imagen). Acciones: **Aprobar** (→ `Aprobado`, notificación
   "Pago aprobado") o **Rechazar** (motivo obligatorio → `Rechazado`, `intentos+1`,
   notificación "Voucher rechazado: <motivo>").
2. **Secretaría → Bandeja de fotos:** lista de estudiantes con `fotoEstado=Pendiente`
   (ver foto grande). Acciones: **Aprobar** (→ `Aprobada`, `fechaAprobacionFoto`) o
   **Rechazar** (motivo obligatorio → `Rechazada`, `reintentosFoto+1`, notificación
   "Foto rechazada: <motivo> — vuelve a subirla").
3. **Paralelismo:** ambas bandejas operan de forma independiente; la matrícula solo avanza
   cuando las dos están aprobadas. El estudiante ve en "Mi matrícula" el estado de cada
   documento (✓/✗ con motivo).
4. **Reintentos:** si un documento fue rechazado, el estudiante puede volver a subirlo
   (límite 3; al agotarse, la matrícula queda bloqueada y debe gestionarse en mesa de partes).

**Equivalente C#:** dos bandejas con vistas parciales + `Update` por AJAX; `SmtpClient/MailKit`
para los correos transaccionales (Pago aprobado, Foto rechazada, Matrícula finalizada).

### Paso 4 — Conformidad y PDF
**Borrador:** Todo aprobado → estado "Matriculado" + PDF descargable como constancia oficial.

**Implementación:**
1. Con `voucherOk && fotoOk`, la matrícula pasa a **"Matriculado"** (consume vacante, como hoy).
2. **Ficha PDF:** botón **"Descargar Ficha de Matrícula (PDF)"** → jsPDF genera el archivo
   (datos del alumno + carrera/ciclo/turno + estado), reutilizando la vista imprimible actual.
3. Notificación "Matrícula finalizada" con enlace a la ficha.
4. A partir de aquí el estudiante puede **solicitar el Carné de Medio Pasaje** (flujo actual
   de trámites, exige matrícula vigente) y demás trámites conservados.

**Equivalente C#:** `Rotativa` (HTML→PDF) o `iText7`; descarga con `File(byte[], "application/pdf", ...)`.

---

## 4. Funcionalidades nuevas (detalle por módulo)

### F1. Fotografía autogestionada
- Subida con vista previa + recorte simple (canvas, fondo blanco sugerido).
- Estados y reintentos (F2.3), revisión por Secretaría (F2.2), notificación al rechazar.
- Archivos: `js/ui/vistas/estudiante.js` (portal), `js/negocio/estudiantes.js` (validación).

### F2. Ficha de Matrícula PDF
- jsPDF + datos reales; se reutiliza `Documentos.fichaMatricula()` (js/ui/documentos.js).
- Disponible para Estudiante (descarga) y Secretaría (ficha + lote en nóminas).

### F3. Notificaciones por correo (simuladas en Fase A)
- `js/negocio/notificaciones.js`: `crear(tipo, destinatario, mensaje)` → inserta notificación
  + marca `emailSimulado=true` (fecha/hora del "envío").
- Campana en header (contador no leídas) + vista `notificaciones` para Estudiante y Secretaría.
- Eventos: pago aprobado, pago rechazado, foto aprobada, foto rechazada, matrícula finalizada,
  carné listo para recojo.
- Fase B: la misma función llama a `SmtpClient.Send()` real.

### F4. Dashboard estadístico (Administrador)
- Gráficos en tiempo real (canvas vanilla o Chart.js vía CDN): 
  - Matrículas por estado (Matriculado/Reservada/Anulada/En validación).
  - Matrículas por carrera y por turno.
  - Documentos pendientes de validación (vouchers + fotos) — "cero filas" en acción.
  - Evolución diaria de matrículas del semestre.
- `js/ui/vistas/dashboard.js` (rama Administrador) + `js/negocio/estadisticas.js`.
- Equivalente C#: `Chart.js` con datos vía AJAX (`JsonResult`).

---

## 5. Sprints (adaptados del borrador, ejecutables en la base actual)

### Sprint 1 — Base de datos, Login inteligente y perfiles
- Esquema v2 (`esquema.js`): campos nuevos en usuarios/pagos/estudiantes/matrículas,
  entidades `ingresantes` y `notificaciones`; `ROLES = [Administrador, Estudiante, Tesorería, Secretaría]`.
- Semillas v2: usuarios demo de los 4 roles + 2 ingresantes demo + pagos demo con voucher simulado.
- Login inteligente: entrada con DNI, pantalla forzada de cambio de clave + correo.
- Menú por rol (autenticacion.js) y router.
- Tests: login normal, primer acceso DNI, cambio de clave forzado, menús por rol (4).
- **Criterio de aceptación:** con cada cuenta demo se ve el menú correcto; el ingresante demo
  completa su primer acceso sin poder saltarse el cambio de clave.

### Sprint 2 — Carga documentaria (Módulo Estudiante)
- "Mi matrícula": iniciar trámite → panel de documentos (voucher + foto con recorte).
- Guardado dataURL + validación de formato/tamaño; estados por documento.
- Tests: subir voucher y foto, rechazo por formato, estados Pendiente.
- **Criterio:** un estudiante demo puede iniciar trámite y dejar ambos documentos en Pendiente.

### Sprint 3 — Bandejas de aprobación y notificaciones
- Vista Tesorería (bandeja de vouchers: aprobar/rechazar con motivo).
- Vista Secretaría (bandeja de fotos: aprobar/rechazar con motivo; reintentos ≤ 3).
- `notificaciones.js` + campana + bandeja del estudiante; emails simulados.
- Transición a `etapa=En validación` y bloqueo por reintentos agotados.
- Tests: aprobación paralela independiente, rechazo → reintento, bloqueo al tercer rechazo,
  notificaciones creadas por evento.
- **Criterio:** el flujo del borrador Paso 3 funciona completo con los 4 roles.

### Sprint 4 — Ficha PDF, Dashboard y pruebas finales
- jsPDF para Ficha de Matrícula (y constancia del carné si aplica).
- Dashboard estadístico del Administrador con gráficos.
- Integración: carné de medio pasaje tras matrícula; nóminas/reportes actualizados al nuevo flujo.
- Pruebas integrales: recorrido completo "ingresante → DNI → documentos → doble validación →
  matriculado → PDF → carné". Actualizar README/PLAN.md y documentar equivalentes C#.
- **Criterio:** recorrido completo sin errores; `node tests/pruebas-logicas.js` verde
  (objetivo ≥ 25 pruebas); documentos PDF descargables.

---

## 6. Archivos afectados (mapa)

| Archivo | Cambio |
|---|---|
| `js/datos/esquema.js` | Campos/entidades nuevas; ROLES (4) |
| `js/datos/semillas.js` | Usuarios 4 roles, ingresantes, vouchers/fotos demo, v2.0 |
| `js/datos/store.js` | Sin cambios (CRUD genérico) — validar tamaño de dataURL |
| `js/negocio/autenticacion.js` | Primer acceso DNI, cambio clave forzado, menú 4 roles |
| `js/negocio/matriculas.js` | Etapa documental, conformidad final, reglas voucher/foto |
| `js/negocio/pagos.js` | Voucher: subida, aprobación/rechazo de Tesorería |
| `js/negocio/estudiantes.js` (nuevo) | Foto: subida, aprobación/rechazo de Secretaría, reintentos |
| `js/negocio/ingresantes.js` (nuevo) | Carga inicial del Administrador |
| `js/negocio/notificaciones.js` (nuevo) | Bandeja + email simulado |
| `js/negocio/estadisticas.js` (nuevo) | Datos para dashboard |
| `js/ui/vistas/login.js` | Entrada con DNI + pantalla de cambio de clave/correo |
| `js/ui/vistas/dashboard.js` | Rama Administrador (gráficos) + estados documentales |
| `js/ui/vistas/matriculas.js` | Bandeja de fotos (Secretaría), conformidad, etapas |
| `js/ui/vistas/pagos.js` | Bandeja de vouchers (Tesorería) |
| `js/ui/vistas/estudiante.js` (nuevo) | Panel de documentos, ficha PDF, notificaciones |
| `js/ui/vistas/notificaciones.js` (nuevo) | Bandeja + campana |
| `js/ui/vistas/catalogos.js` | Pestaña Ingresantes (o vista propia) |
| `js/ui/documentos.js` | jsPDF para ficha PDF |
| `js/ui/componentes.js` | Input file + vista previa + recorte canvas |
| `index.html` | Campana de notificaciones, enlaces de menú |
| `tests/pruebas-logicas.js` | Tests de los 4 sprints |
| `README.md`, `PLAN.md` | Documentación V2 + equivalentes C# |

---

## 7. Riesgos y decisiones pendientes

1. **Tecnología (decisión del usuario):** ¿implementar en la base JS actual simulando
   (Fase A, recomendada) o migrar ya a C#/ASP.NET? La migración es un proyecto aparte
   (requiere Visual Studio, SQL Server); la Fase A cumple roles/flujo/funcionalidad hoy.
2. **SMTP:** sin backend no hay correo real; la simulación queda aislada en
   `notificaciones.js` para sustituirla por `SmtpClient` en la migración.
3. **Almacenamiento de archivos:** dataURL en localStorage tiene límites (~5MB total);
   mitigación: comprimir la foto a ~300px de ancho (canvas) y limitar voucher a 2MB;
   si se llena, migrar esos campos a IndexedDB.
4. **Carné de medio pasaje:** se conserva como trámite posterior (decisión previa);
   en el borrador no aparece — se documenta como extensión coherente con el alcance acordado.
5. **Jefe de Departamento Académico:** no se restaura (no está en el borrador).
