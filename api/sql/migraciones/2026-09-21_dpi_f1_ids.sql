-- ============================================================================
-- 2026-09-21_dpi_f1_ids.sql — FASE 1 (expand) del módulo DPI de asistencias
-- Añade id BIGINT IDENTITY a las tablas FK-target del diseño del equipo
-- (IDs enteros como los especificó el equipo de trabajo).
-- Re-ejecutable: sí. Reversa: al final.
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- estudiantes / docentes / unidades_didacticas / carreras / semestres
ALTER TABLE estudiantes
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_estudiantes_id UNIQUE (id);
ALTER TABLE docentes
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_docentes_id UNIQUE (id);
ALTER TABLE unidades_didacticas
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_unidades_id UNIQUE (id);
ALTER TABLE carreras
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_carreras_id UNIQUE (id);
ALTER TABLE semestres
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_semestres_id UNIQUE (id);
-- usuarios: para registrado_por_usuario_id / revisado_por_docente_id si el
-- equipo apunta a usuarios; docentes.usuario_cod es la referencia actual.
ALTER TABLE usuarios
  ADD COLUMN IF NOT EXISTS id BIGINT GENERATED ALWAYS AS IDENTITY,
  ADD CONSTRAINT uq_usuarios_id UNIQUE (id);

COMMIT;

-- ============================================================================
-- VERIFICACIÓN (aborta si algo falla)
-- ============================================================================
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM information_schema.columns
  WHERE table_schema='public' AND column_name='id'
    AND table_name IN ('estudiantes','docentes','unidades_didacticas','carreras','semestres','usuarios')
    AND data_type='bigint' AND is_identity='YES';
  IF n < 6 THEN
    RAISE EXCEPTION 'FALLO F1: solo % de 6 tablas tienen id IDENTITY', n;
  END IF;
  RAISE NOTICE 'F1 OK: 6 tablas con id IDENTITY + UNIQUE';
END $$;

-- REVERSA:
-- BEGIN;
-- ALTER TABLE estudiantes DROP COLUMN IF EXISTS id;
-- ALTER TABLE docentes DROP COLUMN IF EXISTS id;
-- ALTER TABLE unidades_didacticas DROP COLUMN IF EXISTS id;
-- ALTER TABLE carreras DROP COLUMN IF EXISTS id;
-- ALTER TABLE semestres DROP COLUMN IF EXISTS id;
-- ALTER TABLE usuarios DROP COLUMN IF EXISTS id;
-- COMMIT;
