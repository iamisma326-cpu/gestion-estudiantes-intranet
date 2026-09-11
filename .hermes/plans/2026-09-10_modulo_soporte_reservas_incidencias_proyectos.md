# Plan: Módulo Soporte Técnico + Reservas de Laptops + Incidencias + Repositorio de Proyectos

> **For Hermes:** Ejecutar con subagent-driven-development, tarea por tarea. Toda la BD con la skill mysql-architect (~/.hermes/skills/mysql-architect). Contrato de API/BD estilo del resto del sistema: FKs reales, CHECKs, ON DELETE deliberado.

**Goal:** Integrar al sistema de gestión estudiantil: (1) apartado de Soporte Técnico (inventario de laboratorios + gestión de practicantes con login propio), (2) reserva de laptops y registro de incidencias por parte de Estudiantes y Docentes, (3) repositorio de proyectos — y decidir quién lo gestiona.

**Architecture:** Reutilizar la raíz 3NF existente: `personas` + `usuarios` (rol nuevo 'Soporte' y 'Practicante'), tablas de dominio nuevas (laboratorios, equipos, reservas, incidencias, proyectos) siguiendo el patrón 3NF del sistema (catálogos FK, códigos legibles vía secuencias_codigo, workflows con estados + CHECK). El dominio proviene de labcontrol (11 tablas) pero adaptado a NUESTRA estructura normalizada — no copiar su modelo plano (nombres/DNI duplicados en cada fila, ENUMs).

**Tech Stack:** MariaDB 12 (InnoDB/utf8mb4), PHP 8.5 + PDO (handlers estilo EntidadesHandler), JS vanilla (vistas js/ui/vistas/), e2e.py.

---

## DECISIONES DE ARQUITECTURA (respondiendo tus preguntas)

### D1 — ¿Cómo implementar el login de practicantes? → tabla de ROL como estudiantes/docentes

NO una tabla `usuarios` paralela (error de labcontrol: ahí alumnos/practicantes son
usuarios sueltos duplicando DNI/nombres). En NUESTRO sistema 3NF ya resolvimos esto:

```sql
-- un practicante ES una persona con rol Practicante (usuarios.rol='Practicante')
-- y su información de PRÁCTICA (horario, estado) vive en su tabla de rol:
CREATE TABLE practicantes (
  codigo VARCHAR(20) PRIMARY KEY,              -- P001 (secuencias_codigo)
  persona_id BIGINT UNSIGNED NOT NULL,        -- FK personas (nombres/DNI UNA vez)
  area VARCHAR(60) NOT NULL,                  -- 'Soporte Técnico'
  horario_entrada TIME NOT NULL DEFAULT '08:00:00',
  horario_salida  TIME NOT NULL DEFAULT '15:00:00',
  estado VARCHAR(20) NOT NULL DEFAULT 'Activo',   -- Activo|Finalizado|Retirado
  supervisor_cod VARCHAR(20) NULL,             -- FK usuarios (el de Soporte que lo supervisa)
  creado DATETIME ..., actualizado ...,
  CONSTRAINT fk_practicantes_persona FOREIGN KEY (persona_id) REFERENCES personas (id),
  CONSTRAINT fk_practicantes_supervisor FOREIGN KEY (supervisor_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_practicantes_horas CHECK (horario_entrada < horario_salida),
  CONSTRAINT chk_practicantes_estado CHECK (estado IN ('Activo','Finalizado','Retirado'))
);
```

- **Login:** usuarios.usuario = DNI (como Estudiante ya hace), usuarios.rol='Practicante'.
- **Ventaja 3NF:** la MISMA persona puede ser estudiante y luego practicante sin duplicar datos; cuando el practicante termina, su fila de rol se marca 'Finalizado' (o DELETE RESTRICT por historial).

### D2 — ¿Quién ve qué? (matriz de visibilidad)

| Apartado / Acción | Admin | Sec | Tesor | Estudiante | Docente | Soporte (nuevo) | Practicante (nuevo) |
|---|---|---|---|---|---|---|---|
| Inventario labs/equipos (CRUD) | ✓ | — | — | — | — | **✓ (dueño)** | solo lectura |
| Gestión practicantes (CRUD + constancias) | ✓ | — | — | — | — | **✓ (dueño)** | — |
| Reservas de laptops: crear | — | — | — | **✓** | **✓** | ✓ (en nombre de) | ✓ (en nombre de) |
| Reservas: aprobar/entregar/devolver | — | — | — | — | — | **✓** | **✓** (con aprobación de Soporte para vencidas) |
| Incidencias: reportar (estudiante/docente) | — | — | — | **✓** | **✓** | ✓ | ✓ |
| Incidencias: ver todas + gestionar estados | — | — | — | solo las suyas | solo las suyas | **✓ (dueño)** | **✓** (bandeja compartida) |
| Repositorio proyectos: ver/buscar/descargar | — | — | — | **✓** | **✓** | ✓ | ✓ |
| Repositorio: publicar | — | — | — | **✓** (proyectos propios, con aprobación) | **✓** | ✓ | ✓ |
| Repositorio: aprobar/editar/eliminar CUALQUIER proyecto | ✓ | — | — | — | — | — | — |

### D3 — ¿Quién gestiona el repositorio de proyectos? → **Administrador** (con aprobación opcional de Secretaría)

Razón técnica y de negocio:
- El repositorio es contenido INSTITUCIONAL (no de un solo apartado): proyectos de
  alumnos de todas las carreras. Darlo a Soporte mezcla dominios (soporte = infraestructura
  física, no contenido académico).
- Los roles ya existentes con alcance transversal son Admin (todo) y Secretaría (académico).
- **Decisión:** `proyectos` los PUBLICA el autor (Estudiante/Docente/Soporte/Practicante)
  con estado 'Pendiente' → los APRUEBA y cura Secretaría (puede editar/retirar), con Admin
  como superusuario. `proyectos.subido_cod` (FK usuarios, patrón Fase A) + `aprobado_cod`.

Si más adelante quieres curaduría dedicada, se crea el rol 'Bibliotecario' — hoy es YAGNI.

---

## ESTRUCTURA DE BD — 11 tablas nuevas (en orden FK-safe)

### Catálogos de dominio (3)

```sql
-- laboratorios (catálogo): LB1, LB2, LB5...
CREATE TABLE laboratorios (
  codigo VARCHAR(10) PRIMARY KEY,
  nombre VARCHAR(100) NOT NULL,
  ubicacion VARCHAR(120) NULL,
  responsable_cod VARCHAR(20) NULL,     -- FK usuarios (Soporte)
  activo TINYINT(1) NOT NULL DEFAULT 1,
  creado ..., actualizado ...,
  CONSTRAINT fk_labs_responsable FOREIGN KEY (responsable_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
);

-- tipos_equipo (catálogo): PC-Escritorio|Laptop|Proyector|Impresora|Otro
CREATE TABLE tipos_equipo (
  codigo VARCHAR(10) PRIMARY KEY,
  nombre VARCHAR(60) NOT NULL
);

-- estados de incidencia NO van en catálogo: flujo fijo con CHECK
```

### Núcleo inventario (2)

```sql
-- equipos (PCs, laptops, proyectores...) — codigos EQ-PC-0001 / LAP-0001
CREATE TABLE equipos (
  codigo VARCHAR(20) PRIMARY KEY,
  tipo_equipo VARCHAR(10) NOT NULL,          -- FK tipos_equipo
  laboratorio VARCHAR(10) NULL,              -- FK laboratorios (NULL = laptop itinerante/portátil)
  nombre VARCHAR(120) NOT NULL,              -- 'Dell Latitude 5420'
  marca VARCHAR(60) NULL, modelo VARCHAR(60) NULL, serie VARCHAR(60) NULL,
  es_prestable TINYINT(1) NOT NULL DEFAULT 0,
  estado VARCHAR(20) NOT NULL DEFAULT 'Operativo',  -- Operativo|Mantenimiento|Dañado|Baja
  creado ..., actualizado ...,
  CONSTRAINT fk_eq_tipo FOREIGN KEY (tipo_equipo) REFERENCES tipos_equipo (codigo),
  CONSTRAINT fk_eq_lab FOREIGN KEY (laboratorio) REFERENCES laboratorios (codigo),
  CONSTRAINT chk_eq_estado CHECK (estado IN ('Operativo','Mantenimiento','Dañado','Baja'))
);

-- mantenimientos (historial por equipo) — MT-0001
CREATE TABLE mantenimientos (
  codigo VARCHAR(20) PRIMARY KEY,
  equipo VARCHAR(20) NOT NULL,               -- FK equipos
  fecha DATE NOT NULL,
  tipo VARCHAR(20) NOT NULL,                 -- Preventivo|Correctivo
  descripcion VARCHAR(500) NOT NULL,
  realizado_cod VARCHAR(20) NULL,            -- FK usuarios (quién lo hizo)
  costo DECIMAL(10,2) NULL,
  creado ...,
  CONSTRAINT fk_mt_equipo FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_mt_realizado FOREIGN KEY (realizado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_mt_tipo CHECK (tipo IN ('Preventivo','Correctivo'))
);
```

### Reservas (1)

```sql
-- reservas_equipos — RES-20260001
CREATE TABLE reservas_equipos (
  codigo VARCHAR(20) PRIMARY KEY,
  equipo VARCHAR(20) NOT NULL,               -- FK equipos (validar es_prestable + estado='Operativo')
  solicitante_cod VARCHAR(20) NOT NULL,      -- FK usuarios (estudiante/docente/soporte)
  fecha DATE NOT NULL,
  hora_inicio TIME NOT NULL, hora_fin TIME NOT NULL,
  motivo VARCHAR(300) NULL,
  estado VARCHAR(20) NOT NULL DEFAULT 'Pendiente',  -- Pendiente|Aprobada|Rechazada|Devuelta|Anulada
  resuelto_cod VARCHAR(20) NULL,             -- quién aprobó/rechazó (FK usuarios)
  fecha_resolucion DATE NULL,
  observaciones VARCHAR(300) NULL,
  creado ..., actualizado ...,
  CONSTRAINT fk_res_equipo FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_res_solicitante FOREIGN KEY (solicitante_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_res_resuelve FOREIGN KEY (resuelto_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_res_estado CHECK (estado IN ('Pendiente','Aprobada','Rechazada','Devuelta','Anulada')),
  CONSTRAINT chk_res_horas CHECK (hora_inicio < hora_fin),
  UNIQUE KEY uq_res_equipo_fecha_hora (equipo, fecha, hora_inicio)  -- un equipo no se solapa a la misma hora
);
-- NOTA: la validación anti-solapamiento REAL (equipo ocupado 10-12 vs reserva 11-13) es
-- de la app (handler con SELECT ... FOR UPDATE sobre la franja), la UNIQUE es de red de seguridad.
```

### Incidencias (1)

```sql
-- incidencias — INC-20260001 (reportadas por estudiante/docente sobre un equipo o aula)
CREATE TABLE incidencias (
  codigo VARCHAR(20) PRIMARY KEY,
  equipo VARCHAR(20) NULL,                  -- FK equipos (NULL = incidencia de aula/general)
  laboratorio VARCHAR(10) NULL,              -- FK laboratorios (si no es equipo específico)
  reportado_cod VARCHAR(20) NOT NULL,       -- FK usuarios (estudiante/docente)
  tipo VARCHAR(30) NOT NULL,                -- Hardware|Software|Red|Otro
  gravedad VARCHAR(10) NOT NULL DEFAULT 'Media',  -- Baja|Media|Alta
  descripcion VARCHAR(500) NOT NULL,
  estado VARCHAR(20) NOT NULL DEFAULT 'Reportada',  -- Reportada|En atención|Resuelta|Rechazada
  asignado_cod VARCHAR(20) NULL,             -- FK usuarios (practicante/soporte que la toma)
  solucion VARCHAR(500) NULL,
  fecha_solucion DATE NULL,
  creado ..., actualizado ...,
  CONSTRAINT fk_inc_equipo FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_inc_lab FOREIGN KEY (laboratorio) REFERENCES laboratorios (codigo),
  CONSTRAINT fk_inc_reporta FOREIGN KEY (reportado_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_inc_asigna FOREIGN KEY (asignado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_inc CHECK (equipo IS NOT NULL OR laboratorio IS NOT NULL),  -- ancla: algo debe referenciar
  CONSTRAINT chk_inc_estado CHECK (estado IN ('Reportada','En atención','Resuelta','Rechazada')),
  CONSTRAINT chk_inc_gravedad CHECK (gravedad IN ('Baja','Media','Alta')),
  CONSTRAINT chk_inc_tipo CHECK (tipo IN ('Hardware','Software','Red','Otro'))
);
```

### Repositorio de proyectos (2)

```sql
-- proyectos — PRJ-20260001 (autor + aprobación)
CREATE TABLE proyectos (
  codigo VARCHAR(20) PRIMARY KEY,
  titulo VARCHAR(200) NOT NULL,
  descripcion VARCHAR(1000) NOT NULL,
  carrera VARCHAR(10) NULL,                 -- FK carreras (proyecto de carrera específica)
  semestre VARCHAR(10) NULL,                -- FK semestres (cohorte)
  autor_cod VARCHAR(20) NOT NULL,           -- FK usuarios (estudiante/docente/practicante)
  autores_ext VARCHAR(500) NULL,            -- colaboradores texto libre (JSON de {nombre,codigo}? texto por YAGNI)
  estado VARCHAR(20) NOT NULL DEFAULT 'Pendiente',  -- Pendiente|Publicado|Rechazado
  aprobado_cod VARCHAR(20) NULL,            -- FK usuarios (Secretaría que aprueba)
  fecha_aprobacion DATE NULL,
  vistas INT UNSIGNED NOT NULL DEFAULT 0,
  creado ..., actualizado ...,
  CONSTRAINT fk_prj_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT fk_prj_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT fk_prj_autor FOREIGN KEY (autor_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_prj_aprueba FOREIGN KEY (aprobado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_prj_estado CHECK (estado IN ('Pendiente','Publicado','Rechazado'))
);
-- archivos: REUTILIZAR la tabla existente `archivos` con entidad='proyectos',
-- tipo_documento='proyecto' (patrón ya probado con foto/voucher/silabo) — cero tablas nuevas para blobs.

-- proyectos_categorias N:M (un proyecto puede ser multi-categoría)
CREATE TABLE proyectos_categorias (
  proyecto VARCHAR(20) NOT NULL,
  categoria VARCHAR(30) NOT NULL,            -- 'IA','Web','Movil','Redes','Datos',...(CHECK o catálogo ligero)
  PRIMARY KEY (proyecto, categoria),
  CONSTRAINT fk_pc_proyecto FOREIGN KEY (proyecto) REFERENCES proyectos (codigo) ON DELETE CASCADE
);
```

### Login de practicantes (ya cubierto por D1: practicantes + rol 'Practicante' en usuarios)

### Usuarios: ampliar CHECK de rol
```sql
ALTER TABLE usuarios
  MODIFY rol VARCHAR(20) NOT NULL,
  DROP CONSTRAINT chk_usuarios_rol,
  ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'));
-- + config.php roles[] y matriz de permisos espejo autenticacion.js
```

---

## MATRIZ DE PERMISOS (espejo exacto BD ↔ PHP ↔ autenticacion.js)

```
puedeGestionarSoporte      → ['Administrador', 'Soporte']            // inventario + practicantes + resolver incidencias/reservas
puedeRegistrarReserva      → TODOS los logines                      // crear reserva propia
puedeResolverReserva       → ['Administrador', 'Soporte', 'Practicante']
puedeReportarIncidencia    → TODOS                                  // estudiante/docente sobre equipos
puedeGestionarIncidencias  → ['Administrador', 'Soporte', 'Practicante']
puedePublicarProyecto      → TODOS                                  // autor con aprobación posterior
puedeAprobarProyecto       → ['Administrador', 'Secretaría']         // curaduría del repositorio
```

## APARTADOS DE UI (menú por rol — autenticacion.js menuPorRol)

```
Soporte Técnico (nuevo apartado, id 'soporte'):
  - Admin, Soporte: inventario completo (labs, equipos, mantenimientos, practicantes)
  - Practicante: bandeja de reservas (aprobar préstamos presenciales), mis incidencias asignadas
Estudiante (ampliado):
  - 'Reservas de equipos': ver disponibles, reservar laptop, estado de mis reservas
  - 'Incidencias': reportar + ver las mías
  - 'Proyectos': repositorio (buscar, ver, publicar los míos)
Docente (ampliado):
  - 'Reservas de equipos' + 'Incidencias' (igual que estudiante)
  - 'Proyectos': ver + publicar los suyos
Secretaría (ampliado):
  - 'Proyectos': bandeja de aprobación (Pendiente → Publicado/Rechazado)
```

Rutas nuevas en router.js: `#/soporte`, `#/reservas`, `#/incidencias`, `#/proyectos`
Vistas nuevas: js/ui/vistas/soporte.js, reservas.js, incidencias.js, proyectos.js

## ARCHIVOS QUE SE TOCAN

**BD (migración versionada + schema + seed):**
- Create: `api/sql/migraciones/2026-09-10_modulo_soporte.sql` (expand-contract: aquí es instalación nueva — CREATE TABLE + seed catálogos)
- Modify: `api/sql/01_schema.sql` (11 tablas nuevas + CHECK de roles)
- Modify: `api/sql/03_seed.sql` (labs demo, 12 equipos demo, practicante demo U006 con persona, proyectos demo, reservas/incidencias demo)
- Create: `api/sql/04_views_soporte.sql` (o extender 02_views.sql): vw_equipos_disponibles, vw_incidencias_abiertas, vw_reservas_hoy

**Backend PHP:**
- Create: `api/handlers/SoporteHandler.php` (labs, equipos, mantenimientos, practicantes CRUD + inventario)
- Create: `api/handlers/ReservasHandler.php` (crear con validación de solapamiento FOR UPDATE, aprobar/rechazar/entregar/devolver)
- Create: `api/handlers/IncidenciasHandler.php` (reportar, bandeja por rol, asignar/resolver)
- Create: `api/handlers/ProyectosHandler.php` (publicar, aprobar por Secretaría, listar público, descargar archivo vía archivos existente, +1 vista)
- Modify: `api/index.php` (rutas /soporte/*, /reservas/*, /incidencias/*, /proyectos/*)
- Modify: `api/src/Auth.php` (permisos nuevos espejo), `api/src/Validador.php` (defs de las 11 entidades), `api/src/Tablas.php` (mapa entidades→tablas), `api/config/config.php` + `config.produccion.php` (roles + permisos)

**Frontend JS:**
- Create: `js/negocio/soporte.js`, `js/negocio/reservas.js`, `js/negocio/incidencias.js`, `js/negocio/proyectos.js` (capa negocio)
- Create: `js/ui/vistas/soporte.js`, `reservas.js`, `incidencias.js`, `proyectos.js`
- Modify: `js/negocio/autenticacion.js` (menuPorRol + permisos espejo + rol Practicante/Soporte en Sesion)
- Modify: `js/ui/router.js` (4 rutas nuevas)
- Modify: `js/datos/esquema.js` (ESQUEMA de entidades nuevas: campos, refs, etiquetas — para los formularios de UI.leerFormulario)
- Modify: `js/datos/api.js` (`_entidades` del Store: añadir las nuevas para hidratar)

**Tests:**
- Modify: `api/tests/e2e.py` (bloques nuevos: login practicante, reserva end-to-end con solapamiento rechazado, incidencia reportada→asignada→resuelta, proyecto pendiente→aprobado→visible, permisos por rol en cada endpoint)
- Verify: `python3 api/tests/e2e.py` → 32 + ~15 pruebas nuevas ≈ 47/47

---

## TAREAS (orden de ejecución, cada una con su verificación)

### Task 1 — BD: roles + catálogos + practicantes (F1)
1. Backup: `mariadb-dump ... > api/docs/backups/pre_soporte_$(date +%Y%m%d_%H%M).sql`
2. `ALTER TABLE usuarios` CHECK de roles ampliados (7 roles)
3. CREATE `laboratorios`, `tipos_equipo`, `practicantes` + seed mínimo (3 labs, 5 tipos, 2 practicantes demo con persona_id nueva en personas)
4. schema.sql + seed.sql espejo
5. Verify: `mariadb < migración` + E2E 32/32 intacto + `SHOW CREATE TABLE practicantes` con sus 3 FKs

### Task 2 — BD: inventario (equipos + mantenimientos) (F2)
CREATE `equipos` + `mantenimientos` con FKs y CHECKs; seed 12 equipos (9 PCs fijos, 4 laptops es_prestable=1, 1 proyector), 2 mantenimientos demo. Espejo en schema/seed. Verify igual.

### Task 3 — BD: reservas + incidencias (F3)
CREATE `reservas_equipos` + `incidencias` con todas las FKs/CHECKs/UNIQUE. Seed: 3 reservas (1 pendiente, 1 aprobada-hoy, 1 devuelta), 3 incidencias (Reportada, En atención, Resuelta). Verify igual.

### Task 4 — BD: repositorio proyectos (F4)
CREATE `proyectos` + `proyectos_categorias`. Seed: 3 proyectos (1 Pendiente de E0001, 2 Publicados con archivo PDF vía `archivos` entidad='proyectos'). Verify igual.

### Task 5 — PHP: Auth/Validador/Tablas/config (espejo de roles)
Ampliar CHECK ya hecho; ahora Validador defs (11 entidades con campos/refs/opciones), Tablas mapa, config roles[]+permisos[]. Auth: estudianteDeUsuario funciona igual (por persona_id); añadir `puedeGestionarSoporte`, `puedeResolverReserva`, `puedeGestionarIncidencias`, `puedeAprobarProyecto`. Verify: `php -l` en todos los tocados + E2E 32/32.

### Task 6 — PHP: SoporteHandler (labs/equipos/mantenimientos/practicantes)
CRUD estilo EntidadesHandler con roles ('Administrador','Soporte') para escritura; practicantes: al crear → persona primero (patrón insertarPersonaSiAplica) + usuario (login DNI/clave) en la misma transacción. Verify: curl CRUD de laboratorios y practicante con login del practicante creado.

### Task 7 — PHP: ReservasHandler
- `POST /reservas` (cualquier login): validar equipo es_prestable+Operativo, franja no solapada (SELECT FOR UPDATE en reservas del equipo ese día), código RES-.
- `POST /reservas/{cod}/estado` (Soporte/Practicante): aprobar→entregar (fecha+hora devolución real) → devolver → Rechazar/Anular.
- Regla de negocio: máximo 1 reserva activa (Pendiente|Aprobada) por usuario-día por equipo. Verify: curl reserva end-to-end + intento de solapamiento → error.

### Task 8 — PHP: IncidenciasHandler
- `POST /incidencias` (cualquier login, sobre equipo o laboratorio): código INC-.
- `GET /incidencias` (bandeja): Soporte/Practicante ven TODAS; estudiante/docente solo las suyas.
- `POST /incidencias/{cod}/asignar` (Soporte/Practicante), `.../resolver` (asignado o Soporte): estado + solución + fecha. Verify: curl ciclo completo + permisos (estudiante no puede ver las de otros).

### Task 9 — PHP: ProyectosHandler
- `POST /proyectos` (cualquier login): crea Pendiente + sube archivo (entidad='proyectos' en tabla archivos).
- `GET /proyectos` público (login): solo Publicados para todos; los propios en todos los estados para su autor.
- `POST /proyectos/{cod}/aprobar` (Secretaría/Admin) → Publicado + fecha + aprobado_cod. Rechazar → motivo.
- `GET /proyectos/{cod}/descargar` (+1 a vistas, devuelve dataURL del archivo).
Verify: curl publicar→aprobar→listar→descargar +403 al estudiante queriendo aprobar.

### Task 10 — PHP: rutas index.php
Enganchar los 4 handlers en api/index.php con el patrón existente. Verify: E2E completo pasa.

### Task 11 — JS: capa negocio + esquema + api.js
js/datos/esquema.js: ESQUEMA con las 11 entidades (campos n/req/ref/et para formularios). js/datos/api.js `_entidades` += nuevas. js/negocio/{soporte,reservas,incidencias,proyectos}.js con las llamadas NegocioRemoto. Verify: `python3 api/tests/check_js.py` + check_await.js.

### Task 12 — JS: vistas + menú + router
4 vistas nuevas con el estilo de las existentes (tablas, modales, formularios UI.leerFormulario). menuPorRol ampliado (D2). router.js con #/soporte, #/reservas, #/incidencias, #/proyectos. autenticacion.js permisos espejo. Verify: check_js.py + smoke manual en navegador de cada apartado por rol.

### Task 13 — E2E extendido + verificación final
e2e.py: +15 pruebas (login practicante U006, flujo reserva completo con solapamiento rechazado, incidencia ciclo, proyecto aprobación, permisos por rol). Correr TODO: re-seed + e2e → 47/47. Regenerar diagrama (`python3 api/docs/gen_diagrama.py` + screenshot). Commit final.

---

## RIESGOS Y MITIGACIONES

| Riesgo | Mitigación |
|---|---|
| Reservas solapadas (carrera de concurrencia) | SELECT FOR UPDATE sobre el equipo en la franja + UNIQUE de respaldo; probar con dos reservas simultáneas en el E2E |
| Practicante = estudiante existente (misma persona) | personas raíz lo resuelve: INSERT solo si el DNI no existe (patrón insertarPersonaSiAplica) |
| BLOB de proyecto grande (InfinityFree 10MB límite) | limites.proyecto_max_bytes = 5MB en config; reusar MEDIUMBLOB de archivos |
| Cambiar CHECK de rol en usuarios con fila existente | ALTER simple — MariaDB revalida 5 filas, trivial |
| menú Estudiante/Docente crece | agrupar 'Reservas'+'Incidencias' bajo un apartado 'Laboratorio' con pestañas internas (decisión de UI en Task 12) |

## FUERA DE ALCANCE (YAGNI, documentado)
- Asistencia de practicantes (labcontrol la tiene): NO copiar — el sistema académico ya tiene asistencias de ESTUDIANTES; la de practicantes es otro dominio, agregarla solo si el negocio la pide.
- Constancias de práctica (labcontrol): el módulo de trámites existente ya cubre constancias — un tipo de trámite nuevo 'Constancia de Práctica' alcanzará si se pide.
- Código QR en equipos, notificaciones email reales, API pública del repositorio.
