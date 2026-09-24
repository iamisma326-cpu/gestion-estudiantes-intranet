-- ============================================================================
-- E2E STAGING: probar tus módulos contra el core REAL de Felipe
-- Si esto pasa aquí, pasa en su servidor. Todo en transacción de prueba
-- (rollback al final — la BD queda demo-ready, no con data falsa).
-- ============================================================================
BEGIN;

-- E1: matricular al estudiante seed de Felipe (EST-DSI-2026-001)
INSERT INTO mod01.matriculas (
  codigo_matricula, estudiante_id, periodo_id, carrera_id, ciclo_id, turno_id,
  tipo_matricula_id, condicion, estado, etapa, voucher_ok, foto_ok)
SELECT 'MAT-2026-001', e.id, pa.id, e.carrera_id,
       c.id, t.id, tm.id, 'Ingresante', 'Matriculado', 'Cerrada', true, true
FROM core.estudiantes e
JOIN core.periodos_academicos pa ON pa.codigo='2026-I'
JOIN mod01.ciclos c ON c.codigo='III'
JOIN mod01.turnos t ON t.codigo='N'
JOIN mod01.tipos_matricula tm ON tm.codigo='TM1'
WHERE e.codigo_estudiante='EST-DSI-2026-001';

-- E2: inscribir UD del seed de Felipe en la matrícula (DSI-201)
INSERT INTO mod01.detalles_matricula (matricula_id, unidad_didactica_id)
SELECT m.id, ud.id
FROM mod01.matriculas m JOIN core.unidades_didacticas ud ON ud.codigo='DSI-201'
WHERE m.codigo_matricula='MAT-2026-001';

-- E3: vacante para DSI turno Nocturno
INSERT INTO mod01.vacantes (periodo_id, carrera_id, turno_id, ciclo_id, vacantes)
SELECT pa.id, c.id, t.id, ci.id, 30
FROM core.periodos_academicos pa, core.carreras c, mod01.turnos t, mod01.ciclos ci
WHERE pa.codigo='2026-I' AND c.codigo='DSI' AND t.codigo='N' AND ci.codigo='I';

-- E4: pago TUPA del seed (concepto matrícula: crear primero el concepto)
INSERT INTO mod09.conceptos_pago (codigo, nombre, monto) VALUES
  ('CT07','Matrícula ingresante', 250.00) ON CONFLICT (codigo) DO NOTHING;
INSERT INTO mod09.pagos (codigo, estudiante_id, concepto_pago_id, periodo_id,
  tipo_pago_id, monto, voucher_estado)
SELECT 'PAG-2026-001', e.id, cp.id, pa.id, tp.id, cp.monto, 'Validado'
FROM core.estudiantes e, mod09.conceptos_pago cp,
     core.periodos_academicos pa, mod09.tipos_pago tp
WHERE e.codigo_estudiante='EST-DSI-2026-001' AND cp.codigo='CT07'
  AND pa.codigo='2026-I' AND tp.codigo='TP2';

-- E5: trámite TUPA con checklist
INSERT INTO mod09.tipos_tramite (codigo, nombre, concepto_pago_id, dias_habiles)
SELECT 'TT01','Constancia de estudios', cp.id, 3
FROM mod09.conceptos_pago cp WHERE cp.codigo='CT24'
ON CONFLICT (codigo) DO NOTHING;
-- (si CT24 no existe en el staging recién sembrado, usar el genérico)
INSERT INTO mod09.conceptos_pago (codigo, nombre, monto) VALUES
  ('CT24','Constancia de estudios (desde 1999)', 20.00) ON CONFLICT (codigo) DO NOTHING;

INSERT INTO mod09.tramites (codigo, tipo_tramite_id, estudiante_id, periodo_id,
  fecha_solicitud, estado)
SELECT 'TRA-2026-001', tt.id, e.id, pa.id, CURRENT_DATE, 'Recibido'
FROM mod09.tipos_tramite tt, core.estudiantes e, core.periodos_academicos pa
WHERE tt.codigo='TT01' AND e.codigo_estudiante='EST-DSI-2026-001' AND pa.codigo='2026-I';

-- E6: negativa — pago con monto inválido debe reventar (la BD es la última línea)
DO $$
BEGIN
  BEGIN
    INSERT INTO mod09.pagos (codigo, estudiante_id, concepto_pago_id, periodo_id,
      tipo_pago_id, monto)
    SELECT 'PAG-BAD', e.id, cp.id, pa.id, tp.id, -5
    FROM core.estudiantes e, mod09.conceptos_pago cp, core.periodos_academicos pa, mod09.tipos_pago tp
    WHERE e.codigo_estudiante='EST-DSI-2026-001' AND cp.codigo='CT07' AND pa.codigo='2026-I' AND tp.codigo='TP1';
    RAISE EXCEPTION 'FALLO E6: pago negativo aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'E6 OK: pago negativo rechazado (CHECK monto>0)';
  END;
END $$;

-- E7: negativa — matrícula duplicada del mismo estudiante/periodo
DO $$
BEGIN
  BEGIN
    INSERT INTO mod01.matriculas (codigo_matricula, estudiante_id, periodo_id,
      carrera_id, ciclo_id, turno_id, tipo_matricula_id)
    SELECT 'MAT-2026-DUP', e.id, pa.id, e.carrera_id, c.id, t.id, tm.id
    FROM core.estudiantes e, core.periodos_academicos pa, mod01.ciclos c,
         mod01.turnos t, mod01.tipos_matricula tm
    WHERE e.codigo_estudiante='EST-DSI-2026-001' AND pa.codigo='2026-I'
      AND c.codigo='III' AND t.codigo='N' AND tm.codigo='TM1';
    -- ojo: no hay UNIQUE(estudiante,periodo) en el puerto — el original lo
    -- tiene? El staging debe reflejar el diseño REAL: verificar en el diff
    RAISE NOTICE 'E7: duplicada ACEPTADA (revisar UNIQUE estudiante+periodo)';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'E7 OK: matrícula duplicada rechazada';
  END;
END $$;

-- REPORTES: lo que el jueves se puede demostrar
SELECT 'E1 matrícula' AS paso, m.codigo_matricula||' → '||e.codigo_estudiante||' en '||pa.codigo AS detalle
FROM mod01.matriculas m JOIN core.estudiantes e ON e.id=m.estudiante_id
JOIN core.periodos_academicos pa ON pa.id=m.periodo_id;
SELECT 'E2 detalle' AS paso, ud.codigo||' '||ud.nombre AS detalle
FROM mod01.detalles_matricula d JOIN core.unidades_didacticas ud ON ud.id=d.unidad_didactica_id;
SELECT 'E4 pago' AS paso, p.codigo||' S/.'||p.monto||' '||p.voucher_estado AS detalle
FROM mod09.pagos p;
SELECT 'E5 trámite' AS paso, t.codigo||' → '||tt.nombre||' ['||t.estado||']' AS detalle
FROM mod09.tramites t JOIN mod09.tipos_tramite tt ON tt.id=t.tipo_tramite_id;

ROLLBACK;  -- staging queda limpio para la demo real
