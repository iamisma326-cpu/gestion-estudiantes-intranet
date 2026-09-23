-- ============================================================================
-- 2026-09-22_arq_f3_modulos.sql — F3: DISTRIBUCIÓN SOBERANA mod01..mod10 + academico
-- Cada tabla se mueve a su esquema dueño. Datos y constraints viajan intactos.
-- Las FKs cruzadas se mantienen por OID (PostgreSQL las sigue resolviendo);
-- el re-cableado explícito core.* va en F4.
-- ============================================================================
BEGIN;

-- MOD01 — Matrícula y Admisión (Ismael): matrícula, admisión y SUS trámites-doc
ALTER TABLE matriculas         SET SCHEMA mod01;
ALTER TABLE matricula_cursos   SET SCHEMA mod01;
ALTER TABLE vacantes           SET SCHEMA mod01;
ALTER TABLE tipos_matricula    SET SCHEMA mod01;
ALTER TABLE carnes             SET SCHEMA mod01;

-- ACADÉMICO (sin dueño aún — pregunta del jueves): notas, evaluaciones, silabos,
-- unidades_prerequisitos, cursos_externos, certificados_externos, datos_remitente
-- OJO: unidades_prerequisitos es M:N de unidades_didacticas → merece core, pero
-- como nadie lo reclamó, a academico con todo lo operativo académico.
ALTER TABLE notas               SET SCHEMA academico;
ALTER TABLE evaluaciones        SET SCHEMA academico;
ALTER TABLE silabos             SET SCHEMA academico;
ALTER TABLE unidades_prerequisitos SET SCHEMA academico;
ALTER TABLE cursos_externos     SET SCHEMA academico;
ALTER TABLE certificados_externos SET SCHEMA academico;
ALTER TABLE datos_remitente     SET SCHEMA academico;
ALTER TABLE vw_ocupadas         SET SCHEMA academico;      -- vista de vacantes
ALTER TABLE vw_promedio_ponderado SET SCHEMA academico;    -- vista de notas

-- MOD02 — Asistencia 18 semanas & DPI (Sheyla)
ALTER TABLE clases_docente        SET SCHEMA mod02;
ALTER TABLE clase_horarios        SET SCHEMA mod02;
ALTER TABLE sesiones_clase        SET SCHEMA mod02;
ALTER TABLE asistencias           SET SCHEMA mod02;
ALTER TABLE justificaciones       SET SCHEMA mod02;
ALTER TABLE configuracion         SET SCHEMA mod02;
ALTER TABLE auto_asistencia_ventanas SET SCHEMA mod02;
ALTER TABLE asistencias_practicantes SET SCHEMA mod02;
ALTER TABLE justificaciones_practicantes SET SCHEMA mod02;
ALTER TABLE asistencia_emergencia SET SCHEMA mod02;
ALTER TABLE v_resumen_asistencia_estudiante SET SCHEMA mod02;

-- MOD03 — Inventario y Equipos, solo patrimonio (Brenda)
ALTER TABLE especialidades   SET SCHEMA mod03;
ALTER TABLE ambientes       SET SCHEMA mod03;
ALTER TABLE bienes          SET SCHEMA mod03;
ALTER TABLE asignaciones    SET SCHEMA mod03;
ALTER TABLE movimientos_bien SET SCHEMA mod03;
ALTER TABLE inventarios     SET SCHEMA mod03;
ALTER TABLE v_bienes_situacion SET SCHEMA mod03;

-- MOD04 — Horarios, Aulas y Turnos (Morales): DUEÑO de horarios de clases
-- Los horarios de clase viven hoy en mod02 (diseño DPI: clase_horarios,
-- sesiones_clase) → los horarios de mod04 serán los suyos cuando los diseñe.
-- No se le mueve nada aún: su esquema queda listo.

-- MOD05 — Incidencias (Oliva)
ALTER TABLE incidencias        SET SCHEMA mod05;
ALTER TABLE equipos            SET SCHEMA mod05;
ALTER TABLE tipos_equipo       SET SCHEMA mod05;
ALTER TABLE prestamos_equipos  SET SCHEMA mod05;
ALTER TABLE reservas_equipos   SET SCHEMA mod05;
ALTER TABLE mantenimientos     SET SCHEMA mod05;
ALTER TABLE atenciones_topico  SET SCHEMA mod05;
ALTER TABLE atenciones_psicologia SET SCHEMA mod05;
ALTER TABLE datos_salud_persona SET SCHEMA mod05;
ALTER TABLE v_atenciones_topico_completa SET SCHEMA mod05;
ALTER TABLE v_atenciones_psicologia SET SCHEMA mod05;

-- MOD06 — Egresados y Titulación (Sandra)
ALTER TABLE egresos            SET SCHEMA mod06;
ALTER TABLE seguimiento_egresados SET SCHEMA mod06;
ALTER TABLE expedientes        SET SCHEMA mod06;
ALTER TABLE expedientes_detalle SET SCHEMA mod06;
ALTER TABLE requisitos_catalogo SET SCHEMA mod06;
ALTER TABLE vw_expedientes     SET SCHEMA mod06;

-- MOD07 — Encuestas y Calidad Docente (Brayan)
ALTER TABLE encuestas           SET SCHEMA mod07;
ALTER TABLE encuestas_respuestas SET SCHEMA mod07;
ALTER TABLE vw_encuesta_participacion SET SCHEMA mod07;

-- MOD08 — Login, Seguridad y Roles (Toro)
ALTER TABLE sesiones            SET SCHEMA mod08;

-- MOD09 — Tesorería, Trámites y Pagos TUPA (Ismael)
ALTER TABLE pagos               SET SCHEMA mod09;
ALTER TABLE conceptos_pago      SET SCHEMA mod09;
ALTER TABLE tipos_pago         SET SCHEMA mod09;
ALTER TABLE tipos_tramite      SET SCHEMA mod09;
ALTER TABLE tramites           SET SCHEMA mod09;
ALTER TABLE tramite_requisitos SET SCHEMA mod09;
ALTER TABLE requisitos_tipos_tramite SET SCHEMA mod09;
ALTER TABLE feriados           SET SCHEMA mod09;
ALTER TABLE whatsapp_registrados SET SCHEMA mod09;
ALTER TABLE whatsapp_plantillas  SET SCHEMA mod09;
ALTER TABLE whatsapp_mensajes     SET SCHEMA mod09;
ALTER TABLE whatsapp_despachos    SET SCHEMA mod09;
ALTER TABLE avisos               SET SCHEMA mod09;
ALTER TABLE avisos_destinatarios SET SCHEMA mod09;

-- MOD10 — Repositorio de Proyectos (Jimmy) — nuestra adición al proyecto de Felipe
ALTER TABLE proyectos           SET SCHEMA mod10;
ALTER TABLE proyectos_categorias SET SCHEMA mod10;

-- PUBLIC infra: meta, secuencias_codigo, archivos, notificaciones, laboratorios(僵尸)
-- laboratorios ya fue absorbida por core.aulas pero la tabla física sigue en public.
DROP TABLE laboratorios CASCADE;

-- Verificación F3
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='public';
  IF n > 4 THEN RAISE EXCEPTION 'FALLO F3: public aún tiene % tablas', n; END IF;
  RAISE NOTICE 'F3 OK: public quedó con % tablas de infraestructura', n;
END $$;

SELECT schemaname, count(*) AS tablas FROM pg_tables
WHERE schemaname IN ('core','mod01','mod02','mod03','mod04','mod05','mod06',
                     'mod07','mod08','mod09','mod10','academico','public')
GROUP BY schemaname ORDER BY schemaname;
COMMIT;
