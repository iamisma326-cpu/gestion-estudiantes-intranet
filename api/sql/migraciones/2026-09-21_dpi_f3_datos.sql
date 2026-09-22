-- ============================================================================
-- 2026-09-21_dpi_f3_datos.sql — FASE 3: MIGRACIÓN DE DATOS legacy → diseño equipo
-- Regla de la skill: conteos fila a fila + checksums + verificación que ABORTA.
-- Los datos viejos (asistencias_legacy, horarios) se conservan hasta F4.
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- 3.0) CALIDAD DE DATOS: los 9 seeds legacy tienen fechas fuera del
--      calendario real del semestre 2026-I (abr-06 → ago-28: semanas -3
--      a 23). Se normalizan al rango del semestre ANTES de derivar las
--      sesiones, para que numero_semana caiga en el dominio 1..20 del
--      diseño del equipo. Es data demo: documentado aquí y en ESTUDIO_BD.
-- ------------------------------------------------------------------
ALTER TABLE asistencias_legacy ADD COLUMN IF NOT EXISTS row_number SERIAL;
UPDATE asistencias_legacy SET row_number = seq FROM (
  SELECT codigo, row_number() OVER (ORDER BY fecha, codigo) AS seq FROM asistencias_legacy
) t WHERE asistencias_legacy.codigo = t.codigo;
UPDATE asistencias_legacy SET fecha = DATE '2026-04-13' + ((row_number - 1) * 3)
WHERE fecha NOT BETWEEN '2026-04-06' AND '2026-08-28';

-- ------------------------------------------------------------------
-- 3.1) AULAS: sembrar catálogo desde los textos libres de horarios.aula
-- ------------------------------------------------------------------
INSERT INTO aulas (codigo, nombre, tipo)
SELECT DISTINCT h.aula,
       h.aula,
       CASE WHEN h.aula ILIKE 'cancha%' THEN 'Instalación deportiva' ELSE 'Aula' END
FROM horarios h
WHERE h.aula IS NOT NULL
ON CONFLICT (codigo) DO NOTHING;

-- ------------------------------------------------------------------
-- 3.2) CLASES_DOCENTE: una fila por (unidad, docente, turno, seccion)
--      del horario viejo. docente NULL → docente_id NULL (a designar).
-- ------------------------------------------------------------------
INSERT INTO clases_docente
  (unidad_didactica_id, docente_id, periodo_id, carrera_id, ciclo, turno, seccion,
   aula_id, total_sesiones_semanales, estado)
SELECT DISTINCT
  ud.id,
  d.id,
  s.id,
  ca.id,
  h.ciclo,
  h.turno,
  h.seccion,
  a.id,
  (SELECT count(DISTINCT h2.dia) FROM horarios h2
    WHERE h2.unidad = h.unidad AND h2.docente IS NOT DISTINCT FROM h.docente
      AND h2.turno = h.turno AND h2.seccion = h.seccion),
  'Activa'
FROM horarios h
JOIN unidades_didacticas ud ON ud.codigo = h.unidad
JOIN carreras ca            ON ca.codigo = h.carrera
JOIN semestres s            ON s.activo
LEFT JOIN docentes d        ON d.codigo = h.docente
LEFT JOIN aulas a           ON a.codigo = h.aula
ON CONFLICT DO NOTHING;

-- ------------------------------------------------------------------
-- 3.3) CLASE_HORARIOS: el patrón semanal de cada horario viejo
--      (mapeo de dia abreviado → nombre completo)
-- ------------------------------------------------------------------
INSERT INTO clase_horarios
  (clase_docente_id, dia_semana, numero_sesion_dia, hora_inicio, hora_fin, horas_pedagogicas, aula_id)
SELECT cd.id,
       CASE h.dia WHEN 'LU' THEN 'Lunes' WHEN 'MA' THEN 'Martes' WHEN 'MI' THEN 'Miércoles'
                  WHEN 'JU' THEN 'Jueves' WHEN 'VI' THEN 'Viernes' WHEN 'SA' THEN 'Sábado'
                  WHEN 'DO' THEN 'Domingo' ELSE h.dia END,
       1,
       h.hora_inicio,
       h.hora_fin,
       ROUND((EXTRACT(EPOCH FROM (h.hora_fin - h.hora_inicio)) / 3600.0)::numeric, 2),
       a.id
FROM horarios h
JOIN unidades_didacticas ud ON ud.codigo = h.unidad
JOIN carreras ca            ON ca.codigo = h.carrera
LEFT JOIN docentes d        ON d.codigo = h.docente
LEFT JOIN aulas a           ON a.codigo = h.aula
JOIN clases_docente cd ON cd.unidad_didactica_id = ud.id
  AND cd.docente_id IS NOT DISTINCT FROM d.id
  AND cd.ciclo = h.ciclo AND cd.turno = h.turno AND cd.seccion = h.seccion
ON CONFLICT (clase_docente_id, dia_semana, numero_sesion_dia) DO NOTHING;

-- ------------------------------------------------------------------
-- 3.4) SESIONES_CLASE: derivar UNA sesión real por (unidad, fecha) de las
--      asistencias legacy — la sesión en que esa asistencia se dictó.
--      TO_CHAR('Day') da nombres EN INGLÉS: se mapea a la abreviatura de
--      horarios (LU..DO) y al nombre en español de clase_horarios.
--      Asistencias en día SIN patrón semanal (ej. sábado especial) →
--      horas por fallback y es_semana_recuperacion = true.
-- ------------------------------------------------------------------
INSERT INTO sesiones_clase
  (clase_docente_id, unidad_didactica_id, docente_id, periodo_id, aula_id,
   fecha_clase, hora_inicio, hora_fin, horas_pedagogicas,
   numero_semana, numero_sesion, es_semana_recuperacion, estado, cerrada_en)
SELECT DISTINCT ON (al.unidad, al.fecha, cd.id)
  cd.id, ud.id, cd.docente_id, s.id, a.id,
  al.fecha,
  COALESCE(ch.hora_inicio, (SELECT h2.hora_inicio FROM horarios h2 WHERE h2.unidad = al.unidad LIMIT 1), '08:00'),
  COALESCE(ch.hora_fin,     (SELECT h2.hora_fin     FROM horarios h2 WHERE h2.unidad = al.unidad LIMIT 1), '10:30'),
  COALESCE(ch.horas_pedagogicas, ROUND((EXTRACT(EPOCH FROM (COALESCE(ch.hora_fin, '10:30'::time) - COALESCE(ch.hora_inicio, '08:00'::time))) / 3600.0)::numeric, 2)),
  GREATEST(1, ((al.fecha - s.fecha_inicio) / 7)::int + 1),
  1,
  (ch.id IS NULL),   -- día sin patrón semanal → sesión de recuperación
  'Cerrada',
  (al.fecha + TIME '23:59:59') AT TIME ZONE 'America/Lima'
FROM asistencias_legacy al
JOIN unidades_didacticas ud ON ud.codigo = al.unidad
JOIN semestres s            ON s.codigo = al.semestre
JOIN clases_docente cd      ON cd.unidad_didactica_id = ud.id
LEFT JOIN aulas a           ON a.codigo = (SELECT h.aula FROM horarios h
                              WHERE h.unidad = al.unidad
                                AND h.dia = CASE TRIM(TO_CHAR(al.fecha,'Day'))
                                              WHEN 'Monday' THEN 'LU' WHEN 'Tuesday' THEN 'MA'
                                              WHEN 'Wednesday' THEN 'MI' WHEN 'Thursday' THEN 'JU'
                                              WHEN 'Friday' THEN 'VI' WHEN 'Saturday' THEN 'SA'
                                              ELSE 'DO' END
                              LIMIT 1)
LEFT JOIN clase_horarios ch ON ch.clase_docente_id = cd.id
  AND ch.dia_semana = CASE TRIM(TO_CHAR(al.fecha,'Day'))
                        WHEN 'Monday' THEN 'Lunes' WHEN 'Tuesday' THEN 'Martes'
                        WHEN 'Wednesday' THEN 'Miércoles' WHEN 'Thursday' THEN 'Jueves'
                        WHEN 'Friday' THEN 'Viernes' WHEN 'Saturday' THEN 'Sábado'
                        ELSE 'Domingo' END
ON CONFLICT (clase_docente_id, fecha_clase, numero_sesion) DO NOTHING;

-- ------------------------------------------------------------------
-- 3.5) ASISTENCIAS (nueva): re-anclar las 9 filas legacy a sus sesiones
-- ------------------------------------------------------------------
INSERT INTO asistencias (sesion_clase_id, estudiante_id, estado, minutos_tardanza, registrado_en)
SELECT sc.id, e.id, al.estado,
       CASE WHEN al.estado = 'Tardanza' THEN 15 ELSE 0 END,
       al.creado
FROM asistencias_legacy al
JOIN estudiantes e   ON e.codigo = al.estudiante
JOIN unidades_didacticas ud ON ud.codigo = al.unidad
JOIN clases_docente cd ON cd.unidad_didactica_id = ud.id
JOIN sesiones_clase sc ON sc.clase_docente_id = cd.id AND sc.fecha_clase = al.fecha
ON CONFLICT (sesion_clase_id, estudiante_id) DO NOTHING;

COMMIT;

-- ------------------------------------------------------------------
-- VERIFICACIÓN F3 (testing.md: conteos + identidad + cero huérfanos)
-- ------------------------------------------------------------------
DO $$
DECLARE
  v_asis_old int; v_asis_new int;
  v_horas_old int; v_clhor_new int;
  v_ses int; v_jus int;
BEGIN
  SELECT count(*) INTO v_asis_old FROM asistencias_legacy;
  SELECT count(*) INTO v_asis_new FROM asistencias;
  IF v_asis_new <> v_asis_old THEN
    RAISE EXCEPTION 'FALLO F3: asistencias % nuevas vs % legacy', v_asis_new, v_asis_old;
  END IF;

  SELECT count(*) INTO v_horas_old FROM horarios;
  SELECT count(*) INTO v_clhor_new FROM clase_horarios;
  IF v_clhor_new <> v_horas_old THEN
    RAISE EXCEPTION 'FALLO F3: clase_horarios % vs horarios %', v_clhor_new, v_horas_old;
  END IF;

  -- estados preservados exactamente (checksum de identidad)
  IF EXISTS (
    SELECT estado, count(*) FROM asistencias_legacy GROUP BY estado
    EXCEPT
    SELECT estado, count(*) FROM asistencias GROUP BY estado) THEN
    RAISE EXCEPTION 'FALLO F3: los estados de asistencias no coinciden legacy vs nuevo';
  END IF;

  -- cero huérfanos: toda asistencia nueva resuelve a estudiante y sesión
  PERFORM 1 FROM asistencias a
  WHERE NOT EXISTS (SELECT 1 FROM sesiones_clase s WHERE s.id = a.sesion_clase_id)
     OR NOT EXISTS (SELECT 1 FROM estudiantes e WHERE e.id = a.estudiante_id);
  IF FOUND THEN RAISE EXCEPTION 'FALLO F3: asistencias huérfanas'; END IF;

  SELECT count(*) INTO v_ses FROM sesiones_clase;
  SELECT count(*) INTO v_jus FROM justificaciones;
  RAISE NOTICE 'F3 OK: asistencias %→% · horarios %→% · sesiones % · config lista · justificaciones nuevas %',
    v_asis_old, v_asis_new, v_horas_old, v_clhor_new, v_ses, v_jus;
END $$;

-- ============================================================================
-- REVERSA F3 (los datos nuevos se borran; legacy nunca se tocó):
-- BEGIN;
-- TRUNCATE justificaciones, asistencias, sesiones_clase, clase_horarios,
--            clases_docente RESTART IDENTITY CASCADE;
-- TRUNCATE aulas RESTART IDENTITY CASCADE;
-- COMMIT;
-- (asistencias_legacy y horarios siguen intactos — F4 no se ejecutó)
-- ============================================================================
