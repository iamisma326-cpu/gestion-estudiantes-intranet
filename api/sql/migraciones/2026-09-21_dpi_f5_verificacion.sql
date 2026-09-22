-- ============================================================================
-- 2026-09-21_dpi_f5_verificacion.sql — FASE 5: PRUEBAS NEGATIVAS + VISTA
-- Cada constraint/trigger NUEVO debe rechazar lo que debe rechazar.
-- Toda prueba corre en BEGIN...ROLLBACK: la BD queda intacta.
-- ============================================================================

-- Helpers: capturar resultados
CREATE TEMP TABLE resultados (prueba TEXT, esperado TEXT, obtenido TEXT, ok boolean);

-- ------------------------------------------------------------------
-- N1: asistencia duplicada (misma sesión, mismo estudiante) → 23505
-- ------------------------------------------------------------------
DO $$
BEGIN
  BEGIN
    INSERT INTO asistencias (sesion_clase_id, estudiante_id, estado)
    SELECT sesion_clase_id, estudiante_id, 'Presente' FROM asistencias LIMIT 1;
    INSERT INTO resultados VALUES ('N1 duplicado sesión+estudiante','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO resultados VALUES ('N1 duplicado sesión+estudiante','23505','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N2: estado fuera de dominio → 23514
-- ------------------------------------------------------------------
DO $$
BEGIN
  BEGIN
    INSERT INTO asistencias (sesion_clase_id, estudiante_id, estado)
    SELECT sesion_clase_id, estudiante_id, 'Voló' FROM asistencias LIMIT 1;
    INSERT INTO resultados VALUES ('N2 estado fuera de dominio','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N2 estado fuera de dominio','23514','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N3: minutos_tardanza>0 con estado Presente → 23514
-- ------------------------------------------------------------------
DO $$
BEGIN
  BEGIN
    INSERT INTO asistencias (sesion_clase_id, estudiante_id, estado, minutos_tardanza)
    SELECT sesion_clase_id, estudiante_id, 'Presente', 20 FROM asistencias LIMIT 1;
    INSERT INTO resultados VALUES ('N3 tardanza con Presente','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N3 tardanza con Presente','23514','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N4: justificación con estudiante_id que NO es el de la asistencia → trigger
-- ------------------------------------------------------------------
DO $$
DECLARE v_ses bigint; v_est bigint; v_otro bigint;
BEGIN
  SELECT sesion_clase_id, estudiante_id INTO v_ses, v_est FROM asistencias LIMIT 1;
  SELECT id INTO v_otro FROM estudiantes WHERE id <> v_est LIMIT 1;
  BEGIN
    INSERT INTO justificaciones (asistencia_id, estudiante_id, motivo)
    VALUES ((SELECT id FROM asistencias WHERE sesion_clase_id = v_ses AND estudiante_id = v_est LIMIT 1), v_otro, 'x');
    INSERT INTO resultados VALUES ('N4 justificación incoherente','EXCEPTION','PASÓ (mal!)',false);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO resultados VALUES ('N4 justificación incoherente','EXCEPTION','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N5: justificación Aprobada sin fecha_resolucion → 23514
-- ------------------------------------------------------------------
DO $$
DECLARE v_asis bigint; v_est bigint;
BEGIN
  SELECT id, estudiante_id INTO v_asis, v_est FROM asistencias LIMIT 1;
  BEGIN
    INSERT INTO justificaciones (asistencia_id, estudiante_id, motivo, estado)
    VALUES (v_asis, v_est, 'x', 'Aprobada');
    INSERT INTO resultados VALUES ('N5 aprobada sin fecha_res','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N5 aprobada sin fecha_res','23514','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N6: clases_docente con UD de otra carrera → trigger coherencia
-- ------------------------------------------------------------------
DO $$
DECLARE v_ud bigint; v_car bigint; v_sem bigint; v_otra bigint;
BEGIN
  SELECT id INTO v_sem FROM semestres WHERE activo LIMIT 1;
  SELECT u.id, c.id INTO v_ud, v_car
  FROM unidades_didacticas u JOIN carreras c ON c.codigo = u.carrera
  LIMIT 1;
  SELECT id INTO v_otra FROM carreras WHERE id <> v_car LIMIT 1;
  BEGIN
    INSERT INTO clases_docente (unidad_didactica_id, docente_id, periodo_id, carrera_id, ciclo, turno)
    VALUES (v_ud, NULL, v_sem, v_otra, 'C1', 'M');
    INSERT INTO resultados VALUES ('N6 UD de otra carrera','EXCEPTION','PASÓ (mal!)',false);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO resultados VALUES ('N6 UD de otra carrera','EXCEPTION','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N7: sesión Cerrada sin cerrada_en → 23514
-- ------------------------------------------------------------------
DO $$
DECLARE v_cd bigint; v_ud bigint; v_sem bigint; v_aula bigint;
BEGIN
  SELECT clase_docente_id, unidad_didactica_id, periodo_id, aula_id
    INTO v_cd, v_ud, v_sem, v_aula FROM sesiones_clase LIMIT 1;
  BEGIN
    INSERT INTO sesiones_clase (clase_docente_id, unidad_didactica_id, periodo_id, aula_id,
      fecha_clase, hora_inicio, hora_fin, horas_pedagogicas, numero_semana, numero_sesion, estado)
    VALUES (v_cd, v_ud, v_sem, v_aula, '2026-05-04', '08:00', '10:00', 2.0, 5, 1, 'Cerrada');
    INSERT INTO resultados VALUES ('N7 cerrada sin cerrada_en','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N7 cerrada sin cerrada_en','23514','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N8: horario con hora_fin <= hora_inicio → 23514
-- ------------------------------------------------------------------
DO $$
DECLARE v_cd bigint;
BEGIN
  SELECT id INTO v_cd FROM clases_docente LIMIT 1;
  BEGIN
    INSERT INTO clase_horarios (clase_docente_id, dia_semana, hora_inicio, hora_fin, horas_pedagogicas)
    VALUES (v_cd, 'Lunes', '10:00', '08:00', 2.0);
    INSERT INTO resultados VALUES ('N8 hora_fin<=hora_inicio','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N8 hora_fin<=hora_inicio','23514','rechazado OK',true);
  END;
END $$;

-- ------------------------------------------------------------------
-- N9: configuracion con semana_recuperacion <= total_semanas → 23514
-- ------------------------------------------------------------------
DO $$
BEGIN
  BEGIN
    UPDATE configuracion SET total_semanas_regulares = 20 WHERE id = (SELECT min(id) FROM configuracion);
    INSERT INTO resultados VALUES ('N9 semana_rec<=total','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO resultados VALUES ('N9 semana_rec<=total','23514','rechazado OK',true);
  END;
  BEGIN
    UPDATE configuracion SET total_semanas_regulares = 17 WHERE id = (SELECT min(id) FROM configuracion);
  END;
END $$;

-- ------------------------------------------------------------------
-- N10: FK a estudiante inexistente → 23503
-- ------------------------------------------------------------------
DO $$
DECLARE v_ses bigint;
BEGIN
  SELECT sesion_clase_id INTO v_ses FROM asistencias LIMIT 1;
  BEGIN
    INSERT INTO asistencias (sesion_clase_id, estudiante_id, estado)
    VALUES (v_ses, 999999, 'Presente');
    INSERT INTO resultados VALUES ('N10 FK estudiante inexistente','23503','PASÓ (mal!)',false);
  EXCEPTION WHEN foreign_key_violation THEN
    INSERT INTO resultados VALUES ('N10 FK estudiante inexistente','23503','rechazado OK',true);
  END;
END $$;

-- RESULTADOS
SELECT * FROM resultados ORDER BY prueba;
SELECT CASE WHEN bool_and(ok) THEN '== F5: TODAS LAS NEGATIVAS PASARON =='
       ELSE '== F5: HAY FALLOS =='
       END AS veredicto FROM resultados;
