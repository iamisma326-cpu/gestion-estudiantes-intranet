-- ============================================================================
-- MÓDULO SOPORTE TÉCNICO + RESERVAS + INCIDENCIAS + PROYECTOS (2026-09-10)
-- 11 tablas nuevas, estructura 3NF del sistema (personas raíz, catálogos FK,
-- códigos legibles vía secuencias_codigo, CHECKs de dominio).
-- Dominio inspirado en labcontrol, adaptado a NUESTRO modelo normalizado.
-- ============================================================================

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- 0. ROL ampliado: Soporte y Practicante
-- ---------------------------------------------------------------------------

ALTER TABLE usuarios
  DROP CONSTRAINT chk_usuarios_rol;
ALTER TABLE usuarios
  ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'));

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
  KEY idx_res_equipo_fecha (equipo, fecha),
  KEY idx_res_solicitante (solicitante_cod),
  KEY idx_res_estado (estado),
  CONSTRAINT fk_res_equipo     FOREIGN KEY (equipo) REFERENCES equipos (codigo),
  CONSTRAINT fk_res_solicitante FOREIGN KEY (solicitante_cod) REFERENCES usuarios (codigo),
  CONSTRAINT fk_res_resuelve   FOREIGN KEY (resuelto_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  CONSTRAINT chk_res_estado CHECK (estado IN ('Pendiente','Aprobada','Rechazada','Devuelta','Anulada')),
  CONSTRAINT chk_res_horas CHECK (hora_inicio < hora_fin),
  UNIQUE KEY uq_res_equipo_fecha_hora (equipo, fecha, hora_inicio)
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
-- 7. SECUENCIAS de códigos nuevos
-- ---------------------------------------------------------------------------

INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('laboratorios','LB',1,4),
('equipos','EQ-',4,13),
('mantenimientos','MT-',4,3),
('practicantes','P',3,3),
('reservasEquipos','RES-',4,4),
('incidencias','INC-',4,4),
('proyectos','PRJ-',4,4);
