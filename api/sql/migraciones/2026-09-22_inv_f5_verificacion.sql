-- ============================================================================
-- 2026-09-22_inv_f5_verificacion.sql — F5: PRUEBAS NEGATIVAS DEL MÓDULO
-- Todo en BEGIN/EXCEPTION...ROLLBACK conceptual: la BD queda intacta.
-- ============================================================================

CREATE TEMP TABLE res_inv (prueba TEXT, esperado TEXT, obtenido TEXT, ok boolean);

-- N1: CBI duplicado → 23505
DO $$
BEGIN
  BEGIN
    INSERT INTO bienes (cbi, descripcion, tipo, estado, fecha_registro)
    SELECT cbi, descripcion, tipo, estado, fecha_registro FROM bienes LIMIT 1;
    INSERT INTO res_inv VALUES ('N1 CBI duplicado','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO res_inv VALUES ('N1 CBI duplicado','23505','rechazado OK',true);
  END;
END $$;

-- N2: serie duplicada → 23505 (mejora aceptada)
DO $$
BEGIN
  BEGIN
    INSERT INTO bienes (cbi, descripcion, tipo, serie, estado, fecha_registro)
    SELECT 'CBI-TEST', descripcion, tipo, serie, estado, fecha_registro
    FROM bienes WHERE serie IS NOT NULL LIMIT 1;
    INSERT INTO res_inv VALUES ('N2 serie duplicada','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO res_inv VALUES ('N2 serie duplicada','23505','rechazado OK',true);
  END;
END $$;

-- N3: estado fuera de dominio → 23514
DO $$
BEGIN
  BEGIN
    INSERT INTO bienes (cbi, descripcion, tipo, estado, fecha_registro)
    VALUES ('CBI-T2', 'X', 'RAE', 'Volando', CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N3 estado fuera de dominio','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_inv VALUES ('N3 estado fuera de dominio','23514','rechazado OK',true);
  END;
END $$;

-- N4: tipo fuera de dominio (RAE/Mobiliario) → 23514
DO $$
BEGIN
  BEGIN
    INSERT INTO bienes (cbi, descripcion, tipo, estado, fecha_registro)
    VALUES ('CBI-T3', 'X', 'Vehículo', 'Operativo', CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N4 tipo fuera de dominio','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_inv VALUES ('N4 tipo fuera de dominio','23514','rechazado OK',true);
  END;
END $$;

-- N5: fecha_fin < fecha_asignacion → 23514
DO $$
DECLARE v_b bigint; v_a bigint;
BEGIN
  SELECT id_bien INTO v_b FROM bienes LIMIT 1;
  SELECT id_ambiente INTO v_a FROM ambientes LIMIT 1;
  BEGIN
    INSERT INTO asignaciones (id_bien, id_ambiente, fecha_asignacion, fecha_fin)
    VALUES (v_b, v_a, '2026-09-22', '2026-09-01');
    INSERT INTO res_inv VALUES ('N5 fecha_fin<inicio','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_inv VALUES ('N5 fecha_fin<inicio','23514','rechazado OK',true);
  END;
END $$;

-- N6: doble asignación VIGENTE del mismo bien → 23505 (índice parcial)
DO $$
DECLARE v_b bigint; v_a bigint; v_r bigint;
BEGIN
  SELECT id_bien INTO v_b FROM asignaciones WHERE fecha_fin IS NULL LIMIT 1;
  SELECT id_ambiente INTO v_a FROM ambientes LIMIT 1;
  SELECT id INTO v_r FROM usuarios LIMIT 1;
  BEGIN
    INSERT INTO asignaciones (id_bien, id_ambiente, responsable, fecha_asignacion)
    VALUES (v_b, v_a, v_r, CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N6 2 asignaciones vigentes','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO res_inv VALUES ('N6 2 asignaciones vigentes','23505','rechazado OK',true);
  END;
END $$;

-- N7: responsable inexistente → 23503 (FK a usuarios, decisión del usuario)
--     OJO: usar un bien SIN asignación vigente, si no uq_asig_vigente (23505)
--     dispara antes y tapa el 23503.
DO $$
DECLARE v_b bigint; v_a bigint;
BEGIN
  SELECT b.id_bien INTO v_b FROM bienes b
  WHERE NOT EXISTS (SELECT 1 FROM asignaciones a WHERE a.id_bien = b.id_bien AND a.fecha_fin IS NULL)
  LIMIT 1;
  SELECT id_ambiente INTO v_a FROM ambientes LIMIT 1;
  BEGIN
    INSERT INTO asignaciones (id_bien, id_ambiente, responsable, fecha_asignacion)
    VALUES (v_b, v_a, 999999, CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N7 responsable inexistente','23503','PASÓ (mal!)',false);
  EXCEPTION
    WHEN foreign_key_violation THEN
      INSERT INTO res_inv VALUES ('N7 responsable inexistente','23503','rechazado OK',true);
    WHEN unique_violation THEN
      INSERT INTO res_inv VALUES ('N7 responsable inexistente','23503','no testeado (sin bien libre)',false);
  END;
END $$;

-- N8: bien inexistente en movimiento → 23503
DO $$
BEGIN
  BEGIN
    INSERT INTO movimientos_bien (id_bien, tipo_movimiento, origen, destino, fecha_movimiento)
    VALUES (999999, 'Transferencia', 'A', 'B', CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N8 bien inexistente (mov)','23503','PASÓ (mal!)',false);
  EXCEPTION WHEN foreign_key_violation THEN
    INSERT INTO res_inv VALUES ('N8 bien inexistente (mov)','23503','rechazado OK',true);
  END;
END $$;

-- N9: inventario duplicado por año → 23505
DO $$
DECLARE v_b bigint;
BEGIN
  SELECT id_bien INTO v_b FROM inventarios WHERE anio = 2026 LIMIT 1;
  BEGIN
    INSERT INTO inventarios (id_bien, anio, fecha_verificacion, resultado)
    VALUES (v_b, 2026, CURRENT_DATE, 'Faltante');
    INSERT INTO res_inv VALUES ('N9 inventario duplicado/año','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO res_inv VALUES ('N9 inventario duplicado/año','23505','rechazado OK',true);
  END;
END $$;

-- N10: anio fuera de rango → 23514
DO $$
DECLARE v_b bigint;
BEGIN
  SELECT id_bien INTO v_b FROM bienes LIMIT 1;
  BEGIN
    INSERT INTO inventarios (id_bien, anio, fecha_verificacion, resultado)
    VALUES (v_b, 1999, CURRENT_DATE, 'Físico');
    INSERT INTO res_inv VALUES ('N10 anio fuera de rango','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_inv VALUES ('N10 anio fuera de rango','23514','rechazado OK',true);
  END;
END $$;

-- N11: origen/destino texto libre ACEPTA nombres no registrados (decisión usuario:
--      debe PASAR — sin FK es la semántica elegida)
DO $$
DECLARE v_b bigint;
BEGIN
  SELECT id_bien INTO v_b FROM bienes LIMIT 1;
  BEGIN
    INSERT INTO movimientos_bien (id_bien, tipo_movimiento, origen, destino, fecha_movimiento)
    VALUES (v_b, 'Cambio de ubicación', 'Almacén central', 'Sede Los Olivos', CURRENT_DATE);
    INSERT INTO res_inv VALUES ('N11 origen/destino texto libre','INSERT OK','PASÓ OK',true);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO res_inv VALUES ('N11 origen/destino texto libre','INSERT OK','FALLÓ: '||SQLERRM,false);
  END;
END $$;

-- RESULTADOS
SELECT * FROM res_inv ORDER BY prueba;
SELECT CASE WHEN bool_and(ok) THEN '== F5 INVENTARIO: TODAS LAS NEGATIVAS PASARON =='
       ELSE '== F5 INVENTARIO: HAY FALLOS ==' END AS veredicto FROM res_inv;
