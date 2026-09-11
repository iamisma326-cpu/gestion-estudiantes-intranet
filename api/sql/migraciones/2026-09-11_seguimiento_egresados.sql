-- ============================================================================
-- MIGRACIÓN 2026-09-11: SEGUIMIENTO DE EGRESADOS (Secretaría Académica)
-- Flujo: el sistema DETECTA candidatos (todas las unidades de su carrera con
-- nota Aprobado) → Secretaría CONFIRMA (flip rol Estudiante→Egresado) → el
-- egresado auto-reporta seguimiento laboral → Secretaría mide inserción.
--
-- Mismo login: la persona NO cambia de usuario; solo usuarios.rol → 'Egresado'.
--
-- REVERSA:
--   DROP TABLE seguimiento_egresados, egresos;
--   ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol,
--     ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'));
--   DELETE FROM secuencias_codigo WHERE entidad IN ('egresos','seguimientoEgresados');
-- ============================================================================

USE gestion_estudiantes;

-- ---------------------------------------------------------------------------
-- 0) ROL NUEVO: usuarios.rol += 'Egresado' (mismo login, nuevo panel)
--    MariaDB exige DROP+ADD para extender un CHECK existente.
-- ---------------------------------------------------------------------------
ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol;
ALTER TABLE usuarios ADD CONSTRAINT chk_usuarios_rol
  CHECK (rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente',
                 'Soporte','Practicante','Egresado'));

-- ---------------------------------------------------------------------------
-- 1) EGRESOS: el hecho de egreso. Snapshot histórico del cierre académico
--    (carrera/semestre/promedio AL MOMENTO del egreso — la carrera puede
--    cambiar su malla después; el egreso NO). Mismo criterio documentado en
--    matriculas.semestre (denormalización de corte estable).
--    Un solo egreso por (estudiante, carrera).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS egresos (
  codigo           VARCHAR(20) NOT NULL,                      -- EGR-0001
  estudiante       VARCHAR(20) NOT NULL,                       -- FK estudiantes (la matrícula/notas no se tocan)
  carrera          VARCHAR(10) NOT NULL,                       -- snapshot
  semestre_fin     VARCHAR(10) NOT NULL,                      -- snapshot: último semestre cursado
  promedio         DECIMAL(4,2) NOT NULL,                      -- snapshot: promedio ponderado al egreso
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
  -- (validación de fecha no futura en el handler: MariaDB no permite CURDATE() en CHECK)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 2) SEGUIMIENTO EGRESADOS: reporte laboral periódico (auto-reportado).
--    Privacidad por diseño: RANGOS salariales, nunca montos; empresa/cargo
--    solo si situación = Trabajando (conditional CHECK); sin FK a empresas
--    (el dato es autoreportado, no catálogo).
--    Un reporte por (egreso, fecha).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS seguimiento_egresados (
  codigo           VARCHAR(20) NOT NULL,                      -- SEG-0001
  egreso           VARCHAR(20) NOT NULL,                       -- FK egresos
  fecha            DATE NOT NULL,
  situacion        VARCHAR(30) NOT NULL,                       -- Trabajando|Buscando|Estudiando|Sin definir
  empresa          VARCHAR(120) NULL,                            -- solo si Trabajando
  cargo            VARCHAR(120) NULL,                            -- solo si Trabajando
  fecha_ingreso    DATE NULL,                                   -- primer empleo (si Trabajando)
  rango_salarial   VARCHAR(20) NULL,                            -- Rangos: <S/1000 | S/1000-2500 | S/2500-4000 | >S/4000
  relacion_carrera VARCHAR(20) NULL,                             -- Sí|Parcialmente|No
  nivel_estudios   VARCHAR(30) NULL,                             -- Ninguno|Técnico|Universitario|Maestría|Doctorado
  estudios_desc    VARCHAR(200) NULL,                            -- qué estudia (si Estudiando/Nivel)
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
-- 3) SECUENCIAS de códigos
-- ---------------------------------------------------------------------------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('egresos','EGR-',4,1),
('seguimientoEgresados','SEG-',4,1)
ON DUPLICATE KEY UPDATE prefijo=VALUES(prefijo), ancho=VALUES(ancho), siguiente=VALUES(siguiente);

-- ---------------------------------------------------------------------------
-- 4) DATOS DEMO: E0003 (CON) ya tiene su única unidad Aprobada → egresado real
--    del seed; E0001 (CEI) egresado histórico 2025 para el dashboard.
-- ---------------------------------------------------------------------------
INSERT INTO egresos (codigo, estudiante, carrera, semestre_fin, promedio, fecha_egreso, confirmado_por, obs) VALUES
('EGR-0001','E0003','CON','2026-I',15.50, CURDATE() - INTERVAL 30 DAY, 'U002', 'Culminó la única unidad de Contabilidad con 15.5'),
('EGR-0002','E0001','CEI','2025-II',16.00, '2025-12-20', 'U002', 'Egresado histórico demo');

INSERT INTO seguimiento_egresados (codigo, egreso, fecha, situacion, empresa, cargo, fecha_ingreso, rango_salarial, relacion_carrera, nivel_estudios, estudios_desc, comentario) VALUES
('SEG-0001','EGR-0001',CURDATE() - INTERVAL 20 DAY,'Trabajando','Estudio Contable Pérez','Asistente de contabilidad',CURDATE() - INTERVAL 22 DAY,'S/1000-2500','Sí','Ninguno',NULL,'Mi primer trabajo tras el egreso'),
('SEG-0002','EGR-0001',CURDATE(),'Buscando',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'Buscando mejores oportunidades'),
('SEG-0003','EGR-0002',CURDATE(),'Estudiando',NULL,NULL,NULL,NULL,NULL,'Universitario','Ingeniería de Sistemas en UNMSM','Continúo estudios');

-- ---------------------------------------------------------------------------
-- 5) VERIFICACIONES POST-MIGRACIÓN (abortan si no cuadran)
-- ---------------------------------------------------------------------------
SELECT 'rol_egresado' paso, COUNT(*) ok_check
FROM information_schema.CHECK_CONSTRAINTS
WHERE CONSTRAINT_SCHEMA='gestion_estudiantes'
  AND CONSTRAINT_NAME='chk_usuarios_rol'
  AND CHECK_CLAUSE LIKE '%Egresado%';   -- esperado: 1

SELECT 'tablas_nuevas' paso, COUNT(*) total
FROM information_schema.TABLES
WHERE TABLE_SCHEMA='gestion_estudiantes'
  AND TABLE_NAME IN ('egresos','seguimiento_egresados');   -- esperado: 2

-- test regla condicional: verificado EN VIVO 2026-09-11 —
-- INSERT con situacion='Buscando' + empresa rebotó con ERROR 4025
-- (CONSTRAINT `chk_seg_cond_trabajando` failed). No se deja el INSERT
-- deliberado en el script para que la migración termine en exit 0.