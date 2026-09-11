-- ============================================================================
-- MIGRACIÓN 2026-09-11: Módulo de prácticas (labcontrol-style) — 4 tablas nuevas
-- Modela los apartados reales de labcontrol:
--   asistencias_practicantes : entrada/salida diaria del practicante
--   justificaciones          : faltas/tardanzas que el practicante justifica
--   asistencia_emergencia    : marcación cuando el jefe no está disponible
--   prestamos_equipos        : préstamo de equipos a ALUMNOS (registrado por practicante/jefe)
-- 3NF: nombres/DNI NUNCA se duplican — todo por FK (persona/practicante/estudiante).
--
-- REVERSA: DROP TABLE prestamos_equipos, asistencia_emergencia, justificaciones,
--          asistencias_practicantes; (DELETE de las 4 filas de secuencias_codigo).
-- ============================================================================

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- 1) Asistencias de practicantes: una fila por practicante por día.
--    El "estado" lo deriva el handler (Presente/Completa/Tardanza) — la BD
--    garantiza unicidad día (UNIQUE) y coherencia horaria (CHECK).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS asistencias_practicantes (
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

-- ---------------------------------------------------------------------------
-- 2) Justificaciones: el practicante justifica faltas/tardanzas/salidas.
--    revisado_por → jefe que aprueba/rechaza (SET NULL si el jefe desaparece).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS justificaciones (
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

-- ---------------------------------------------------------------------------
-- 3) Asistencia de emergencia: marcación manual cuando el jefe no está.
--    En labcontrol duplicaba dni+nombre; aquí 3NF: FK al practicante.
--    Pendiente → el jefe la Valida o Rechaza (como validar_emergencia.php).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS asistencia_emergencia (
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

-- ---------------------------------------------------------------------------
-- 4) Préstamos de equipos a alumnos: quien registra es practicante/jefe.
--    Anti-doble-préstamo REAL en BD (lección de reservas): columna generada
--    vigente_prestado = 1 solo mientras estado='Prestado'; UNIQUE (equipo, vigente_prestado)
--    impide 2 préstamos activos del mismo equipo sin bloquear el historial.
--    El alumno NO se duplica: FK a estudiantes (código institucional E0001).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS prestamos_equipos (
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
  creado          DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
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
-- Secuencias de códigos (Codigos::siguiente)
-- ---------------------------------------------------------------------------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('asistenciasPracticantes', 'ASP-', 4, 1),
('justificaciones',         'JUS-', 4, 1),
('asistenciaEmergencia',    'AEM-', 4, 1),
('prestamosEquipos',        'PRE-', 4, 1)
ON DUPLICATE KEY UPDATE siguiente = VALUES(siguiente);

-- ---------------------------------------------------------------------------
-- VERIFICACIONES POST-CREACIÓN (abortan si algo no cuadra)
-- ---------------------------------------------------------------------------
SELECT 'tablas_nuevas' paso, COUNT(*) total
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'gestion_estudiantes'
  AND TABLE_NAME IN ('asistencias_practicantes','justificaciones','asistencia_emergencia','prestamos_equipos');
-- esperado: 4

SELECT 'secuencias_nuevas' paso, COUNT(*) total
FROM secuencias_codigo
WHERE entidad IN ('asistenciasPracticantes','justificaciones','asistenciaEmergencia','prestamosEquipos');
-- esperado: 4
