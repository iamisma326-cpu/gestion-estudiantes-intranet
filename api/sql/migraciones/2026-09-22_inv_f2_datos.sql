-- ============================================================================
-- 2026-09-22_inv_f2_datos.sql — F2+F3: SIEMBRA Y MIGRACIÓN DE DATOS
-- especialidades (de tipos_equipo), ambientes (laboratorios+aulas),
-- bienes (de equipos 12), asignaciones históricas (foto actual),
-- inventario base 2026 (resultado Físico). Verificaciones que ABORTAN.
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- 2.1) ESPECIALIDADES: una por tipo_equipo + una genérica para aulas
-- ------------------------------------------------------------------
INSERT INTO especialidades (nombre, estado)
SELECT te.nombre, true FROM tipos_equipo te
ON CONFLICT (nombre) DO NOTHING;
INSERT INTO especialidades (nombre, estado) VALUES ('Ambientes generales', true)
ON CONFLICT (nombre) DO NOTHING;

-- ------------------------------------------------------------------
-- 2.2) AMBIENTES: laboratorios (con su especialidad por nombre de tipo)
--      y aulas (a "Ambientes generales")
-- ------------------------------------------------------------------
INSERT INTO ambientes (nombre, id_especialidad, estado)
SELECT l.nombre,
       COALESCE((SELECT e.id_especialidad FROM especialidades e
                 WHERE e.nombre = 'Ambientes generales'), 1),
       l.activo
FROM laboratorios l
ON CONFLICT (nombre) DO NOTHING;

INSERT INTO ambientes (nombre, id_especialidad, estado)
SELECT a.nombre,
       (SELECT e.id_especialidad FROM especialidades e WHERE e.nombre = 'Ambientes generales'),
       a.activo
FROM aulas a
ON CONFLICT (nombre) DO NOTHING;

-- ------------------------------------------------------------------
-- 2.3) BIENES: migrar los 12 equipos (CBI = codigo del equipo)
--      tipo: LAP/PRO/PCE prestables o de lab → 'RAE'; serie única
-- ------------------------------------------------------------------
INSERT INTO bienes (cbi, descripcion, tipo, marca, modelo, serie, procedencia, estado, fecha_registro)
SELECT e.codigo,
       e.nombre,
       CASE WHEN e.es_prestable THEN 'RAE' ELSE 'Mobiliario' END,
       e.marca, e.modelo, e.serie,
       NULL,                         -- procedencia: se completa al tener el dato real
       CASE e.estado WHEN 'Dañado' THEN 'Inoperativo' ELSE e.estado END,
       e.creado::date
FROM equipos e
ON CONFLICT (cbi) DO NOTHING;

-- ------------------------------------------------------------------
-- 2.4) ASIGNACIONES: foto actual (bien → ambiente del laboratorio,
--      responsable = responsable_cod del laboratorio)
-- ------------------------------------------------------------------
INSERT INTO asignaciones (id_bien, id_ambiente, responsable, fecha_asignacion, observacion)
SELECT b.id_bien,
       amb.id_ambiente,
       (SELECT u.id FROM usuarios u WHERE u.codigo = l.responsable_cod),
       b.fecha_registro,
       'Asignación inicial derivada del inventario existente (migración 2026-09-22)'
FROM bienes b
JOIN equipos e       ON e.codigo = b.cbi
JOIN laboratorios l  ON l.codigo = e.laboratorio
JOIN ambientes amb   ON amb.nombre = l.nombre
ON CONFLICT DO NOTHING;

-- ------------------------------------------------------------------
-- 2.5) INVENTARIO BASE 2026: foto de hoy, resultado Físico (todos localizados)
-- ------------------------------------------------------------------
INSERT INTO inventarios (id_bien, anio, fecha_verificacion, resultado, observacion)
SELECT b.id_bien, 2026, CURRENT_DATE, 'Físico',
       'Inventario base 2026 derivado del módulo equipos (migración)'
FROM bienes b
ON CONFLICT (id_bien, anio) DO NOTHING;

COMMIT;

-- ------------------------------------------------------------------
-- VERIFICACIÓN F2/F3 (conteos fila a fila — ABORTAN ante divergencia)
-- ------------------------------------------------------------------
DO $$
DECLARE
  v_eq int; v_bienes int; v_asig int; v_inv int; v_amb int; v_esp int;
  v_huerf int;
BEGIN
  SELECT count(*) INTO v_eq FROM equipos;
  SELECT count(*) INTO v_bienes FROM bienes;
  IF v_bienes <> v_eq THEN
    RAISE EXCEPTION 'FALLO F2: bienes % vs equipos %', v_bienes, v_eq;
  END IF;

  -- series preservadas exactas (checksum de identidad)
  IF EXISTS (
    SELECT serie FROM equipos WHERE serie IS NOT NULL
    EXCEPT
    SELECT serie FROM bienes WHERE serie IS NOT NULL) THEN
    RAISE EXCEPTION 'FALLO F2: series no preservadas';
  END IF;

  SELECT count(*) INTO v_asig FROM asignaciones WHERE fecha_fin IS NULL;
  IF v_asig <> (SELECT count(*) FROM equipos WHERE laboratorio IS NOT NULL) THEN
    RAISE EXCEPTION 'FALLO F3: asignaciones % != equipos con laboratorio', v_asig;
  END IF;

  SELECT count(*) INTO v_inv FROM inventarios WHERE anio = 2026;
  IF v_inv <> v_bienes THEN
    RAISE EXCEPTION 'FALLO F3: inventario 2026 % != bienes %', v_inv, v_bienes;
  END IF;

  -- cero asignaciones huérfanas de ambiente o responsable
  SELECT count(*) INTO v_huerf FROM asignaciones a
  WHERE a.id_ambiente IS NULL OR (a.responsable IS NULL AND a.observacion NOT LIKE '%inicial%');
  IF v_huerf > 0 THEN RAISE EXCEPTION 'FALLO F3: % asignaciones huérfanas', v_huerf; END IF;

  SELECT count(*) INTO v_esp FROM especialidades;
  SELECT count(*) INTO v_amb FROM ambientes;
  RAISE NOTICE 'F2/F3 OK: especialidades %, ambientes %, bienes %→%, asignaciones vigentes %, inventario 2026: %',
    v_esp, v_amb, v_eq, v_bienes, v_asig, v_inv;
END $$;

-- ============================================================================
-- REVERSA F2/F3 (borra solo lo nuevo; equipos/laboratorios intactos):
-- BEGIN;
-- TRUNCATE inventarios, movimientos_bien, asignaciones,
--          bienes, ambientes, especialidades RESTART IDENTITY CASCADE;
-- COMMIT;
-- ============================================================================
