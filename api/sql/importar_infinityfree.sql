-- ============================================================================
-- GESTIÓN ESTUDIANTIL — IMPORT ÚNICO PARA INFINITYFREE
-- (01_schema.sql + 02_views.sql + 03_seed.sql combinados y adaptados)
--
-- CÓMO IMPORTARLO:
--   1. Entra a phpMyAdmin desde el panel de InfinityFree (VistaPanel).
--   2. Haz CLIC en el nombre de tu base de datos: if0_42851120_gestion_estudiantes
--      (¡importante! primero selecciona la BD, no importes sin seleccionar).
--   3. Pestaña "Import" → "Choose File" → selecciona este archivo → "Import".
--   4. Verifica: 34 tablas (en phpMyAdmin, columna Type = TABLE).
--
-- IMPORTANTE sobre vistas: InfinityFree deniega CREATE VIEW (#1142) en hosting
-- gratuito. Este archivo NO crea las vistas (vw_ocupadas, vw_asistencia_curso,
-- vw_promedio_ponderado, vw_encuesta_participacion): sus consultas quedaron
-- inline en api/handlers/AcademicoHandler.php. En tu servidor local sí puedes
-- usar 02_views.sql normalmente.
--
-- Re-ejecutable: puedes importar este archivo N veces (hace DROP + recreate).
--
-- Cambios respecto a los archivos originales:
--   - Sin CREATE DATABASE (InfinityFree no permite crear BDs por SQL).
--   - Sin USE (la BD destino se selecciona en phpMyAdmin).
--   - Sin CREATE USER / GRANT (no permitido en hosting compartido).
--   - Sin CREATE VIEW (no permitido en InfinityFree; queries inline en PHP).
--   - Con DROP TABLE IF EXISTS antes de cada CREATE (import repetible).
--   - Compatible MySQL 8+ / MariaDB 10.2+.
-- ============================================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

DROP VIEW IF EXISTS vw_ocupadas, vw_asistencia_curso, vw_promedio_ponderado, vw_encuesta_participacion;

-- ---------------------------------------------------------------------------
-- SEGURIDAD: usuarios y sesiones
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS usuarios;
CREATE TABLE usuarios (
  codigo      VARCHAR(20)  NOT NULL,                        -- U001
  usuario     VARCHAR(60)  NOT NULL,
  clave_hash  VARCHAR(255) NOT NULL,                         -- password_hash() bcrypt (legacy: h<base36>)
  rol         VARCHAR(20)  NOT NULL,                         -- Administrador|Secretaría|Tesorería|Estudiante|Docente
  nombre      VARCHAR(120) NOT NULL,
  estado      VARCHAR(20)  NOT NULL DEFAULT 'Activo',
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_usuarios_usuario (usuario),
  CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente')),
  CONSTRAINT chk_usuarios_estado CHECK (estado IN ('Activo','Inactivo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS sesiones;
CREATE TABLE sesiones (
  token       CHAR(64)    NOT NULL,                          -- bin2hex(random_bytes(32))
  usuario_cod VARCHAR(20) NOT NULL,
  creado      DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expira      DATETIME    NOT NULL,
  PRIMARY KEY (token),
  KEY idx_sesiones_usuario (usuario_cod),
  CONSTRAINT fk_sesiones_usuario FOREIGN KEY (usuario_cod) REFERENCES usuarios (codigo) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- CATÁLOGOS
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS carreras;
CREATE TABLE carreras (
  codigo      VARCHAR(10)  NOT NULL,                        -- CEI
  nombre      VARCHAR(120) NOT NULL,
  descripcion VARCHAR(255) NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS turnos;
CREATE TABLE turnos (
  codigo   VARCHAR(10) NOT NULL,                            -- M / N
  nombre   VARCHAR(60) NOT NULL,
  horario  VARCHAR(60) NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS ciclos;
CREATE TABLE ciclos (
  codigo   VARCHAR(10) NOT NULL,                            -- C1..C6
  nombre   VARCHAR(60) NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS semestres;
CREATE TABLE semestres (
  codigo       VARCHAR(10) NOT NULL,                         -- 2026-I
  nombre       VARCHAR(30) NOT NULL,
  fecha_inicio DATE NOT NULL,
  fecha_fin    DATE NOT NULL,
  activo       TINYINT(1) NOT NULL DEFAULT 0,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_semestres_fechas CHECK (fecha_inicio < fecha_fin)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS conceptos_pago;
CREATE TABLE conceptos_pago (
  codigo   VARCHAR(10)   NOT NULL,                          -- CP01
  nombre   VARCHAR(120)  NOT NULL,
  monto    DECIMAL(10,2) NOT NULL,
  tipo     VARCHAR(20)   NOT NULL,                           -- Matrícula|Mensual|Trámite|Otro
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_conceptos_monto CHECK (monto >= 0),
  CONSTRAINT chk_conceptos_tipo CHECK (tipo IN ('Matrícula','Mensual','Trámite','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS tipos_matricula;
CREATE TABLE tipos_matricula (
  codigo  VARCHAR(10)   NOT NULL,                            -- TM1
  nombre  VARCHAR(60)   NOT NULL,
  recargo DECIMAL(5,2) NOT NULL DEFAULT 0,
  creado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_tipos_recargo CHECK (recargo >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS docentes;
CREATE TABLE docentes (
  codigo       VARCHAR(20)  NOT NULL,                        -- D001
  usuario_cod  VARCHAR(20)  NULL,                           -- FK usuarios (login Docente)
  nombre       VARCHAR(80)  NOT NULL,
  apellido     VARCHAR(80)  NOT NULL,
  email        VARCHAR(120) NULL,
  telefono     VARCHAR(30)  NULL,
  especialidad VARCHAR(120) NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_docentes_email (email),
  CONSTRAINT fk_docentes_usuario FOREIGN KEY (usuario_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS unidades_didacticas;
CREATE TABLE unidades_didacticas (
  codigo     VARCHAR(10)  NOT NULL,                          -- ADS01
  nombre     VARCHAR(150) NOT NULL,
  carrera    VARCHAR(10)  NOT NULL,
  ciclo      VARCHAR(10)  NOT NULL,
  creditos   INT          NOT NULL,
  estado     VARCHAR(20)  NOT NULL DEFAULT 'Activo',
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT fk_ud_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT fk_ud_ciclo   FOREIGN KEY (ciclo)   REFERENCES ciclos (codigo),
  CONSTRAINT chk_ud_creditos CHECK (creditos >= 0),
  CONSTRAINT chk_ud_estado CHECK (estado IN ('Activo','Inactivo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS unidades_prerequisitos;
CREATE TABLE unidades_prerequisitos (                        -- N:M preRequisitos[]
  unidad       VARCHAR(10) NOT NULL,
  prerequisito VARCHAR(10) NOT NULL,
  PRIMARY KEY (unidad, prerequisito),
  CONSTRAINT fk_up_unidad FOREIGN KEY (unidad)       REFERENCES unidades_didacticas (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_up_prereq FOREIGN KEY (prerequisito) REFERENCES unidades_didacticas (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- ESTUDIANTES
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS estudiantes;
CREATE TABLE estudiantes (
  codigo               VARCHAR(20)  NOT NULL,                -- E0001
  apellidos            VARCHAR(100) NOT NULL,
  nombres              VARCHAR(100) NOT NULL,
  dni                  CHAR(8)      NOT NULL,
  fecha_nac            DATE         NOT NULL,
  sexo                 CHAR(1)      NOT NULL,
  direccion            VARCHAR(255) NOT NULL,
  distrito             VARCHAR(100) NOT NULL,
  telefono             VARCHAR(30)  NULL,
  correo               VARCHAR(120) NULL,
  estado_civil         VARCHAR(20)  NULL,
  ocupacion            VARCHAR(100) NULL,
  foto_estado          VARCHAR(20)  NOT NULL DEFAULT 'Sin foto',  -- Sin foto|Pendiente|Aprobada|Rechazada
  motivo_rechazo_foto  VARCHAR(255) NULL,
  reintentos_foto      INT NOT NULL DEFAULT 0,
  fecha_aprobacion_foto DATE NULL,
  creado               DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_estudiantes_dni (dni),
  CONSTRAINT chk_estudiantes_sexo CHECK (sexo IN ('M','F')),
  CONSTRAINT chk_estudiantes_fotoestado CHECK (foto_estado IN ('Sin foto','Pendiente','Aprobada','Rechazada')),
  CONSTRAINT chk_estudiantes_reintentos CHECK (reintentos_foto >= 0 AND reintentos_foto <= 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS vacantes;
CREATE TABLE vacantes (
  codigo   VARCHAR(30) NOT NULL,                             -- 2026-I-CEI-M
  semestre VARCHAR(10) NOT NULL,
  carrera  VARCHAR(10) NOT NULL,
  turno    VARCHAR(10) NOT NULL,
  total    INT NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_vacantes_sct (semestre, carrera, turno),
  CONSTRAINT fk_vacantes_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT fk_vacantes_carrera  FOREIGN KEY (carrera)  REFERENCES carreras (codigo),
  CONSTRAINT fk_vacantes_turno    FOREIGN KEY (turno)    REFERENCES turnos (codigo),
  CONSTRAINT chk_vacantes_total CHECK (total >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- MATRÍCULAS
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS matriculas;
CREATE TABLE matriculas (
  codigo              VARCHAR(20) NOT NULL,                  -- MAT-2026I-001
  semestre            VARCHAR(10) NOT NULL,
  estudiante          VARCHAR(20) NOT NULL,
  carrera             VARCHAR(10) NOT NULL,
  ciclo               VARCHAR(10) NOT NULL,
  turno               VARCHAR(10) NOT NULL,
  tipo                VARCHAR(10) NOT NULL,
  condicion           VARCHAR(40) NOT NULL,
  estado              VARCHAR(20) NOT NULL,
  etapa               VARCHAR(30) NULL,
  voucher_ok          TINYINT(1)   NOT NULL DEFAULT 0,
  foto_ok             TINYINT(1)   NOT NULL DEFAULT 0,
  fecha_conformidad   DATE NULL,
  conformidad_por     VARCHAR(60)  NULL,
  fecha               DATE NULL,
  observaciones_cursos VARCHAR(500) NULL,
  turno_origen        VARCHAR(10)  NULL,
  estado_vigente      VARCHAR(20) GENERATED ALWAYS AS (IF(estado = 'Anulada', NULL, estado)) STORED,
  creado              DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_mat_vigente (estudiante, semestre, estado_vigente),   -- máx 1 matrícula no-anulada por est+sem (cubre FK estudiante)
  KEY idx_matriculas_filtro (semestre, carrera, turno, estado),
  CONSTRAINT fk_mat_semestre  FOREIGN KEY (semestre)  REFERENCES semestres (codigo),
  CONSTRAINT fk_mat_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_mat_carrera   FOREIGN KEY (carrera)   REFERENCES carreras (codigo),
  CONSTRAINT fk_mat_ciclo     FOREIGN KEY (ciclo)      REFERENCES ciclos (codigo),
  CONSTRAINT fk_mat_turno     FOREIGN KEY (turno)      REFERENCES turnos (codigo),
  CONSTRAINT fk_mat_tipo      FOREIGN KEY (tipo)       REFERENCES tipos_matricula (codigo),
  CONSTRAINT chk_mat_estado    CHECK (estado IN ('En trámite','Matriculado','Reservada','Anulada')),
  CONSTRAINT chk_mat_condicion CHECK (condicion IN ('Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS matricula_cursos;
CREATE TABLE matricula_cursos (                              -- m.cursos[]
  matricula VARCHAR(20) NOT NULL,
  unidad    VARCHAR(10) NOT NULL,
  PRIMARY KEY (matricula, unidad),
  KEY idx_mc_unidad (unidad),
  CONSTRAINT fk_mc_matricula FOREIGN KEY (matricula) REFERENCES matriculas (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_mc_unidad    FOREIGN KEY (unidad)    REFERENCES unidades_didacticas (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- PAGOS
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS pagos;
CREATE TABLE pagos (
  codigo            VARCHAR(20)   NOT NULL,                  -- R0001
  estudiante        VARCHAR(20)   NOT NULL,
  concepto          VARCHAR(10)   NOT NULL,
  monto             DECIMAL(10,2) NOT NULL,
  fecha             DATE NOT NULL,
  semestre          VARCHAR(10)   NOT NULL,
  tipo              VARCHAR(20)   NOT NULL,
  voucher_estado    VARCHAR(20)   NOT NULL DEFAULT 'Sin voucher',
  motivo_rechazo    VARCHAR(255)  NULL,
  fecha_validacion  DATE NULL,
  validado_por      VARCHAR(60)   NULL,
  intentos          INT NOT NULL DEFAULT 0,
  creado            DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_pagos_estudiante_sem (estudiante, semestre, tipo),
  KEY idx_pagos_voucher_pend (voucher_estado),
  CONSTRAINT fk_pagos_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_pagos_concepto   FOREIGN KEY (concepto)   REFERENCES conceptos_pago (codigo),
  CONSTRAINT fk_pagos_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT chk_pagos_monto   CHECK (monto >= 0.01),
  CONSTRAINT chk_pagos_tipo    CHECK (tipo IN ('Matrícula','Mensual','Trámite','Otro')),
  CONSTRAINT chk_pagos_voucher CHECK (voucher_estado IN ('Sin voucher','Pendiente','Aprobado','Rechazado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- TRÁMITES
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS tramites;
CREATE TABLE tramites (
  codigo           VARCHAR(20)  NOT NULL,                    -- T0001
  tipo             VARCHAR(40)  NOT NULL,
  estudiante       VARCHAR(20)  NOT NULL,
  semestre         VARCHAR(10)  NOT NULL,
  fecha_solicitud  DATE NOT NULL,
  estado           VARCHAR(30)  NOT NULL DEFAULT 'Pendiente',
  datos            JSON NULL,                                 -- {turnoActual, turnoDeseado, carrera, ciclo, tipoEmision, detalle}
  resolucion       VARCHAR(500) NULL,
  fecha_resolucion DATE NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_tramites_estado (estado),
  KEY idx_tramites_estudiante (estudiante),
  CONSTRAINT fk_tramites_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_tramites_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT chk_tramites_tipo   CHECK (tipo IN ('Carné de Medio Pasaje','Cambio de Turno','Constancia de Matrícula','Duplicado de Carné')),
  CONSTRAINT chk_tramites_estado CHECK (estado IN ('Pendiente','En proceso','Aprobado','Rechazado','Listo para recojo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS tramite_requisitos;
CREATE TABLE tramite_requisitos (                            -- t.requisitos[] (RequisitoDocs)
  tramite        VARCHAR(20) NOT NULL,
  indice         INT NOT NULL,
  nombre         VARCHAR(100) NOT NULL,
  entregado      TINYINT(1) NOT NULL DEFAULT 0,
  validado       TINYINT(1) NOT NULL DEFAULT 0,
  observacion    VARCHAR(255) NULL,
  nombre_archivo VARCHAR(255) NULL,
  PRIMARY KEY (tramite, indice),
  CONSTRAINT fk_tramites_req FOREIGN KEY (tramite) REFERENCES tramites (codigo) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS carnes;
CREATE TABLE carnes (
  codigo         VARCHAR(20) NOT NULL,                       -- CMP-2026I-001
  tramite        VARCHAR(20) NOT NULL,
  estudiante     VARCHAR(20) NOT NULL,
  semestre       VARCHAR(10) NOT NULL,
  tipo_emision   VARCHAR(20) NOT NULL,
  fecha_emision  DATE NOT NULL,
  vigencia_hasta DATE NOT NULL,
  estado         VARCHAR(20) NOT NULL,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_carnes_tramite (tramite),                     -- idempotencia de emisión
  CONSTRAINT fk_carnes_tramite    FOREIGN KEY (tramite)    REFERENCES tramites (codigo),
  CONSTRAINT fk_carnes_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_carnes_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT chk_carnes_emision CHECK (tipo_emision IN ('Nueva','Renovación')),
  CONSTRAINT chk_carnes_estado  CHECK (estado IN ('Emitido','Entregado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- ACADÉMICO
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS horarios;
CREATE TABLE horarios (
  codigo      VARCHAR(20) NOT NULL,                          -- H0001
  unidad      VARCHAR(10) NOT NULL,
  carrera     VARCHAR(10) NOT NULL,
  ciclo       VARCHAR(10) NOT NULL,
  turno       VARCHAR(10) NOT NULL,
  seccion     VARCHAR(10) NOT NULL,
  dia         VARCHAR(4)  NOT NULL,                           -- LU|MA|MI|JU|VI|SA
  hora_inicio TIME NOT NULL,
  hora_fin    TIME NOT NULL,
  aula        VARCHAR(60) NULL,
  docente     VARCHAR(20) NULL,                               -- D001
  cupo_total  INT NOT NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_horarios_ubic (carrera, ciclo, turno),
  KEY idx_horarios_docente (docente),
  KEY idx_horarios_unidad (unidad),
  CONSTRAINT fk_horarios_unidad  FOREIGN KEY (unidad)  REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_horarios_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT fk_horarios_ciclo   FOREIGN KEY (ciclo)   REFERENCES ciclos (codigo),
  CONSTRAINT fk_horarios_turno   FOREIGN KEY (turno)   REFERENCES turnos (codigo),
  CONSTRAINT fk_horarios_docente FOREIGN KEY (docente) REFERENCES docentes (codigo),
  CONSTRAINT chk_horarios_dia   CHECK (dia IN ('LU','MA','MI','JU','VI','SA')),
  CONSTRAINT chk_horarios_horas CHECK (hora_inicio < hora_fin),
  CONSTRAINT chk_horarios_cupo  CHECK (cupo_total >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS notas;
CREATE TABLE notas (
  codigo     VARCHAR(20)   NOT NULL,                          -- N0001
  estudiante VARCHAR(20)   NOT NULL,
  unidad     VARCHAR(10)   NOT NULL,
  semestre   VARCHAR(10)   NOT NULL,
  nota       DECIMAL(4,2) NOT NULL,
  estado     VARCHAR(20)   NOT NULL,                          -- Pendiente|Aprobado|Desaprobado
  veces      INT NOT NULL DEFAULT 1,
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_notas_estudiante_unidad_sem (estudiante, unidad, semestre),
  KEY idx_notas_estudiante_sem (estudiante, semestre),
  CONSTRAINT fk_notas_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_notas_unidad     FOREIGN KEY (unidad)     REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_notas_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT chk_notas_rango  CHECK (nota >= 0 AND nota <= 20),
  CONSTRAINT chk_notas_estado CHECK (estado IN ('Pendiente','Aprobado','Desaprobado')),
  CONSTRAINT chk_notas_veces   CHECK (veces >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS asistencias;
CREATE TABLE asistencias (
  codigo     VARCHAR(20) NOT NULL,                            -- A0001
  estudiante VARCHAR(20) NOT NULL,
  unidad     VARCHAR(10) NOT NULL,
  semestre   VARCHAR(10) NOT NULL,
  fecha      DATE NOT NULL,
  estado     VARCHAR(20) NOT NULL,                            -- Presente|Ausente|Tardanza
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_asistencias_dia (estudiante, unidad, fecha),  -- 1 registro por día
  KEY idx_asistencias_unidad_sem (unidad, semestre),
  CONSTRAINT fk_asistencias_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_asistencias_unidad     FOREIGN KEY (unidad)     REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_asistencias_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT chk_asistencias_estado CHECK (estado IN ('Presente','Ausente','Tardanza'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS auto_asistencia_ventanas;
CREATE TABLE auto_asistencia_ventanas (
  codigo      VARCHAR(20) NOT NULL,                           -- V0001
  unidad      VARCHAR(10) NOT NULL,
  turno       VARCHAR(10) NOT NULL,
  fecha       DATE NOT NULL,
  hora_inicio TIME NOT NULL,
  hora_fin    TIME NOT NULL,
  activa      TINYINT(1) NOT NULL DEFAULT 1,
  creado_por  VARCHAR(60) NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_ventanas_activas (activa, fecha, unidad),
  CONSTRAINT fk_ventanas_unidad FOREIGN KEY (unidad) REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_ventanas_turno   FOREIGN KEY (turno)   REFERENCES turnos (codigo),
  CONSTRAINT chk_ventanas_horas CHECK (hora_inicio < hora_fin)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS encuestas;
CREATE TABLE encuestas (
  codigo    VARCHAR(20)  NOT NULL,                             -- ENC01
  titulo    VARCHAR(200) NOT NULL,
  semestre  VARCHAR(10)  NOT NULL,
  curso     VARCHAR(10)  NOT NULL,
  docente   VARCHAR(20)  NOT NULL,
  preguntas JSON NOT NULL,
  activa    TINYINT(1)  NOT NULL DEFAULT 1,
  creado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_encuestas_activas (activa, semestre),
  CONSTRAINT fk_encuestas_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT fk_encuestas_curso    FOREIGN KEY (curso)    REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_encuestas_docente  FOREIGN KEY (docente)  REFERENCES docentes (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS encuestas_respuestas;
CREATE TABLE encuestas_respuestas (
  codigo     VARCHAR(20) NOT NULL,                             -- ER001
  encuesta   VARCHAR(20) NOT NULL,
  estudiante VARCHAR(20) NOT NULL,
  respuestas JSON NOT NULL,
  fecha      DATE NOT NULL,
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_respuestas_encuesta_est (encuesta, estudiante),
  CONSTRAINT fk_respuestas_encuesta   FOREIGN KEY (encuesta)   REFERENCES encuestas (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_respuestas_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS evaluaciones;
CREATE TABLE evaluaciones (
  codigo       VARCHAR(20)   NOT NULL,                         -- EV0001
  unidad       VARCHAR(10)   NOT NULL,
  semestre     VARCHAR(10)   NOT NULL,
  tipo         VARCHAR(20)   NOT NULL,                          -- Parcial 1|Parcial 2|Examen Final|Proyecto Final
  fecha        DATE NOT NULL,
  hora_inicio  TIME NULL,
  hora_fin     TIME NULL,
  peso         DECIMAL(5,2) NULL,
  observaciones VARCHAR(255) NULL,
  creado_por   VARCHAR(60)  NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_evaluaciones_ust (unidad, semestre, tipo),
  CONSTRAINT fk_evaluaciones_unidad   FOREIGN KEY (unidad)   REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_evaluaciones_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT chk_evaluaciones_tipo CHECK (tipo IN ('Parcial 1','Parcial 2','Examen Final','Proyecto Final')),
  CONSTRAINT chk_evaluaciones_peso CHECK (peso IS NULL OR (peso >= 0 AND peso <= 100))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- RECURSOS
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS silabos;
CREATE TABLE silabos (
  codigo         VARCHAR(20) NOT NULL,                         -- SIL001
  curso          VARCHAR(10) NOT NULL,
  semestre       VARCHAR(10) NOT NULL,
  nombre_archivo VARCHAR(255) NULL,
  subido_por     VARCHAR(60)  NULL,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_silabos_curso_sem (curso, semestre),
  CONSTRAINT fk_silabos_curso    FOREIGN KEY (curso)    REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_silabos_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS cursos_externos;
CREATE TABLE cursos_externos (
  codigo      VARCHAR(20)  NOT NULL,                           -- CE001
  nombre      VARCHAR(255) NOT NULL,
  entidad     VARCHAR(150) NOT NULL,
  url         VARCHAR(500) NOT NULL,
  categoria   VARCHAR(30)  NOT NULL,
  duracion    VARCHAR(60)  NULL,
  certificado TINYINT(1)   NOT NULL DEFAULT 0,
  activo      TINYINT(1)   NOT NULL DEFAULT 1,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_cursos_cat CHECK (categoria IN ('Tecnología','Ofimática','Idiomas','Soft skills','Emprendimiento','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS certificados_externos;
CREATE TABLE certificados_externos (
  codigo         VARCHAR(20) NOT NULL,                         -- CX001
  estudiante     VARCHAR(20) NOT NULL,
  curso          VARCHAR(20) NOT NULL,
  nombre_archivo VARCHAR(255) NULL,
  fecha_registro DATE NOT NULL,
  validado       TINYINT(1) NOT NULL DEFAULT 0,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_certificados_est_curso (estudiante, curso),
  CONSTRAINT fk_cert_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_cert_curso      FOREIGN KEY (curso)      REFERENCES cursos_externos (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- TRANSVERSALES
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS archivos;
CREATE TABLE archivos (                                       -- TODOS los blobs: foto, voucher, silabo, certificado, requisito
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  entidad         VARCHAR(30) NOT NULL,                         -- estudiantes|pagos|silabos|certificados_externos|tramite_requisitos
  registro        VARCHAR(20) NOT NULL,
  tipo_documento  VARCHAR(30) NOT NULL,                        -- foto|voucher|silabo|certificado|requisito
  mime            VARCHAR(100) NOT NULL,
  tamano          INT UNSIGNED NOT NULL,
  datos           MEDIUMBLOB NOT NULL,
  subido_por      VARCHAR(60) NULL,
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_archivos_dueno (entidad, registro, tipo_documento)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS notificaciones;
CREATE TABLE notificaciones (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  destinatario   VARCHAR(60) NOT NULL,                         -- código estudiante O username
  tipo           VARCHAR(60) NOT NULL,
  mensaje        VARCHAR(500) NOT NULL,
  leida          TINYINT(1) NOT NULL DEFAULT 0,
  email_simulado TINYINT(1) NOT NULL DEFAULT 1,
  fecha          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_notif_destinatario (destinatario, leida)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS avisos_destinatarios;
DROP TABLE IF EXISTS avisos;

CREATE TABLE avisos (
  codigo            VARCHAR(20) NOT NULL,
  titulo            VARCHAR(150) NOT NULL,
  mensaje           VARCHAR(1000) NOT NULL,
  categoria         VARCHAR(20) NOT NULL DEFAULT 'Informativo',
  rol_destino       VARCHAR(20) NULL,
  vigencia_hasta    DATE NULL,
  remitente_cod     VARCHAR(20) NOT NULL,
  creado            DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_avisos_remitente (remitente_cod),
  CONSTRAINT fk_avisos_remitente FOREIGN KEY (remitente_cod) REFERENCES usuarios (codigo),
  CONSTRAINT chk_avisos_categoria CHECK (categoria IN ('Informativo','Urgente','Fechas','Académico','Pagos','Prácticas')),
  CONSTRAINT chk_avisos_roldestino CHECK (rol_destino IS NULL OR rol_destino IN
    ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante','Egresado'))
) COMMENT='Buzón de Secretaría Académica: 1 aviso + fan-out a avisos_destinatarios (leída individual)' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE avisos_destinatarios (
  aviso             VARCHAR(20) NOT NULL,
  destinatario_cod  VARCHAR(20) NOT NULL,
  leida             TINYINT(1) NOT NULL DEFAULT 0,
  leida_en          DATETIME NULL,
  PRIMARY KEY (aviso, destinatario_cod),
  KEY idx_buzon (destinatario_cod, leida),
  CONSTRAINT fk_ad_aviso FOREIGN KEY (aviso) REFERENCES avisos (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_ad_destinatario FOREIGN KEY (destinatario_cod) REFERENCES usuarios (codigo) ON DELETE CASCADE
) COMMENT='Fan-out del buzón: entrega individual por usuario con leída individual' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS bitacora;
CREATE TABLE bitacora (
  id      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  fecha   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  usuario VARCHAR(60) NOT NULL,
  rol     VARCHAR(20) NULL,
  accion  VARCHAR(120) NOT NULL,
  detalle VARCHAR(500) NULL,
  PRIMARY KEY (id),
  KEY idx_bitacora_fecha (fecha),
  KEY idx_bitacora_usuario (usuario)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- SECUENCIAS DE CÓDIGOS (reemplaza Store.siguienteId)
-- ---------------------------------------------------------------------------

DROP TABLE IF EXISTS secuencias_codigo;
CREATE TABLE secuencias_codigo (
  entidad   VARCHAR(30) NOT NULL,
  prefijo   VARCHAR(10) NOT NULL,
  ancho     INT NOT NULL DEFAULT 3,
  siguiente INT UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (entidad)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

DROP TABLE IF EXISTS meta;
CREATE TABLE meta (
  clave  VARCHAR(50) NOT NULL,
  valor  VARCHAR(255) NOT NULL,
  PRIMARY KEY (clave)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- NOTA: las 4 vistas (vw_ocupadas, vw_asistencia_curso, vw_promedio_ponderado,
-- vw_encuesta_participacion) NO se crean aquí: InfinityFree deniega CREATE VIEW
-- (#1142). Sus consultas están inline en api/handlers/AcademicoHandler.php.

SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------------
-- SEED — catálogos + usuarios demo + datos de demostración
-- Credenciales: admin/admin123 secretaria/sec123 tesoreria/tes123
--               docente/doc123 74296138/74296138
-- ---------------------------------------------------------------------------

-- Re-ejecutable: limpia datos de un seed previo (FK-safe: desactiva checks durante el truncate)
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE bitacora; TRUNCATE TABLE notificaciones; TRUNCATE TABLE archivos;
TRUNCATE TABLE certificados_externos; TRUNCATE TABLE cursos_externos; TRUNCATE TABLE silabos;
TRUNCATE TABLE evaluaciones; TRUNCATE TABLE encuestas_respuestas; TRUNCATE TABLE encuestas;
TRUNCATE TABLE auto_asistencia_ventanas; TRUNCATE TABLE asistencias; TRUNCATE TABLE notas;
TRUNCATE TABLE carnes; TRUNCATE TABLE tramite_requisitos; TRUNCATE TABLE tramites;
TRUNCATE TABLE pagos; TRUNCATE TABLE matricula_cursos; TRUNCATE TABLE matriculas;
TRUNCATE TABLE vacantes; TRUNCATE TABLE estudiantes; TRUNCATE TABLE unidades_prerequisitos;
TRUNCATE TABLE unidades_didacticas; TRUNCATE TABLE horarios; TRUNCATE TABLE docentes;
TRUNCATE TABLE tipos_matricula; TRUNCATE TABLE conceptos_pago; TRUNCATE TABLE semestres;
TRUNCATE TABLE ciclos; TRUNCATE TABLE turnos; TRUNCATE TABLE carreras;
TRUNCATE TABLE secuencias_codigo; TRUNCATE TABLE meta; TRUNCATE TABLE sesiones;
TRUNCATE TABLE usuarios;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- usuarios (bcrypt) ----------
INSERT INTO usuarios (codigo, usuario, clave_hash, rol, nombre, estado) VALUES
('U001','admin',      '$2y$12$PjsqPfxJvw9B8tlzO6Sxs.03vfHslRhHW36z02FWT5kXKNfXrWAk.','Administrador','Carlos Ramírez Soto','Activo'),
('U002','secretaria', '$2y$12$7C5v5qUWFjaijLZGWIlIUuqMwZyXPpoF3S5M4yaqsFQ3Y5txb5Bxu','Secretaría',   'Lucía Fernández Rojas','Activo'),
('U003','tesoreria',  '$2y$12$HUI2cMjNmcwJc3sqYPvnI.q15n8nONtBM8o1gUDmxTXR5/Wvf7K/2','Tesorería',    'Marta Quispe Alanoca','Activo'),
('U004','74296138',   '$2y$12$ymET3IOXZ6so4JHx4HBYS.PPSg6zoSGCkBliev3IEDxc9nnEQmRpu','Estudiante',   'Carlos Ismael Espinoza','Activo'),
('U005','docente',    '$2y$12$Dbww0dgEUBB0xPQBYv99ZOTaR048z82jUVDfKT1ayZ4/jLShvCqcq','Docente',      'Roberto Quispe Mamani','Activo');

-- ---------- catálogos ----------
INSERT INTO carreras (codigo, nombre, descripcion) VALUES
('CEI','Computación e Informática','Carrera tecnológica de sistemas y software'),
('CON','Contabilidad','Carrera de contabilidad y finanzas'),
('ADM','Administración de Empresas','Carrera de gestión y negocios');

INSERT INTO turnos (codigo, nombre, horario) VALUES
('M','Mañana','08:00 - 12:30'),
('N','Noche','18:00 - 22:30');

INSERT INTO ciclos (codigo, nombre) VALUES
('C1','1° ciclo'),('C2','2° ciclo'),('C3','3° ciclo'),
('C4','4° ciclo'),('C5','5° ciclo'),('C6','6° ciclo');

INSERT INTO semestres (codigo, nombre, fecha_inicio, fecha_fin, activo) VALUES
('2025-II','2025 - II','2025-09-15','2026-03-06',0),
('2026-I','2026 - I','2026-04-06','2026-08-28',1),
('2026-II','2026 - II','2026-09-14','2027-02-05',0);

INSERT INTO conceptos_pago (codigo, nombre, monto, tipo) VALUES
('CP01','Derecho de matrícula',80.00,'Matrícula'),
('CP02','Mensualidad laboratorio',50.00,'Mensual'),
('CP03','Carné de medio pasaje',15.00,'Trámite'),
('CP04','Duplicado de carné',10.00,'Trámite'),
('CP05','Cargo por matrícula extemporánea',20.00,'Matrícula');

INSERT INTO tipos_matricula (codigo, nombre, recargo) VALUES
('TM1','Ordinaria',0),('TM2','Extemporánea',25),('TM3','Extraordinaria',0),
('TM4','Traslado Interno',0),('TM5','Traslado Externo',0);

INSERT INTO vacantes (codigo, semestre, carrera, turno, total) VALUES
('2026-I-CEI-M','2026-I','CEI','M',30),
('2026-I-CEI-N','2026-I','CEI','N',30),
('2026-I-CON-M','2026-I','CON','M',30),
('2026-I-CON-N','2026-I','CON','N',30),
('2026-I-ADM-M','2026-I','ADM','M',30),
('2026-I-ADM-N','2026-I','ADM','N',30);

INSERT INTO docentes (codigo, usuario_cod, nombre, apellido, email, telefono, especialidad) VALUES
('D001','U005','Roberto','Quispe Mamani','rquispe@istpargentina.edu.pe','987654321','Desarrollo de Software'),
('D002',NULL,'Elena','Vargas Ccama','evargas@istpargentina.edu.pe','987654322','Matemática');

INSERT INTO unidades_didacticas (codigo, nombre, carrera, ciclo, creditos, estado) VALUES
('ADS01','Algorítmica y Estructura de Datos','CEI','C2',4,'Activo'),
('PR02','Programación II','CEI','C2',4,'Activo'),
('MAT01','Matemática Básica','CEI','C1',3,'Activo'),
('COM01','Comunicación','CEI','C1',3,'Activo'),
('ING01','Inglés I','CEI','C1',2,'Activo'),
('CFD01','Cultura Física y Deportes','CEI','C1',2,'Activo'),
('CON01','Contabilidad General','CON','C1',4,'Activo');

INSERT INTO unidades_prerequisitos (unidad, prerequisito) VALUES
('ADS01','MAT01'),('PR02','ADS01');

INSERT INTO horarios (codigo, unidad, carrera, ciclo, turno, seccion, dia, hora_inicio, hora_fin, aula, docente, cupo_total) VALUES
('H0001','ADS01','CEI','C2','M','AB','LU','08:00:00','10:30:00','A-201','D001',30),
('H0002','ADS01','CEI','C2','M','AB','JU','08:00:00','10:30:00','A-201','D001',30),
('H0003','MAT01','CEI','C1','M','AB','MA','10:45:00','13:15:00','A-102','D002',42),
('H0004','COM01','CEI','C1','M','AB','MI','08:00:00','10:30:00','A-103',NULL,35),
('H0005','ING01','CEI','C1','M','AB','VI','14:00:00','16:00:00','A-104',NULL,30),
('H0006','CFD01','CEI','C1','M','AB','SA','08:00:00','10:00:00','Cancha',NULL,50),
('H0007','CON01','CON','C1','N','AB','LU','18:00:00','21:00:00','B-101','D002',40);
-- NOTA: la semilla JS original tenía turno 'T' en H0007, que no existe en el catálogo turnos;
-- se normaliza a 'N' para respetar el FK. El comportamiento de la UI no cambia.

-- ---------- estudiantes demo (12) ----------
INSERT INTO estudiantes (codigo, apellidos, nombres, dni, fecha_nac, sexo, direccion, distrito, telefono, correo, estado_civil, ocupacion, foto_estado) VALUES
('E0001','Espinoza','Carlos Ismael','74296138','1998-03-15','M','Av. Los Próceres 1250','San Juan de Lurigancho','97429613','carlosismael.espinoza@gmail.com','Soltero(a)','Estudiante','Sin foto'),
('E0002','Flores Soto','María','71893456','1999-07-22','F','Jr. Lima 455','Cercado de Lima','97189345','maria.flores@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0003','Rojas Vega','Carlos','70456123','2000-11-02','M','Av. Brasil 2100','Magdalena del Mar','97045612','carlos.rojas@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0004','Huamán Ccahuana','Rosa','73451209','1997-01-30','F','Calle Las Begonias 320','Jesús María','97345120','rosa.huaman@gmail.com','Soltero(a)','Estudiante','Pendiente'),
('E0005','Torres Apaza','Luis','74567890','2001-05-18','M','Av. Aviación 3500','San Borja','97456789','luis.torres@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0006','Mendoza Ríos','Ana','75678901','2000-09-09','F','Jr. Huancavelica 210','Cercado de Lima','97567890','ana.mendoza@gmail.com','Soltero(a)','Estudiante','Sin foto'),
('E0007','Cruz Ramos','Diego','76789012','1999-12-25','M','Av. Túpac Amaru 890','Comas','97678901','diego.cruz@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0008','Paredes Linares','Gabriela','77890123','2002-02-14','F','Av. Universitaria 1500','San Miguel','97789012','gabriela.paredes@gmail.com','Soltero(a)','Estudiante','Sin foto'),
('E0009','Salazar Choque','Pedro','78901234','1998-08-08','M','Av. Del Aire 445','San Luis','97890123','pedro.salazar@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0010','Ramírez Nina','Sofía','79012345','2001-06-21','F','Jr. Lampa 780','Cercado de Lima','97901234','sofia.ramirez@gmail.com','Soltero(a)','Estudiante','Sin foto'),
('E0011','Castillo Tello','Marco','70123456','2000-04-03','M','Av. Sucre 560','Los Olivos','97012345','marco.castillo@gmail.com','Soltero(a)','Trabaja','Sin foto'),
('E0012','Espinoza Cueto','Valeria','71234590','2002-10-17','F','Av. Bolívar 1215','Pueblo Libre','97123459','valeria.espinoza@gmail.com','Soltero(a)','Estudiante','Sin foto');

-- ---------- matrículas demo (3, flujo V2 completo) ----------
INSERT INTO matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha_conformidad, conformidad_por, fecha, observaciones_cursos) VALUES
('MAT-2026I-001','2026-I','E0001','CEI','C1','M','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-11','secretaria','2026-03-11',''),
('MAT-2026I-002','2026-I','E0002','CON','C1','N','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-12','secretaria','2026-03-12',''),
('MAT-2026I-003','2026-I','E0003','CEI','C1','N','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-13','secretaria','2026-03-13','');

-- ---------- pagos demo (6) ----------
INSERT INTO pagos (codigo, estudiante, concepto, monto, fecha, semestre, tipo, voucher_estado, motivo_rechazo, fecha_validacion, validado_por, intentos) VALUES
('R0001','E0001','CP01',80.00,'2026-03-11','2026-I','Matrícula','Aprobado',NULL,'2026-03-11','tesoreria',0),
('R0002','E0002','CP01',80.00,'2026-03-12','2026-I','Matrícula','Aprobado',NULL,'2026-03-12','tesoreria',0),
('R0003','E0003','CP01',80.00,'2026-03-13','2026-I','Matrícula','Aprobado',NULL,'2026-03-13','tesoreria',0),
('R0004','E0002','CP02',50.00,'2026-04-10','2026-I','Mensual','Aprobado',NULL,'2026-04-10','tesoreria',0),
('R0005','E0003','CP03',15.00,'2026-04-12','2026-I','Trámite','Aprobado',NULL,'2026-04-12','tesoreria',0),
('R0006','E0004','CP02',50.00,'2026-04-14','2026-I','Mensual','Aprobado',NULL,'2026-04-14','tesoreria',0);

-- ---------- trámites demo (5) ----------
INSERT INTO tramites (codigo, tipo, estudiante, semestre, fecha_solicitud, estado, datos, resolucion, fecha_resolucion) VALUES
('T0001','Carné de Medio Pasaje','E0001','2026-I','2026-03-20','Listo para recojo','{"tipoEmision":"Nueva"}','Carné emitido. Recojar en Secretaría con DNI.','2026-03-22'),
('T0002','Constancia de Matrícula','E0002','2026-I','2026-03-25','Aprobado','{"detalle":"Para trámite de transporte"}','Constancia generada.','2026-03-26'),
('T0003','Cambio de Turno','E0003','2026-I','2026-04-02','Pendiente','{"turnoActual":"N","turnoDeseado":"M","carrera":"CEI","ciclo":"C1"}',NULL,NULL),
('T0004','Duplicado de Carné','E0004','2026-I','2026-04-05','En proceso','{"detalle":"Carné extraviado"}',NULL,NULL),
('T0005','Carné de Medio Pasaje','E0005','2026-I','2026-04-08','Rechazado','{"tipoEmision":"Nueva"}','Sin matrícula vigente al momento de la solicitud.','2026-04-09');

INSERT INTO tramite_requisitos (tramite, indice, nombre, entregado, validado) VALUES
('T0001',0,'Copia de DNI',1,1),('T0001',1,'Foto tamaño carnet',1,1),('T0001',2,'Ficha de matrícula vigente',1,1),
('T0002',0,'Copia de DNI',1,1),
('T0003',0,'Solicitud escrita',0,0),('T0003',1,'Ficha de matrícula vigente',0,0),
('T0004',0,'Copia de DNI',0,0),('T0004',1,'Pago de derecho (recibo)',0,0),
('T0005',0,'Copia de DNI',0,0),('T0005',1,'Foto tamaño carnet',0,0),('T0005',2,'Ficha de matrícula vigente',0,0);

-- ---------- carné demo ----------
INSERT INTO carnes (codigo, tramite, estudiante, semestre, tipo_emision, fecha_emision, vigencia_hasta, estado) VALUES
('CMP-2026I-001','T0001','E0001','2026-I','Nueva','2026-03-22','2026-08-28','Emitido');

-- ---------- notas demo (récord 2025-II) ----------
INSERT INTO notas (codigo, estudiante, unidad, semestre, nota, estado, veces) VALUES
('N0001','E0001','MAT01','2025-II',16.00,'Aprobado',1),
('N0002','E0001','COM01','2025-II',15.00,'Aprobado',1),
('N0003','E0001','ING01','2025-II',11.00,'Aprobado',1),
('N0004','E0001','CFD01','2025-II',10.00,'Aprobado',1),
('N0005','E0002','MAT01','2025-II',9.00,'Desaprobado',2),
('N0006','E0002','COM01','2025-II',14.00,'Aprobado',1),
('N0007','E0003','MAT01','2025-II',13.00,'Aprobado',1);

-- ---------- asistencias demo (2026-I) ----------
INSERT INTO asistencias (codigo, estudiante, unidad, semestre, fecha, estado) VALUES
('A0001','E0001','ADS01','2026-I','2026-03-09','Presente'),
('A0002','E0001','ADS01','2026-I','2026-03-12','Presente'),
('A0003','E0001','ADS01','2026-I','2026-03-16','Tardanza'),
('A0004','E0001','ADS01','2026-I','2026-03-19','Ausente'),
('A0005','E0001','ADS01','2026-I','2026-03-23','Presente'),
('A0006','E0002','ADS01','2026-I','2026-03-09','Presente'),
('A0007','E0002','ADS01','2026-I','2026-03-12','Ausente'),
('A0008','E0002','ADS01','2026-I','2026-03-16','Presente');

-- ---------- ventana de auto-asistencia (activa hoy para demo) ----------
INSERT INTO auto_asistencia_ventanas (codigo, unidad, turno, fecha, hora_inicio, hora_fin, activa, creado_por) VALUES
('V0001','ADS01','M',CURDATE(),'00:00:00','23:59:59',1,'docente');

-- ---------- encuestas ----------
INSERT INTO encuestas (codigo, titulo, semestre, curso, docente, preguntas, activa) VALUES
('ENC01','Evaluación docente — Algorítmica y Estructura de Datos','2026-I','ADS01','D001',
'["Domina el tema que enseña","Explica con claridad","Cumple el horario de clases","Evalúa conforme a lo enseñado","Fomenta la participación"]',1);

-- ---------- evaluaciones (calendario) ----------
INSERT INTO evaluaciones (codigo, unidad, semestre, tipo, fecha, hora_inicio, hora_fin, peso, observaciones, creado_por) VALUES
('EV0001','ADS01','2026-I','Parcial 1','2026-05-15','08:00:00','10:00:00',20.00,'Tema 1-4','D001'),
('EV0002','ADS01','2026-I','Parcial 2','2026-06-20','08:00:00','10:00:00',20.00,'Tema 5-8','D001'),
('EV0003','ADS01','2026-I','Examen Final','2026-07-15','08:00:00','11:00:00',30.00,'','D001'),
('EV0004','ADS01','2026-I','Proyecto Final','2026-07-10',NULL,NULL,30.00,'Entrega en grupo de 3','D001'),
('EV0005','COM01','2026-I','Parcial 1','2026-05-16','10:00:00','12:00:00',20.00,'','D001'),
('EV0006','COM01','2026-I','Parcial 2','2026-06-21','10:00:00','12:00:00',20.00,'','D001'),
('EV0007','COM01','2026-I','Examen Final','2026-07-16','10:00:00','13:00:00',30.00,'','D001'),
('EV0008','COM01','2026-I','Proyecto Final','2026-07-11',NULL,NULL,30.00,'Ensayo argumentativo','D001');

-- ---------- sílabos (PDFs demo, mismo contenido que semillas.js) ----------
INSERT INTO silabos (codigo, curso, semestre, nombre_archivo, subido_por) VALUES
('SIL001','MAT01','2026-I','silabo_matematica_basica.pdf','secretaria'),
('SIL002','COM01','2026-I','silabo_comunicacion.pdf','secretaria');

-- blobs de los sílabos (PDF mínimo válido, idéntico al de semillas.js)
INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_por) VALUES
('silabos','SIL001','silabo','application/pdf', 478, FROM_BASE64('JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIDIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iaiAzIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqIDQgMCBvYmo8PC9MZW5ndGggOTA+PnN0cmVhbSBCVCAvRjEgMTQgVGYgNzIgNzIwIFRkIChTSUxBQk8gLSBNYXRlbWF0aWNhIEJhc2ljYSAtIElFU1RQIEFyZ2VudGluYSAtIDIwMjYtSSkgVGogRVQgZW5kc3RyZWFtIGVuZG9iaiA1IDAgb2JqPDwvVHlwZS9Gb250L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhPj5lbmRvYmogdHJhaWxlcjw8L1Jvb3QgMSAwIFI+Pg=='),'secretaria'),
('silabos','SIL002','silabo','application/pdf', 476, FROM_BASE64('JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIDIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iaiAzIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqIDQgMCBvYmo8PC9MZW5ndGggOTA+PnN0cmVhbSBCVCAvRjEgMTQgVGYgNzIgNzIwIFRkIChTSUxBQk8gLSBDb211bmljYWNpb24gLSBJRVNUUCBBcmdlbnRpbmEgLSAyMDI2LUkpIFRqIEVUIGVuZHN0cmVhbSBlbmRvYmogNSAwIG9iajw8L1R5cGUvRm9udC9TdWJ0eXBlL1R5cGUxL0Jhc2VGb250L0hlbHZldGljYT4+ZW5kb2JqIHRyYWlsZXI8PC9Sb290IDEgMCBSPj4='),'secretaria');

-- ---------- cursos externos (8) ----------
INSERT INTO cursos_externos (codigo, nombre, entidad, url, categoria, duracion, certificado, activo) VALUES
('CE001','Portal de Capacitación Laboral (200+ cursos: Excel, Python, marketing, ofimática y más)','MTPE — Ministerio de Trabajo','https://capacitacionlaboral.trabajo.gob.pe/cursos/','Otro','Variada',1,1),
('CE002','Becas Grupo Romero — emprendimiento y empleabilidad','Fundación Romero','https://www.becasgruporomero.pe','Emprendimiento','Variada',1,1),
('CE003','Cursos MOOC del Estado (ENAP)','SERVIR — Plataforma del Estado Peruano','https://www.gob.pe/cursosmooc','Otro','4-8 sem',1,1),
('CE004','Formación digital de Google (ex Actívate)','Grow with Google','https://grow.google/intl/es_la/','Tecnología','Variada',1,1),
('CE005','Ciberseguridad, redes y programación','Cisco Networking Academy','https://www.netacad.com/es','Tecnología','15-30 h',1,1),
('CE006','IA, nube y datos (rutas con insignias)','Microsoft Learn','https://learn.microsoft.com/es-es/training/','Tecnología','Variada',1,1),
('CE007','Habilidades digitales y datos con credenciales','IBM SkillsBuild','https://skillsbuild.org/','Tecnología','Variada',1,1),
('CE008','Agregador de cursos, becas y voluntariados','Formate.pe','https://www.formate.pe/','Otro','Variada',1,1);

-- ---------- notificaciones demo ----------
INSERT INTO notificaciones (destinatario, tipo, mensaje, leida, email_simulado) VALUES
('E0001','Bienvenida','Bienvenido(a) al Portal de Matrícula Integrada. Su matrícula 2026-I está confirmada.',0,1),
('E0001','Carné listo','Su Carné de Medio Pasaje está listo para recojo en Secretaría.',0,1);

-- ---------- avisos de Secretaría demo (buzón) ----------
INSERT INTO avisos (codigo, titulo, mensaje, categoria, rol_destino, vigencia_hasta, remitente_cod) VALUES
('AVI-0001','Inicio del semestre 2026-II','Las clases del semestre 2026-II inician el lunes 14 de septiembre. Los horarios ya están publicados en su portal.','Informativo',NULL,'2026-09-30','secretaria'),
('AVI-0002','Entrega de sílabos','Docentes: subir el sílabo de sus unidades didácticas en Recursos Académicos antes del viernes 18.','Urgente','Docente','2026-09-18','secretaria'),
('AVI-0003','Ventana de auto-asistencia','Practicantes: la marcación de asistencia está habilitada de 07:30 a 09:00. Las justificaciones se revisan los viernes.','Prácticas','Practicante',NULL,'secretaria');

INSERT INTO avisos_destinatarios (aviso, destinatario_cod, leida) VALUES
('AVI-0001','U001',0),('AVI-0001','U002',0),('AVI-0001','U003',0),('AVI-0001','U004',1),
('AVI-0001','U005',0),('AVI-0001','U006',0),('AVI-0001','U007',0),
('AVI-0002','U005',0),
('AVI-0003','U007',0);
UPDATE avisos_destinatarios SET leida_en = NOW() WHERE leida = 1;

-- ---------- bitácora inicial ----------
INSERT INTO bitacora (usuario, rol, accion, detalle) VALUES
('sistema','—','Instalación','Datos iniciales cargados (seed v1.0.0 — backend MySQL)');

-- ---------- secuencias de códigos (siguiente = max actual + 1) ----------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('matriculas','MAT-',3,4),
('estudiantes','E',4,13),
('pagos','R',4,7),
('tramites','T',4,6),
('carnes','CMP-',3,2),
('notas','N',4,8),
('asistencias','A',4,9),
('horarios','H',4,8),
('docentes','D',3,3),
('encuestas','ENC',3,2),
('encuestasRespuestas','ER',3,1),
('evaluaciones','EV',4,9),
('silabos','SIL',3,3),
('certificadosExternos','CX',3,1),
('cursosExternos','CE',3,9),
('autoAsistenciaVentanas','V',4,2),
('avisos','AVI-',4,4);

INSERT INTO meta (clave, valor) VALUES
('seed_version','1.0.0'),
('schema_version','1.0.0');
