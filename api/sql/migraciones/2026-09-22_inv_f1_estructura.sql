-- ============================================================================
-- 2026-09-22_inv_f1_estructura.sql — MÓDULO INVENTARIO Y EQUIPOS (F1 estructura)
-- Diseño del equipo de trabajo como fuente de verdad (columnas exactas,
-- snake_case minúsculas por convención PG). Decisiones aprobadas:
--   * responsable (ASIGNACION) → FK a usuarios(id)
--   * origen/destino (MOVIMIENTO_BIEN) → texto libre, sin FK
--   * estado TINYINT → BOOLEAN · anio YEAR → SMALLINT CHECK
-- Convive con equipos/tipos_equipo (módulo operación NO se toca).
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- ESPECIALIDAD: áreas técnicas del instituto
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS especialidades (
  id_especialidad BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nombre          VARCHAR(100) NOT NULL,
  estado          BOOLEAN      NOT NULL DEFAULT true,   -- equipo: Activo/Inactivo (TINYINT→BOOLEAN)
  CONSTRAINT uq_especialidades_nombre UNIQUE (nombre)
);

-- ------------------------------------------------------------------
-- AMBIENTE: espacios físicos (aulas, labs)
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS ambientes (
  id_ambiente     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nombre          VARCHAR(100) NOT NULL,
  id_especialidad BIGINT       NOT NULL,
  estado          BOOLEAN      NOT NULL DEFAULT true,
  CONSTRAINT fk_amb_especialidad FOREIGN KEY (id_especialidad) REFERENCES especialidades(id_especialidad),
  CONSTRAINT uq_ambientes_nombre UNIQUE (nombre)
);
CREATE INDEX IF NOT EXISTS idx_amb_especialidad ON ambientes (id_especialidad);

-- ------------------------------------------------------------------
-- BIEN: inventario patrimonial (CBI único)
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bienes (
  id_bien       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cbi           VARCHAR(50)  NOT NULL,
  descripcion   VARCHAR(150) NOT NULL,
  tipo          VARCHAR(50)  NOT NULL,
  marca         VARCHAR(100),
  modelo        VARCHAR(100),
  serie         VARCHAR(100),
  procedencia   VARCHAR(50),
  estado        VARCHAR(50)  NOT NULL,
  observacion   TEXT,
  fecha_registro DATE        NOT NULL,
  creado        TIMESTAMPTZ  NOT NULL DEFAULT now(),
  actualizado   TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT uq_bienes_cbi   UNIQUE (cbi),
  CONSTRAINT uq_bienes_serie UNIQUE (serie),           -- mejora: serie única (NULLs múltiples permitidos)
  CONSTRAINT chk_bienes_tipo  CHECK (tipo IN ('RAE','Mobiliario')),
  CONSTRAINT chk_bienes_proc  CHECK (procedencia IS NULL OR procedencia IN ('Donación','Adquisición')),
  CONSTRAINT chk_bienes_estado CHECK (estado IN ('Operativo','Inoperativo','Mantenimiento','Baja'))
);
CREATE INDEX IF NOT EXISTS idx_bienes_estado ON bienes (estado);
CREATE INDEX IF NOT EXISTS idx_bienes_tipo   ON bienes (tipo);

-- ------------------------------------------------------------------
-- ASIGNACION: bien → ambiente + responsable (histÓRICO)
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS asignaciones (
  id_asignacion   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_bien         BIGINT       NOT NULL,
  id_ambiente     BIGINT       NOT NULL,
  responsable     BIGINT,                                 -- FK a usuarios (decisión del usuario)
  fecha_asignacion DATE       NOT NULL,
  fecha_fin        DATE       NULL,                      -- "si corresponde"
  observacion      TEXT,
  creado           TIMESTAMPTZ NOT NULL DEFAULT now(),
  actualizado      TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_asig_bien     FOREIGN KEY (id_bien)     REFERENCES bienes(id_bien) ON DELETE CASCADE,
  CONSTRAINT fk_asig_ambiente FOREIGN KEY (id_ambiente) REFERENCES ambientes(id_ambiente),
  CONSTRAINT fk_asig_responsable FOREIGN KEY (responsable) REFERENCES usuarios(id),
  CONSTRAINT chk_asig_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_asignacion)
);
-- mejora (patrón préstamo del repo): un bien tiene UNA asignación vigente
CREATE UNIQUE INDEX IF NOT EXISTS uq_asig_vigente
  ON asignaciones (id_bien) WHERE fecha_fin IS NULL;
CREATE INDEX IF NOT EXISTS idx_asig_bien     ON asignaciones (id_bien);
CREATE INDEX IF NOT EXISTS idx_asig_ambiente ON asignaciones (id_ambiente);
CREATE INDEX IF NOT EXISTS idx_asig_responsable ON asignaciones (responsable);

-- ------------------------------------------------------------------
-- MOVIMIENTO_BIEN: traslados (origen/destino texto libre — decisión usuario)
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS movimientos_bien (
  id_movimiento   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_bien         BIGINT       NOT NULL,
  tipo_movimiento VARCHAR(50)  NOT NULL,
  origen          VARCHAR(150) NOT NULL,
  destino         VARCHAR(150) NOT NULL,
  fecha_movimiento DATE        NOT NULL,
  documento       VARCHAR(100),
  observacion     TEXT,
  creado          TIMESTAMPTZ NOT NULL DEFAULT now(),
  actualizado     TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_mov_bien FOREIGN KEY (id_bien) REFERENCES bienes(id_bien) ON DELETE CASCADE,
  CONSTRAINT chk_mov_tipo CHECK (tipo_movimiento IN ('Transferencia','Cambio de ubicación'))
);
CREATE INDEX IF NOT EXISTS idx_mov_bien ON movimientos_bien (id_bien);
CREATE INDEX IF NOT EXISTS idx_mov_fecha ON movimientos_bien (fecha_movimiento);

-- ------------------------------------------------------------------
-- INVENTARIO: verificación física anual
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS inventarios (
  id_inventario     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_bien           BIGINT      NOT NULL,
  anio              SMALLINT    NOT NULL,
  fecha_verificacion DATE       NOT NULL,
  resultado         VARCHAR(50) NOT NULL,
  observacion       TEXT,
  creado            TIMESTAMPTZ NOT NULL DEFAULT now(),
  actualizado       TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_inv_bien FOREIGN KEY (id_bien) REFERENCES bienes(id_bien) ON DELETE CASCADE,
  CONSTRAINT chk_inv_anio  CHECK (anio BETWEEN 2000 AND 2100),
  CONSTRAINT chk_inv_res   CHECK (resultado IN ('Físico','Faltante','Sobrante')),
  CONSTRAINT uq_inv_bien_anio UNIQUE (id_bien, anio)   -- mejora: 1 verificación por bien por año
);
CREATE INDEX IF NOT EXISTS idx_inv_bien ON inventarios (id_bien);
CREATE INDEX IF NOT EXISTS idx_inv_anio ON inventarios (anio);

-- ------------------------------------------------------------------
-- TRIGGERS de auditoría temporal (columnas de la casa)
-- ------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_bienes_actualizado ON bienes;
CREATE TRIGGER trg_bienes_actualizado BEFORE UPDATE ON bienes
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_asig_actualizado ON asignaciones;
CREATE TRIGGER trg_asig_actualizado BEFORE UPDATE ON asignaciones
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_mov_actualizado ON movimientos_bien;
CREATE TRIGGER trg_mov_actualizado BEFORE UPDATE ON movimientos_bien
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_inv_actualizado ON inventarios;
CREATE TRIGGER trg_inv_actualizado BEFORE UPDATE ON inventarios
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();

COMMIT;

-- VERIFICACIÓN F1
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='public' AND tablename IN
    ('especialidades','ambientes','bienes','asignaciones','movimientos_bien','inventarios');
  IF n < 6 THEN RAISE EXCEPTION 'FALLO F1: % de 6 tablas', n; END IF;
  -- responsables con FK, origen/destino sin FK (decisión del usuario)
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='fk_asig_responsable') THEN
    RAISE EXCEPTION 'FALLO F1: falta FK de responsable'; END IF;
  IF EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid='movimientos_bien'::regclass AND contype='f'
             AND conname LIKE '%origen%') THEN
    RAISE EXCEPTION 'FALLO F1: origen no debía llevar FK'; END IF;
  RAISE NOTICE 'F1 OK: 6 tablas del equipo, responsable FK, origen/destino texto libre';
END $$;

-- ============================================================================
-- REVERSA F1:
-- BEGIN;
-- DROP TABLE IF EXISTS inventarios, movimientos_bien, asignaciones,
--   bienes, ambientes, especialidades CASCADE;
-- COMMIT;
-- ============================================================================
