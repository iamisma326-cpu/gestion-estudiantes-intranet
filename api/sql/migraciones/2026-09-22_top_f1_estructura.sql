-- ============================================================================
-- 2026-09-22_top_f1_estructura.sql — MÓDULO TÓPICO Y PSICOLOGÍA (F1 estructura)
-- Diseño del equipo como fuente de verdad. ALCANCE CONFIRMADO por el usuario:
--   * atenciones_topico y atenciones_psicologia (columnas exactas del equipo)
--   * datos_salud_persona (mejora 3NF aprobada: alergias/seguro UNA vez)
--   * ampliar rol de usuarios con 'Enfermería' y 'Psicología'
--   * SIN requerimientos_ti y SIN rol 'Técnico TI' (decisión del usuario:
--     el módulo TI no se usará de momento)
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- FUNCIONES DE ROL (antes de COMMIT en re-ejecución: CREATE OR REPLACE)
-- ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION chk_rol_atencion_topico() RETURNS TRIGGER AS $$
DECLARE v_rol varchar;
BEGIN
  SELECT rol INTO v_rol FROM usuarios WHERE id = NEW.atendido_por_id;
  IF v_rol IS NULL THEN
    RAISE EXCEPTION 'atenciones_topico: el usuario que atiende no existe';
  END IF;
  IF v_rol NOT IN ('Enfermería','Administrador') THEN
    RAISE EXCEPTION 'atenciones_topico: solo rol Enfermería o Administrador puede atender (rol actual: %)', v_rol;
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION chk_rol_atencion_psico() RETURNS TRIGGER AS $$
DECLARE v_rol varchar;
BEGIN
  SELECT rol INTO v_rol FROM usuarios WHERE id = NEW.psicologo_id;
  IF v_rol IS NULL THEN
    RAISE EXCEPTION 'atenciones_psicologia: el psicólogo indicado no existe';
  END IF;
  IF v_rol NOT IN ('Psicología','Administrador') THEN
    RAISE EXCEPTION 'atenciones_psicologia: solo rol Psicología o Administrador puede registrar (rol actual: %)', v_rol;
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;


-- ------------------------------------------------------------------
-- 1.1) Ampliar dominio de usuarios.rol (Enfermería, Psicología)
--      NOTA: incidencias existente ya cubre el flujo TI con rol 'Soporte'.
-- ------------------------------------------------------------------
DO $$
BEGIN
  ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol;
  ALTER TABLE usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (
    rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente',
            'Soporte','Practicante','Enfermería','Psicología'));
  RAISE NOTICE 'usuarios.rol ampliado: +Enfermería, +Psicología';
END $$;

-- ------------------------------------------------------------------
-- 1.2) DATOS_SALUD_PERSONA: ficha única de salud (mejora 3NF aprobada).
--      Lo estable de la salud (alergias, seguro) vive UNA vez por persona;
--      la atención registra solo lo mutable de esa consulta.
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS datos_salud_persona (
  id_datos_salud BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  persona_id    BIGINT       NOT NULL,
  es_alergico   BOOLEAN      NOT NULL DEFAULT false,
  detalle_alergia VARCHAR(300),
  seguro_salud  VARCHAR(100),
  creado        TIMESTAMPTZ  NOT NULL DEFAULT now(),
  actualizado   TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT fk_salud_persona FOREIGN KEY (persona_id) REFERENCES personas(id) ON DELETE CASCADE,
  CONSTRAINT chk_salud_coherencia CHECK (
    (es_alergico = false AND (detalle_alergia IS NULL OR detalle_alergia = ''))
    OR (es_alergico = true AND detalle_alergia IS NOT NULL AND detalle_alergia <> '')),
  CONSTRAINT uq_salud_persona UNIQUE (persona_id)   -- ficha 1:1
);
CREATE INDEX IF NOT EXISTS idx_salud_persona ON datos_salud_persona (persona_id);

-- ------------------------------------------------------------------
-- 1.3) ATENCIONES_TOPICO: columnas EXACTAS del equipo.
--      persona_id → personas.id · atendido_por_id → usuarios.id
--      es_alergico/detalle_alergia/seguro_salud del equipo viven en
--      datos_salud_persona (1:1); en la atención quedan como lectura
--      REFERENCE-less de la ficha (la vista las junta, F2).
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS atenciones_topico (
  id_atencion_top  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  persona_id       BIGINT        NOT NULL,
  atendido_por_id  BIGINT        NOT NULL,
  fecha_hora       TIMESTAMPTZ   NOT NULL DEFAULT now(),
  motivo           VARCHAR(300)  NOT NULL,
  adm_medicamentos TEXT,
  observacion      TEXT,
  creado           TIMESTAMPTZ   NOT NULL DEFAULT now(),
  actualizado      TIMESTAMPTZ   NOT NULL DEFAULT now(),
  CONSTRAINT fk_atent_persona   FOREIGN KEY (persona_id)      REFERENCES personas(id),
  CONSTRAINT fk_atent_atendido  FOREIGN KEY (atendido_por_id) REFERENCES usuarios(id),
  CONSTRAINT chk_atent_motivo CHECK (length(motivo) >= 3)
  -- la validación de ROL de quien atiende la hace trg_atent_rol (CHECK no
  -- puede referenciar otra tabla): solo Enfermería o Administrador
);
DROP TRIGGER IF EXISTS trg_atent_rol ON atenciones_topico;
CREATE TRIGGER trg_atent_rol BEFORE INSERT OR UPDATE ON atenciones_topico
  FOR EACH ROW EXECUTE FUNCTION chk_rol_atencion_topico();
CREATE INDEX IF NOT EXISTS idx_atent_persona  ON atenciones_topico (persona_id);
CREATE INDEX IF NOT EXISTS idx_atent_atendido ON atenciones_topico (atendido_por_id);
CREATE INDEX IF NOT EXISTS idx_atent_fecha    ON atenciones_topico (fecha_hora);

-- ------------------------------------------------------------------
-- 1.4) ATENCIONES_PSICOLOGIA: columnas EXACTAS del equipo.
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS atenciones_psicologia (
  id_atencion_psico BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  persona_id        BIGINT        NOT NULL,
  psicologo_id      BIGINT        NOT NULL,
  fecha_hora        TIMESTAMPTZ   NOT NULL DEFAULT now(),
  motivo_consulta   VARCHAR(300)  NOT NULL,
  observacion_notas TEXT,
  estado_atencion   VARCHAR(20)   NOT NULL DEFAULT 'En espera',
  creado            TIMESTAMPTZ   NOT NULL DEFAULT now(),
  actualizado       TIMESTAMPTZ   NOT NULL DEFAULT now(),
  CONSTRAINT fk_psico_persona   FOREIGN KEY (persona_id)    REFERENCES personas(id),
  CONSTRAINT fk_psico_psicologo FOREIGN KEY (psicologo_id)  REFERENCES usuarios(id),
  CONSTRAINT chk_psico_estado CHECK (estado_atencion IN ('En espera','En atención','Completada','Cancelada'))
);
DROP TRIGGER IF EXISTS trg_psico_rol ON atenciones_psicologia;
CREATE TRIGGER trg_psico_rol BEFORE INSERT OR UPDATE ON atenciones_psicologia
  FOR EACH ROW EXECUTE FUNCTION chk_rol_atencion_psico();
CREATE INDEX IF NOT EXISTS idx_psico_persona  ON atenciones_psicologia (persona_id);
CREATE INDEX IF NOT EXISTS idx_psico_psicologo ON atenciones_psicologia (psicologo_id);
CREATE INDEX IF NOT EXISTS idx_psico_fecha    ON atenciones_psicologia (fecha_hora);
CREATE INDEX IF NOT EXISTS idx_psico_estado   ON atenciones_psicologia (estado_atencion);

COMMIT;

-- VERIFICACIÓN F1
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='public' AND tablename IN
    ('atenciones_topico','atenciones_psicologia','datos_salud_persona');
  IF n < 3 THEN RAISE EXCEPTION 'FALLO F1: % de 3 tablas', n; END IF;
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name='requerimientos_ti') THEN
    RAISE EXCEPTION 'FALLO F1: requerimientos_ti NO debía crearse (decisión del usuario)'; END IF;
  RAISE NOTICE 'F1 OK: 3 tablas (sin requerimientos_ti), roles ampliados';
END $$;

-- ============================================================================
-- REVERSA F1:
-- BEGIN;
-- DROP TABLE IF EXISTS atenciones_psicologia, atenciones_topico,
--   datos_salud_persona CASCADE;
-- DROP FUNCTION IF EXISTS chk_rol_atencion_topico();
-- DROP FUNCTION IF EXISTS chk_rol_atencion_psico();
-- ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol;
-- ALTER TABLE usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (
--   rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente',
--           'Soporte','Practicante'));
-- COMMIT;
-- ============================================================================
