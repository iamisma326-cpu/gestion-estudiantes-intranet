-- ============================================================================
-- E2E STAGING mod06: egresados y titulación contra el core REAL de Felipe
-- Egreso → seguimiento laboral → expediente → checklist validado por rol.
-- Todo en transacción de prueba (rollback al final).
-- ============================================================================
BEGIN;

-- E1: egresar al estudiante seed de Felipe (EST-DSI-2026-001)
INSERT INTO mod06.egresos (codigo, estudiante_id, carrera_id, periodo_fin_id,
  promedio, fecha_egreso, confirmado_por_id)
SELECT 'EGR-2026-001', e.id, e.carrera_id, e.periodo_ingreso_id, 15.5,
       CURRENT_DATE, u.id
FROM core.estudiantes e, core.usuarios u
WHERE e.codigo_estudiante='EST-DSI-2026-001' AND u.codigo_institucional='ADMIN-2026';

-- E2: seguimiento laboral (Trabajando → exige empresa y cargo)
INSERT INTO mod06.seguimiento_egresados (codigo, egreso_id, fecha, situacion,
  empresa, cargo, rango_salarial, relacion_carrera)
SELECT 'SEG-2026-001', g.id, CURRENT_DATE, 'Trabajando',
       'TechSur S.A.C.','Desarrollador Junior','S/2500-4000','Sí'
FROM mod06.egresos g WHERE g.codigo='EGR-2026-001';

-- E3: expediente de titulación del egresado
INSERT INTO mod06.expedientes (codigo, estudiante_id, carrera_id, estado_general)
SELECT 'EXP-2026-001', e.id, e.carrera_id, 'En revisión'
FROM core.estudiantes e WHERE e.codigo_estudiante='EST-DSI-2026-001';

-- E4: checklist con 3 requisitos (2 validados por Secretaria, 1 pendiente)
INSERT INTO mod06.expedientes_detalle (expediente_id, requisito_id, estado, evaluado_por_id, evaluado_en, observacion)
SELECT x.id, r.id, 'Validado', u.id, now(), 'Documento conforme'
FROM mod06.expedientes x, mod06.requisitos_catalogo r, core.usuarios u
WHERE x.codigo='EXP-2026-001' AND u.codigo_institucional='SEC-ACAD'
  AND r.codigo IN ('RQ-ADM-01','RQ-ADM-02');
INSERT INTO mod06.expedientes_detalle (expediente_id, requisito_id, estado)
SELECT x.id, r.id, 'Pendiente'
FROM mod06.expedientes x, mod06.requisitos_catalogo r
WHERE x.codigo='EXP-2026-001' AND r.codigo='RQ-PAG-01';

-- NEGATIVAS
-- N1: egreso duplicado (mismo estudiante+carrera) → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.egresos (codigo, estudiante_id, carrera_id, promedio, fecha_egreso)
    SELECT 'EGR-DUP', e.id, e.carrera_id, 14, CURRENT_DATE
    FROM core.estudiantes e WHERE e.codigo_estudiante='EST-DSI-2026-001';
    RAISE EXCEPTION 'FALLO N1: egreso duplicado aceptado';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N1 OK: un egreso por estudiante+carrera';
  END;
END $$;

-- N2: promedio fuera de vigesimal (25) → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.egresos (codigo, estudiante_id, carrera_id, promedio, fecha_egreso)
    SELECT 'EGR-BAD', e2.id, e2.carrera_id, 25, CURRENT_DATE
    FROM core.estudiantes e2 WHERE e2.codigo_estudiante='EST-DSI-2026-002';
    RAISE EXCEPTION 'FALLO N2: promedio 25 aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'N2 OK: promedio 0-20 vigesimal forzado';
  END;
END $$;

-- N3: Trabajando sin empresa → rechazado (coherencia del seguimiento)
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.seguimiento_egresados (codigo, egreso_id, situacion)
    SELECT 'SEG-BAD', g.id, 'Trabajando' FROM mod06.egresos g WHERE g.codigo='EGR-2026-001';
    RAISE EXCEPTION 'FALLO N3: Trabajando sin empresa aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'N3 OK: Trabajando exige empresa y cargo';
  END;
END $$;

-- N4: segundo expediente VIGENTE del mismo estudiante → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.expedientes (codigo, estudiante_id, carrera_id)
    SELECT 'EXP-DUP', e.id, e.carrera_id FROM core.estudiantes e
    WHERE e.codigo_estudiante='EST-DSI-2026-001';
    RAISE EXCEPTION 'FALLO N4: dos expedientes vigentes aceptados';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N4 OK: un expediente vigente por estudiante+carrera';
  END;
END $$;

-- N5: requisito Validado sin evaluador → rechazado (coherencia)
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.expedientes_detalle (expediente_id, requisito_id, estado)
    SELECT x.id, r.id, 'Validado'
    FROM mod06.expedientes x, mod06.requisitos_catalogo r
    WHERE x.codigo='EXP-2026-001' AND r.codigo='RQ-ACA-01';
    RAISE EXCEPTION 'FALLO N5: Validado sin evaluador aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'N5 OK: Validado exige evaluador y fecha';
  END;
END $$;

-- N6: requisito Pendiente CON evaluador → rechazado (la coherencia inversa)
DO $$
BEGIN
  BEGIN
    INSERT INTO mod06.expedientes_detalle (expediente_id, requisito_id, estado, evaluado_por_id, evaluado_en)
    SELECT x.id, r.id, 'Pendiente', u.id, now()
    FROM mod06.expedientes x, mod06.requisitos_catalogo r, core.usuarios u
    WHERE x.codigo='EXP-2026-001' AND r.codigo='RQ-ACA-02' AND u.codigo_institucional='SEC-ACAD';
    RAISE EXCEPTION 'FALLO N6: Pendiente con evaluador aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'N6 OK: Pendiente no puede tener evaluador';
  END;
END $$;

-- REPORTE demostrable: el expediente con su progreso
SELECT x.codigo AS expediente, e.codigo_estudiante, x.estado_general,
       count(*) FILTER (WHERE d.estado='Validado') AS validados,
       count(*) AS total_requisitos,
       CASE WHEN count(*) FILTER (WHERE d.estado='Validado') = count(*)
            THEN 'LISTO PARA TITULAR' ELSE 'EN CURSO' END AS progreso
FROM mod06.expedientes x
JOIN core.estudiantes e ON e.id=x.estudiante_id
LEFT JOIN mod06.expedientes_detalle d ON d.expediente_id=x.id
GROUP BY x.codigo, e.codigo_estudiante, x.estado_general;

ROLLBACK;
