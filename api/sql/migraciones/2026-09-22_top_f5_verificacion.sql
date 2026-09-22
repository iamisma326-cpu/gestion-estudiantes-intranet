-- ============================================================================
-- 2026-09-22_top_f5_verificacion.sql — F5: PRUEBAS NEGATIVAS (TÓPICO/PSICOLOGÍA)
-- La BD queda intacta (todo en EXCEPTION-captured, sin commits).
-- ============================================================================

CREATE TEMP TABLE res_top (prueba TEXT, esperado TEXT, obtenido TEXT, ok boolean);

-- crear usuarios de prueba con los roles nuevos (se limpian al final)
DO $$
DECLARE v_inf bigint; v_ipsi bigint; v_otro bigint; v_per bigint;
BEGIN
  INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres)
  VALUES ('DNI', '99988877', 'Prueba', 'Salud') RETURNING id INTO v_per;

  -- usuario con rol Enfermería
  INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado)
  VALUES ('UTOP1', v_per, 'utop1', 'x', 'Enfermería', 'Enfermera Prueba', 'Activo') RETURNING id INTO v_inf;
  -- usuario con rol Psicología
  INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado)
  VALUES ('UPSI1', v_per, 'upsi1', 'x', 'Psicología', 'Psicólogo Prueba', 'Activo') RETURNING id INTO v_ipsi;
  -- usuario con rol ajeno (Estudiante) — para probar el rechazo
  SELECT id INTO v_otro FROM usuarios WHERE rol='Estudiante' LIMIT 1;

  -- N1: atención de tópico atendida por un ESTUDIANTE → trigger rechaza
  BEGIN
    INSERT INTO atenciones_topico (persona_id, atendido_por_id, motivo)
    VALUES (v_per, v_otro, 'Dolor de cabeza');
    INSERT INTO res_top VALUES ('N1 estudiante atiende tópico','EXCEPTION','PASÓ (mal!)',false);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO res_top VALUES ('N1 estudiante atiende tópico','EXCEPTION','rechazado OK',true);
  END;

  -- N2: atención de tópico por ENFERMERÍA → debe pasar
  BEGIN
    INSERT INTO atenciones_topico (persona_id, atendido_por_id, motivo)
    VALUES (v_per, v_inf, 'Dolor de cabeza');
    INSERT INTO res_top VALUES ('N2 enfermería atiende OK','INSERT OK','PASÓ OK',true);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO res_top VALUES ('N2 enfermería atiende OK','INSERT OK','FALLÓ: '||SQLERRM,false);
  END;

  -- N3: ficha de salud alérgica sin detalle → 23514
  BEGIN
    INSERT INTO datos_salud_persona (persona_id, es_alergico, detalle_alergia)
    VALUES (v_per, true, NULL);
    INSERT INTO res_top VALUES ('N3 alérgico sin detalle','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_top VALUES ('N3 alérgico sin detalle','23514','rechazado OK',true);
  END;

  -- N4: ficha duplicada (misma persona 2 fichas) → 23505
  BEGIN
    INSERT INTO datos_salud_persona (persona_id) VALUES (v_per);
    INSERT INTO datos_salud_persona (persona_id) VALUES (v_per);
    INSERT INTO res_top VALUES ('N4 ficha salud duplicada','23505','PASÓ (mal!)',false);
  EXCEPTION WHEN unique_violation THEN
    INSERT INTO res_top VALUES ('N4 ficha salud duplicada','23505','rechazado OK',true);
  END;

  -- N5: atención de psicología registrada por ENFERMERÍA → trigger rechaza
  BEGIN
    INSERT INTO atenciones_psicologia (persona_id, psicologo_id, motivo_consulta)
    VALUES (v_per, v_inf, 'Ansiedad');
    INSERT INTO res_top VALUES ('N5 enfermería registra psico','EXCEPTION','PASÓ (mal!)',false);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO res_top VALUES ('N5 enfermería registra psico','EXCEPTION','rechazado OK',true);
  END;

  -- N6: atención de psicología por PSICÓLOGO → debe pasar
  BEGIN
    INSERT INTO atenciones_psicologia (persona_id, psicologo_id, motivo_consulta)
    VALUES (v_per, v_ipsi, 'Ansiedad');
    INSERT INTO res_top VALUES ('N6 psicólogo registra OK','INSERT OK','PASÓ OK',true);
  EXCEPTION WHEN OTHERS THEN
    INSERT INTO res_top VALUES ('N6 psicólogo registra OK','INSERT OK','FALLÓ: '||SQLERRM,false);
  END;

  -- N7: estado_atencion fuera de dominio → 23514
  BEGIN
    INSERT INTO atenciones_psicologia (persona_id, psicologo_id, motivo_consulta, estado_atencion)
    VALUES (v_per, v_ipsi, 'X', 'En marcha');
    INSERT INTO res_top VALUES ('N7 estado psico inválido','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_top VALUES ('N7 estado psico inválido','23514','rechazado OK',true);
  END;

  -- N8: persona inexistente en atención → 23503
  --     (motivo de 3+ chars para aislar la FK del chk de longitud)
  BEGIN
    INSERT INTO atenciones_topico (persona_id, atendido_por_id, motivo)
    VALUES (999999, v_inf, 'Xyz revisión');
    INSERT INTO res_top VALUES ('N8 persona inexistente','23503','PASÓ (mal!)',false);
  EXCEPTION WHEN foreign_key_violation THEN
    INSERT INTO res_top VALUES ('N8 persona inexistente','23503','rechazado OK',true);
  END;

  -- N9: motivo demasiado corto → 23514
  BEGIN
    INSERT INTO atenciones_topico (persona_id, atendido_por_id, motivo)
    VALUES (v_per, v_inf, 'x');
    INSERT INTO res_top VALUES ('N9 motivo corto','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_top VALUES ('N9 motivo corto','23514','rechazado OK',true);
  END;

  -- N10: el CHECK ampliado acepta el rol nuevo 'Enfermería' (regresión dominio)
  BEGIN
    UPDATE usuarios SET rol='Enfermería' WHERE id=v_otro AND rol='Estudiante';
    IF NOT FOUND THEN
      INSERT INTO res_top VALUES ('N10 rol Enfermería aceptado','UPDATE OK','PASÓ OK',true);
    ELSE
      UPDATE usuarios SET rol='Estudiante' WHERE id=v_otro;
      INSERT INTO res_top VALUES ('N10 rol Enfermería aceptado','UPDATE OK','PASÓ OK',true);
    END IF;
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_top VALUES ('N10 rol Enfermería aceptado','UPDATE OK','FALLÓ (dominio no ampliado)',false);
  END;

  -- N11: rol inventado sigue rechazado (regresión del dominio ampliado)
  BEGIN
    UPDATE usuarios SET rol='Técnico TI' WHERE id=v_inf;
    UPDATE usuarios SET rol='Enfermería' WHERE id=v_inf;
    INSERT INTO res_top VALUES ('N11 rol Técnico TI rechazado','23514','PASÓ (mal!)',false);
  EXCEPTION WHEN check_violation THEN
    INSERT INTO res_top VALUES ('N11 rol Técnico TI rechazado','23514','rechazado OK',true);
  END;

  -- LIMPIEZA de los datos de prueba
  DELETE FROM atenciones_topico WHERE persona_id = v_per;
  DELETE FROM atenciones_psicologia WHERE persona_id = v_per;
  DELETE FROM datos_salud_persona WHERE persona_id = v_per;
  DELETE FROM usuarios WHERE codigo IN ('UTOP1','UPSI1');
  DELETE FROM personas WHERE numero_documento = '99988877';
END $$;

SELECT * FROM res_top ORDER BY prueba;
SELECT CASE WHEN bool_and(ok) THEN '== F5 TÓPICO/PSICO: TODAS LAS NEGATIVAS PASARON =='
       ELSE '== F5 TÓPICO/PSICO: HAY FALLOS ==' END AS veredicto FROM res_top;
