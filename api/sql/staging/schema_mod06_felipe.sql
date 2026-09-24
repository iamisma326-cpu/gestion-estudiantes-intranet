-- ============================================================================
-- 🗄️ ESQUEMA SOBERANO mod06: EGRESADOS Y TITULACIÓN (Equipo 06)
-- Portado desde db_intranet_iestp local (schema 3.2.0) a las reglas del
-- proyecto: FKs INT al core de Felipe, DDL idempotente, snake_case.
-- Historia: diseño del equipo 06 — egreso como hecho único por
-- estudiante+carrera, seguimiento laboral, expediente de titulación con
-- checklist y validación por rol. Verificado con negativas en
-- gestion-estudiantes-intranet.
-- ============================================================================

-- 1. Egresos: el hecho de egresar (único por estudiante+carrera)
CREATE TABLE IF NOT EXISTS mod06.egresos (
    id SERIAL PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL UNIQUE,
    estudiante_id INT NOT NULL REFERENCES core.estudiantes(id) ON DELETE RESTRICT,
    carrera_id INT NOT NULL REFERENCES core.carreras(id) ON DELETE RESTRICT,
    periodo_fin_id INT NULL REFERENCES core.periodos_academicos(id) ON DELETE SET NULL,
    promedio NUMERIC(4,2) NOT NULL CHECK (promedio BETWEEN 0 AND 20),
    fecha_egreso DATE NOT NULL,
    confirmado_por_id INT NULL REFERENCES core.usuarios(id) ON DELETE SET NULL,
    obs TEXT,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (estudiante_id, carrera_id)   -- un egreso por carrera
);
CREATE INDEX IF NOT EXISTS idx_egresos_estudiante ON mod06.egresos (estudiante_id);

-- 2. Seguimiento laboral de egresados (encuesta de inserción)
CREATE TABLE IF NOT EXISTS mod06.seguimiento_egresados (
    id SERIAL PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL UNIQUE,
    egreso_id INT NOT NULL REFERENCES mod06.egresos(id) ON DELETE CASCADE,
    fecha DATE NOT NULL DEFAULT CURRENT_DATE,
    situacion VARCHAR(30) NOT NULL CHECK (situacion IN ('Trabajando','Buscando','Estudiando','Sin definir')),
    empresa VARCHAR(150),
    cargo VARCHAR(100),
    fecha_ingreso DATE NULL,
    rango_salarial VARCHAR(20) CHECK (rango_salarial IS NULL OR rango_salarial IN ('<S/1000','S/1000-2500','S/2500-4000','>S/4000')),
    relacion_carrera VARCHAR(15) CHECK (relacion_carrera IS NULL OR relacion_carrera IN ('Sí','Parcialmente','No')),
    nivel_estudios VARCHAR(20) CHECK (nivel_estudios IS NULL OR nivel_estudios IN ('Ninguno','Técnico','Universitario','Maestría','Doctorado')),
    estudios_desc VARCHAR(200),
    comentario VARCHAR(300),
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- si está Trabajando, exige empresa y cargo (coherencia)
    CONSTRAINT chk_seg_trabajando CHECK (
      (situacion='Trabajando' AND empresa IS NOT NULL AND cargo IS NOT NULL)
      OR (situacion<>'Trabajando' AND empresa IS NULL AND cargo IS NULL))
);
CREATE INDEX IF NOT EXISTS idx_seg_egreso ON mod06.seguimiento_egresados (egreso_id);

-- 3. Catálogo de requisitos de titulación (con rol autorizado a validar)
CREATE TABLE IF NOT EXISTS mod06.requisitos_catalogo (
    id SERIAL PRIMARY KEY,
    codigo VARCHAR(15) NOT NULL UNIQUE,
    categoria VARCHAR(50) NOT NULL CHECK (categoria IN ('Documentos administrativos','Documentos académicos','Pagos')),
    nombre_requisito VARCHAR(150) NOT NULL UNIQUE,
    -- roles del core de Felipe (sin acentos): quien puede validar el requisito
    rol_autorizado VARCHAR(50) NOT NULL CHECK (rol_autorizado IN
        ('Admin','Secretaria','Tesoreria','Docente','Alumno')),
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

-- 4. Expediente de titulación: 1 incompleto por estudiante+carrera
--    (el completo es histórico; el índice parcial lo garantiza)
CREATE TABLE IF NOT EXISTS mod06.expedientes (
    id SERIAL PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL UNIQUE,
    estudiante_id INT NOT NULL REFERENCES core.estudiantes(id) ON DELETE RESTRICT,
    carrera_id INT NOT NULL REFERENCES core.carreras(id) ON DELETE RESTRICT,
    estado_general VARCHAR(20) NOT NULL DEFAULT 'Pendiente' CHECK (estado_general IN ('Pendiente','En revisión','Observado','Completo')),
    fecha_apertura DATE NOT NULL DEFAULT CURRENT_DATE CHECK (fecha_apertura <= CURRENT_DATE),
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
-- UN expediente VIGENTE (incompleto) por estudiante+carrera
CREATE UNIQUE INDEX IF NOT EXISTS uq_exp_vigente
  ON mod06.expedientes (estudiante_id, carrera_id)
  WHERE estado_general <> 'Completo';
CREATE INDEX IF NOT EXISTS idx_exp_estudiante ON mod06.expedientes (estudiante_id);

-- 5. Detalle del expediente: checklist requisito por requisito
CREATE TABLE IF NOT EXISTS mod06.expedientes_detalle (
    id SERIAL PRIMARY KEY,
    expediente_id INT NOT NULL REFERENCES mod06.expedientes(id) ON DELETE CASCADE,
    requisito_id INT NOT NULL REFERENCES mod06.requisitos_catalogo(id) ON DELETE RESTRICT,
    estado VARCHAR(20) NOT NULL DEFAULT 'Pendiente' CHECK (estado IN ('Pendiente','Validado','Observado')),
    observacion VARCHAR(300),
    evaluado_por_id INT NULL REFERENCES core.usuarios(id) ON DELETE SET NULL,
    evaluado_en TIMESTAMP WITH TIME ZONE NULL,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- coherencia: solo si NO está Pendiente debe tener evaluador y fecha
    CONSTRAINT chk_expdet_eval CHECK (
      (estado='Pendiente' AND evaluado_por_id IS NULL AND evaluado_en IS NULL)
      OR (estado<>'Pendiente' AND evaluado_por_id IS NOT NULL AND evaluado_en IS NOT NULL)),
    UNIQUE (expediente_id, requisito_id)
);
CREATE INDEX IF NOT EXISTS idx_expdet_expediente ON mod06.expedientes_detalle (expediente_id);

-- ============================================================================
-- SEMILLA: los 6 requisitos reales de titulación del instituto
-- (roles adaptados al catálogo de Felipe: Secretaría→Secretaria)
-- ============================================================================
INSERT INTO mod06.requisitos_catalogo (codigo, categoria, nombre_requisito, rol_autorizado) VALUES
  ('RQ-ADM-01','Documentos administrativos','Ficha de egresado','Secretaria'),
  ('RQ-ADM-02','Documentos administrativos','Copia de DNI','Secretaria'),
  ('RQ-ACA-01','Documentos académicos','Certificado de estudios','Secretaria'),
  ('RQ-ACA-02','Documentos académicos','Constancia de no adeudo de biblioteca','Secretaria'),
  ('RQ-ACA-03','Documentos académicos','Constancia de práctica preprofesional','Secretaria'),
  ('RQ-PAG-01','Pagos','Pago de derecho de titulación','Tesoreria')
ON CONFLICT (codigo) DO NOTHING;
