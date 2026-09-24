-- ============================================================================
-- FIX matriculas SERVIDOR (plan B: sin DROP de la tabla ajena de postgres)
-- Contexto: mod01.matriculas (owner postgres, 7 columnas, 2 filas TEST)
-- NO puede dropearse por user_equipo01 (solo el owner puede). Decisión:
-- 1) crear matriculas_v2 COMPLETA (nuestra, owner user_equipo01)
-- 2) migrar las 2 filas TEST
-- 3) re-anclar detalles_matricula (nuestra y vacía) → matriculas_v2
-- 4) congelar la tabla vieja: DELETE de sus filas y comentario claro
--    (la estructura vieja queda de respaldo histórico; Felipe puede
--    dropearla él cuando quiera con un solo comando que le pasamos)
-- Ejecutado por: user_equipo01
-- ============================================================================
BEGIN;

-- 1) la versión COMPLETA como matriculas_v2
CREATE TABLE IF NOT EXISTS mod01.matriculas_v2 (
    id SERIAL PRIMARY KEY,
    codigo_matricula VARCHAR(20) NOT NULL UNIQUE,
    estudiante_id INT NOT NULL REFERENCES core.estudiantes(id) ON DELETE RESTRICT,
    periodo_id INT NOT NULL REFERENCES core.periodos_academicos(id) ON DELETE RESTRICT,
    carrera_id INT NOT NULL REFERENCES core.carreras(id) ON DELETE RESTRICT,
    ciclo_id INT NOT NULL REFERENCES mod01.ciclos(id) ON DELETE RESTRICT,
    turno_id INT NOT NULL REFERENCES mod01.turnos(id) ON DELETE RESTRICT,
    tipo_matricula_id INT NOT NULL REFERENCES mod01.tipos_matricula(id) ON DELETE RESTRICT,
    condicion VARCHAR(30) NOT NULL DEFAULT 'Ingresante' CHECK (condicion IN
        ('Ingresante','Promovido','Promovido con curso a cargo','Repitente',
         'Reingresante','Traslado')),
    estado VARCHAR(20) NOT NULL DEFAULT 'En trámite' CHECK (estado IN
        ('En trámite','Matriculado','Reservada','Anulada')),
    etapa VARCHAR(20) NOT NULL DEFAULT 'Validación' CHECK (etapa IN
        ('Validación','Conformidad','Cerrada')),
    voucher_ok BOOLEAN NOT NULL DEFAULT FALSE,
    foto_ok BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_conformidad DATE NULL,
    conforme_por INT NULL REFERENCES core.usuarios(id) ON DELETE SET NULL,
    fecha_matricula DATE NULL,
    observaciones_cursos TEXT NULL,
    turno_origen_id INT NULL REFERENCES mod01.turnos(id),
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_mat_v2_vigente
  ON mod01.matriculas_v2 (estudiante_id, periodo_id) WHERE estado <> 'Anulada';
CREATE INDEX IF NOT EXISTS idx_mat_v2_estudiante ON mod01.matriculas_v2 (estudiante_id);
CREATE INDEX IF NOT EXISTS idx_mat_v2_periodo ON mod01.matriculas_v2 (periodo_id);
CREATE INDEX IF NOT EXISTS idx_mat_v2_carrera ON mod01.matriculas_v2 (carrera_id);

-- 2) migrar las 2 filas TEST de la tabla vieja
INSERT INTO mod01.matriculas_v2 (codigo_matricula, estudiante_id, periodo_id,
  carrera_id, ciclo_id, turno_id, tipo_matricula_id, condicion, estado, etapa,
  fecha_matricula, observaciones_cursos)
SELECT v.codigo, v.estudiante_id, v.periodo_id, e.carrera_id,
       1,
       t.id, tm.id,
       'Ingresante', 'En trámite', 'Validación',
       v.fecha_matricula::date,
       'Migrada de la tabla previa (estado Registrada) 2026-09-24'
FROM mod01.matriculas v
JOIN core.estudiantes e ON e.id = v.estudiante_id
CROSS JOIN (SELECT id FROM mod01.turnos WHERE codigo='M') t
CROSS JOIN (SELECT id FROM mod01.tipos_matricula WHERE codigo='TM1') tm
WHERE NOT EXISTS (SELECT 1 FROM mod01.matriculas_v2 x WHERE x.codigo_matricula = v.codigo);

-- 3) re-anclar detalles_matricula: es NUESTRA y está VACÍA → drop + re-create
DROP TABLE mod01.detalles_matricula CASCADE;
CREATE TABLE mod01.detalles_matricula (
    id SERIAL PRIMARY KEY,
    matricula_id INT NOT NULL REFERENCES mod01.matriculas_v2(id) ON DELETE CASCADE,
    unidad_didactica_id INT NOT NULL REFERENCES core.unidades_didacticas(id) ON DELETE RESTRICT,
    estado VARCHAR(20) NOT NULL DEFAULT 'Inscrito' CHECK (estado IN ('Inscrito','Retirado','Convalidado'))
);
CREATE INDEX idx_detmat_matricula ON mod01.detalles_matricula (matricula_id);

-- 4) la tabla vieja NO se toca (owner postgres: ni DELETE ni COMMENT son
--    nuestros). Queda INERTE: nada la referencia (detalles_matricula ya
--    apunta a v2). La deprecación se documenta en matriculas_v2 (nuestra):
COMMENT ON TABLE mod01.matriculas_v2 IS
'Versión oficial del equipo 01 (2026-09-24). Reemplaza a mod01.matriculas
(versión de prueba simplificada owner postgres, ya sin referencias).
Felipe puede dropear la vieja cuando quiera: DROP TABLE mod01.matriculas;';

-- 5) verificación
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM information_schema.columns
  WHERE table_schema='mod01' AND table_name='matriculas_v2';
  IF n <> 20 THEN RAISE EXCEPTION 'FALLO: matriculas_v2 con % columnas (esperaba 20)', n; END IF;
  SELECT count(*) INTO n FROM mod01.matriculas_v2;
  IF n <> 2 THEN RAISE EXCEPTION 'FALLO: % filas migradas (esperaba 2)', n; END IF;
  -- la vieja conserva sus filas originales (no se toca: es de postgres)
  SELECT count(*) INTO n FROM mod01.matriculas;
  IF n <> 2 THEN RAISE EXCEPTION 'FALLO: la vieja cambió (% filas, esperaba 2)', n; END IF;
  SELECT count(*) INTO n FROM pg_constraint k
  WHERE k.conrelid='mod01.matriculas_v2'::regclass AND k.contype='f';
  IF n < 8 THEN RAISE EXCEPTION 'FALLO: % FKs en matriculas_v2', n; END IF;
  RAISE NOTICE 'PLAN B OK: matriculas_v2 completa (2 filas migradas, 8 FKs, uq vigente); vieja inerte sin referencias';
END $$;

COMMIT;
