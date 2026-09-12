-- ============================================================================
-- 02_triggers_pg.sql — equivalente PG de "ON UPDATE CURRENT_TIMESTAMP"
-- MariaDB actualiza la columna `actualizado` sola en cada UPDATE;
-- PostgreSQL no tiene esa cláusula: se implementa con UNA función + UN trigger
-- por tabla. Solo dispara cuando la fila realmente cambia (OLD IS DISTINCT FROM NEW).
-- ============================================================================

CREATE OR REPLACE FUNCTION set_actualizado() RETURNS trigger AS $$
BEGIN
  NEW.actualizado := now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Aplicar a TODAS las tablas que tienen columna actualizado (39 en el esquema)
DO $$
DECLARE t text;
BEGIN
  FOR t IN
    SELECT table_name FROM information_schema.columns
    WHERE table_schema = 'public' AND column_name = 'actualizado'
    GROUP BY table_name
  LOOP
    -- NOTA: sin WHEN (OLD.* IS DISTINCT FROM NEW.*) porque las tablas con columnas
    -- GENERATED (matriculas.estado_vigente, prestamos_equipos.vigente_prestado)
    -- no permiten referenciar NEW completo en el WHEN de un BEFORE trigger.
    EXECUTE format('CREATE TRIGGER trg_%s_actualizado BEFORE UPDATE ON %I
                    FOR EACH ROW
                    EXECUTE FUNCTION set_actualizado()', t, t);
  END LOOP;
END $$;
