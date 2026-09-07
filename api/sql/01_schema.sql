-- ============================================================================
-- GESTIÓN ESTUDIANTIL — Esquema MySQL/MariaDB (Portal Matrícula 2.0 + Intranet Académica)
-- Compatible MySQL 8+ / MariaDB 10.2+ | phpMyAdmin Import
-- Generado desde el ESQUEMA JS de gestionest1 (esquema.js)
-- ============================================================================

CREATE DATABASE IF NOT EXISTS gestion_estudiantes
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- SEGURIDAD: usuarios y sesiones
-- ---------------------------------------------------------------------------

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

CREATE TABLE carreras (
  codigo      VARCHAR(10)  NOT NULL,                        -- CEI
  nombre      VARCHAR(120) NOT NULL,
  descripcion VARCHAR(255) NULL,
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE turnos (
  codigo   VARCHAR(10) NOT NULL,                            -- M / N
  nombre   VARCHAR(60) NOT NULL,
  horario  VARCHAR(60) NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE ciclos (
  codigo   VARCHAR(10) NOT NULL,                            -- C1..C6
  nombre   VARCHAR(60) NOT NULL,
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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

CREATE TABLE tipos_matricula (
  codigo  VARCHAR(10)   NOT NULL,                            -- TM1
  nombre  VARCHAR(60)   NOT NULL,
  recargo DECIMAL(5,2) NOT NULL DEFAULT 0,
  creado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_tipos_recargo CHECK (recargo >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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

CREATE TABLE matriculas (
  codigo              VARCHAR(20) NOT NULL,                  -- MAT-2026I-001
  semestre            VARCHAR(10) NOT NULL,
  estudiante          VARCHAR(20) NOT NULL,
  carrera             VARCHAR(10) NOT NULL,
  ciclo               VARCHAR(10) NOT NULL,
  turno               VARCHAR(10) NOT NULL,
  tipo                VARCHAR(30) NOT NULL,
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
  UNIQUE KEY uq_mat_vigente (estudiante, semestre, estado_vigente),   -- máx 1 matrícula no-anulada por est+sem
  KEY idx_matriculas_filtro (semestre, carrera, turno, estado),
  KEY idx_matriculas_estudiante (estudiante),
  CONSTRAINT fk_mat_semestre  FOREIGN KEY (semestre)  REFERENCES semestres (codigo),
  CONSTRAINT fk_mat_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_mat_carrera   FOREIGN KEY (carrera)   REFERENCES carreras (codigo),
  CONSTRAINT fk_mat_ciclo     FOREIGN KEY (ciclo)      REFERENCES ciclos (codigo),
  CONSTRAINT fk_mat_turno     FOREIGN KEY (turno)      REFERENCES turnos (codigo),
  CONSTRAINT chk_mat_estado    CHECK (estado IN ('En trámite','Matriculado','Reservada','Anulada')),
  CONSTRAINT chk_mat_condicion CHECK (condicion IN ('Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado')),
  CONSTRAINT chk_mat_tipo      CHECK (tipo IN ('Ordinaria','Extemporánea','Extraordinaria','Traslado Interno','Traslado Externo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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

CREATE TABLE secuencias_codigo (
  entidad   VARCHAR(30) NOT NULL,
  prefijo   VARCHAR(10) NOT NULL,
  ancho     INT NOT NULL DEFAULT 3,
  siguiente INT UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (entidad)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE meta (
  clave  VARCHAR(50) NOT NULL,
  valor  VARCHAR(255) NOT NULL,
  PRIMARY KEY (clave)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- USUARIO MYSQL DEDICADO (least privilege)
-- ---------------------------------------------------------------------------

CREATE USER IF NOT EXISTS 'gestion_app'@'localhost' IDENTIFIED BY 'GEST2026app';
GRANT SELECT, INSERT, UPDATE, DELETE ON gestion_estudiantes.* TO 'gestion_app'@'localhost';
FLUSH PRIVILEGES;
