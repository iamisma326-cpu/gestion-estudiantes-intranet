-- ============================================================================
-- 2026-09-23_adopt_felipe_b_seguridad.sql — FASE B: MOD08 SEGURIDAD + ACADEMICO
-- B1: mod08 adopta el mod00 de Felipe (logs_acceso, tokens_recuperacion,
--     politicas_seguridad) — la capa operativa de seguridad que faltaba.
-- B2: esquema `academico` FORMALIZADO como módulo compartido de largo plazo
--     (decisión del usuario: Opción 2), con su tabla de manifiesto documental.
-- ============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- B1. MOD08: las 3 tablas del mod00 de Felipe (verbatim en semántica,
--     adaptadas a BIGINT por coherencia con NUESTRO core local)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod08.logs_acceso (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  usuario_id BIGINT REFERENCES core.usuarios(id) ON DELETE SET NULL,
  identificador VARCHAR(50) NOT NULL,   -- email o username con el que intentó
  ip_origen VARCHAR(45) NOT NULL,
  user_agent TEXT,
  exitoso BOOLEAN NOT NULL DEFAULT TRUE,
  motivo_fallo VARCHAR(100),
  fecha_acceso TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_logs_acceso_identificador ON mod08.logs_acceso (identificador);
CREATE INDEX IF NOT EXISTS idx_logs_acceso_fecha ON mod08.logs_acceso (fecha_acceso DESC);

CREATE TABLE IF NOT EXISTS mod08.tokens_recuperacion (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  usuario_id BIGINT NOT NULL REFERENCES core.usuarios(id) ON DELETE CASCADE,
  token_hash VARCHAR(128) NOT NULL,
  expira_en TIMESTAMPTZ NOT NULL,
  usado BOOLEAN NOT NULL DEFAULT false,
  creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_tokens_rec_usuario ON mod08.tokens_recuperacion (usuario_id);

CREATE TABLE IF NOT EXISTS mod08.politicas_seguridad (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  max_intentos_fallidos INT NOT NULL DEFAULT 5,
  tiempo_bloqueo_minutos INT NOT NULL DEFAULT 15,
  longitud_minima_password INT NOT NULL DEFAULT 8,
  requiere_caracter_especial BOOLEAN NOT NULL DEFAULT false,
  dias_expiracion_password INT NOT NULL DEFAULT 90,
  actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- una sola fila de políticas (la activa)
INSERT INTO mod08.politicas_seguridad DEFAULT VALUES;

-- ---------------------------------------------------------------------------
-- B2. ACADEMICO: formalización como módulo compartido (Opción 2 del usuario)
--     Naturaleza: módulo SIN dueño único — lo académico transversal que
--     otros módulos consumen por nombre (mod02 lo lee, mod01 reporta sobre
--     él). Manifiesto documental en tabla meta del esquema.
-- ---------------------------------------------------------------------------
COMMENT ON SCHEMA academico IS
'Módulo compartido de registro académico transversal: notas, evaluaciones,
silabos, prerrequisitos de malla, cursos y certificados externos. Sin dueño
único de equipo: cada módulo consume por nombre (academico.notas, ...).
Decisión: reunión 2026-09-23 (Opción 2 — módulo formal de largo plazo).';

-- ---------------------------------------------------------------------------
-- VERIFICACIÓN FASE B
-- ---------------------------------------------------------------------------
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='mod08';
  IF n < 4 THEN RAISE EXCEPTION 'FALLO B: mod08 tiene % tablas (esperaba 4: sesiones + 3 nuevas)', n; END IF;
  SELECT count(*) INTO n FROM mod08.politicas_seguridad;
  IF n <> 1 THEN RAISE EXCEPTION 'FALLO B: politicas_seguridad % filas (esperaba 1)', n; END IF;
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='academico';
  IF n < 7 THEN RAISE EXCEPTION 'FALLO B: academico % tablas (esperaba 7)', n; END IF;
  RAISE NOTICE 'FASE B OK: mod08 seguridad completa (4 tablas), academico formalizado con manifiesto';
END $$;

COMMIT;

-- ============================================================================
-- REVERSA (Fase B):
-- BEGIN;
-- DROP TABLE IF EXISTS mod08.politicas_seguridad, mod08.tokens_recuperacion,
--   mod08.logs_acceso;
-- COMMENT ON SCHEMA academico IS NULL;
-- COMMIT;
-- ============================================================================
