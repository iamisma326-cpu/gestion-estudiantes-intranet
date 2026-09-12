-- ============================================================================
-- GESTIÓN ESTUDIANTIL — Esquema MySQL/MariaDB 3NF (v2.0.0)
-- Portal Matrícula 2.0 + Intranet Académica
-- Compatible MySQL 8+ / MariaDB 10.2+ | phpMyAdmin Import
-- Normalización 3NF: personas como raíz de usuarios/estudiantes/docentes,
-- catálogos tipos_pago/tipos_tramite/requisitos, sin dependencias transitivas
-- ============================================================================

CREATE DATABASE IF NOT EXISTS gestion_estudiantes
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- PERSONAS (raíz 3NF: datos personales una sola vez para cualquier rol)
-- ---------------------------------------------------------------------------

CREATE TABLE personas (
  id              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  tipo_documento  VARCHAR(20)  NOT NULL DEFAULT 'DNI',   -- DNI|Carné de Extranjería|Pasaporte|Email|Usuario (provisionales)
  numero_documento VARCHAR(60) NOT NULL,
  apellidos       VARCHAR(100) NOT NULL,
  nombres         VARCHAR(100) NOT NULL,
  sexo            CHAR(1)      NULL,
  fecha_nac       DATE         NULL,
  direccion       VARCHAR(255) NULL,
  distrito        VARCHAR(100) NULL,
  telefono        VARCHAR(30)  NULL,
  correo          VARCHAR(120) NULL,
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_personas_documento (tipo_documento, numero_documento),
  KEY idx_personas_apellidos (apellidos),
  KEY idx_personas_nombres (nombres),
  CONSTRAINT chk_personas_sexo CHECK (sexo IS NULL OR sexo IN ('M','F'))
) COMMENT='Raíz 3NF: datos personales UNA vez para todos los roles (estudiante/docente/usuario)' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- SEGURIDAD: usuarios y sesiones
-- ---------------------------------------------------------------------------

CREATE TABLE usuarios (
  codigo      VARCHAR(20)  NOT NULL,                        -- U001
  persona_id  BIGINT UNSIGNED NOT NULL,                      -- FK personas
  usuario     VARCHAR(60)  NOT NULL,
  clave_hash  VARCHAR(255) NOT NULL,                         -- password_hash() bcrypt (legacy: h<base36>)
  rol         VARCHAR(20)  NOT NULL,                         -- Administrador|Secretaría|Tesorería|Estudiante|Docente
  nombre      VARCHAR(120) NOT NULL,                         -- display rápido (redundancia aceptada: denormalización de lectura)
  estado      VARCHAR(20)  NOT NULL DEFAULT 'Activo',
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_usuarios_usuario (usuario),
  KEY idx_usuarios_persona (persona_id),
  CONSTRAINT fk_usuarios_persona FOREIGN KEY (persona_id) REFERENCES personas (id),
  CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante')),  -- 'Egresado' es ESTADO (EXISTS en egresos), no rol
  CONSTRAINT chk_usuarios_estado CHECK (estado IN ('Activo','Inactivo'))
) COMMENT='nombre = denormalización de lectura documentada (personas.nombres + apellidos); evita JOIN en cada request de auth' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE sesiones (
  token       CHAR(64)    NOT NULL,                          -- bin2hex(random_bytes(32))
  usuario_cod VARCHAR(20) NOT NULL,
  creado      DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expira      DATETIME    NOT NULL,
  PRIMARY KEY (token),
  KEY idx_sesiones_usuario (usuario_cod),
  KEY idx_sesiones_expira (expira),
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

-- 3NF: el "tipo" de pago vive UNA sola vez (catálogo) — pagos/conceptos lo referencian
CREATE TABLE tipos_pago (
  codigo  VARCHAR(10) NOT NULL,                             -- TPM/MEN/TRA/OTR
  nombre  VARCHAR(30) NOT NULL,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_tipos_pago_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE conceptos_pago (
  codigo   VARCHAR(10)   NOT NULL,                          -- CP01
  nombre   VARCHAR(120)  NOT NULL,
  monto    DECIMAL(10,2) NOT NULL,
  tipo_pago VARCHAR(10)  NOT NULL,                           -- FK tipos_pago
  creado   DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT fk_conceptos_tipopago FOREIGN KEY (tipo_pago) REFERENCES tipos_pago (codigo),
  CONSTRAINT chk_conceptos_monto CHECK (monto >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE tipos_matricula (
  codigo  VARCHAR(10)   NOT NULL,                            -- TM1
  nombre  VARCHAR(60)  NOT NULL,
  recargo DECIMAL(5,2) NOT NULL DEFAULT 0,
  creado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT chk_tipos_recargo CHECK (recargo >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3NF: tipos de trámite y sus requisitos en catálogo (antes duplicados por instancia)
CREATE TABLE tipos_tramite (
  codigo  VARCHAR(10) NOT NULL,                             -- TT01
  tipo    VARCHAR(40) NOT NULL,                            -- 'Carné de Medio Pasaje' (valor legible)
  orden   INT NOT NULL DEFAULT 1,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_tipos_tramite_tipo (tipo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE requisitos_tipos_tramite (
  tipo_tramite  VARCHAR(10) NOT NULL,                       -- FK tipos_tramite
  orden         INT NOT NULL,
  requisito     VARCHAR(100) NOT NULL,
  PRIMARY KEY (tipo_tramite, orden),
  CONSTRAINT fk_rtt_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES tipos_tramite (codigo) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- DOCENTES (datos personales en personas)
-- ---------------------------------------------------------------------------

CREATE TABLE docentes (
  codigo       VARCHAR(20)  NOT NULL,                        -- D001
  persona_id   BIGINT UNSIGNED NOT NULL,
  usuario_cod  VARCHAR(20)  NULL,                           -- FK usuarios (login Docente)
  especialidad VARCHAR(120) NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_docentes_persona (persona_id),
  CONSTRAINT fk_docentes_persona FOREIGN KEY (persona_id) REFERENCES personas (id),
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
-- ESTUDIANTES (datos personales en personas)
-- ---------------------------------------------------------------------------

CREATE TABLE estudiantes (
  codigo               VARCHAR(20)  NOT NULL,                -- E0001
  persona_id           BIGINT UNSIGNED NOT NULL,
  estado_civil         VARCHAR(20)  NULL,
  ocupacion            VARCHAR(100) NULL,
  foto_estado          VARCHAR(20)  NOT NULL DEFAULT 'Sin foto',  -- Sin foto|Pendiente|Aprobada|Rechazada
  motivo_rechazo_foto  VARCHAR(255) NULL,
  reintentos_foto      INT NOT NULL DEFAULT 0,
  fecha_aprobacion_foto DATE NULL,
  creado               DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_estudiantes_persona (persona_id),
  CONSTRAINT fk_estudiantes_persona FOREIGN KEY (persona_id) REFERENCES personas (id),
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
  tipo                VARCHAR(10) NOT NULL,                  -- FK tipos_matricula (auditoría 3NF 2026-09-11)
  condicion           VARCHAR(40) NOT NULL,
  estado              VARCHAR(20) NOT NULL,
  etapa               VARCHAR(30) NULL,
  voucher_ok          TINYINT(1)   NOT NULL DEFAULT 0,
  foto_ok             TINYINT(1)   NOT NULL DEFAULT 0,
  fecha_conformidad   DATE NULL,
  conformidad_cod     VARCHAR(20)  NULL,       -- FK usuarios (Fase A)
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
  CONSTRAINT fk_mat_conformidad FOREIGN KEY (conformidad_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_mat_estado    CHECK (estado IN ('En trámite','Matriculado','Reservada','Anulada')),
  CONSTRAINT chk_mat_condicion CHECK (condicion IN ('Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado'))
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
-- PAGOS (3NF: tipo_pago → catálogo, no texto duplicado)
-- ---------------------------------------------------------------------------

CREATE TABLE pagos (
  codigo            VARCHAR(20)   NOT NULL,                  -- R0001
  estudiante        VARCHAR(20)   NOT NULL,
  concepto          VARCHAR(10)   NOT NULL,
  monto             DECIMAL(10,2) NOT NULL,
  fecha             DATE NOT NULL,
  semestre          VARCHAR(10)   NOT NULL,
  tipo_pago         VARCHAR(10)   NOT NULL,                  -- FK tipos_pago
  voucher_estado    VARCHAR(20)   NOT NULL DEFAULT 'Sin voucher',
  motivo_rechazo    VARCHAR(255)  NULL,
  fecha_validacion  DATE NULL,
  validado_cod      VARCHAR(20)   NULL,            -- FK usuarios (Fase A)
  intentos          INT NOT NULL DEFAULT 0,
  creado            DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_pagos_estudiante_sem (estudiante, semestre, tipo_pago),
  KEY idx_pagos_voucher_pend (voucher_estado),
  CONSTRAINT fk_pagos_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_pagos_concepto   FOREIGN KEY (concepto)   REFERENCES conceptos_pago (codigo),
  CONSTRAINT fk_pagos_semestre   FOREIGN KEY (semestre)   REFERENCES semestres (codigo),
  CONSTRAINT fk_pagos_tipopago   FOREIGN KEY (tipo_pago)  REFERENCES tipos_pago (codigo),
  CONSTRAINT fk_pagos_validador FOREIGN KEY (validado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_pagos_monto   CHECK (monto >= 0.01),
  CONSTRAINT chk_pagos_voucher CHECK (voucher_estado IN ('Sin voucher','Pendiente','Aprobado','Rechazado'))
) COMMENT='tipo_pago denormalizado: derivable de conceptos_pago.tipo_pago; duplicación estable (el tipo no cambia tras crear el pago), evita JOIN en hot path de tesorería' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- TRÁMITES (3NF: tipo_tramite → catálogo; requisitos referencian catálogo)
-- ---------------------------------------------------------------------------

CREATE TABLE tramites (
  codigo           VARCHAR(20)  NOT NULL,                    -- T0001
  tipo_tramite     VARCHAR(10)  NOT NULL,                    -- FK tipos_tramite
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
  CONSTRAINT fk_tramites_estudiante  FOREIGN KEY (estudiante)   REFERENCES estudiantes (codigo),
  CONSTRAINT fk_tramites_semestre    FOREIGN KEY (semestre)     REFERENCES semestres (codigo),
  CONSTRAINT fk_tramites_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES tipos_tramite (codigo),
  CONSTRAINT chk_tramites_estado CHECK (estado IN ('Pendiente','En proceso','Aprobado','Rechazado','Listo para recojo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE tramite_requisitos (                            -- instancia de requisitos del catálogo
  tramite        VARCHAR(20) NOT NULL,
  requisito_cat  VARCHAR(10) NOT NULL,                       -- FK tipos_tramite
  orden_cat      INT NOT NULL,                                -- FK requisitos_tipos_tramite.orden
  entregado      TINYINT(1) NOT NULL DEFAULT 0,
  validado       TINYINT(1) NOT NULL DEFAULT 0,
  observacion    VARCHAR(255) NULL,
  nombre_archivo VARCHAR(255) NULL,
  PRIMARY KEY (tramite, orden_cat),
  CONSTRAINT fk_tramites_req     FOREIGN KEY (tramite)       REFERENCES tramites (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_tr_req_catalogo  FOREIGN KEY (requisito_cat, orden_cat) REFERENCES requisitos_tipos_tramite (tipo_tramite, orden)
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
) COMMENT='Denormalización aceptada (3NF-): estudiante/semestre derivables de tramites; duplicación estable (1 emisión por trámite), evita JOIN en hot path de consulta de carné' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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
) COMMENT='Denormalización aceptada (3NF-): carrera/ciclo derivables de unidades_didacticas; dimensión de corte estable, evita JOIN en toda consulta de horarios' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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
) COMMENT='semestre denormalizado: dimensión de corte académico estable; derivable pero mantenida por performance de reportes' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE auto_asistencia_ventanas (
  codigo      VARCHAR(20) NOT NULL,                           -- V0001
  unidad      VARCHAR(10) NOT NULL,
  turno       VARCHAR(10) NOT NULL,
  fecha       DATE NOT NULL,
  hora_inicio TIME NOT NULL,
  hora_fin    TIME NOT NULL,
  activa      TINYINT(1) NOT NULL DEFAULT 1,
  creado_por_cod VARCHAR(20) NULL,           -- FK usuarios (Fase A)
  creado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_ventanas_activas (activa, fecha, unidad),
  CONSTRAINT fk_ventanas_unidad FOREIGN KEY (unidad) REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_ventanas_turno   FOREIGN KEY (turno)   REFERENCES turnos (codigo),
  CONSTRAINT chk_ventanas_horas CHECK (hora_inicio < hora_fin),
  CONSTRAINT fk_ventanas_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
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
  creado_por_cod VARCHAR(20) NULL,            -- FK usuarios (Fase A)
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_evaluaciones_ust (unidad, semestre, tipo),
  CONSTRAINT fk_evaluaciones_unidad   FOREIGN KEY (unidad)   REFERENCES unidades_didacticas (codigo),
  CONSTRAINT fk_evaluaciones_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT chk_evaluaciones_tipo CHECK (tipo IN ('Parcial 1','Parcial 2','Examen Final','Proyecto Final')),
  CONSTRAINT chk_evaluaciones_peso CHECK (peso IS NULL OR (peso >= 0 AND peso <= 100)),
  CONSTRAINT fk_eval_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- RECURSOS
-- ---------------------------------------------------------------------------

CREATE TABLE silabos (
  codigo         VARCHAR(20) NOT NULL,                         -- SIL001
  curso          VARCHAR(10) NOT NULL,
  semestre       VARCHAR(10) NOT NULL,
  nombre_archivo VARCHAR(255) NULL,
  subido_cod     VARCHAR(20)  NULL,              -- FK usuarios (Fase A)
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_silabos_curso_sem (curso, semestre),
  CONSTRAINT fk_silabos_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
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
  nombre_archivo_original VARCHAR(255) NULL,
  tamano          INT UNSIGNED NOT NULL,
  datos           MEDIUMBLOB NOT NULL,
  subido_cod      VARCHAR(20) NULL,           -- FK usuarios (Fase A)
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_archivos_dueno (entidad, registro, tipo_documento),
  CONSTRAINT fk_arch_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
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

-- ---------------------------------------------------------------------------
-- BUZÓN DE AVISOS DE SECRETARÍA ACADÉMICA (2026-09-11)
-- 1 aviso + fan-out a avisos_destinatarios (leída INDIVIDUAL por usuario).
-- Notificaciones (arriba) queda para mensajes automáticos de workflows.
-- ---------------------------------------------------------------------------

CREATE TABLE avisos (
  codigo            VARCHAR(20) NOT NULL,          -- AVI-0001 (secuencias_codigo)
  titulo            VARCHAR(150) NOT NULL,
  mensaje           VARCHAR(1000) NOT NULL,
  categoria         VARCHAR(20) NOT NULL DEFAULT 'Informativo',
  rol_destino       VARCHAR(20) NULL,              -- auditoría: rol objetivo del envío (NULL = individual)
  vigencia_hasta    DATE NULL,                    -- expira solo de la vista del buzón
  remitente_cod     VARCHAR(20) NOT NULL,          -- FK usuarios (quién de Secretaría envió)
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
  aviso             VARCHAR(20) NOT NULL,          -- FK avisos
  destinatario_cod  VARCHAR(20) NOT NULL,           -- FK usuarios
  leida             TINYINT(1) NOT NULL DEFAULT 0,
  leida_en          DATETIME NULL,
  PRIMARY KEY (aviso, destinatario_cod),
  KEY idx_buzon (destinatario_cod, leida),          -- hot path: "mi buzón, no leídas primero"
  CONSTRAINT fk_ad_aviso FOREIGN KEY (aviso) REFERENCES avisos (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_ad_destinatario FOREIGN KEY (destinatario_cod) REFERENCES usuarios (codigo) ON DELETE CASCADE
) COMMENT='Fan-out del buzón: entrega individual por usuario con leída individual' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE bitacora (
  id      BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  fecha   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  usuario VARCHAR(60) NOT NULL,                          -- username texto (forense: sobrevive a DELETE)
  usuario_cod VARCHAR(20) NULL,                           -- FK cruzada opcional (Fase A)
  rol     VARCHAR(20) NULL,
  accion  VARCHAR(120) NOT NULL,
  detalle VARCHAR(500) NULL,
  PRIMARY KEY (id),
  KEY idx_bitacora_fecha (fecha),
  KEY idx_bitacora_usuario (usuario),
  KEY idx_bitacora_ucod (usuario_cod)
) COMMENT='usuario texto = forense (sobrevive a DELETE de usuarios); usuario_cod = referencia cruzada opcional' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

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
-- MIGRACIÓN 3NF: respaldo de remitentes originales (auditoría Fase 2)
-- ---------------------------------------------------------------------------

CREATE TABLE datos_remitente (
  entidad    VARCHAR(30) NOT NULL,                    -- estudiantes|docentes|usuarios
  registro   VARCHAR(20) NOT NULL,                    -- código E0001/D001/U001
  remitente  VARCHAR(60) NOT NULL,                     -- valor original de dni/usuario/email
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (entidad, registro)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;


-- ---------------------------------------------------------------------------
-- MÓDULO SOPORTE TÉCNICO + RESERVAS + INCIDENCIAS + PROYECTOS (2026-09-10)
-- 3NF: practicante = persona (rol Practicante); dominio adaptado de labcontrol
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 0. ROL ampliado: Soporte y Practicante (Egresado se añadió en 2026-09-11
--    directamente en el CREATE TABLE usuarios de arriba — este ALTER quedó
--    histórico; ver migraciones/2026-09-11_seguimiento_egresados.sql)
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- 1. CATÁLOGOS DE SOPORTE
-- ---------------------------------------------------------------------------

CREATE TABLE tipos_equipo (
  codigo  VARCHAR(10) NOT NULL,                             -- TPE/PCE/LAP/PRO/IMP/OTR
  nombre  VARCHAR(60) NOT NULL,
  PRIMARY KEY (codigo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE laboratorios (
  codigo          VARCHAR(10) NOT NULL,                      -- LB1/LB2/LB5
  nombre          VARCHAR(100) NOT NULL,
  ubicacion       VARCHAR(120) NULL,
  responsable_cod VARCHAR(20) NULL,                          -- FK usuarios (Soporte)
  activo          TINYINT(1) NOT NULL DEFAULT 1,
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  CONSTRAINT fk_labs_responsable FOREIGN KEY (responsable_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 2. PRACTICANTES (tabla de ROL — persona + usuarios ya existen; 3NF)
--    Un practicante ES una persona con usuarios.rol='Practicante' (login DNI)
-- ---------------------------------------------------------------------------

CREATE TABLE practicantes (
  codigo          VARCHAR(20) NOT NULL,                      -- P001
  persona_id      BIGINT UNSIGNED NOT NULL,                  -- FK personas (datos personales UNA vez)
  area            VARCHAR(60) NOT NULL DEFAULT 'Soporte Técnico',
  horario_entrada TIME NOT NULL DEFAULT '08:00:00',
  horario_salida  TIME NOT NULL DEFAULT '15:00:00',
  estado          VARCHAR(20) NOT NULL DEFAULT 'Activo',
  supervisor_cod  VARCHAR(20) NULL,                          -- FK usuarios (Soporte que supervisa)
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_practicantes_persona (persona_id),
  CONSTRAINT fk_practicantes_persona FOREIGN KEY (persona_id) REFERENCES personas (id),
  CONSTRAINT fk_practicantes_supervisor FOREIGN KEY (supervisor_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_practicantes_horas CHECK (horario_entrada < horario_salida),
  CONSTRAINT chk_practicantes_estado CHECK (estado IN ('Activo','Finalizado','Retirado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 3. INVENTARIO
-- ---------------------------------------------------------------------------

CREATE TABLE equipos (
  codigo       VARCHAR(20) NOT NULL,                         -- EQ-0001 / LAP-0001
  tipo_equipo  VARCHAR(10) NOT NULL,                         -- FK tipos_equipo
  laboratorio  VARCHAR(10) NULL,                             -- FK laboratorios (NULL = itinerante)
  nombre       VARCHAR(120) NOT NULL,                         -- 'Dell Latitude 5420'
  marca        VARCHAR(60) NULL,
  modelo       VARCHAR(60) NULL,
  serie        VARCHAR(60) NULL,
  es_prestable TINYINT(1) NOT NULL DEFAULT 0,
  estado       VARCHAR(20) NOT NULL DEFAULT 'Operativo',     -- Operativo|Mantenimiento|Dañado|Baja
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_equipos_lab (laboratorio),
  KEY idx_equipos_tipo (tipo_equipo),
  KEY idx_equipos_prestable (es_prestable, estado),
  CONSTRAINT fk_eq_tipo FOREIGN KEY (tipo_equipo) REFERENCES tipos_equipo (codigo),
  CONSTRAINT fk_eq_lab  FOREIGN KEY (laboratorio) REFERENCES laboratorios (codigo),
  CONSTRAINT chk_eq_estado CHECK (estado IN ('Operativo','Mantenimiento','Dañado','Baja'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE mantenimientos (
  codigo         VARCHAR(20) NOT NULL,                       -- MT-0001
  equipo         VARCHAR(20) NOT NULL,                       -- FK equipos
  fecha          DATE NOT NULL,
  tipo           VARCHAR(20) NOT NULL,                       -- Preventivo|Correctivo
  descripcion    VARCHAR(500) NOT NULL,
  realizado_cod  VARCHAR(20) NULL,                           -- FK usuarios (quién lo hizo)
  costo          DECIMAL(10,2) NULL,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_mt_equipo (equipo),
  KEY idx_mt_fecha (fecha),
  CONSTRAINT fk_mt_equipo    FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_mt_realizado FOREIGN KEY (realizado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_mt_tipo CHECK (tipo IN ('Preventivo','Correctivo')),
  CONSTRAINT chk_mt_costo CHECK (costo IS NULL OR costo >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 4. RESERVAS DE EQUIPOS (laptops prestables)
-- ---------------------------------------------------------------------------

CREATE TABLE reservas_equipos (
  codigo           VARCHAR(20) NOT NULL,                      -- RES-0001
  equipo           VARCHAR(20) NOT NULL,                      -- FK equipos (validar es_prestable+Operativo en handler)
  solicitante_cod  VARCHAR(20) NOT NULL,                       -- FK usuarios
  fecha            DATE NOT NULL,
  hora_inicio      TIME NOT NULL,
  hora_fin         TIME NOT NULL,
  motivo           VARCHAR(300) NULL,
  estado           VARCHAR(20) NOT NULL DEFAULT 'Pendiente',  -- Pendiente|Aprobada|Rechazada|Devuelta|Anulada
  resuelto_cod     VARCHAR(20) NULL,                           -- FK usuarios (aprobó/rechazó)
  fecha_resolucion DATE NULL,
  observaciones    VARCHAR(300) NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_res_solicitante (solicitante_cod),
  KEY idx_res_estado (estado),
  CONSTRAINT fk_res_equipo     FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_res_solicitante FOREIGN KEY (solicitante_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_res_resuelve   FOREIGN KEY (resuelto_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_res_estado CHECK (estado IN ('Pendiente','Aprobada','Rechazada','Devuelta','Anulada')),
  CONSTRAINT chk_res_horas CHECK (hora_inicio < hora_fin),
  UNIQUE KEY uq_res_equipo_fecha_hora (equipo, fecha, hora_inicio)   -- cubre FK equipo (idx_res_equipo_fecha eliminado por redundante)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 5. INCIDENCIAS (reportadas por estudiante/docente sobre equipos o labs)
-- ---------------------------------------------------------------------------

CREATE TABLE incidencias (
  codigo         VARCHAR(20) NOT NULL,                        -- INC-0001
  equipo         VARCHAR(20) NULL,                            -- FK equipos (NULL = aula/general)
  laboratorio    VARCHAR(10) NULL,                            -- FK laboratorios
  reportado_cod  VARCHAR(20) NOT NULL,                        -- FK usuarios
  tipo           VARCHAR(30) NOT NULL,                         -- Hardware|Software|Red|Otro
  gravedad       VARCHAR(10) NOT NULL DEFAULT 'Media',         -- Baja|Media|Alta
  descripcion    VARCHAR(500) NOT NULL,
  estado         VARCHAR(20) NOT NULL DEFAULT 'Reportada',     -- Reportada|En atención|Resuelta|Rechazada
  asignado_cod   VARCHAR(20) NULL,                             -- FK usuarios (practicante/soporte)
  solucion       VARCHAR(500) NULL,
  fecha_solucion DATE NULL,
  creado         DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_inc_estado (estado),
  KEY idx_inc_equipo (equipo),
  KEY idx_inc_asignado (asignado_cod),
  CONSTRAINT fk_inc_equipo   FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_inc_lab      FOREIGN KEY (laboratorio) REFERENCES laboratorios (codigo),
  CONSTRAINT fk_inc_reporta FOREIGN KEY (reportado_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_inc_asigna   FOREIGN KEY (asignado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_inc_ancla   CHECK (equipo IS NOT NULL OR laboratorio IS NOT NULL),
  CONSTRAINT chk_inc_estado  CHECK (estado IN ('Reportada','En atención','Resuelta','Rechazada')),
  CONSTRAINT chk_inc_gravedad CHECK (gravedad IN ('Baja','Media','Alta')),
  CONSTRAINT chk_inc_tipo     CHECK (tipo IN ('Hardware','Software','Red','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 6. REPOSITORIO DE PROYECTOS (autor publica → Secretaría aprueba)
--    Archivos: reutiliza tabla `archivos` (entidad='proyectos', tipo_documento='proyecto')
-- ---------------------------------------------------------------------------

CREATE TABLE proyectos (
  codigo           VARCHAR(20) NOT NULL,                      -- PRJ-0001
  titulo           VARCHAR(200) NOT NULL,
  descripcion      VARCHAR(1000) NOT NULL,
  carrera          VARCHAR(10) NULL,                           -- FK carreras
  semestre         VARCHAR(10) NULL,                           -- FK semestres
  autor_cod        VARCHAR(20) NOT NULL,                       -- FK usuarios
  autores_ext      VARCHAR(500) NULL,                          -- colaboradores texto libre
  estado           VARCHAR(20) NOT NULL DEFAULT 'Pendiente',   -- Pendiente|Publicado|Rechazado
  aprobado_cod     VARCHAR(20) NULL,                            -- FK usuarios (Secretaría)
  fecha_aprobacion DATE NULL,
  vistas           INT UNSIGNED NOT NULL DEFAULT 0,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_prj_estado (estado),
  KEY idx_prj_autor (autor_cod),
  KEY idx_prj_carrera (carrera),
  CONSTRAINT fk_prj_carrera  FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT fk_prj_semestre FOREIGN KEY (semestre) REFERENCES semestres (codigo),
  CONSTRAINT fk_prj_autor    FOREIGN KEY (autor_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_prj_aprueba  FOREIGN KEY (aprobado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_prj_estado CHECK (estado IN ('Pendiente','Publicado','Rechazado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE proyectos_categorias (
  proyecto  VARCHAR(20) NOT NULL,
  categoria VARCHAR(30) NOT NULL,                              -- IA|Web|Móvil|Redes|Datos|Robotica|Otro
  PRIMARY KEY (proyecto, categoria),
  CONSTRAINT fk_pc_proyecto FOREIGN KEY (proyecto) REFERENCES proyectos (codigo) ON DELETE CASCADE,
  CONSTRAINT chk_pc_categoria CHECK (categoria IN ('IA','Web','Móvil','Redes','Datos','Robótica','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 7. MÓDULO DE PRÁCTICAS (labcontrol-style, 2026-09-11): asistencias de
--    practicantes, justificaciones, asistencia de emergencia y préstamos
--    de equipos a alumnos. 3NF: sin duplicar DNI/nombres — todo por FK.
-- ---------------------------------------------------------------------------

CREATE TABLE asistencias_practicantes (
  codigo           VARCHAR(20) NOT NULL,                      -- ASP-0001
  practicante      VARCHAR(20) NOT NULL,                       -- FK practicantes
  fecha            DATE NOT NULL,
  hora_entrada     TIME NOT NULL,
  hora_salida      TIME NULL,
  estado           VARCHAR(20) NOT NULL DEFAULT 'Presente',    -- Presente|Completa|Tardanza|Salida
  observaciones    VARCHAR(300) NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_asp_practicante_dia (practicante, fecha),
  KEY idx_asp_fecha (fecha),
  CONSTRAINT fk_asp_practicante FOREIGN KEY (practicante) REFERENCES practicantes (codigo),
  CONSTRAINT chk_asp_estado CHECK (estado IN ('Presente','Completa','Tardanza','Salida'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE justificaciones (
  codigo           VARCHAR(20) NOT NULL,                      -- JUS-0001
  practicante      VARCHAR(20) NOT NULL,                       -- FK practicantes
  fecha_falta      DATE NOT NULL,
  tipo             VARCHAR(20) NOT NULL DEFAULT 'Inasistencia', -- Tardanza|Inasistencia|Salida temprana
  motivo           VARCHAR(500) NOT NULL,
  estado           VARCHAR(20) NOT NULL DEFAULT 'Pendiente',  -- Pendiente|Aprobada|Rechazada
  revisado_por     VARCHAR(20) NULL,                            -- FK usuarios (jefe)
  revisado_en      DATETIME NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_jus_practicante_fecha (practicante, fecha_falta),
  KEY idx_jus_estado (estado),
  CONSTRAINT fk_jus_practicante FOREIGN KEY (practicante) REFERENCES practicantes (codigo),
  CONSTRAINT fk_jus_revisor FOREIGN KEY (revisado_por) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_jus_tipo CHECK (tipo IN ('Tardanza','Inasistencia','Salida temprana')),
  CONSTRAINT chk_jus_estado CHECK (estado IN ('Pendiente','Aprobada','Rechazada'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE asistencia_emergencia (
  codigo           VARCHAR(20) NOT NULL,                      -- AEM-0001
  practicante      VARCHAR(20) NOT NULL,                       -- FK practicantes
  fecha            DATE NOT NULL,
  hora             TIME NOT NULL,
  motivo           VARCHAR(500) NOT NULL,
  estado           VARCHAR(20) NOT NULL DEFAULT 'Pendiente',  -- Pendiente|Validada|Rechazada
  validado_por     VARCHAR(20) NULL,                            -- FK usuarios (jefe)
  validado_en      DATETIME NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado      DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_aem_practicante_fecha (practicante, fecha),
  KEY idx_aem_estado (estado),
  CONSTRAINT fk_aem_practicante FOREIGN KEY (practicante) REFERENCES practicantes (codigo),
  CONSTRAINT fk_aem_validador FOREIGN KEY (validado_por) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_aem_estado CHECK (estado IN ('Pendiente','Validada','Rechazada'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE prestamos_equipos (
  codigo           VARCHAR(20) NOT NULL,                      -- PRE-0001
  equipo          VARCHAR(20) NOT NULL,                       -- FK equipos
  estudiante      VARCHAR(20) NOT NULL,                       -- FK estudiantes
  fecha_prestamo  DATE NOT NULL,
  hora_prestamo   TIME NOT NULL,
  fecha_devolucion DATE NULL,
  hora_devolucion  TIME NULL,
  estado          VARCHAR(20) NOT NULL DEFAULT 'Prestado',    -- Prestado|Devuelto|Vencido
  observaciones   VARCHAR(300) NULL,
  registrado_por  VARCHAR(20) NOT NULL,                        -- FK usuarios (practicante/jefe/soporte)
  vigente_prestado TINYINT GENERATED ALWAYS AS (IF(estado = 'Prestado', 1, NULL)) STORED,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_pre_equipo_vigente (equipo, vigente_prestado),
  KEY idx_pre_estudiante (estudiante),
  KEY idx_pre_estado (estado),
  CONSTRAINT fk_pre_equipo FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_pre_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_pre_registrador FOREIGN KEY (registrado_por) REFERENCES usuarios (codigo),
  CONSTRAINT chk_pre_estado CHECK (estado IN ('Prestado','Devuelto','Vencido'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 8. SEGUIMIENTO DE EGRESADOS (2026-09-11, Secretaría Académica)
--    Flujo: sistema detecta candidatos → Secretaría confirma el egreso →
--    alumno queda en ESTADO egresado (EXISTS en egresos, mismo usuario
--    Estudiante) → auto-reporta seguimiento → Secretaría mide inserción.
--    "Mi Egreso" se desbloquea por flag (usuario.egresado), no por rol.
-- ---------------------------------------------------------------------------

CREATE TABLE egresos (
  codigo           VARCHAR(20) NOT NULL,                      -- EGR-0001
  estudiante       VARCHAR(20) NOT NULL,                       -- FK estudiantes
  carrera          VARCHAR(10) NOT NULL,                       -- snapshot al egreso
  semestre_fin     VARCHAR(10) NOT NULL,                      -- snapshot: último semestre
  promedio         DECIMAL(4,2) NOT NULL,                      -- snapshot: promedio al egreso
  fecha_egreso     DATE NOT NULL,
  confirmado_por   VARCHAR(20) NOT NULL,                        -- FK usuarios (Secretaría)
  obs              VARCHAR(300) NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_egreso_estudiante_carrera (estudiante, carrera),
  KEY idx_egresos_carrera (carrera),
  KEY idx_egresos_fecha (fecha_egreso),
  CONSTRAINT fk_egreso_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_egreso_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT fk_egreso_secretaria FOREIGN KEY (confirmado_por) REFERENCES usuarios (codigo),
  CONSTRAINT chk_egreso_promedio CHECK (promedio >= 0 AND promedio <= 20)
  -- (fecha no futura la valida el handler: MariaDB no admite CURDATE() en CHECK)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE seguimiento_egresados (
  codigo           VARCHAR(20) NOT NULL,                      -- SEG-0001
  egreso           VARCHAR(20) NOT NULL,                       -- FK egresos
  fecha            DATE NOT NULL,
  situacion        VARCHAR(30) NOT NULL,                       -- Trabajando|Buscando|Estudiando|Sin definir
  empresa          VARCHAR(120) NULL,                            -- solo si Trabajando (CHECK condicional)
  cargo            VARCHAR(120) NULL,
  fecha_ingreso    DATE NULL,                                   -- primer empleo
  rango_salarial   VARCHAR(20) NULL,                            -- rangos por privacidad, no montos
  relacion_carrera VARCHAR(20) NULL,                             -- Sí|Parcialmente|No
  nivel_estudios   VARCHAR(30) NULL,                             -- Ninguno|Técnico|Universitario|Maestría|Doctorado
  estudios_desc    VARCHAR(200) NULL,
  comentario       VARCHAR(500) NULL,
  creado           DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_seg_egreso_fecha (egreso, fecha),
  KEY idx_seg_situacion (situacion),
  CONSTRAINT fk_seg_egreso FOREIGN KEY (egreso) REFERENCES egresos (codigo) ON DELETE CASCADE,
  CONSTRAINT chk_seg_situacion CHECK (situacion IN ('Trabajando','Buscando','Estudiando','Sin definir')),
  CONSTRAINT chk_seg_cond_trabajando CHECK (
    (situacion = 'Trabajando' AND empresa IS NOT NULL AND cargo IS NOT NULL)
    OR (situacion <> 'Trabajando' AND empresa IS NULL AND cargo IS NULL)
  ),
  CONSTRAINT chk_seg_relacion CHECK (relacion_carrera IS NULL OR relacion_carrera IN ('Sí','Parcialmente','No')),
  CONSTRAINT chk_seg_rango CHECK (rango_salarial IS NULL OR rango_salarial IN ('<S/1000','S/1000-2500','S/2500-4000','>S/4000')),
  CONSTRAINT chk_seg_nivel CHECK (nivel_estudios IS NULL OR nivel_estudios IN ('Ninguno','Técnico','Universitario','Maestría','Doctorado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 7. SECUENCIAS de códigos nuevos
-- ---------------------------------------------------------------------------



-- ---------------------------------------------------------------------------
-- USUARIO MYSQL DEDICADO (least privilege)
-- ---------------------------------------------------------------------------

CREATE USER IF NOT EXISTS 'gestion_app'@'localhost' IDENTIFIED BY 'GEST2026app';
GRANT SELECT, INSERT, UPDATE, DELETE ON gestion_estudiantes.* TO 'gestion_app'@'localhost';
FLUSH PRIVILEGES;
