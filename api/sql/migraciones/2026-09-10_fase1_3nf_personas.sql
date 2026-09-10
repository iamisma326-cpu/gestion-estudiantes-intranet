-- ============================================================================
-- FASE 1 (Normalización 3NF) — Estructuras paralelas, SIN tocar datos
-- Crea: personas (tabla raíz) + persona_id en usuarios/estudiantes/docentes
--        + catálogos de tipos de trámite y requisitos
-- Reversibles: toda columna nueva es NULL-able + sin FK aún (Fase 3)
-- ============================================================================

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- personas: tabla raíz (usuario/estudiante/docente heredan de ella)
-- ---------------------------------------------------------------------------

CREATE TABLE personas (
  id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  tipo_documento VARCHAR(20)  NOT NULL DEFAULT 'DNI',   -- DNI|Carné de Extranjería|Pasaporte
  numero_documento VARCHAR(20) NOT NULL,                -- 74296138
  apellidos    VARCHAR(100) NOT NULL,
  nombres      VARCHAR(100) NOT NULL,
  sexo         CHAR(1)      NULL,                       -- M|F (nullable: admins no tienen)
  fecha_nac    DATE         NULL,                       -- nullable: admins no tienen
  direccion    VARCHAR(255) NULL,
  distrito     VARCHAR(100) NULL,
  telefono     VARCHAR(30)  NULL,
  correo       VARCHAR(120) NULL,
  creado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado  DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_personas_documento (tipo_documento, numero_documento),
  KEY idx_personas_apellidos (apellidos),
  CONSTRAINT chk_personas_sexo CHECK (sexo IS NULL OR sexo IN ('M','F'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- Columnas puente persona_id (se pueblan en Fase 2, FKs en Fase 3)
-- ---------------------------------------------------------------------------

ALTER TABLE usuarios
  ADD COLUMN persona_id BIGINT UNSIGNED NULL AFTER codigo,
  ADD KEY idx_usuarios_persona (persona_id);

ALTER TABLE estudiantes
  ADD COLUMN persona_id BIGINT UNSIGNED NULL AFTER codigo,
  ADD KEY idx_estudiantes_persona (persona_id);

ALTER TABLE docentes
  ADD COLUMN persona_id BIGINT UNSIGNED NULL AFTER codigo,
  ADD KEY idx_docentes_persona (persona_id);

-- ---------------------------------------------------------------------------
-- 3NF en trámites: nombre de requisito dependía del tipo de trámite, no
-- de la instancia → catálogo tipos_requisitos + catálogo de requisitos
-- por tipo (tramite_requisitos queda solo con FKs + estado)
-- ---------------------------------------------------------------------------

CREATE TABLE tipos_tramite (
  codigo  VARCHAR(10) NOT NULL,                       -- TT01
  tipo    VARCHAR(40) NOT NULL,                       -- 'Carné de Medio Pasaje' (valor de tramites.tipo)
  orden   INT NOT NULL DEFAULT 1,
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_tipos_tramite_tipo (tipo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE requisitos_tipos_tramite (
  tipo_tramite  VARCHAR(10) NOT NULL,                 -- FK tipos_tramite
  orden         INT NOT NULL,                         -- posición en la lista
  requisito     VARCHAR(100) NOT NULL,                -- nombre del requisito
  PRIMARY KEY (tipo_tramite, orden),
  CONSTRAINT fk_rtt_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES tipos_tramite (codigo) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 3NF en pagos: pagos.tipo era derivable de conceptos_pago.tipo (transitiva)
-- → catálogo tipos_pago con el que se vincula conceptos_pago
-- ---------------------------------------------------------------------------

CREATE TABLE tipos_pago (
  codigo  VARCHAR(10) NOT NULL,                       -- TPM/MEN/TRA/OTR
  nombre  VARCHAR(30) NOT NULL,                      -- Matrícula|Mensual|Trámite|Otro
  PRIMARY KEY (codigo),
  UNIQUE KEY uq_tipos_pago_nombre (nombre)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- datos_remitente = backup temporal de la Fase 2: congela el DNI/usuario
-- original de cada registro antes del UPDATE masivo, para auditoría/reversión
-- ---------------------------------------------------------------------------

CREATE TABLE datos_remitente (
  entidad    VARCHAR(30) NOT NULL,                    -- estudiantes|docentes|usuarios
  registro   VARCHAR(20) NOT NULL,                    -- código E0001/D001/U001
  remitente  VARCHAR(60) NOT NULL,                    -- valor original de dni/usuario
  creado     DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (entidad, registro)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
