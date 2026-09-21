-- ============================================================================
-- 2026-09-21_fk_indices_deuda.sql — ÍNDICES EN FKs QUE PG NO CREA SOLO
-- Origen: revisión con skill postgresql-architect (2026-09-21) sobre la BD
-- "IstArgentina": el check "FKs SIN índice" detectó 4 columnas de clave
-- foránea sin índice (PostgreSQL NO indexa FKs automáticamente — a
-- diferencia de MySQL/InnoDB). Sin índice, todo DELETE/UPDATE en la tabla
-- padre dispara un seq scan en la hija por cada fila afectada.
--
-- Deuda detectada (query de la skill, pg_constraint × pg_index):
--   tipos_tramite.concepto_pago       → pagos_tipos? (ver FK real abajo)
--   whatsapp_mensajes.registrado_id   → whatsapp_registrados(id)
--   whatsapp_despachos.plantilla      → whatsapp_plantillas(codigo)
--   expedientes_detalle.evaluado_por  → usuarios? (ver FK real abajo)
--
-- Aplicar:  psql -U postgres -d "IstArgentina" -f api/sql/migraciones/2026-09-21_fk_indices_deuda.sql
-- Re-ejecutable: sí (IF NOT EXISTS en todo).
-- Reversa:   DROP INDEX al final del archivo (transacción incluida abajo).
-- ============================================================================

BEGIN;

-- 1) tipos_tramite.concepto_pago (FK a conceptos_pago — TUPA: precio por trámite)
CREATE INDEX IF NOT EXISTS idx_tipos_tramite_concepto_pago
  ON tipos_tramite (concepto_pago);

-- 2) whatsapp_mensajes.registrado_id (FK a whatsapp_registrados)
CREATE INDEX IF NOT EXISTS idx_wmsg_registrado
  ON whatsapp_mensajes (registrado_id);

-- 3) whatsapp_despachos.plantilla (FK a whatsapp_plantillas)
CREATE INDEX IF NOT EXISTS idx_wdesp_plantilla
  ON whatsapp_despachos (plantilla);

-- 4) expedientes_detalle.evaluado_por (FK a usuarios — auditoría de quién evaluó)
CREATE INDEX IF NOT EXISTS idx_expdet_evaluado_por
  ON expedientes_detalle (evaluado_por);

COMMIT;

-- ============================================================================
-- REVERSA (v2.2.1 → sin estos 4 índices):
-- BEGIN;
-- DROP INDEX IF EXISTS idx_tipos_tramite_concepto_pago;
-- DROP INDEX IF EXISTS idx_wmsg_registrado;
-- DROP INDEX IF EXISTS idx_wdesp_plantilla;
-- DROP INDEX IF EXISTS idx_expdet_evaluado_por;
-- COMMIT;
-- ============================================================================
