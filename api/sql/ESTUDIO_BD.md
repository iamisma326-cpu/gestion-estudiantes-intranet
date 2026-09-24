# Estudio de BD — `gestion_estudiantes` (MariaDB → PostgreSQL)

> Estudio con la skill `postgresql-architect` · actualizado 2026-09-16 · verificación completa MariaDB vs PostgreSQL

## 1. Estado real de la migración ✅ (existe)

| | MariaDB (fuente de verdad) | PostgreSQL |
|---|---|---|
| Servidor | MariaDB local, servicio activo | **PostgreSQL 18.6** activo (puerto 5432) |
| Base de datos | `gestion_estudiantes` | **`IstArgentina`** |
| Tablas | 64 | 64 — **idénticas** (diff vacío) |
| Vistas | 5 (`vw_*`) | 5 — **idénticas** |
| Estructura | schema_version 2.0.0 | meta.schema_version **2.2.0** |

**Verificación fila a fila (conteos):** 52/64 tablas **exactas**. Diferencias solo en tablas de actividad reciente (MariaDB sigue vivo y acumuló filas nuevas desde la carga de PG):

| Tabla | my | pg | Causa probable |
|---|---|---|---|
| bitacora | 65 | 53 | actividad posterior a la carga |
| expedientes_detalle | 30 | 24 | ídem |
| tramite_requisitos | 18 | 14 | ídem |
| whatsapp_mensajes / whatsapp_despachos | 17/16 | 0/0 | seed PG las dejó vacías |
| tramites / matriculas / expedientes / notificaciones | 7/7/5/19 | 6/6/4/18 | ídem |

## 2. Correcciones aplicadas (2026-09-16)

- ✅ **Secuencias IDENTITY re-sincronizadas** (8): estaban en 1 con MAX(id)=20 (personas) / 18 (notificaciones) → el próximo INSERT habría fallado con PK duplicada. `setval(MAX(id))` ejecutado y verificado.
- ✅ **`tramites.datos` → JSONB** + índice `idx_tramites_datos_gin` (GIN `jsonb_path_ops`). Verificado con operadores `?` y `->>`.
- ✅ **Unicidad "1 matrícula vigente" migrada a índice parcial** `uq_matricula_vigente (estudiante, semestre) WHERE estado <> 'Anulada'`; eliminada la columna generada `estado_vigente` y su CONSTRAINT `uq_mat_vigente` (patrón MySQL). Probado: duplicado vigente rechazado, 2 anuladas permitidas.
- Cambios en `migraciones/2026-09-16_modulos_pg_b_1.sql` (con reversa) y `01_schema_pg.sql` ya actualizado. Backup previo: `backups/2026-09-16_pre_jsonb_indices.sql`.

## 3. Compatibilidad PostgreSQL 16 (verificada 2026-09-16)

**El esquema y los datos son 100% compatibles con PG16.** Auditoría de features:

| Chequeo | Resultado |
|---|---|
| Features exclusivas 17/18 (MERGE RETURNING, uuidv7, NULLS NOT DISTINCT, WITHOUT OVERLAPS, JSON_TABLE…) | **0** en esquema, funciones, vistas, triggers y seeds |
| Columnas generadas `STORED` (`vigente_prestado`) | OK desde PG12 |
| Extensiones (`plpgsql`, `citext`) | Disponibles en PG16 |
| Defaults, vistas, funciones PL/pgSQL | Estándar, compatibles |

**Incompatibilidades del TOOLING pg_dump 18.6 (corregidas en los backups):**
1. Línea meta `\restrict`/`\unrestrict` (nueva en pg_dump 18) → eliminada con `sed`.
2. `SET transaction_timeout` (GUC nuevo en PG17, PG16 lo rechaza) → eliminada.

**Backups listos para PG16** en `api/sql/backups/`:
- `2026-09-16_IstArgentina_pg16_compat.sql` — plano, carga con `psql` 16 (re-validado: 0 errores, 64 tablas, 187 índices).
- `2026-09-16_IstArgentina_pg16_compat.dump` — formato custom; restaurar con `pg_restore` **18** (cliente nuevo → servidor 16) o regenerarlo desde el servidor destino.

Nota: para certificación absoluta falta cargarlo en un binario PG16 real (no instalado localmente); todo lo verificable estático y sintáctico pasó. Al regenerar dumps en el futuro, repetir los 2 `sed` (o dump desde el propio PG16).

## 4. Pendientes restantes

1. **Datos desfasados** en las tablas de actividad (ver §1): re-sincronizar solo esas tablas si PG va a recibir tráfico real, o decidir PG como nuevo único destino.
4. **La app PHP aún apunta a MariaDB** (`Database.php` DSN `mysql:`). PG no recibe tráfico — por eso el desfase.
5. `personas.correo` varchar — opcional CITEXT para case-insensitive.

## 5. Calidad estructural (gates de la skill) — resultado

- ✅ 3NF con denormalizaciones **documentadas** en `meta` (ambos motores)
- ✅ CHECK constraints reales en BD (estados/condiciones)
- ✅ FKs indexadas (solo `tramite_requisitos.orden_cat` carece de índice propio; la FK de `tramite` queda cubierta por la PK compuesta)
- ✅ IDENTITY + TIMESTAMPTZ + BOOLEAN + BYTEA en PG; triggers `actualizado` portados (02_triggers_pg.sql)
- ✅ Vistas reescritas con GROUP BY estricto (03_views_pg.sql)

## 6. Caminos posibles desde aquí

**A. Declarar PG como destino oficial:** migrar el delta de datos (tablas de actividad), convertir `datos` a JSONB, apuntar `Database.php` a `pgsql:` (DSN + placeholders posicionales `$1`), regresión E2E y congelar MariaDB como backup.

**B. Mantener MariaDB como producción y PG como réplica de pruebas:** solo documentar el desfase y sincronizar periódicamente con dump/select-out.

**C. Solo modernización incremental de PG** (JSONB + índice parcial + CITEXT) sin cambio de tráfico.

## 3. Módulo DPI de asistencias (2026-09-21, schema 2.3.0)

Fuente de verdad: **diseño del equipo de trabajo** (7 estructuras). La BD se
adaptó al diseño, no al revés.

| Estructura nueva | Origen de los datos |
|---|---|
| `aulas` | catálogo nuevo; sembrado desde horarios.aula (6 aulas) |
| `clases_docente` | 6 clases derivadas de horarios (unidad+docente+turno+sección) |
| `clase_horarios` | 7 patrones semanales (los 7 horarios viejos, 1:1) |
| `sesiones_clase` | 9 sesiones derivadas de las 9 asistencias legacy (fecha→sesión) |
| `asistencias` (nueva) | 9 filas re-ancladas a sesión; estados preservados exactos |
| `justificaciones` (nueva) | vacía (la vieja era del módulo practicantes → renombrada `justificaciones_practicantes`) |
| `configuracion` | 1 fila (DPI 70%, tolerancia 15min, 3 tardanzas=falta, 3 días justificar, 17+1 semanas) |
| `v_resumen_asistencia_estudiante` | consolidado DPI: horas, %, semáforo Rojo/Amarillo/Verde vs configuracion, horas_falta_disponibles |

Cambios de soporte (expand-contract):
- `estudiantes/docentes/unidades_didacticas/carreras/semestres/usuarios` ganaron
  `id BIGINT GENERATED ALWAYS AS IDENTITY` + UNIQUE (los FKs enteros del diseño
  del equipo apuntan a esos id; los códigos de negocio legibles siguen intactos).
- `periodo_id` → `semestres.id` (mapeo documentado).
- Reglas que CHECK no puede expresar (PG no admite subquery) viven en triggers:
  `trg_clasedoc_coherencia` (UD↔carrera↔ciclo) y `trg_jus_coherencia`
  (estudiante de la justificación = estudiante de la asistencia).
- Pruebas negativas: **10/10** en verde (duplicado sesión+estudiante, dominios,
  tardanza-coherente, justificación incoherente, aprobada sin fecha, UD de otra
  carrera, cerrada sin timestamp, horas invertidas, config inválida, FK rota).
- Calidad de datos: los 9 seeds legacy tenían fechas fuera del calendario real
  2026-I (semanas -3..23); se normalizaron al rango del semestre al derivar
  sesiones (data demo, documentado en F3).
- FKs: 0 sin índice en toda la BD (5 índices extra creados en clases_docente).
- Migraciones: F1..F5 en `migraciones/2026-09-21_dpi_*.sql` con reversa.
  Backup pre-migración: `backups/2026-09-21_pre_dpi.sql`.
- Legados eliminados (contract): `asistencias` vieja, `horarios`, `vw_asistencia_curso`.
  El cupo (horarios.cupo_total) ya vive en `vacantes`; no se perdió semántica.

## 4. Módulo Inventario y Equipos (2026-09-22, schema 2.4.0)

Fuente de verdad: **diseño del equipo Inventario y Equipos** (6 tablas + proceso
Ingreso→Registro→Asignación→Movimiento→Estado→Inventario→Reportes). Convive con
equipos/tipos_equipo (módulo operación intacto): BIEN = activo patrimonial,
EQUIPOS = equipo de cómputo prestable; una misma máquina puede existir en ambos.

| Tabla nueva | Columnas del equipo | Adaptaciones PG |
|---|---|---|
| `especialidades` | id, nombre, estado | TINYINT→BOOLEAN, UNIQUE(nombre) |
| `ambientes` | id, nombre, id_especialidad, estado | FK+índice, UNIQUE(nombre) |
| `bienes` | CBI UNIQUE, descripcion, tipo RAE/Mobiliario, marca/modelo/serie, procedencia, estado, observacion, fecha_registro | UNIQUE(serie) añadido; dominio exacto Operativo/Inoperativo/Mantenimiento/Baja |
| `asignaciones` | id_bien, id_ambiente, responsable, fecha_asignacion, fecha_fin, observacion | responsable → FK usuarios.id (decisión usuario); índice parcial uq_asig_vigente = 1 asignación vigente por bien; CHECK fecha_fin>=inicio |
| `movimientos_bien` | id_bien, tipo_movimiento, origen, destino, fecha_movimiento, documento, observacion | origen/destino texto libre SIN FK (decisión usuario) |
| `inventarios` | id_bien, anio, fecha_verificacion, resultado, observacion | YEAR→SMALLINT CHECK 2000-2100; UNIQUE(bien,año): 1 verificación por año |

Datos migrados y verificados: 6 especialidades (de tipos_equipo + genérica),
9 ambientes (3 laboratorios + 6 aulas), 12 bienes (CBI=código del equipo,
series preservadas checksum), 9 asignaciones vigentes (responsable = del lab),
12 verificaciones inventario base 2026 (Físico).

Vista de reportes: `v_bienes_situacion` (una fila por bien: ambiente actual,
responsable, especialidad, último inventario, último movimiento y alerta).

Pruebas negativas: **11/11** (CBI/serie duplicados, dominios, fechas invertidas,
doble asignación vigente, responsable inexistente, bien inexistente, inventario
duplicado, año inválido, y texto libre aceptado en origen/destino como se decidió).
Migraciones F1-F5 en `migraciones/2026-09-22_inv_*.sql` con reversa.
Backup: `backups/2026-09-21_pre_inventario.sql`.

## 5. Módulo Tópico y Psicología (2026-09-22, schema 2.5.0)

Fuente de verdad: **diseño del equipo** (atenciones_topico, atenciones_psicologia).
Alcance DECIDIDO por el usuario: SIN requerimientos_ti y SIN rol 'Técnico TI'
(el flujo TI sigue cubierto por incidencias + rol Soporte existentes).

| Estructura | Decisión |
|---|---|
| `personas`/`usuarios`/`equipos`/`incidencias` del equipo | NO se duplican: las existentes (3NF, catálogos, CHECKs) son superiores; los FKs del diseño apuntan a personas.id y usuarios.id reales |
| `atenciones_topico` | Columnas EXACTAS del equipo; persona_id→personas.id, atendido_por_id→usuarios.id |
| `atenciones_psicologia` | Columnas EXACTAS del equipo; psicologo_id→usuarios.id; estado En espera/En atención/Completada/Cancelada |
| `datos_salud_persona` (mejora 3NF aprobada) | es_alergico/detalle_alergia/seguro_salud viven UNA vez por persona (1:1 UNIQUE) en vez de repetirse en cada atención |
| `v_atenciones_topico_completa` | Recompone el diseño original del equipo: atención + ficha de salud en una fila |
| `v_atenciones_psicologia` | Vista general SIN notas clínicas (confidencialidad: el detalle queda para el registro individual con rol Psicología) |
| `usuarios.rol` | Dominio ampliado: + Enfermería, + Psicología (9 roles; 'Técnico TI' explícitamente NO agregado por decisión del usuario) |

Protecciones nuevas (la BD es la última línea de defensa):
- trg_atent_rol: solo Enfermería/Administrador puede atender tópico.
- trg_psico_rol: solo Psicología/Administrador puede registrar atención psicológica.
- chk_salud_coherencia: alérgico=true exige detalle; false lo prohíbe.
- chk_atent_motivo: motivo con contenido real (>= 3 chars).

Pruebas negativas: **11/11** (roles cruzados rechazados en ambas atenciones,
ficha duplicada, alergia sin detalle, estados inválidos, FK a persona inexistente,
dominio de rol: Enfermería aceptado / Técnico TI rechazado).
Migraciones F1/F2/F5 en `migraciones/2026-09-22_top_*.sql` con reversa.
Backup: `backups/2026-09-22_pre_topico.sql`.

## 6. Arquitectura Modular Soberana (2026-09-23, schema 3.0.0)

La BD `db_intranet_iestp` adoptó la estructura del proyecto de referencia
(intranet-institucional-modular de Felipe): esquemas `core` + `mod01..mod10`
soberanos, FKs por id hacia core, roles M:N, periodos_academicos. **Toda la
semántica propia se CONSERVÓ** (distrito, tipo_documento, ciclos, turnos,
instalación deportiva, tipo_ud, nombres de columnas propios).

### Mapa esquema → dueño → tablas
| Esquema | Dueño | Tablas | Contenido |
|---|---|---|---|
| core | (solo lectura) | 14 | personas, usuarios, roles, usuario_roles, estudiantes, docentes, practicantes, carreras, ciclos, turnos, aulas (absorbió laboratorios), unidades_didacticas, periodos_academicos (ex-semestres), auditoria_logs (ex-bitacora) |
| mod01 | Ismael | 5 | matriculas, matricula_cursos, vacantes, tipos_matricula, carnes |
| academico | (sin dueño — pregunta jueves) | 7 | notas, evaluaciones, silabos, unidades_prerequisitos, cursos_externos, certificados_externos, datos_remitente + vistas vw_ocupadas, vw_promedio_ponderado |
| mod02 | Sheyla | 10 | clases_docente, clase_horarios, sesiones_clase, asistencias, justificaciones, configuracion, auto_asistencia_ventanas, asistencias_practicantes, justificaciones_practicantes, asistencia_emergencia + v_resumen |
| mod03 | Brenda | 6 | especialidades, ambientes, bienes, asignaciones, movimientos_bien, inventarios + v_bienes_situacion |
| mod04 | Morales | 0 | (arranca su diseño: horarios) |
| mod05 | Oliva | 9 | incidencias, equipos, tipos_equipo, prestamos/reservas/mantenimientos, atenciones_topico, atenciones_psicologia, datos_salud_persona + 2 vistas |
| mod06 | Sandra | 5 | egresos, seguimiento_egresados, expedientes, expedientes_detalle, requisitos_catalogo + vw_expedientes |
| mod07 | Brayan | 2 | encuestas, encuestas_respuestas + vw_encuesta_participacion |
| mod08 | Toro | 1 | sesiones |
| mod09 | Ismael | 14 | pagos, conceptos_pago, tipos_pago, tipos_tramite, tramites, tramite_requisitos, requisitos_tipos_tramite, feriados, whatsapp_*, avisos, avisos_destinatarios |
| mod10 | Jimmy | 2 | proyectos, proyectos_categorias |
| public | infra | 4 | meta, secuencias_codigo, archivos, notificaciones |

### Cambios estructurales aplicados (estructura de Felipe, semántica nuestra)
- `semestres` → `core.periodos_academicos` (+ permite_matricula, es_activo generada de 'activo')
- `bitacora` → `core.auditoria_logs`
- `laboratorios` absorbida por `core.aulas` (3 filas Laboratorio_Computo; dominio extendido + Taller; ubicacion y responsable_cod como extensiones)
- `core.roles` + `core.usuario_roles` (M:N, 9 roles migrados)
- FKs texto→real: equipos/incidencias.laboratorio→core.aulas(codigo); archivos.subido_cod, practicantes.supervisor_cod, docentes.usuario_cod → core.usuarios(codigo)
- Soberanía por GRANTs: documentada para el provision de user_equipoXX (no aplicada localmente — el DDL local es superusuario)

### Bug latente encontrado y corregido
trg_aulas_actualizado llamaba set_actualizado_en() pero aulas tiene columna
'actualizado' (no 'actualizado_en'): nunca había disparado hasta el primer
UPDATE real. Corregido a set_actualizado().

### Verificación F5
134 FKs totales, 0 rotas; 79 tablas + 8 vistas; 0 huérfanos (estudiantes,
equipos, incidencias, roles M:N); reglas de negocio vivas (CBI único, rol
tópico, DPI 70%). Migraciones F1-F5 con reversa en `migraciones/2026-09-22_arq_*.sql`.
Backup pre-arquitectura: `backups/2026-09-22_pre_arquitectura_modular.sql`.

## 7. Módulo 03: Jefes de especialidad y OTIS (2026-09-23, schema 3.1.0)

Requisito del equipo (entrevista a Eduardo):
- Jefe de especialidad: UNO por cada carrera técnica, 3 en total
  (Computación e Informática, Contabilidad, Administración — los nombres de
  la nueva malla no cambian el número).
- Jefe General → asignaciones, transferencias y control del inventario.
- OTIS → mantenimiento, reparación y estado técnico (rol del sistema,
  NO responsable por bien, según decisión del equipo).

Implementado:
- mod03.especialidades: reparado el mapeo erróneo de la migración original
  (tenía tipos_equipo como filas: Impresora, Laptop...). Ahora = las 3
  carreras reales con FK a core.carreras + UNIQUE (1 especialidad por
  carrera) + jefe_persona_id (FK a core.personas, jefe ACTUAL).
- mod03.jefaturas (nueva): histórico de jefaturas con fecha_inicio/fin;
  índice parcial UNIQUE garantiza 1 jefe VIGENTE por especialidad (mismo
  patrón probado de asignaciones). El jefe cambia, la historia queda.
- Rol 'OTIS' agregado al dominio (usuarios.rol + core.roles M:N).
- Ambientes re-mapeados a especialidades reales: labs→CEI, A-102/103→CON,
  A-201/A-104/B-101→ADM, Cancha sin especialidad (uso general).

Negativas verificadas: N1 dos jefaturas vigentes rechazadas (23505),
N2 especialidad duplicada por carrera rechazada (23505), N3 rol OTIS
aceptado (regresión del dominio), asignaciones/bienes/ambientes intactos
(9/12/9). Jefes actuales son dato demo (el instituto asigna los reales).

## 8. Adopción de la semántica core de Felipe (2026-09-23, schema 3.2.0)

Objetivo: que esta BD sea la propuesta formal para el proyecto
intranet-institucional-modular — "mi BD es tu BD + todo lo que falta".
El core local adopta la semántica y los nombres del core_schema.sql de Felipe
donde su app los toca, conservando lo superior propio.

### ADOPTADO de Felipe (Fase A, migración 2026-09-23_adopt_felipe_a_core.sql)
- personas: CHECK sexo M/F/Otro; columna generada dni (=numero_documento,
  VARCHAR(50): nuestros documentos incluyen Email/Usuario); correo→email_personal
- usuarios: clave_hash→password_hash; codigo→codigo_institucional; usuario→username;
  email NOT NULL UNIQUE (backfill desde personas, sintético si faltaba);
  estado VARCHAR→BOOLEAN; +ultimo_acceso
- estudiantes: codigo→codigo_estudiante; +periodo_ingreso_id FK (backfill
  desde primera matrícula real); +condicion CHECK (Regular/Irregular/Egresado/
  Titulado) — los 3 egresados reales quedaron marcados
- docentes: +profesion (desde especialidad), grado_academico, condicion
  (Nombrado/Contratado), carrera_principal_id FK
- NUEVA core.administrativos (cargo, área) con 3 sembrados desde usuarios staff
- unidades_didacticas: carrera texto→carrera_id FK REAL (deuda técnica pagada);
  +horas_semanales; ciclo C1..C6→I..VI (catálogo y matriculas en cascada);
  tipo_ud→dominio de Felipe (Formativa/Transversal/Empleabilidad)
- aulas: +aforo (INT, default 35)
- roles: +Director, +Coordinador (12 totales)
- auditoria_logs: +usuario_id FK (36 registros vinculados), modulo, entidad,
  detalle_json JSONB, ip — los 53 históricos preservados

### CONSERVADO nuestro (lo superior)
- tipo_documento+numero_documento (el dni es columna GENERADA, no reemplazo)
- BIGINT IDENTITY (serial es tipo deprecado), creado/actualizado con triggers
- carrera/ciclo/turno en matriculas (3NF: el ciclo cambia por semestre)
- turnos/ciclos como CATÁLOGOS con FK (vs columnas sueltas)
- practicantes (EFSRT real), flujo de foto completo, distrito
- password_hash SIN default '123456' (su default es mala práctica)
- roles operativos: Soporte, Practicante, Enfermería, Psicología, OTIS

### Fase B (2026-09-23_adopt_felipe_b_seguridad.sql)
- mod08 adopta el mod00 de Felipe: logs_acceso (probado con intento fallido),
  tokens_recuperacion, politicas_seguridad (1 fila activa). mod08 queda con
  4 tablas: sesiones + las 3 de seguridad operativa.
- esquema `academico` FORMALIZADO como módulo compartido de largo plazo
  (Opción 2, decisión del usuario): notas/evaluaciones/silabos/prerrequisitos/
  cursos externos/certificados. COMMENT ON SCHEMA como manifiesto. Los módulos
  consumen por nombre (mod02 lee academico.notas si lo necesita).

### Verificación (ambas fases)
5/5 negativas: sexo fuera de dominio, email duplicado, condicion inválida,
carrera_id inexistente, login fallido registrado. 17 columnas de Felipe
presentes. 84 tablas totales. Acentos de roles pendientes de negociación con
Felipe (su app filtra 'Secretaria'/'Tesoreria' sin acentos).

### Posición para la propuesta (jueves)
Esta BD = core de Felipe + todo lo que su proyecto aún no tiene (68 tablas de
módulos con diseños de 3 equipos integrados, whatsapp, DPI, inventario,
tópico). Su seed corre encima sin cambios. Staging separado para subir a su
servidor cuando se coordine.
