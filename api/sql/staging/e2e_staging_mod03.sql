-- ============================================================================
-- E2E STAGING mod03: inventario completo contra el core REAL de Felipe
-- Alta de bien → asignación con responsable → traslado → inventario anual.
-- Todo en transacción de prueba (rollback al final).
-- ============================================================================
BEGIN;

-- E1: alta de bien (RAE) con CBI único
INSERT INTO mod03.bienes (cbi, descripcion, tipo, marca, modelo, serie, procedencia, estado)
VALUES ('EQ-2026-001','Laptop Lenovo para laboratorio','RAE','Lenovo','ThinkPad E14',
        'SN-LEN-001','Adquisición','Operativo');

-- E2: alta de ambiente (el módulo gestiona los suyos)
INSERT INTO mod03.ambientes (nombre, id_especialidad)
VALUES ('LAB-COMP-01', (SELECT id_especialidad FROM mod03.especialidades
                        WHERE nombre LIKE 'Desarrollo%'))
ON CONFLICT (nombre) DO NOTHING;

-- E3: asignación del bien al ambiente, responsable = Admin de TI (su seed)
INSERT INTO mod03.asignaciones (id_bien, id_ambiente, responsable_id, fecha_asignacion)
SELECT b.id_bien, a.id_ambiente, u.id, CURRENT_DATE
FROM mod03.bienes b, mod03.ambientes a, core.usuarios u
WHERE b.cbi='EQ-2026-001' AND a.nombre='LAB-COMP-01' AND u.codigo_institucional='ADMIN-2026';

-- E4: traslado con documento de respaldo
INSERT INTO mod03.movimientos_bien (id_bien, tipo_movimiento, origen, destino, fecha_movimiento, documento)
SELECT b.id_bien, 'Cambio de ubicación', 'Almacén central', 'LAB-COMP-01', CURRENT_DATE, 'ACTA-2026-001'
FROM mod03.bienes b WHERE b.cbi='EQ-2026-001';

-- E5: verificación de inventario 2026
INSERT INTO mod03.inventarios (id_bien, anio, fecha_verificacion, resultado)
SELECT b.id_bien, 2026, CURRENT_DATE, 'Físico'
FROM mod03.bienes b WHERE b.cbi='EQ-2026-001';

-- NEGATIVAS (la BD es la última línea de defensa)
-- N1: CBI duplicado → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod03.bienes (cbi, descripcion, tipo) VALUES ('EQ-2026-001','duplicado','RAE');
    RAISE EXCEPTION 'FALLO N1: CBI duplicado aceptado';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N1 OK: CBI duplicado rechazado';
  END;
END $$;

-- N2: segunda asignación VIGENTE del mismo bien → rechazada (índice parcial)
DO $$
BEGIN
  BEGIN
    INSERT INTO mod03.asignaciones (id_bien, id_ambiente, responsable_id)
    SELECT b.id_bien, a.id_ambiente, u.id FROM mod03.bienes b, mod03.ambientes a, core.usuarios u
    WHERE b.cbi='EQ-2026-001' AND a.nombre='LAB-COMP-01' AND u.codigo_institucional='ADMIN-2026';
    RAISE EXCEPTION 'FALLO N2: doble asignación vigente aceptada';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N2 OK: una sola asignación vigente por bien';
  END;
END $$;

-- N3: inventario duplicado mismo año → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod03.inventarios (id_bien, anio, resultado)
    SELECT b.id_bien, 2026, 'Faltante' FROM mod03.bienes b WHERE b.cbi='EQ-2026-001';
    RAISE EXCEPTION 'FALLO N3: inventario duplicado aceptado';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N3 OK: un bien se verifica una vez por año';
  END;
END $$;

-- N4: serie duplicada (mismo equipo registrado 2 veces) → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod03.bienes (cbi, descripcion, tipo, serie)
    VALUES ('EQ-2026-002','otra laptop','RAE','SN-LEN-001');
    RAISE EXCEPTION 'FALLO N4: serie duplicada aceptada';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N4 OK: serie duplicada rechazada (mismo equipo 2 veces)';
  END;
END $$;

-- N5: jefe de especialidad: segunda jefatura VIGENTE → rechazada
DO $$
DECLARE v_esp int;
BEGIN
  SELECT id_especialidad INTO v_esp FROM mod03.especialidades LIMIT 1;
  BEGIN
    INSERT INTO mod03.jefaturas (id_especialidad, jefe_persona_id)
    VALUES (v_esp, (SELECT id FROM core.personas WHERE dni='10000001'));
    RAISE EXCEPTION 'FALLO N5: dos jefes vigentes aceptados';
  EXCEPTION WHEN unique_violation THEN
    RAISE NOTICE 'N5 OK: un solo jefe vigente por especialidad';
  END;
END $$;

-- N6: bien con estado inválido → rechazado
DO $$
BEGIN
  BEGIN
    INSERT INTO mod03.bienes (cbi, descripcion, tipo, estado)
    VALUES ('EQ-2026-003','x','RAE','Volando');
    RAISE EXCEPTION 'FALLO N6: estado Volando aceptado';
  EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'N6 OK: dominio de estado Operativo/Inoperativo/Mantenimiento/Baja';
  END;
END $$;

-- REPORTE final (lo demostrable)
SELECT b.cbi, b.descripcion, b.estado,
       a.nombre AS ambiente, u.codigo_institucional AS responsable,
       i.resultado AS inventario_2026
FROM mod03.bienes b
LEFT JOIN mod03.asignaciones a2 ON a2.id_bien=b.id_bien AND a2.fecha_fin IS NULL
LEFT JOIN mod03.ambientes a ON a.id_ambiente=a2.id_ambiente
LEFT JOIN core.usuarios u ON u.id=a2.responsable_id
LEFT JOIN mod03.inventarios i ON i.id_bien=b.id_bien AND i.anio=2026
WHERE b.cbi='EQ-2026-001';

ROLLBACK;
