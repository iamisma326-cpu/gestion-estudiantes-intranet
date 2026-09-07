# Migración a Backend PHP + MySQL — Plan de Implementación Detallado

> **For Hermes:** Use subagent-driven-development skill to implement this plan task-by-task.

**Goal:** Reemplazar la capa de persistencia localStorage del sistema de gestión estudiantil (gestionest1) por una base de datos MySQL real servida por un backend PHP, conservando el 100% de los flujos de negocio y la UI vanilla JS existentes.

**Architecture:** API REST JSON en PHP 8.5 puro (PDO, sin framework) bajo `api/`, replicando la semántica exacta del `Store` actual (entidad → tabla, misma validación, mismos códigos `MAT-2026I-001`). La UI existente consume la API mediante un módulo `Api` con la misma interfaz de `Store` (adaptador); la migración de datos se hace una sola vez con un script que exporta localStorage → JSON → SQL. Archivos (fotos/vouchers/sílabos/certificados) en la BD (MEDIUMBLOB) con un endpoint de descarga.

**Tech Stack:** PHP 8.5 (PDO + pdo_mysql, ya instalado), MariaDB 12.3 (ya activa, compatible MySQL), vanilla JS (frontend existente), phpdocs/curl para pruebas.

---

## PARTE A — ESTUDIO COMPLETO DEL FLUJO DEL SISTEMA (fuente de verdad)

### A.1 Arquitectura actual (3 capas vanilla JS + localStorage)

```
index.html
├── js/app.js                  → arranque, login session restore
├── js/ui/router.js            → SPA por hash (#/dashboard, #/matriculas...)
├── js/ui/componentes.js       → UI.esc, toasts, modales (UI)
├── la UI (13 vistas) llama directamente a los módulos de negocio
├── js/negocio/*.js (9 módulos) → TODA la lógica de negocio y reglas
│     ├── Sesion (autenticacion.js) → hashSimple() + bitácora + permisos por rol
│     ├── Matriculas, Pagos, Tramites, EstudiantesNegocio, Academico, Recursos
│     └── TODOS usan Store (datos/store.js)
└── js/datos/store.js          → CRUD genérico sobre localStorage con ESQUEMA-driven validation
```

Capa `datos` (18 nodos, 36 fan-in) = core; `negocio` y `ui` solo llaman hacia adentro. Store genera códigos secuenciales con prefijo (`MAT-2026I-001`, `E0001`...) y valida según `ESQUEMA` (requeridos, tipos, patrones, opciones, unicidad de DNI/usuario/código).

### A.2 Los 5 roles y sus permisos (fuente: autenticacion.js:35-62)

| Rol | Puede | Restricciones clave |
|---|---|---|
| Administrador | Todo | — |
| Secretaría | Estudiantes, matrículas, trámites, validaciones (fotos, requisitos, certificados), pagos directos, reportes, catálogos, bitácora | No valida vouchers (eso es Tesorería) |
| Tesorería | Registra/valida vouchers, ve pagos | `puedeRegistrarPagos()` = Admin+Sec+Tes |
| Estudiante | Portal propio: subir foto/voucher, ver matrícula/notas/asistencias/encuestas/trámites/recursos | Notas bloqueadas si tiene encuestas activas sin responder |
| Docente | Mis cursos, notas, asistencias (manual + ventanas auto-asistencia), encuestas, evaluaciones | Solo sus cursos (vía `docentes.usuario`) |

**Autenticación actual:** hash no salado tipo djb2 (`hashSimple`, esquema.js:364) — `h` + base36. En PHP: `password_hash(PASSWORD_DEFAULT)` (bcrypt). La UI envía `{usuario, clave}`; el backend responde con token de sesión.

### A.3 ENTIDADES (22, fuente esquema.js) — la base del modelo MySQL

**Catálogos (PK VARCHAR natural):** carreras(CEI), turnos(M/N), ciclos(C1-C6), semestres(2026-I, `activo` flag), conceptosPago(CP01, monto), tiposMatricula(TM1, recargo%), unidadesDidacticas(ADS01, creditos, preRequisitos[] refs a unidades, estado), cursosExternos(CE001, url, categoria enum).

**Operativas (código VARCHAR PK):** usuarios(U001, rol enum 5, claveHash, estado), docentes(D001, `usuario` ref → usuarios), estudiantes(E0001, DNI UNIQUE CHAR(8), 12 campos + foto workflow), vacantes(codigo compuesto, UNIQUE(semestre,carrera,turno)), matriculas(MAT-2026I-001, refs semestre/estudiante/carrera/ciclo/turno, tipo+condicion+estado enums, etapa enum, voucherOk/fotoOk bools, fechaConformidad, observacionesCursos, turnoOrigen), pagos(R0001, refs estudiante/concepto/semestre, monto DECIMAL, voucher workflow con intentos), tramites(T0001, tipo enum 4, refs estudiante/semestre, requisitos[], datos JSON, estado enum 5 + flujo de transiciones), carnes(CMP-2026I-001, ref tramite, vigenciaHasta), notas(N0001, refs estudiante/unidad/semestre, nota DECIMAL(4,2) 0-20, veces), asistencias(A0001, refs, fecha, estado enum 3), evaluaciones(EV0001, refs unidad/semestre, tipo enum 4, fecha+horas, peso, UNIQUE(unidad,semestre,tipo)), encuestas(ENC01, refs semestre/curso/docente, preguntas[] JSON, activa), encuestasRespuestas(ER001, refs encuesta/estudiante, respuestas[] JSON, UNIQUE(encuesta,estudiante)), silabos(SIL001, refs curso/semestre, archivo dataURL, UNIQUE(curso,semestre)), certificadosExternos(CX001, refs estudiante/curso, archivo, UNIQUE(estudiante,curso)), autoAsistenciaVentanas(V0001, refs unidad/turno, fecha+horaInicio+horaFin, activa), notificaciones(id INT, destinatario, tipo, mensaje, leida, emailSimulado, fecha), bitacora(id INT, usuario, rol, accion, detalle).

**Estado de sesión:** localStorage `ia_sesion` (no BD). En PHP → tabla `sesiones` con token.

### A.4 FLUJOS DE NEGOCIO (los que la BD+API deben respetar al 100%)

**F1 — Login (Sesion.entrar):** buscar usuario por nombre + comparar hash → verificar estado Activo → crear sesión {codigo, usuario, rol, nombre} + bitácora "Iniciar sesión". Mapeo usuario→estudiante: DNI (dashboard.js:123) o nombre (fallback heurístico, NO migrar tal cual — resolver por FK en BD).

**F2 — Matrícula "Cero Filas" (Portal 2.0, matriculas.js):**
- Paso 1: estudiante entra al portal (semestre activo, sin matrícula en curso)
- Paso 2: inicia trámite → matrícula estado "En trámite", etapa "Documentos pendientes". NO consume vacante. Código autogenerado `MAT-<semestre sin guión>-NNN`.
- Paso 3a: sube foto (EstudiantesNegocio.subirFoto) → fotoEstado "Pendiente", reintentosFoto+1, máx 3 intentos
- Paso 3b: sube voucher (Pagos.subirVoucher) → pago tipo "Matrícula" voucherEstado "Pendiente", máx 2.5MB, crea etapa "En validación"
- Paso 3c: Tesorería valida voucher (validarVoucher) → voucherOk=true en matrícula (solo si Aprobado)
- Paso 3d: Secretaría valida foto (aprobarFoto) → fotoOk=true
- Paso 4: Secretaría da conformidad (darConformidad) → valida voucherOk && fotoOk → estado "Matriculado", consume vacante (CHECK de disponibilidad con restantes(carrera,turno,semestre) > 0), registra fechaConformidad + conformidadPor, notifica al estudiante
- Estados matrícula: En trámite / Matriculado / Reservada / Anulada. Etapas: Documentos pendientes / En validación / Matrículado.
- Regla de unicidad: UNA matrícula vigente por estudiante+semestre (En trámite o Matriculado/Reservada).

**F3 — Pagos (pagos.js):** registro directo (Sec/Tes/Admin), pago matrícula existe→actualiza voucher, voucherEstado: Sin voucher→Pendiente→Aprobado/Rechazado (rechazo requiere motivo, notifica, estudiante reintenta con intentos+1). `semestreActivo()` = semestres WHERE activo=1.

**F4 — Trámites (M4, tramites.js + requisitoDocs.js):** 4 tipos. FLUJO de estados rígido: Pendiente→En proceso→Aprobado/Rechazado→Listo para recojo (matriz FLUJO en tramites.js:48). Reglas por tipo: Carné exige matrícula vigente + emisión Nueva/Renovación según yaTiene; Cambio de Turno exige turnoDeseado≠actual + vacantes en destino (al aprobar: actualiza matrícula.turno + turnoOrigen). Requisitos por tipo (REQUISITOS_TRAMITE, esquema.js:352): array de {nombre, archivo, entregado, validado, observacion}; "Copia de DNI" solo PDF. Aprobar Carné → inserta carnes (idempotente, vigencia = semestre.fechaFin). No eliminar trámite aprobado.

**F5 — Académico (academico.js):**
- Notas: upsert por (estudiante, unidad, semestre) UNIQUE, nota 0-20 DECIMAL, estado auto: ≥10.5 Aprobado (ACTUALIZAR regla en BD: CHECK + lógica PHP), veces. Promedio ponderado por créditos; avance curricular = plan vs notas; récord histórico; "código rojo" (desaprobado).
- Bloqueo de notas: notasBloqueadas() = encuestas activas sin responder → SELECT EXISTS encuestas_respuestas.
- Asistencias: manual (docente, Presente/Ausente/Tardanza) + auto-asistencia (ventana activa hoy dentro de horario, 1 por estudiante+unidad+fecha UNIQUE).
- Encuestas: responder (1 respuesta por estudiante+encuesta UNIQUE), reporte docente con promedio por pregunta + % participación.
- Evaluaciones: upsert (unidad, semestre, tipo) UNIQUE, peso 0-100.
- Horario del estudiante: matrícula (cursos[] o carrera/ciclo/turno) × horarios.

**F6 — Recursos (recursos.js):** sílabos (PDF, upsert curso+semestre), cursos externos (catálogo, URL http/https), certificados externos (PDF, 1 por estudiante+curso, validado por Sec).

**F7 — Transversales:** Bitácora (todas las acciones de Sesion.registrarAccion — 30+ call sites), Notificaciones (destinatario = código estudiante o usuario, email simulado), semestreActivo() pivote de todo el portal.

### A.5 Reglas de integridad que el frontend NO valida (la BD debe garantizar)

1. Unicidad vigente de matrícula por estudiante+semestre (regla de negocio F2, no es constraint simple — hay excepciones de estado)
2. Vacantes: total en vacantes vs COUNT(matriculas Matriculado) — control de concurrencia de conformidad (transacción + SELECT ... FOR UPDATE)
3. DNI unique, usuario unique, códigos PK
4. estados/opciones de enums del esquema
5. monto ≥ 0.01, nota 0-20, peso 0-100, recargo ≥ 0 (CHECKs)
6. prerequisitos de unidades referencian unidades existentes
7. horarios.docente debe existir en docentes
8. Fechas ISO (DATE) — hoyISO/ahoraISO hoy son strings; en BD → DATE/DATETIME con app en zona America/Lima (PHP `date_default_timezone_set('America/Lima')`).

### A.6 Mapa UI → Negocio (endpoints API necesarios)

| Vista (hash) | Rol | Módulo | Operaciones que hace la UI |
|---|---|---|---|
| #/dashboard | Todos | Pagos, Matriculas, Tramites, Notificaciones | semestreActivo, conteos por rol, bandejas |
| #/catalogos | Admin/Sec | — (Store directo) | CRUD carreras/turnos/ciclos/semestres/conceptos/tipos/unidades/horarios/vacantes/docentes |
| #/estudiantes | Admin/Sec | EstudiantesNegocio | list, search, CRUD, subirFoto, fotosPendientes |
| #/matriculas | Admin/Sec/ESt | Matriculas | listar, registrar, actualizar, reservar, anular, darConformidad, nomina, proponer, restantes |
| #/bandejas | Admin/Tes/Sec | Pagos+EstudiantesNegocio+RequisitoDocs | vouchersPendientes, validarVoucher, fotosPendientes, aprobar/rechazarFoto, requisitos subir/validar |
| #/tramites | Admin/Sec/Est | Tramites+RequisitoDocs | registrar, actualizarEstado, eliminar, requisitos |
| #/pagos | 4 roles | Pagos | listar, registrar, eliminar, subirVoucher |
| #/mis-cursos | Docente | Academico | cursosDelDocente, guardarNota(s), asistencias, ventanas, evaluaciones CRUD, reportes encuestas |
| #/academica | Estudiante | Academico | notasDelPeriodo, recordAcademico, avanceCurricular, horario, asistencias %, encuestas responder, evaluacionesDelEstudiante |
| #/recursos | Estudiante | Recursos | silabos, cursosExternos, certificados registrar/validar |
| #/reportes | Admin/Sec | documentos.js | nóminas (nomina(sem,carrera,ciclo,turno)), ficha matrícula, carné, reportes |
| #/bitacora | Admin/Sec | Sesion | leer bitácora |
| login | — | Sesion | entrar, salir, restaurar (session restore) |

### A.7 Riesgos técnicos identificados del estudio

- **XSS en vistas:** la UI usa UI.esc() en la mayoría de templates pero algunos inputs (notas, evaluaciones) interpolan valores sin escapar (docente.js:230-233) — el backend debe sanitizar/validar todo input (el PHP solo sirve JSON + archivos, el XSS sigue siendo responsabilidad del frontend al renderizar; los datos del servidor deben llegar "confiables").
- **`siguienteId` O(n) por lista completa** → en MySQL AUTO_INCREMENT + tabla de secuencias por prefijo (ver Tarea 4).
  - **IMPORTANTE:** el usuario pasa código explícito en varias entidades (usuarios, carreras...), el AUTO_INCREMENT no aplica directo; se mantiene el VARCHAR PK + tabla `secuencias_codigo` con SELECT ... FOR UPDATE para generar el siguiente sufijo numérico por entidad.
- **dataURLs en localStorage** (foto, voucher, sílabo, certificado) → MEDIUMBLOB (16MB) con metadata mime en columna aparte; el límite de 2.5MB lo valida la API igual que hoy.
- **hashSimple no es seguro** → migrar a password_hash() bcrypt; login inicial: si claveHash empieza con "h" (formato legacy) comparar hashSimple Y rehash en el mismo login (rehash-on-login, patrón estándar).
- **Semillas con `ia_version` gate** → reemplazado por `seed_version` en tabla meta + migración de datos demo reales (los datos actuales del navegador del usuario no se pierden).

---

## PARTE B — DISEÑO MySQL (experto)

### B.1 Convenciones

- MariaDB 12.3 → sintaxis MySQL compatible; `utf8mb4` + `utf8mb4_unicode_ci` en TODO.
- PKs VARCHAR naturales (códigos visibles: E0001, MAT-2026I-001) — preservar la UX actual de códigos.
- `creado`/`actualizado` DATETIME NULL, `actualizado` con ON UPDATE CURRENT_TIMESTAMP.
- Enum de estados como VARCHAR(32) + CHECK (o tabla lookup si crece): mantener los valores EXACTOS del esquema JS ("Matriculado", "En trámite"...).
- FKs explícitas ON DELETE RESTRICT (los datos académicos no se borran en cascada) excepto dependientes puros (asistencias→estudiante RESTRICT; encuestasRespuestas→encuestas CASCADE).
- Archivos: tabla `archivos` centralizada (id, entidad, registro_id, tipo_documento enum[foto,voucher,silabo,certificado,requerimiento], mime, tamano, datos MEDIUMBLOB, subido_por, fecha) — así una sola tabla maneja todos los blobs + endpoint `/api/archivos/{id}` único.
- Dinero: DECIMAL(10,2). Nota: DECIMAL(4,2). Horas: TIME. Fechas: DATE. "bools": TINYINT(1).

### B.2 Esquema SQL completo (22 tablas + soporte)

```sql
-- ============ BD: gestion_estudiantes (MariaDB 12.3 / MySQL 8+) ============
CREATE DATABASE IF NOT EXISTS gestion_estudiantes
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE gestion_estudiantes;

-- ---------- seguridad ----------
CREATE TABLE usuarios (
  codigo        VARCHAR(20)  PRIMARY KEY,             -- U001
  usuario       VARCHAR(60)  NOT NULL,
  clave_hash    VARCHAR(255) NOT NULL,                -- password_hash() bcrypt
  rol           VARCHAR(20)  NOT NULL,                -- Administrador|Secretaría|Tesorería|Estudiante|Docente
  nombre        VARCHAR(120) NOT NULL,
  estado        VARCHAR(20)  NOT NULL DEFAULT 'Activo',
  creado        DATETIME     NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado   DATETIME     NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_usuarios_usuario (usuario),
  CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente')),
  CONSTRAINT chk_usuarios_estado CHECK (estado IN ('Activo','Inactivo'))
) ENGINE=InnoDB;

CREATE TABLE sesiones (                            -- reemplaza ia_sesion localStorage
  token       CHAR(64)     PRIMARY KEY,            -- bin2hex(random_bytes(32))
  usuario_cod VARCHAR(20)  NOT NULL,
  creado      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expira      DATETIME     NOT NULL,
  KEY idx_sesiones_usuario (usuario_cod),
  CONSTRAINT fk_sesiones_usuario FOREIGN KEY (usuario_cod) REFERENCES usuarios(codigo) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------- catálogos ----------
CREATE TABLE carreras (
  codigo      VARCHAR(10)  PRIMARY KEY,            -- CEI
  nombre      VARCHAR(120) NOT NULL,
  descripcion VARCHAR(255) NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE turnos (
  codigo   VARCHAR(10)  PRIMARY KEY,               -- M / N
  nombre   VARCHAR(60)  NOT NULL,
  horario  VARCHAR(60)  NOT NULL,                  -- '08:00 - 12:30'
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE ciclos (
  codigo   VARCHAR(10)  PRIMARY KEY,               -- C1..C6
  nombre   VARCHAR(60)  NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE semestres (
  codigo       VARCHAR(10)  PRIMARY KEY,           -- 2026-I
  nombre       VARCHAR(30)  NOT NULL,
  fecha_inicio DATE NOT NULL,
  fecha_fin    DATE NOT NULL,
  activo       TINYINT(1)   NOT NULL DEFAULT 0,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_semestres_fechas CHECK (fecha_inicio < fecha_fin)
) ENGINE=InnoDB;
-- solo un semestre activo: índice único sobre (activo) filtrado — MariaDB no tiene índices parciales;
-- se garantiza con transacción al activar (desactivar anteriores) + CHECK (activo IN (0,1)).

CREATE TABLE conceptos_pago (
  codigo   VARCHAR(10)   PRIMARY KEY,              -- CP01
  nombre   VARCHAR(120)  NOT NULL,
  monto    DECIMAL(10,2) NOT NULL,
  tipo     VARCHAR(20)   NOT NULL,                 -- Matrícula|Mensual|Trámite|Otro
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_conceptos_monto CHECK (monto >= 0),
  CONSTRAINT chk_conceptos_tipo CHECK (tipo IN ('Matrícula','Mensual','Trámite','Otro'))
) ENGINE=InnoDB;

CREATE TABLE tipos_matricula (
  codigo  VARCHAR(10) PRIMARY KEY,                  -- TM1
  nombre  VARCHAR(60) NOT NULL,
  recargo DECIMAL(5,2) NOT NULL DEFAULT 0,         -- porcentaje
  creado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_tipos_recargo CHECK (recargo >= 0)
) ENGINE=InnoDB;

CREATE TABLE unidades_didacticas (
  codigo     VARCHAR(10)  PRIMARY KEY,              -- ADS01
  nombre     VARCHAR(150) NOT NULL,
  carrera    VARCHAR(10)  NOT NULL,
  ciclo      VARCHAR(10)  NOT NULL,
  creditos   INT          NOT NULL,
  estado     VARCHAR(20)  NOT NULL DEFAULT 'Activo',
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_ud_carrera FOREIGN KEY (carrera) REFERENCES carreras(codigo),
  CONSTRAINT fk_ud_ciclo   FOREIGN KEY (ciclo)   REFERENCES ciclos(codigo),
  CONSTRAINT chk_ud_creditos CHECK (creditos >= 0),
  CONSTRAINT chk_ud_estado CHECK (estado IN ('Activo','Inactivo'))
) ENGINE=InnoDB;

CREATE TABLE unidades_prerequisitos (              -- relación N:M preRequisitos[]
  unidad       VARCHAR(10) NOT NULL,
  prerequisito VARCHAR(10) NOT NULL,
  PRIMARY KEY (unidad, prerequisito),
  CONSTRAINT fk_up_unidad FOREIGN KEY (unidad)       REFERENCES unidades_didacticas(codigo) ON DELETE CASCADE,
  CONSTRAINT fk_up_prereq FOREIGN KEY (prerequisito) REFERENCES unidades_didacticas(codigo)
) ENGINE=InnoDB;

CREATE TABLE docentes (
  codigo       VARCHAR(20)  PRIMARY KEY,            -- D001
  usuario_cod  VARCHAR(20)  NULL,                   -- FK usuarios (login Docente)
  nombre       VARCHAR(80)  NOT NULL,
  apellido     VARCHAR(80)  NOT NULL,
  email        VARCHAR(120) NULL,
  telefono     VARCHAR(30)  NULL,
  especialidad VARCHAR(120) NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_docentes_usuario FOREIGN KEY (usuario_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  UNIQUE KEY uq_docentes_email (email)
) ENGINE=InnoDB;

-- ---------- estudiantes ----------
CREATE TABLE estudiantes (
  codigo             VARCHAR(20)  PRIMARY KEY,      -- E0001
  apellidos          VARCHAR(100) NOT NULL,
  nombres            VARCHAR(100) NOT NULL,
  dni                CHAR(8)      NOT NULL,
  fecha_nac          DATE         NOT NULL,
  sexo               CHAR(1)      NOT NULL,
  direccion          VARCHAR(255) NOT NULL,
  distrito           VARCHAR(100) NOT NULL,
  telefono           VARCHAR(30)  NULL,
  correo             VARCHAR(120) NULL,
  estado_civil       VARCHAR(20)  NULL,
  ocupacion          VARCHAR(100) NULL,
  foto_estado        VARCHAR(20)  NOT NULL DEFAULT 'Sin foto',   -- Sin foto|Pendiente|Aprobada|Rechazada
  motivo_rechazo_foto VARCHAR(255) NULL,
  reintentos_foto     INT NOT NULL DEFAULT 0,
  fecha_aprobacion_foto DATE NULL,
  creado             DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado        DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_estudiantes_dni (dni),
  CONSTRAINT chk_estudiantes_sexo CHECK (sexo IN ('M','F')),
  CONSTRAINT chk_estudiantes_fotoestado CHECK (foto_estado IN ('Sin foto','Pendiente','Aprobada','Rechazada')),
  CONSTRAINT chk_estudiantes_reintentos CHECK (reintentos_foto >= 0 AND reintentos_foto <= 3)
) ENGINE=InnoDB;
-- Foto física: tabla archivos (entidad='estudiantes', registro_id=codigo, tipo_documento='foto').

CREATE TABLE vacantes (
  codigo   VARCHAR(30) PRIMARY KEY,                 -- 2026-I-CEI-M
  semestre VARCHAR(10) NOT NULL,
  carrera  VARCHAR(10) NOT NULL,
  turno    VARCHAR(10) NOT NULL,
  total    INT NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_vacantes_sct (semestre, carrera, turno),
  CONSTRAINT fk_vacantes_semestre FOREIGN KEY (semestre) REFERENCES semestres(codigo),
  CONSTRAINT fk_vacantes_carrera  FOREIGN KEY (carrera)  REFERENCES carreras(codigo),
  CONSTRAINT fk_vacantes_turno    FOREIGN KEY (turno)    REFERENCES turnos(codigo),
  CONSTRAINT chk_vacantes_total CHECK (total >= 0)
) ENGINE=InnoDB;

-- ---------- matrículas ----------
CREATE TABLE matriculas (
  codigo              VARCHAR(20) PRIMARY KEY,       -- MAT-2026I-001
  semestre           VARCHAR(10) NOT NULL,
  estudiante         VARCHAR(20) NOT NULL,
  carrera            VARCHAR(10) NOT NULL,
  ciclo              VARCHAR(10) NOT NULL,
  turno              VARCHAR(10) NOT NULL,
  tipo               VARCHAR(30) NOT NULL,          -- Ordinaria|Extemporánea|...
  condicion          VARCHAR(40) NOT NULL,          -- Ingresante|Promovido|...
  estado             VARCHAR(20) NOT NULL,          -- En trámite|Matriculado|Reservada|Anulada
  etapa              VARCHAR(30) NULL,               -- Documentos pendientes|En validación|Matriculado
  voucher_ok         TINYINT(1) NOT NULL DEFAULT 0,
  foto_ok            TINYINT(1) NOT NULL DEFAULT 0,
  fecha_conformidad  DATE NULL,
  conformidad_por    VARCHAR(60) NULL,
  fecha              DATE NULL,
  observaciones_cursos VARCHAR(500) NULL,
  turno_origen       VARCHAR(10) NULL,
  creado             DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado        DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_matriculas_vigente (estudiante, semestre, estado),  -- ⚠ ver Tarea 4: regla de negocio, no constraint dura
  KEY idx_matriculas_semestre (semestre),
  KEY idx_matriculas_filtro (semestre, carrera, turno, estado),      -- para ocupadas()/nomina()
  CONSTRAINT fk_mat_semestre FOREIGN KEY (semestre) REFERENCES semestres(codigo),
  CONSTRAINT fk_mat_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_mat_carrera FOREIGN KEY (carrera) REFERENCES carreras(codigo),
  CONSTRAINT fk_mat_ciclo FOREIGN KEY (ciclo) REFERENCES ciclos(codigo),
  CONSTRAINT fk_mat_turno FOREIGN KEY (turno) REFERENCES turnos(codigo),
  CONSTRAINT chk_mat_estado CHECK (estado IN ('En trámite','Matriculado','Reservada','Anulada')),
  CONSTRAINT chk_mat_condicion CHECK (condicion IN ('Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado')),
  CONSTRAINT chk_mat_tipo CHECK (tipo IN ('Ordinaria','Extemporánea','Extraordinaria','Traslado Interno','Traslado Externo'))
) ENGINE=InnoDB;
-- UNIQUE(estudiante,semestre,estado) NO es la regla de negocio correcta (permitiría 2 "Anulada"... la regla real:
-- máx 1 matrícula no-Anulada por (estudiante,semestre)). Solución MySQL: (estudiante,semestre,estado) único + Estados
-- 'En trámite'/'Matriculado'/'Reservada' mutuamente excluyentes garantizado por lógica de la API + validación
-- transaccional. Alternativa experta: índice único funcional generado:
--   estado_vigente AS (IF(estado='Anulada', NULL, estado)) — usar en MariaDB: UNIQUE KEY uq_mat_vigente
--   (estudiante, semestre, estado_vigente) con columna generada STORED. ✅ Elegida (Tarea 4).

CREATE TABLE matricula_cursos (                     -- m.cursos[] (horarioDeEstudiante/evaluacionesDelEstudiante)
  matricula VARCHAR(20) NOT NULL,
  unidad    VARCHAR(10) NOT NULL,
  PRIMARY KEY (matricula, unidad),
  CONSTRAINT fk_mc_matricula FOREIGN KEY (matricula) REFERENCES matriculas(codigo) ON DELETE CASCADE,
  CONSTRAINT fk_mc_unidad   FOREIGN KEY (unidad)    REFERENCES unidades_didacticas(codigo)
) ENGINE=InnoDB;

-- ---------- pagos ----------
CREATE TABLE pagos (
  codigo            VARCHAR(20) PRIMARY KEY,         -- R0001
  estudiante        VARCHAR(20) NOT NULL,
  concepto          VARCHAR(10) NOT NULL,
  monto             DECIMAL(10,2) NOT NULL,
  fecha             DATE NOT NULL,
  semestre          VARCHAR(10) NOT NULL,
  tipo              VARCHAR(20) NOT NULL,
  voucher_estado    VARCHAR(20) NOT NULL DEFAULT 'Sin voucher',   -- Sin voucher|Pendiente|Aprobado|Rechazado
  motivo_rechazo    VARCHAR(255) NULL,
  fecha_validacion  DATE NULL,
  validado_por      VARCHAR(60) NULL,
  intentos          INT NOT NULL DEFAULT 0,
  creado            DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_pagos_estudiante_sem (estudiante, semestre, tipo),     -- pagoMatricula/tienePagoMatricula
  KEY idx_pagos_voucher_pend (voucher_estado),                   -- vouchersPendientes()
  CONSTRAINT fk_pagos_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_pagos_concepto   FOREIGN KEY (concepto)   REFERENCES conceptos_pago(codigo),
  CONSTRAINT fk_pagos_semestre   FOREIGN KEY (semestre)   REFERENCES semestres(codigo),
  CONSTRAINT chk_pagos_monto CHECK (monto >= 0.01),
  CONSTRAINT chk_pagos_tipo CHECK (tipo IN ('Matrícula','Mensual','Trámite','Otro')),
  CONSTRAINT chk_pagos_voucher CHECK (voucher_estado IN ('Sin voucher','Pendiente','Aprobado','Rechazado'))
) ENGINE=InnoDB;

-- ---------- trámites ----------
CREATE TABLE tramites (
  codigo           VARCHAR(20) PRIMARY KEY,          -- T0001
  tipo             VARCHAR(40) NOT NULL,
  estudiante       VARCHAR(20) NOT NULL,
  semestre         VARCHAR(10) NOT NULL,
  fecha_solicitud  DATE NOT NULL,
  estado           VARCHAR(30) NOT NULL DEFAULT 'Pendiente',     -- Pendiente|En proceso|Aprobado|Rechazado|Listo para recojo
  datos            JSON NULL,                         -- {turnoActual, turnoDeseado, carrera, ciclo, tipoEmision, detalle}
  resolucion       VARCHAR(500) NULL,
  fecha_resolucion DATE NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_tramites_estado (estado),
  KEY idx_tramites_estudiante (estudiante),
  CONSTRAINT fk_tramites_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_tramites_semestre   FOREIGN KEY (semestre)   REFERENCES semestres(codigo),
  CONSTRAINT chk_tramites_tipo CHECK (tipo IN ('Carné de Medio Pasaje','Cambio de Turno','Constancia de Matrícula','Duplicado de Carné')),
  CONSTRAINT chk_tramites_estado CHECK (estado IN ('Pendiente','En proceso','Aprobado','Rechazado','Listo para recojo'))
) ENGINE=InnoDB;

CREATE TABLE tramite_requisitos (                    -- t.requisitos[] (RequisitoDocs)
  tramite  VARCHAR(20) NOT NULL,
  indice   INT NOT NULL,                             -- orden del requisito
  nombre   VARCHAR(100) NOT NULL,
  entregado TINYINT(1) NOT NULL DEFAULT 0,
  validado TINYINT(1) NOT NULL DEFAULT 0,
  observacion VARCHAR(255) NULL,
  nombre_archivo VARCHAR(255) NULL,
  PRIMARY KEY (tramite, indice),
  CONSTRAINT fk_tramites_req FOREIGN KEY (tramite) REFERENCES tramites(codigo) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE carnes (
  codigo         VARCHAR(20) PRIMARY KEY,            -- CMP-2026I-001
  tramite        VARCHAR(20) NOT NULL,
  estudiante     VARCHAR(20) NOT NULL,
  semestre       VARCHAR(10) NOT NULL,
  tipo_emision   VARCHAR(20) NOT NULL,               -- Nueva|Renovación
  fecha_emision  DATE NOT NULL,
  vigencia_hasta DATE NOT NULL,
  estado         VARCHAR(20) NOT NULL,                -- Emitido|Entregado
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_carnes_tramite (tramite),             -- idempotencia de emisión (tramites.js:66-67)
  CONSTRAINT fk_carnes_tramite    FOREIGN KEY (tramite)    REFERENCES tramites(codigo),
  CONSTRAINT fk_carnes_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_carnes_semestre   FOREIGN KEY (semestre)   REFERENCES semestres(codigo),
  CONSTRAINT chk_carnes_emision CHECK (tipo_emision IN ('Nueva','Renovación')),
  CONSTRAINT chk_carnes_estado CHECK (estado IN ('Emitido','Entregado'))
) ENGINE=InnoDB;

-- ---------- académico ----------
CREATE TABLE horarios (
  codigo      VARCHAR(20) PRIMARY KEY,               -- H0001
  unidad      VARCHAR(10) NOT NULL,
  carrera     VARCHAR(10) NOT NULL,
  ciclo       VARCHAR(10) NOT NULL,
  turno       VARCHAR(10) NOT NULL,
  seccion     VARCHAR(10) NOT NULL,
  dia         VARCHAR(4)  NOT NULL,                   -- LU|MA|MI|JU|VI|SA
  hora_inicio TIME NOT NULL,
  hora_fin    TIME NOT NULL,
  aula        VARCHAR(60) NULL,
  docente     VARCHAR(20) NULL,                      -- D001
  cupo_total  INT NOT NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_horarios_ubic (carrera, ciclo, turno),     -- horarioDeEstudiante
  KEY idx_horarios_docente (docente),                -- cursosDelDocente
  KEY idx_horarios_unidad (unidad),
  CONSTRAINT fk_horarios_unidad  FOREIGN KEY (unidad)  REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_horarios_carrera FOREIGN KEY (carrera) REFERENCES carreras(codigo),
  CONSTRAINT fk_horarios_ciclo   FOREIGN KEY (ciclo)   REFERENCES ciclos(codigo),
  CONSTRAINT fk_horarios_turno   FOREIGN KEY (turno)   REFERENCES turnos(codigo),
  CONSTRAINT fk_horarios_docente FOREIGN KEY (docente) REFERENCES docentes(codigo),
  CONSTRAINT chk_horarios_dia CHECK (dia IN ('LU','MA','MI','JU','VI','SA')),
  CONSTRAINT chk_horarios_horas CHECK (hora_inicio < hora_fin),
  CONSTRAINT chk_horarios_cupo CHECK (cupo_total >= 1)
) ENGINE=InnoDB;

CREATE TABLE notas (
  codigo    VARCHAR(20) PRIMARY KEY,                 -- N0001
  estudiante VARCHAR(20) NOT NULL,
  unidad    VARCHAR(10) NOT NULL,
  semestre  VARCHAR(10) NOT NULL,
  nota      DECIMAL(4,2) NOT NULL,
  estado    VARCHAR(20) NOT NULL,                     -- Pendiente|Aprobado|Desaprobado
  veces     INT NOT NULL DEFAULT 1,
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_notas_estudiante_unidad_sem (estudiante, unidad, semestre),   -- upsert _upsertNota
  CONSTRAINT fk_notas_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_notas_unidad     FOREIGN KEY (unidad)     REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_notas_semestre   FOREIGN KEY (semestre)   REFERENCES semestres(codigo),
  CONSTRAINT chk_notas_rango CHECK (nota >= 0 AND nota <= 20),
  CONSTRAINT chk_notas_estado CHECK (estado IN ('Pendiente','Aprobado','Desaprobado')),
  CONSTRAINT chk_notas_veces CHECK (veces >= 1)
) ENGINE=InnoDB;

CREATE TABLE asistencias (
  codigo    VARCHAR(20) PRIMARY KEY,                  -- A0001
  estudiante VARCHAR(20) NOT NULL,
  unidad    VARCHAR(10) NOT NULL,
  semestre  VARCHAR(10) NOT NULL,
  fecha     DATE NOT NULL,
  estado    VARCHAR(20) NOT NULL,                    -- Presente|Ausente|Tardanza
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_asistencias_dia (estudiante, unidad, fecha),   -- 1 por día (confirmarAsistencia)
  KEY idx_asistencias_unidad_sem (unidad, semestre),
  CONSTRAINT fk_asistencias_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_asistencias_unidad     FOREIGN KEY (unidad)     REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fifo_asistencias_semestre FOREIGN KEY (semestre)   REFERENCES semestres(codigo),
  CONSTRAINT chk_asistencias_estado CHECK (estado IN ('Presente','Ausente','Tardanza'))
) ENGINE=InnoDB;

CREATE TABLE auto_asistencia_ventanas (
  codigo      VARCHAR(20) PRIMARY KEY,                -- V0001
  unidad      VARCHAR(10) NOT NULL,
  turno       VARCHAR(10) NOT NULL,
  fecha       DATE NOT NULL,
  hora_inicio TIME NOT NULL,
  hora_fin    TIME NOT NULL,
  activa      TINYINT(1) NOT NULL DEFAULT 1,
  creado_por  VARCHAR(60) NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_ventanas_activas (activa, fecha, unidad),
  CONSTRAINT fk_ventanas_unidad FOREIGN KEY (unidad) REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_ventanas_turno   FOREIGN KEY (turno)   REFERENCES turnos(codigo),
  CONSTRAINT chk_ventanas_horas CHECK (hora_inicio < hora_fin)
) ENGINE=InnoDB;

CREATE TABLE encuestas (
  codigo    VARCHAR(20) PRIMARY KEY,                 -- ENC01
  titulo    VARCHAR(200) NOT NULL,
  semestre  VARCHAR(10) NOT NULL,
  curso     VARCHAR(10) NOT NULL,                    -- ref unidades_didacticas
  docente   VARCHAR(20) NOT NULL,
  preguntas JSON NOT NULL,                           -- ["preg1", ...]
  activa    TINYINT(1) NOT NULL DEFAULT 1,
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_encuestas_activas (activa, semestre),
  CONSTRAINT fk_encuestas_semestre FOREIGN KEY (semestre) REFERENCES semestres(codigo),
  CONSTRAINT fk_encuestas_curso    FOREIGN KEY (curso)    REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_encuestas_docente  FOREIGN KEY (docente)  REFERENCES docentes(codigo)
) ENGINE=InnoDB;

CREATE TABLE encuestas_respuestas (
  codigo    VARCHAR(20) PRIMARY KEY,                 -- ER001
  encuesta  VARCHAR(20) NOT NULL,
  estudiante VARCHAR(20) NOT NULL,
  respuestas JSON NOT NULL,                          -- [1,4,5,3,2]
  fecha     DATE NOT NULL,
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_respuestas_encuesta_est (encuesta, estudiante),  -- "Ya respondiste esta encuesta"
  CONSTRAINT fk_respuestas_encuesta   FOREIGN KEY (encuesta)   REFERENCES encuestas(codigo) ON DELETE CASCADE,
  CONSTRAINT fk_respuestas_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo)
) ENGINE=InnoDB;

CREATE TABLE evaluaciones (
  codigo       VARCHAR(20) PRIMARY KEY,               -- EV0001
  unidad       VARCHAR(10) NOT NULL,
  semestre     VARCHAR(10) NOT NULL,
  tipo         VARCHAR(20) NOT NULL,                 -- Parcial 1|Parcial 2|Examen Final|Proyecto Final
  fecha        DATE NOT NULL,
  hora_inicio  TIME NULL,
  hora_fin     TIME NULL,
  peso         DECIMAL(5,2) NULL,
  observaciones VARCHAR(255) NULL,
  creado_por   VARCHAR(60) NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_evaluaciones_ust (unidad, semestre, tipo),      -- upsert guardarEvaluacion
  CONSTRAINT fk_evaluaciones_unidad   FOREIGN KEY (unidad)   REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_evaluaciones_semestre FOREIGN KEY (semestre) REFERENCES semestres(codigo),
  CONSTRAINT chk_evaluaciones_tipo CHECK (tipo IN ('Parcial 1','Parcial 2','Examen Final','Proyecto Final')),
  CONSTRAINT chk_evaluaciones_peso CHECK (peso IS NULL OR (peso >= 0 AND peso <= 100))
) ENGINE=InnoDB;

-- ---------- recursos ----------
CREATE TABLE silabos (
  codigo         VARCHAR(20) PRIMARY KEY,            -- SIL001
  curso          VARCHAR(10) NOT NULL,
  semestre       VARCHAR(10) NOT NULL,
  nombre_archivo VARCHAR(255) NULL,
  subido_por     VARCHAR(60) NULL,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_silabos_curso_sem (curso, semestre),             -- upsert subirSilabo
  CONSTRAINT fk_silabos_curso    FOREIGN KEY (curso)    REFERENCES unidades_didacticas(codigo),
  CONSTRAINT fk_silabos_semestre FOREIGN KEY (semestre) REFERENCES semestres(codigo)
) ENGINE=InnoDB;

CREATE TABLE cursos_externos (
  codigo      VARCHAR(20) PRIMARY KEY,               -- CE001
  nombre      VARCHAR(255) NOT NULL,
  entidad     VARCHAR(150) NOT NULL,
  url         VARCHAR(500) NOT NULL,
  categoria   VARCHAR(30)  NOT NULL,
  duracion    VARCHAR(60)  NULL,
  certificado TINYINT(1)   NOT NULL DEFAULT 0,
  activo      TINYINT(1)   NOT NULL DEFAULT 1,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT chk_cursos_cat CHECK (categoria IN ('Tecnología','Ofimática','Idiomas','Soft skills','Emprendimiento','Otro'))
) ENGINE=InnoDB;

CREATE TABLE certificados_externos (
  codigo         VARCHAR(20) PRIMARY KEY,            -- CX001
  estudiante     VARCHAR(20) NOT NULL,
  curso          VARCHAR(20) NOT NULL,               -- ref cursos_externos
  nombre_archivo VARCHAR(255) NULL,
  fecha_registro DATE NOT NULL,
  validado       TINYINT(1) NOT NULL DEFAULT 0,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_certificados_est_curso (estudiante, curso),      -- "Ya registraste un certificado"
  CONSTRAINT fk_cert_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes(codigo),
  CONSTRAINT fk_cert_curso      FOREIGN KEY (curso)      REFERENCES cursos_externos(codigo)
) ENGINE=InnoDB;

-- ---------- transversales ----------
CREATE TABLE archivos (                              -- TODOS los blobs (foto, voucher, silabo, certificado, requisito)
  id        BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  entidad   VARCHAR(30) NOT NULL,                    -- estudiantes|pagos|silabos|certificados_externos|tramite_requisitos
  registro  VARCHAR(20) NOT NULL,                    -- codigo del registro dueño
  tipo_documento VARCHAR(30) NOT NULL,               -- foto|voucher|silabo|certificado|requisito
  mime      VARCHAR(100) NOT NULL,
  tamano    INT UNSIGNED NOT NULL,                   -- bytes
  datos     MEDIUMBLOB NOT NULL,                     -- hasta 16MB (límite de negocio: 2.5MB)
  subido_por VARCHAR(60) NULL,
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_archivos_dueno (entidad, registro, tipo_documento)
) ENGINE=InnoDB;

CREATE TABLE notificaciones (
  id           BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  destinatario VARCHAR(60) NOT NULL,                 -- codigo estudiante O username usuario
  tipo         VARCHAR(60) NOT NULL,
  mensaje      VARCHAR(500) NOT NULL,
  leida        TINYINT(1) NOT NULL DEFAULT 0,
  email_simulado TINYINT(1) NOT NULL DEFAULT 1,
  fecha        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_notif_destinatario (destinatario, leida)
) ENGINE=InnoDB;

CREATE TABLE bitacora (
  id      BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  fecha   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  usuario VARCHAR(60) NOT NULL,
  rol     VARCHAR(20) NULL,
  accion  VARCHAR(120) NOT NULL,
  detalle VARCHAR(500) NULL,
  KEY idx_bitacora_fecha (fecha),
  KEY idx_bitacora_usuario (usuario)
) ENGINE=InnoDB;

-- ---------- secuencias de códigos (reemplaza Store.siguienteId) ----------
CREATE TABLE secuencias_codigo (
  entidad  VARCHAR(30) PRIMARY KEY,
  prefijo  VARCHAR(10) NOT NULL,
  ancho    INT NOT NULL DEFAULT 3,
  siguiente INT UNSIGNED NOT NULL DEFAULT 1
) INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
  ('matriculas','MAT-',3,1),('estudiantes','E',4,1),('pagos','R',4,1),('tramites','T',4,1),
  ('carnes','CMP-',3,1),('notas','N',4,1),('asistencias','A',4,1),('horarios','H',4,1),
  ('docentes','D',3,1),('encuestas','ENC',3,1),('encuestasRespuestas','ER',3,1),
  ('evaluaciones','EV',4,1),('silabos','SIL',3,1),('certificadosExternos','CX',3,1),
  ('cursosExternos','CE',3,1),('vacantes','2026-I-',3,1),('autoAsistenciaVentanas','V',4,1);
-- matriculas usa formato compuesto MAT-<semestre>-NNN: la API compone el prefijo con el semestre activo;
-- la tabla guarda por entidad el último sufijo usado (SELECT ... FOR UPDATE en la misma transacción del INSERT).

CREATE TABLE meta (
  clave  VARCHAR(50) PRIMARY KEY,
  valor  VARCHAR(255) NOT NULL
) ENGINE=InnoDB;                                     -- seed_version, schema_version

-- ---------- usuario MySQL dedicado (least privilege) ----------
CREATE USER IF NOT EXISTS 'gestion_app'@'localhost' IDENTIFIED BY 'GEST2026app';
GRANT SELECT, INSERT, UPDATE, DELETE ON gestion_estudiantes.* TO 'gestion_app'@'localhost';
-- admin solo para migraciones:
CREATE USER IF NOT EXISTS 'gestion_admin'@'localhost' IDENTIFIED BY 'GEST2026admin';
GRANT ALL PRIVILEGES ON gestion_estudiantes.* TO 'gestion_admin'@'localhost';
```

### B.3 Índices — justificación experta (cada índice nace de una query del sistema)

| Índice | Query que sirve (código actual) |
|---|---|
| `uq_estudiantes_dni (dni)` | validación DNI único + búsqueda por DNI en login-estudiante |
| `idx_matriculas_filtro (semestre,carrera,turno,estado)` | `ocupadas()` (matriculas.js:48-52) — la query más hot del sistema (validación de vacantes) |
| `idx_pagos_estudiante_sem (estudiante,semestre,tipo)` | `tienePagoMatricula` / `pagoMatricula` (pagos.js:10-14,41-45) |
| `idx_pagos_voucher_pend (voucher_estado)` | `vouchersPendientes()` bandeja Tesorería (pagos.js:114-116) |
| `uq_notas_...` / `uq_evaluaciones_ust` / `uq_silabos_curso_sem` | upserts del negocio (academico.js:49-64,327-351; recursos.js:20-37) |
| `uq_asistencias_dia (estudiante,unidad,fecha)` | "Ya registraste tu asistencia hoy" (academico.js:171-173) |
| `idx_horarios_docente (docente)` | `cursosDelDocente` (academico.js:28-32) — home del Docente |
| `uq_mat_vigente` (generada) | "ya tiene matrícula vigente" (matriculas.js:67-69,94-99) |
| `idx_tramites_estado` / `idx_encuestas_activas` | bandejas de Secretaría |
| `idx_notif_destinatario (destinatario,leida)` | `noLeidas()` (notificaciones.js:17) |

### B.4 Vistas SQL para los cálculos agregados del sistema (reemplazan loops JS)

```sql
-- Matrículas ocupadas por carrera/turno/semestre (ocupadas())
CREATE OR REPLACE VIEW vw_ocupadas AS
SELECT semestre, carrera, turno, COUNT(*) AS ocupadas
FROM matriculas WHERE estado = 'Matriculado'
GROUP BY semestre, carrera, turno;

-- % asistencia por curso (porcentajePorCurso)
CREATE OR REPLACE VIEW vw_asistencia_curso AS
SELECT a.estudiante, a.unidad, a.semestre,
  COUNT(*) AS total,
  SUM(a.estado IN ('Presente','Tardanza')) AS asistidas,
  ROUND(100 * SUM(a.estado IN ('Presente','Tardanza')) / COUNT(*)) AS porcentaje
FROM asistencias a GROUP BY a.estudiante, a.unidad, a.semestre;

-- Promedio ponderado por créditos (promedioPonderado) — por estudiante+semestre
CREATE OR REPLACE VIEW vw_promedio_ponderado AS
SELECT n.estudiante, n.semestre,
  ROUND(SUM(n.nota * u.creditos) / NULLIF(SUM(u.creditos),0), 2) AS promedio
FROM notas n JOIN unidades_didacticas u ON u.codigo = n.unidad
WHERE n.estado <> 'Pendiente'
GROUP BY n.estudiante, n.semestre;

-- Participación de encuestas (reporteDeEncuesta)
CREATE OR REPLACE VIEW vw_encuesta_participacion AS
SELECT e.codigo, e.curso, e.semestre,
  COUNT(er.codigo) AS respuestas,
  ROUND(100 * COUNT(er.codigo) / NULLIF((SELECT COUNT(*) FROM matricula_cursos mc
    JOIN matriculas m ON m.codigo = mc.matricula
    WHERE mc.unidad = e.curso AND m.semestre = e.semestre AND m.estado <> 'Anulada'),0)) AS participacion
FROM encuestas e LEFT JOIN encuestas_respuestas er ON er.encuesta = e.codigo
GROUP BY e.codigo, e.curso, desc: e.semestre;
```

### B.4b Corrección de vista (usar esta)
```sql
CREATE OR REPLACE VIEW vw_encuesta_participacion AS
SELECT e.codigo, e.curso, e.semestre,
  COUNT(er.codigo) AS respuestas,
  ROUND(100 * COUNT(er.codigo) / NULLIF((SELECT COUNT(*) FROM matricula_cursos mc
    JOIN matriculas m ON m.codigo = mc.matricula
    WHERE mc.unidad = e.curso AND m.semestre = e.semestre AND m.estado <> 'Anulada'),0)) AS participacion
FROM encuestas e
LEFT JOIN encuestas_respuestas er ON er.encuesta = e.codigo
GROUP BY e.codigo, e.curso, e.semestre;
```

### B.5 Estrategia de transacciones (reglas de negocio críticas)

1. **Conformidad de matrícula (consumo de vacante):** `START TRANSACTION; SELECT total FROM vacantes WHERE semestre=? AND carrera=? AND turno=? FOR UPDATE;` verificar `ocupadas < total` (o `SELECT COUNT(*) ... FOR UPDATE` en matriculas del filtro), UPDATE matrícula, COMMIT — evita sobrevender vacantes con usuarios concurrentes.
2. **Cambio de turno vía trámite:** transacción única: validar vacantes destino FOR UPDATE → UPDATE matriculas.turno → UPDATE tramites.estado.
3. **Generación de código:** `SELECT siguiente FROM secuencias_codigo WHERE entidad=? FOR UPDATE; UPDATE ... siguiente = siguiente+1` en la misma transacción del INSERT (sin gaps por rollback — aceptable, los códigos no necesitan ser gapless).
4. **Rehash on login:** SELECT usuario; if clave_hash LIKE 'h%' → verificar hashSimple legacy, y en el mismo request hacer UPDATE a password_hash.
5. **Activar semestre:** transacción: UPDATE semestres SET activo=0 WHERE activo=1; UPDATE semestre nuevo SET activo=1.

### B.6 Migración de claves (hashSimple → bcrypt)

- Los 5 usuarios demo tienen hashSimple(clave) en el seed. El migrador convierte: `password_hash(clave_plano, PASSWORD_DEFAULT)`.
- Para usuarios creados en localStorage tras el seed: mismo tratamiento en el migrador (el migrador lee localStorage del navegador, la clave original no está — por eso el login soporta ambos formatos: si clave_hash empieza con 'h', comparar hashSimple() y rehash on the fly; si es bcrypt, password_verify()).
- hashSimple() en PHP (djb2, ver esquema.js:364-368): `function hash_simple(string $s): string { $h = 5381; foreach (str_split($s) as $c) { $h = (($h << 5) + $h + ord($c)) & 0xFFFFFFFF; } return 'h'.base_convert($h, 10, 36); }` — nota: JS usa `>>> 0` que es módulo 2^32 sin signo; PHP & 0xFFFFFFFF replica exactamente.

### B.7 Config MariaDB local (ya activa) — ajustes recomendados

```ini
# /etc/my.cnf.d/server.cnf  [mysqld] (verificar y aplicar solo si difiere)
character-set-server = utf8mb4
collation-server = utf8mb4_unicode_ci
innodb_buffer_pool_size = 512M        # equipo personal, ajustar a RAM
max_allowed_packet = 64M               # MEDIUMBLOB de hasta 2.5MB + margen
```

---

## PARTE C — DISEÑO DE LA API PHP

### C.1 Estructura de archivos del backend

```
api/
├── .htaccess                  → ruteo a index.php (si Apache; con PHP built-in server usar router.php)
├── index.php                  → front controller + ruteo por método+path
├── router.php                 → router para `php -S` (sirve estáticos del raíz y /api/*)
.php
├── config/
│   └── config.php             → credenciales BD (fuera de git), constants (roles, estados, límites)
├── src/
│   ├── Database.php          → PDO singleton (charset utf8mb4, ERRMODE_EXCEPTION, fetch assoc)
│   ├── Auth.php              → login (legacy rehash), tokens, requiere_rol()
│   ├── Responder.php         → helpers JSON: ok(), error(), paginado()
│   ├── Validador.php         → ESQUEMA-driven (puerto del ESQUEMA JS a PHP)
│   ├── Codigos.php           → siguienteCodigo(entidad) con FOR UPDATE
│   ├── Bitacora.php / Notificaciones.php (servicios)
│   └── Tablas.php            → mapa entidad JS → tabla SQL (usuarios→usuarios, tiposMatricula→tipos_matricula, camelCase→snake_case)
├── handlers/                  → un archivo por dominio
│   ├── AuthHandler.php       → POST /login, /logout, GET /me
│   ├── CatalogosHandler.php  → CRUD de las 10 entidades catálogo + docentes
│   ├── EstudiantesHandler.php→ CRUD + foto workflow
│   ├── MatriculasHandler.php → flujo Cero Filas completo (iniciarTramite, subirVoucher, conformidad…)
│   ├── PagosHandler.php      → CRUD + vouchers
│   mapa: TramitesHandler.php → flujo estados + requisitos + carnes
│   ├── AcademicoHandler.php  → notas/asistencias/encuestas/evaluaciones
│   ├── RecursosHandler.php   → silabos/cursos/certificados
│   └── TransversalHandler.php→ bitácora, notificaciones, archivos, meta
└── sql/
    ├── 01_schema.sql         → Parte B.2
    ├── 02_views.sql          → Parte B.4b
             03_seed.sql          → catálogos + usuarios demo (contraseñas bcrypt)
    └── 04_migrar_demo.php    → script CLI: lee localStorage exportado (JSON) e inserta datos demo históricos
```

### C.2 Contrato API (JSON, misma forma que Store devuelve hoy)

Todas las respuestas: `{"ok": true, "registro": {...}} | {"ok": false, "errores": ["..."]}` — **idéntico al contrato del Store actual** para que la UI apenas cambie.

```
POST /api/login                  {usuario, clave} → {ok, usuario:{codigo,usuario,rol,nombre}, token}
POST /api/logout
GET  /api/me                     → sesión actual
GET  /api/{entidad}              → lista (filtros query params: semestre, estado, estudiante, q)
GET  /api/{entidad}/{codigo}     → registro con refs resueltas
POST /api/{entidad}              → insertar (validación ESQUEMA + reglas negocio)
PUT  /api/{entidad}/{codigo}     → actualizar
DELETE /api/{entidad}/{codigo}   → eliminar (con reglas: no eliminar trámite aprobado, etc.)
POST /api/estudiantes/{cod}/subir-foto        (multipart o dataURL) → workflow F2
POST /api/matriculas/{cod}/conformidad       → flujo F2 Paso 4 (transacción vacantes)
POST /api/pagos/{cod}/voucher                 → subir voucher (F3)
POST /api/pagos/{cod}/validar-voucher         → Tesorería
POST /api/tramites/{cod}/estado               → transición FLUJO (F4)
POST /api/tramites/{cod}/requisitos/{i}/subir | /validar
POST /api/academico/notas      → guardarNotas (batch del docente)
POST /api/academico/encuestas/{cod}/responder
POST /api/academico/asistencias/confirmar    → auto-asistencia (valida ventana activa)
GET  /api/archivos/{id}                       → sirve blob con Content-Type
GET  /api/reportes/nomina?semestre&carrera&ciclo&turno → nómina MINEDU
GET  /api/bitacora                            → bitácora (rol Admin/Sec)
```

**Autenticación por token:** header `Authorization: Bearer <token>`; tabla sesiones; expiración 8h; logout la borra. Roles verificados POR ENDPOINT con la misma matriz que `Sesion.esRol/puede*`.

### C.3 Adaptador frontend (mínima invasión)

Crear `js/datos/api.js` con las MISMAS firmas que Store: `Api.leer(entidad)`, `Api.obtener(entidad, id)`, `Api.insertar`, `Api.actualizar`, `Api.eliminar` — pero async (fetch). Estrategia:
- **Fase 1 (transición):** los métodos de negocio (Matriculas, Pagos...) cambian sus llamadas `Store.X` → `await Api.X`. Las vistas ya renderizan tras llamar al negocio; se agrega async/await en los onclick/render (mecánica, sin cambio de lógica).
- **Fase 2 (limpieza):** eliminar store.js/semillas.js/esquema.js del bundle (dejar esquema.js solo como referencia de validación cliente opcional).
- El token se guarda en localStorage `ia_token` (mismo patrón de ia_sesion actual).
- Los dataURL de archivos: la UI sigue enviando dataURL (ya lo hace) y la API lo decodifica a blob; los GET de archivos devuelven la URL `/api/archivos/{id}` o el dataURL según convenga para no romper `UI` render (fotos `<img src=data:...>`). Decisión: devolver dataURL en el registro (compat total) y endpoint directo para descargas.

## PARTE D — TAREAS DE IMPLEMENTACIÓN (TDD, bite-sized)

> Regla de commits: `git add -p` de los archivos de cada tarea; mensaje `feat(backend): ...`.

### Tarea 0 — Verificación del entorno (ya probada en este plan)
PHP 8.5.8 + pdo_mysql ✓, MariaDB 12.3 activa ✓, mysql CLI ✓. Sin composer (PHP puro, no hace falta).

### Tarea 1 — BD: crear esquema (schema.sql)
**Files:** Create `api/sql/01_schema.sql` (contenido = Parte B.2), Create `api/sql/02_views.sql` (B.4b), Create `api/sql/03_seed.sql`
**Steps:**
1. `mkdir -p api/sql api/config api/src api/handlers`
2. Escribir 01_schema.sql EXACTO como B.2 + columna generada de matrícula vigente:
   ```sql
   estado_vigente VARCHAR(20) GENERATED ALWAYS AS (IF(estado='Anulada', NULL, estado)) STORED,
   UNIQUE KEY uq_mat_vigente (estudiante, semestre, estado_vigente)
   ```
3. Escribir 02_views.sql (B.4b) y 03_seed.sql: carreras(3), turnos(2), ciclos(6), semestres(2026-I activo, 2026-II), conceptosPago(5), tiposMatricula(5), vacantes(6: 3 carreras×2 turnos), usuarios(5 con bcrypt: admin/admin123, secretaria/sec123, tesoreria/tes123, docente/doc123, 74296138/74296138), docentes(2), unidadesDidacticas(7), unidades_prerequisitos(ADS01←MAT01, PR02←ADS01), horarios(7), cursosExternos(8)
   - Claves bcrypt: generar con `php -r "echo password_hash('admin123', PASSWORD_DEFAULT), PHP_EOL;"` — NO hardcodear hashes inventados.
4. **Run:** `mariadb -u root < api/sql/01_schema.sql && mariadb -u root < api/sql/02_views.sql && mariadb -u root < api/sql/03_seed.sql`
5. **Verify:** `mariadb -u root gestion_estudiantes -e "SHOW TABLES; SELECT COUNT(*) FROM usuarios; SELECT codigo,usuario,rol FROM usuarios;"`
   Expected: 24 tables (22 + sesiones + archivos + secuencias_codigo + meta + unidades_prerequisitos + matricula_cursos = 28 total), usuarios=5.

### Tarea 2 — PHP: base (config, Database, Responder, Validador, Codigos)
**Files:** Create `api/config/config.php` (+ plantilla `config.php.example` para git, config real en .gitignore), `api/src/Database.php`, `api/src/Responder.php`, `api/src/Validador.php`, `api/src/Codigos.php`, `api/index.php` (front controller), `api/router.php`, `api/.htaccess`
**Steps:**
1. `config.php`: PDO dsn `mysql:host=localhost;dbname=gestion_estudiantes;charset=utf8mb4`, user gestion_app, clave (mismas del SQL Tarea 1), `date_default_timezone_set('America/Lima')`, límites (2.5MB voucher, 1.2MB foto, 3 reintentos foto).
2. `Database.php`: singleton PDO, `PDO::ATTR_ERRMODE => EXCEPTION`, `ATTR_EMULATE_PREPARES => false` (bloquea inyección), FETCH_ASSOC.
3. `Responder.php`: `ok($data)`, `error(array $errores, int $status=400)`, `denegado()`.
4. `Validador.php`: puerto del ESQUEMA JS → PHP: definición de entidades con campos (n, req, tipo, min/max, patron, opciones, pk) idéntica a esquema.js; métodos `validar(entidad, datos, idExcluir)` devolviendo `{ok, errores[]}` en el mismo orden de mensajes que el Store actual (ej. "Código es obligatorio", "El DNI ya está registrado"). Soporte refs (FK): verifica existencia en tabla referida (igual que hace el store implícitamente al listar).
5. `Codigos.php`: `siguienteCodigo(PDO $pdo, string $entidad, ?string $semestre)`: SELECT ... FOR UPDATE + UPDATE + composición `MAT-2026I-001` (semestre sin guion), `E0001`. Debe llamarse DENTRO de la transacción del insert.
6. Front controller `index.php`: parse PATH_INFO/query, método HTTP, dispatch a handlers, try/catch global → JSON error 500 con detalle en desarrollo.
7. `router.php` para `php -S localhost:8870 router.php` (dev server): sirven estáticos del proyecto (`/js/...`, `/css/...`, `index.html`) y `/api/*` → `api/index.php`.
8. **Verify:** `php -S localhost:8870 api/router.php &` luego `curl -s localhost:8870/api/ping` → `{"ok":true,"db":true}` (endpoint de prueba), `curl -s localhost:8870/` devuelve el index.html actual.
9. **Commit:** `feat(backend): base PHP + PDO + esquema MySQL`

### Tarea 3 — Auth (login bcrypt + rehash legacy + tokens)
**Files:** Create `api/src/Auth.php`, `api/handlers/AuthHandler.php`; Modify `api/index.php` (registrar ruta)
**Steps:**
1. `Auth.php`: `hash_simple()` (djb2 PHP, B.6), `entrar($usuario,$clave)`: SELECT por usuario → si clave_hash empieza 'h' → comparar hash_simple && UPDATE password_hash (rehash on login) → else password_verify. Crear token bin2hex(random_bytes(32)), INSERT sesiones (expira +8h), INSERT bitacora 'Iniciar sesión'.
2. `AuthHandler`: POST /login {usuario, clave} → {ok, usuario, token}; POST /logout (borra sesión+bitácora); GET /me.
3. `requiere_rol(['Administrador','Secretaría'])` helper — matriz de permisos EXACTA de autenticacion.js:38-44 (puedeEditarMatriculas, puedeGestionarTramites, puedeRegistrarPagos) + validación voucher (Admin/Tes).
4. **Test con curl (TDD):**
   - `curl -s -X POST localhost:8870/api/login -d '{"usuario":"admin","clave":"admin123"}' -H 'Content-Type: application/json'` → `{ok:true, token}` 
   - `curl ... -d '{"usuario":"admin","clave":"MAL"}'` → `{ok:false, errores:["Usuario o contraseña incorrectos"]}`
   - `curl ... '{"usuario":"74296138","clave":"74296138"}'` → ok (estudiante)
   - login con usuario 'inactivo' → error "Usuario inactivo" (crear un usuario inactivo en seed para probar)
   - GET /api/me con token válido → datos usuario; sin token → 401.
   - Rehash: loguear 2 veces → segunda vez clave_hash ya no empieza con 'h' (verificar en BD `SELECT LEFT(clave_hash,1) FROM usuarios WHERE usuario='admin'`).
5. **Commit:** `feat(backend): auth bcrypt + tokens + rehash legacy`

### Tarea 4 — CRUD genérico + reglas de negocio catálogos
**Files:** Create `api/handlers/CatalogosHandler.php`, `api/src/Tablas.php`; tests en `api/tests/test_catalogos.php` (CLI con curl o file_get_contents)
**Steps:**
1. `Tablas.php`: mapa entidad→tabla (usuarios→usuarios, tiposMatricula→tipos_matricula, cursosExternos→cursos_externos, unidadesDidacticas→unidades_didacticas...) + mapa campos camelCase→snake_case (fechaNac→fecha_nac, voucherOk→voucher_ok, preRequisitos→tabla N:M).
2. GET/POST/PUT/DELETE `/api/{entidad}` para las 10 catálogo + docentes, con Validador y permisos (solo Admin/Sec gestionan catálogos, salvo: semestres solo Admin; horarios/vacantes Admin+Sec).
3. Casos especiales:
   - `unidadesDidacticas.preRequisitos` → sincronizar tabla N:M en la misma transacción (DELETE+INSERT).
   - `semestres PUT` activo=1 → transacción desactivar el resto (B.5.5).
   - `carreras` con código mayúsculas (mayus:true en esquema) — normalizar en Validador.
4. **Tests curl:** GET /api/carreras → 3 registros; POST /api/carreras {'codigo':'enf','nombre':'Enfermería'} → error por mayúscula o insertado como 'ENF'; POST duplicado código → "El código CEI ya existe"; PUT /api/semestres/2026-II {...,activo:1} → verificar solo 1 activo: `SELECT codigo FROM semestres WHERE activo=1` → 2026-II; volver a activar 2026-I.
5. **Commit:** `feat(backend): CRUD catálogos + semestre único activo`

### Tarea 5 — Estudiantes + foto workflow
**Files:** Create `api/handlers/EstudiantesHandler.php`
**Steps:**
1. GET lista con búsqueda `?q=` (apellidos+nombres+dni+codigo LIKE) — igual vista estudiantes.js:9.
2. POST/PUT con Validador (DNI 8 dígitos regex, fechaNac DATE, sexo M/F, fotoEstado enum).
3. `POST /api/estudiantes/{cod}/subir-foto` {dataURL}: valida PNG/JPG, ≤1.2MB, reintentos<3 (si Rechazada y ≥3 → error exacto "Ha agotado los 3 intentos..."), decodifica base64 → INSERT/UPDATE archivos + UPDATE estudiantes.foto_estado='Pendiente', reintentos+1, limpia fechaAprobacion (workflow F2 3a). Bitácora "Subir foto".
4. `GET /api/estudiantes/{cod}/foto` → dataURL (para el frontend, compat UI) desde archivos.
5. `POST /api/estudiantes/{cod}/aprobar-foto` / `rechazar-foto` {motivo}: rol Sec/Admin; solo si Pendiente; aprobar → fotoEstado=Aprobada, fechaAprobacion=hoy, sincroniza matriculas.foto_ok=true del trámite activo (semestre activo) + notificación. Rechazar → motivo obligatorio + notifica (workflow F2 3d y estudiantes.js:31-78).
6. `GET /api/estudiantes/fotos-pendientes` → bandeja.
7. **Tests curl:** subir foto dataURL pequeña PNG (generar con base64 de 1x1) → ok, foto_estado=Pendiente, archivos tiene 1 fila; aprobar con token secretaria → matrícula en trámite del estudiante E0004 (seedear trámite) con foto_ok=1; rechazar sin motivo → error "Indique el motivo del rechazo"; 4ª subida tras 3 rechazos → "agotado los 3 intentos".
8. **Commit:** `feat(backend): estudiantes + workflow foto`

### Tarea 6 — Pagos + vouchers (Tesorería)
**Files:** Create `api/handlers/PagosHandler.php`
**Steps:**
1. GET /api/pagos (filtros estudiante, semestre, tipo, voucherEstado); POST/PUT/DELETE con permisos puedeRegistrarPagos (Admin/Sec/Tes); código R#### auto por Codigos.php.
2. `POST /api/pagos/{cod}/voucher` {dataURL}: valida PNG/JPG/PDF ≤2.5MB (regex del pagos.js:53-56), upsert del pago de matrícula del estudiante en semestre activo (si existe pagoMatricula → UPDATE con intentos+1, sino INSERT tipo Matrícula concepto CP01 monto del concepto), voucher_estado=Pendiente, bitácora "Subir voucher", avanza matrícula en trámite a etapa 'En validación' + notifica (F3, pagos.js:50-83).
3. `POST /api/pagos/{cod}/validar-voucher` {aprobar, motivo}: rol Admin/Tes; solo si Pendiente; rechazo exige motivo; set voucher_estado, fecha_validacion, validado_por; sincroniza matriculas.voucher_ok del trámite; notifica al estudiante con mensajes EXACTOS de pagos.js:105-108.
4. `GET /api/pagos/vouchers-pendientes` → bandeja Tesorería.
5. **Tests curl:** subir voucher PNG a estudiante con trámite → pago creado voucher_estado=Pendiente + matrícula etapa=En validación; validar con tesoreria → voucher_ok=1 en matrícula, voucher_estado=Aprobado; rechazo sin motivo → error exacto; validar 2 veces → "El voucher ya fue validado (Aprobado)".
6. **Commit:** `feat(backend): pagos + workflow voucher`

### Tarea 6b — Bitácora + notificaciones (transversal)
**Files:** Create `api/src/Bitacora.php`, `api/src/Notificaciones.php`, `api/handlers/TransversalHandler.php`
**Steps:**
1. Bitacora::registrar($accion, $detalle) — usado por TODOS los handlers (mismas 30+ acciones: "Registrar matrícula", "Iniciar trámite de matrícula", "Conformidad final de matrícula", "Subir voucher", "Aprobar voucher", ...).
2. Notificaciones::crear($destinatario, $tipo, $mensaje) — llamadas exactas de cada flujo.
3. GET /api/bitacora (Admin/Sec), GET /api/notificaciones (por sesión: destinatario=codigo estudiante o username), POST /api/notificaciones/{id}/leer.
4. **Test:** completar flujo matrícula (Tarea 7) y verificar notificaciones generadas en cada paso.
5. **Commit:** `feat(backend): bitácora + notificaciones`

### Tarea 7 — Matrículas: flujo Cero Filas completo
**Files:** Create `api/handlers/MatriculasHandler.php`
**Steps:**
1. GET /api/matriculas (filtros semestre/estado/estudiante/carrera/turno); GET /api/matriculas/{cod} (con estudiante JOIN).
2. `POST /api/matriculas` → `Matriculas.registrar` portado: validarPrecondiciones (estudiante existe, semestre existe, tienePagoMatricula), regla vigente (uq_mat_vigente + SELECT), vacantes al estado Matriculado, código `MAT-{sem}-NNN` por Codigos, bitácora. Roles: puedeEditarMatriculas (Admin/Sec).
3. `POST /api/matriculas/iniciar-tramite` {estudiante, carrera, ciclo, turno, tipo, condicion, observacionesCursos} → matriculas.js:90-119: semestre activo, sin matrícula no-Anulada existente, estado En trámite etapa Documentos pendientes, sin consumo de vacante. Rol: Estudiante (o Sec).
4. `POST /api/matriculas/{cod}/conformidad` → darConformidad (matriculas.js:130-148): rol Sec/Admin; estado En trámite; voucher_ok && foto_ok; **TRANSACCIÓN vacantes** (B.5.1: SELECT COUNT(*) matriculas WHERE sem/carrera/turno AND estado='Matriculado' FOR UPDATE comparado con vacantes.total); set Matriculado+Matriculado(etapa), fecha_conformidad, conformidad_por; notificación "Matrícula finalizada" (mensaje exacto).
5. `POST /api/matriculas/{cod}/reservar` / `anular` / PUT general (actualizar con validación de vacante al pasar a Matriculado, matriculas.js:161-178).
6. `GET /api/matriculas/proponer?estudiante=E0001` → {ciclo, condicion, tipo, turno, carrera} (matriculas.js:30-40).
7. `GET /api/matriculas/restantes?semestre&carrera&turno` → vacantes restantes (para UI en vivo).
8. `GET /api/reportes/nomina?...` → nomina MINEDU (JOIN estudiantes, ORDER BY apellidos+nombres collation es) + ficha/carné endpoints de documentos.js.
9. **Tests curl (flujo E2E del sistema):** con tokens de cada rol:
   - login 74296138 → iniciar-tramite E0001 CEI C1 M → MAT-2026I-00N estado En trámite
   - subir voucher → tesorería valida → subir foto → secretaria aprueba → secretaria da conformidad → estado Matriculado, consumió vacante (restantes baja de 30 a 29)
   - repetir iniciar-tramite mismo estudiante → error "Ya tiene un trámite o matrícula..."
   - conformidad sin voucherOk → "faltan documentos aprobados"
   - vacantes: setear vacante CEI-M total=1 (PUT catálogos), matricular 2 → segundo falla "No hay vacantes disponibles..."
   - anular y re-matricular → ok.
10. **Commit:** `feat(backend): matrículas flujo Cero Filas + transacción vacantes`

### Tarea 8 — Trámites + requisitos + carnés
**Files:** Create `api/handlers/TramitesHandler.php`
**Steps:**
1. GET /api/tramites (filtros estudiante/estado/tipo); POST → registrar (tramites.js:7-40): validar por tipo (Cambio de Turno: turnos distintos + vacantes destino; Carné: matrícula vigente + tipoEmisión Nueva/Renovación según yaTiene), requisitos inicializados por REQUISITOS_TRAMITE (INSERT tramite_requisitos), semestre activo default.
2. `POST /api/tramites/{cod}/estado` {estado, resolucion} → actualizarEstado con matriz FLUJO EXACTA (tramites.js:48) + efectos: Cambio de Turno aprobado → transacción cambia matrícula.turno + turno_origen; Carné aprobado → INSERT carnes idempotente (uq_carnes_tramite) con vigencia=semestre.fecha_fin, bitácora "Emitir carné de medio pasaje".
3. `POST /api/tramites/{cod}/requisitos/{indice}/subir` {dataURL, tipoArchivo, nombreArchivo}: solo Pendiente/En proceso; "Copia de DNI" solo PDF (requisitoDocs.js:24-30); guarda archivo + entregado=1, validado=0, notifica "Requisito recibido".
4. `POST /api/tramites/{cod}/requisitos/{indice}/validar` {ok, observacion}: entregado requerido; set validado + observacion; notifica.
5. DELETE /api/tramites/{cod}: no aprobados; carné → eliminar carnes asociado (tramites.js:92-95).
6. **Tests curl:** crear Cambio de Turno E0003 N→M (ya hay semilla T0003 pendiente) → aprobar → matrícula de E0003 tiene turno M y turno_origen N; crear Carné sin matrícula vigente (E0005 seed rechazado) → error exacto; subir requisito "Copia de DNI" como PNG → error "debe ser un archivo PDF"; aprobar carné → carnes 1 fila + trámite Aprobado → "Listo para recojo"; DELETE trámite aprobado → "No se puede eliminar un trámite aprobado".
7. **Commit:** `feat(backend): trámites + requisitos + carnés`

### Tarea 9 — Académico: notas, asistencias, encuestas, evaluaciones
**Files:** Create `api/handlers/AcademicoHandler.php`
**Steps:1..** (comprimir aquí, detalle en implementación)
1. GET /api/academico/cursos-docente (token Docente) → cursosDelDocente + cupo (JOIN horarios+docentes+unidades, matriculados por unidad).
2. `POST /api/academico/notas` {unidad, notas:[{estudiante,nota,veces}]} → batch docente: upsert UNIQUE, estado auto ≥10.5 Aprobado, bitácora.
3. GET /api/academico/notas-estudiante (token Estudiante) → notasDelPeriodo con bloqueo: EXISTS encuestas activas sin responder (semestre activo) → {bloqueado:true, filas:[]} (academico.js:277-285); récord histórico, avance curricular (LEFT JOIN plan vs notas), promedio (vw_promedio_ponderado).
4. Asistencias: `POST /api/academico/asistencias` (manual docente: reemplaza la del día si existe — DELETE+INSERT transaccional), `POST /api/academico/asistencias/confirmar` (estudiante: ventana activa hoy/hora, UNIQUE día), ventanas abrir/cerrar (docente), GET % por curso (vw_asistencia_curso).
5. Encuestas: GET activas para estudiante (pendientesDe), POST responder (UNIQUE encuesta+estudiante, count respuestas=preguntas), GET reporte docente (promedios por pregunta + participación vw_encuesta_participacion).
6. Evaluaciones: GET por curso+semestre, POST upsert (UNIDAD+semestre+tipo), DELETE. `GET /api/academico/evaluaciones-estudiante` → del estudiante matriculado (vía matricula_cursos o carrera/ciclo/turno fallback).
7. Horario estudiante: GET /api/academico/horario (matrícula.cursos vía matricula_cursos, fallback carrera/ciclo/turno — academico.js:257-274).
8. **Tests curl (rol docente):** login docente → GET cursos → 2 cursos (H0001/H0002 ADS01, H0007 CON01); POST notas E0001 ADS01 nota 15 → Aprobado; nota 9 → Desaprobado; GET notas-estudiante E0001 con encuesta ENC01 activa sin responder → bloqueado:true; responder encuesta → desbloqueado y aparece la nota; confirmar asistencia sin ventana → error; abrir ventana → confirmar → ok, 2ª vez → "Ya registraste tu asistencia hoy"; programar evaluación Parcial 1 EV fecha → ok, 2ª vez mismo tipo → upsert (1 fila).
9. **Commit:** `feat(backend): académico (notas/asistencias/encuestas/evaluaciones)`

### Tarea 10 — Recursos + reportes + archivos
**Files:** Create `api/handlers/RecursosHandler.php`, `api/handlers/ReportesHandler.php`
**Steps:**
1. Sílabos: GET por curso, POST subir (PDF, upsert curso+semestre), DELETE. Archivo a tabla archivos.
2. Cursos externos CRUD (Admin/Sec) + GET activos.
3. Certificados externos: POST registrar (estudiante, PDF, 1 por curso UNIQUE), POST validar (Sec), GET lista del estudiante.
4. Reportes: GET /api/reportes/nomina (JOIN + ORDER BY es), resumen dashboard por rol (conteos: matriculas por estado, pagos pendientes de validación, trámites por estado, fotos pendientes, etc. — igual dashboard.js).
5. GET /api/archivos/{id} → header Content-Type + blob; GET /api/archivos/{id}/dataurl → dataURL (compat UI).
6. **Tests:** subir silabo PDF → GET → PDF válido; registrar certificado 2 veces → "Ya registraste un certificado para este curso"; validar → validado=1; nomina 2026-I CEI C1 M → 1 fila E0001 "Espinoza..." alfabético.
7. **Commit:** `feat(backend): recursos + reportes + archivos`

### Tarea 11 — Frontend: adaptador Api + migración de vistas (Fase 1)
**Files:** Create `js/datos/api.js`; Modify: TODOS los js/negocio/*.js (Store→Api), js/app.js, js/ui/router.js, js/ui/vistas/*.js (async), index.html (cargar api.js antes de store.js... o reemplazar), tests/pruebas-logicas.js
**Steps:**
1. `api.js`: clase Api con fetch wrapper: token en localStorage 'ia_token', métodos leer/obtener/insertar/actualizar/eliminar/buscar(entidad, filtros) → mismos nombres y contrato del Store; `leer` hace fetch con cache de sesión por entidad+filtros (para no romper los `.filter()` encadenados en las vistas, Api.leer devuelve Promesa → las vistas usan `const listas = await Api.leer(...)`).
2. **Migración por módulo (orden para no romper nada):**
   a. `Sesion` (autenticacion.js): entrar → POST /api/login (guarda token+usuario), registrarAccion → lo hace el backend en cada endpoint (quitar duplicado frontend), restaurar → GET /api/me con ia_token.
   b. `Pagos.semestreActivo` → GET /api/semestres?activo=1 (cache corto).
   c. Matriculas/Pagos/Tramites/EstudiantesNegocio/Academico/Recursos → reemplazo de Store.X por await Api.X + llamadas a endpoints específicos para workflows (subir-foto, voucher, conformidad, estado trámite...).
   d. Vistas: `render(cont)` → `async render(cont)` (router.js ya llama sin await — envolver en Promise en Router.renderizar); los onclick pasan a async.
   Este paso es mecánico pero extenso: plan de sub-tareas por vista (dashboard → login → catalogos → estudiantes → matriculas → bandejas → tramites → pagos → academica → recursos → reportes → bitacora → docente).
3. Los dataURLs de archivos: los GET devuelven dataURL (compat) — fotos/vouchers/sílabos siguen funcionando idéntico en <img> y <a href>.
4. **Verify:** `php -S localhost:8870 router.php` + abrir http://localhost:8870 → login con admin/admin123 → todos los menús renderizan datos de la BD (verificar con F12 Network: sin errores 4xx/5xx, requests a /api/*).
5. **E2E manual con las credenciales:** cada rol: admin (todo), secretaria (flujos F2 conformidad, F4), tesoreria (F3), 74296138 (portal estudiante completo), docente (F5). Verificar con localStorage limpio (`Store.vaciarTodo` ya no debe afectar).
6. **Commit:** `feat(frontend): adaptador API — migración a backend PHP+MySQL`
7. **Sub-tarea 11b — tests/pruebas-logicas.js:** portar los tests de lógica pura a los handlers (tests/pruebas-logicas.js:17-30 ya importa archivos js/negocio — adaptar el array `archivos` para los módulos nuevos o excluir los que dependen de fetch si corren en Node).

### Tarea 12 — Migración de datos localStorage → MySQL
**Files:** Create `api/sql/04_migrar_demo.php` (CLI), `api/sql/export_localstorage.html`
**Steps:**
1. `export_localstorage.html`: página standalone que carga js/datos/*.js, lee TODAS las claves `ia_*` de localStorage y las descarga como JSON (botón "Exportar datos" → download gestionest1-dump.json). El usuario la abre 1 vez en su navegador actual para preservar sus datos reales.
2. `04_migrar_demo.php`: CLI `php 04_migrar_demo.php dump.json`:
   - Parsea el dump, mapea entidades (camelCase→snake) y hace INSERTs en orden de FK (catálogos→usuarios→estudiantes→matriculas→pagos→tramites+carnes→académico→recursos→notificaciones→bitacora), decodifica dataURLs→archivos, convierte claves hashSimple→bcrypt (B.6), sincroniza secuencias_codigo.siguiente = max+1 por entidad.
   - Idempotente: si ya hay matrículas, pregunta / flag --force.
3. **Verify:** exportar del navegador real → ejecutar → `SELECT COUNT(*) FROM matriculas` == longitud de la lista exportada; login con usuario del dump funciona.
4. **Commit:** `feat(backend): migrador localStorage→MySQL`

### Tarea 13 — Endurecimiento y validación final
1. **SQL review experto (per skill mysql-patterns):** EXPLAIN de las 5 queries hot (ocupadas, vouchersPendientes, notasDelPeriodo, cursosDelDocente, nomina) — todas deben usar índice (type=ref, no ALL). Verificar SHOW TABLE STATUS, row count estimados razonables.
2. Seguridad: `ATTR_EMULATE_PREPARES=false` en todo; validar Content-Type JSON en POST; rate limit simple de login (sleep+fail counter por usuario en sesiones o tabla intentos_login); CORS no necesario (mismo origen) — si se abre a LAN, restrinigir en router.
3. `php -l` sobre todos los archivos; smoke test completo con curl de todos los endpoints (script `api/tests/smoke.sh`).
4. Re-indexar el proyecto con codebase-memory (`index_repository` MCP) para el grafo actualizado.
5. **Verify final:** correr E2E completo de los 5 roles + smoke.sh 100% verde + EXPLAIN sin full scans.
6. **Commit:** `chore: endurecimiento backend`

## PARTE E — VERIFICACIÓN GLOBAL (criterios de aceptación)

1. **Login 5 roles funciona contra MySQL** (admin/secretaria/tesoreria/docente/74296138 con claves actuales).
2. **Flujo Cero Filas E2E:** estudiante inicia trámite → sube voucher → tesorería valida → sube foto → secretaría aprueba → secretaría conformidad → Matriculado + vacante consumida + notificaciones en cada paso + bitácora completa.
3. **Flujo trámites E2E:** cambio de turno con validación de vacantes + carné con requisitos PDF + idempotencia de emisión.
4. **Académico:** notas con bloqueo por encuestas, auto-asistencia con ventana, evaluaciones upsert, promedio ponderado correcto (E0001 2025-II: (16×3+15×3+11×2+10×2)/10 = 14.0).
5. **Datos migrados:** los registros del navegador actual (si el usuario exporta) presentes en MySQL; secuencias al día (siguiente MAT correcto).
6. **Sin regresión UI:** mismo aspecto, mismos mensajes de error, mismos códigos visibles (E0001, MAT-2026I-001...).
7. **EXPLAIN de queries hot usa índices; sin SELECT *;** prepared statements en el 100% de queries.
100% verificado con curl + navegador (php -S localhost:8870) + mariadb CLI.

## PARTE F — RIESGOS Y TRADEOFFS

- **Cambio de storage** puede romper vistas con render síncrono (router llama V.render sin await) → mitigado con async render + Router.renderizar con await.
- **UTF-8 y acentos** en roles ('Secretaría', 'Tesorería') — BD utf8mb4_unicode_ci obligatorio (ya en el DDL), strings PHP utf-8 nativo.
- **BLOB en BD** vs filesystem: elegido BD por simplicidad (un solo sistema de backup); el tamaño demo es pequeño; si crece → mover a disco con ruta (fácil: tabla archivos ya abstraída).
- **PHP built-in server** es single-thread-ish para dev — para "producción" local sugerir `php -S 127.0.0.1:8870 -t . router.php` o Apache/nginx+php-fpm (fuera de scope del plan).
- **CHECKs MariaDB** se aplican desde 10.2+ (12.3 OK).
- **Vista SQL `vw_encuesta_participacion`** con subconsulta correlacionada puede ser lenta con muchos datos — demo OK; en producción materializar.
- **Índice único (estudiante,semestre,estado_vigente)** usa columna generada — si MariaDB versión vieja no soporta GENERATED, fallback a lógica transaccional (ya presente).

## PARTE G — ARCHIVOS QUE CAMBIARÁN

**Crear:** api/ (30 archivos: index.php, router.php, config/, src/ 8, handlers/ 9, sql/ 4, tests/), js/datos/api.js, api/sql/export_localstorage.html
**Modificar:** js/app.js, js/ui/router.js, js/ui/vistas/*.js (13 vistas async), js/negocio/*.js (9 módulos Store→Api), index.html (incluye api.js), tests/pruebas-logicas.js (array archivos), .gitignore (api/config/config.php, dumps)
**Eliminar (al final, Fase 2):** js/datos/store.js, js/datos/semillas.js (el ESQUEMA de js/datos/esquema.js se conserva en Validador.php)
