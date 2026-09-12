-- ============================================================================
-- 04_auditoria_pg.sql — MEJORAS POST-MIGRACIÓN aplicadas el 2026-09-12
-- Origen: auditoría con skill postgresql-architect sobre la BD IstArgentina.
-- Todas las verificaciones (conteos, EXPLAIN, pruebas negativas) en el
-- commit del mismo día. Reversible: cada bloque con su camino de vuelta.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1. ÍNDICES DE FK (36): PG no crea índices automáticos en FKs (MySQL sí).
--    Beneficio: JOINs por FK y DELETE/UPDATE en tablas padre sin Seq Scan.
-- ---------------------------------------------------------------------------
CREATE INDEX idx_conceptos_pago_tipo_pago      ON conceptos_pago (tipo_pago);
CREATE INDEX idx_docentes_usuario_cod          ON docentes (usuario_cod);
CREATE INDEX idx_ud_carrera                     ON unidades_didacticas (carrera);
CREATE INDEX idx_ud_ciclo                       ON unidades_didacticas (ciclo);
CREATE INDEX idx_matriculas_carrera            ON matriculas (carrera);
CREATE INDEX idx_matriculas_ciclo              ON matriculas (ciclo);
CREATE INDEX idx_matriculas_turno              ON matriculas (turno);
CREATE INDEX idx_matriculas_tipo               ON matriculas (tipo);
CREATE INDEX idx_matriculas_conformidad_cod    ON matriculas (conformidad_cod);
CREATE INDEX idx_pagos_concepto                ON pagos (concepto);
CREATE INDEX idx_pagos_validado_cod            ON pagos (validado_cod);
CREATE INDEX idx_tramites_semestre             ON tramites (semestre);
CREATE INDEX idx_tramites_tipo_tramite         ON tramites (tipo_tramite);
CREATE INDEX idx_tr_req_catalogo               ON tramite_requisitos (requisito_cat);
CREATE INDEX idx_carnes_estudiante             ON carnes (estudiante);
CREATE INDEX idx_carnes_semestre               ON carnes (semestre);
CREATE INDEX idx_asistencias_semestre          ON asistencias (semestre);
CREATE INDEX idx_ventanas_turno                ON auto_asistencia_ventanas (turno);
CREATE INDEX idx_ventanas_creado_por_cod       ON auto_asistencia_ventanas (creado_por_cod);
CREATE INDEX idx_encuestas_curso               ON encuestas (curso);
CREATE INDEX idx_encuestas_docente             ON encuestas (docente);
CREATE INDEX idx_evaluaciones_creado_por_cod  ON evaluaciones (creado_por_cod);
CREATE INDEX idx_silabos_subido_cod            ON silabos (subido_cod);
CREATE INDEX idx_archivos_subido_cod           ON archivos (subido_cod);
CREATE INDEX idx_laboratorios_responsable_cod  ON laboratorios (responsable_cod);
CREATE INDEX idx_practicantes_supervisor_cod   ON practicantes (supervisor_cod);
CREATE INDEX idx_mantenimientos_realizado_cod ON mantenimientos (realizado_cod);
CREATE INDEX idx_reservas_resuelto_cod         ON reservas_equipos (resuelto_cod);
CREATE INDEX idx_incidencias_laboratorio       ON incidencias (laboratorio);
CREATE INDEX idx_incidencias_reportado_cod     ON incidencias (reportado_cod);
CREATE INDEX idx_proyectos_semestre            ON proyectos (semestre);
CREATE INDEX idx_proyectos_aprobado_cod        ON proyectos (aprobado_cod);
CREATE INDEX idx_justificaciones_revisado_por  ON justificaciones (revisado_por);
CREATE INDEX idx_aem_validado_por              ON asistencia_emergencia (validado_por);
CREATE INDEX idx_prestamos_registrado_por      ON prestamos_equipos (registrado_por);
CREATE INDEX idx_egresos_confirmado_por        ON egresos (confirmado_por);

-- ---------------------------------------------------------------------------
-- 2. TIPOS: 15 columnas SMALLINT(0/1) -> BOOLEAN (semántica real, defaults
--    true/false); sesiones.token CHAR(64) -> TEXT; personas.sexo -> TEXT.
--    Requiere extensión citext (ya activa) para el punto 4.
-- ---------------------------------------------------------------------------
ALTER TABLE matriculas ALTER COLUMN voucher_ok DROP DEFAULT;
ALTER TABLE matriculas ALTER COLUMN voucher_ok TYPE BOOLEAN USING voucher_ok::int::boolean;
ALTER TABLE matriculas ALTER COLUMN voucher_ok SET DEFAULT false;
ALTER TABLE matriculas ALTER COLUMN foto_ok DROP DEFAULT;
ALTER TABLE matriculas ALTER COLUMN foto_ok TYPE BOOLEAN USING foto_ok::int::boolean;
ALTER TABLE matriculas ALTER COLUMN foto_ok SET DEFAULT false;
ALTER TABLE semestres ALTER COLUMN activo DROP DEFAULT;
ALTER TABLE semestres ALTER COLUMN activo TYPE BOOLEAN USING activo::int::boolean;
ALTER TABLE semestres ALTER COLUMN activo SET DEFAULT false;
ALTER TABLE notificaciones ALTER COLUMN leida DROP DEFAULT;
ALTER TABLE notificaciones ALTER COLUMN leida TYPE BOOLEAN USING leida::int::boolean;
ALTER TABLE notificaciones ALTER COLUMN leida SET DEFAULT false;
ALTER TABLE notificaciones ALTER COLUMN email_simulado DROP DEFAULT;
ALTER TABLE notificaciones ALTER COLUMN email_simulado TYPE BOOLEAN USING email_simulado::int::boolean;
ALTER TABLE notificaciones ALTER COLUMN email_simulado SET DEFAULT true;
ALTER TABLE avisos_destinatarios ALTER COLUMN leida DROP DEFAULT;
ALTER TABLE avisos_destinatarios ALTER COLUMN leida TYPE BOOLEAN USING leida::int::boolean;
ALTER TABLE avisos_destinatarios ALTER COLUMN leida SET DEFAULT false;
ALTER TABLE encuestas ALTER COLUMN activa DROP DEFAULT;
ALTER TABLE encuestas ALTER COLUMN activa TYPE BOOLEAN USING activa::int::boolean;
ALTER TABLE encuestas ALTER COLUMN activa SET DEFAULT true;
ALTER TABLE equipos ALTER COLUMN es_prestable DROP DEFAULT;
ALTER TABLE equipos ALTER COLUMN es_prestable TYPE BOOLEAN USING es_prestable::int::boolean;
ALTER TABLE equipos ALTER COLUMN es_prestable SET DEFAULT false;
ALTER TABLE laboratorios ALTER COLUMN activo DROP DEFAULT;
ALTER TABLE laboratorios ALTER COLUMN activo TYPE BOOLEAN USING activo::int::boolean;
ALTER TABLE laboratorios ALTER COLUMN activo SET DEFAULT true;
ALTER TABLE cursos_externos ALTER COLUMN activo DROP DEFAULT;
ALTER TABLE cursos_externos ALTER COLUMN activo TYPE BOOLEAN USING activo::int::boolean;
ALTER TABLE cursos_externos ALTER COLUMN activo SET DEFAULT true;
ALTER TABLE cursos_externos ALTER COLUMN certificado DROP DEFAULT;
ALTER TABLE cursos_externos ALTER COLUMN certificado TYPE BOOLEAN USING certificado::int::boolean;
ALTER TABLE cursos_externos ALTER COLUMN certificado SET DEFAULT false;
ALTER TABLE certificados_externos ALTER COLUMN validado DROP DEFAULT;
ALTER TABLE certificados_externos ALTER COLUMN validado TYPE BOOLEAN USING validado::int::boolean;
ALTER TABLE certificados_externos ALTER COLUMN validado SET DEFAULT false;
ALTER TABLE auto_asistencia_ventanas ALTER COLUMN activa DROP DEFAULT;
ALTER TABLE auto_asistencia_ventanas ALTER COLUMN activa TYPE BOOLEAN USING activa::int::boolean;
ALTER TABLE auto_asistencia_ventanas ALTER COLUMN activa SET DEFAULT true;
ALTER TABLE tramite_requisitos ALTER COLUMN entregado DROP DEFAULT;
ALTER TABLE tramite_requisitos ALTER COLUMN entregado TYPE BOOLEAN USING entregado::int::boolean;
ALTER TABLE tramite_requisitos ALTER COLUMN entregado SET DEFAULT false;
ALTER TABLE tramite_requisitos ALTER COLUMN validado DROP DEFAULT;
ALTER TABLE tramite_requisitos ALTER COLUMN validado TYPE BOOLEAN USING validado::int::boolean;
ALTER TABLE tramite_requisitos ALTER COLUMN validado SET DEFAULT false;
ALTER TABLE sesiones ALTER COLUMN token TYPE TEXT;
ALTER TABLE personas ALTER COLUMN sexo TYPE TEXT;

-- ---------------------------------------------------------------------------
-- 3. ÍNDICES REDUNDANTES (4 DROPs): prefijo izquierdo de un índice único.
--    idx_mc_unidad           ⊂ matricula_cursos_pkey
--    idx_notas_estudiante_sem ⊂ uq_notas_estudiante_unidad_sem
--    idx_asp_fecha           ⊂ uq_asp_practicante_dia
--    idx_egresos_carrera     ⊂ uq_egreso_estudiante_carrera
-- ---------------------------------------------------------------------------
DROP INDEX idx_mc_unidad;
DROP INDEX idx_notas_estudiante_sem;
DROP INDEX idx_asp_fecha;
DROP INDEX idx_egresos_carrera;

-- ---------------------------------------------------------------------------
-- 4. LOGIN CASE-INSENSITIVE: usuarios.usuario -> CITEXT.
--    MariaDB (utf8mb4_unicode_ci) encontraba 'ADMIN' como 'admin';
--    PostgreSQL es case-sensitive por defecto — CITEXT restaura la semántica
--    y el UNIQUE uq_usuarios_usuario sigue rechazando duplicados por caso.
-- ---------------------------------------------------------------------------
ALTER TABLE usuarios ALTER COLUMN usuario TYPE citext;

-- ---------------------------------------------------------------------------
-- 5. AUDITORÍA TEMPORAL NOT NULL: creado/actualizado obligatorios en todas
--    las tablas operativas (39 tablas + 3 con solo 'creado').
-- ---------------------------------------------------------------------------
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT table_name AS t FROM information_schema.columns
    WHERE table_schema='public' AND column_name IN ('creado','actualizado')
    GROUP BY table_name HAVING count(*) = 2
  LOOP
    EXECUTE format('ALTER TABLE %I ALTER COLUMN creado SET NOT NULL', r.t);
    EXECUTE format('ALTER TABLE %I ALTER COLUMN actualizado SET NOT NULL', r.t);
  END LOOP;
END $$;
ALTER TABLE datos_remitente        ALTER COLUMN creado SET NOT NULL;
ALTER TABLE egresos                 ALTER COLUMN creado SET NOT NULL;
ALTER TABLE seguimiento_egresados   ALTER COLUMN creado SET NOT NULL;

-- ---------------------------------------------------------------------------
-- 6. POST-CARGA: estadísticas al día para el planner.
-- ---------------------------------------------------------------------------
VACUUM (ANALYZE);

-- ---------------------------------------------------------------------------
-- TUNING DEL CLÚSTER (fuera de este archivo, ejecutado por separado —
-- requiere restart): ALTER SYSTEM SET shared_buffers='1GB',
-- effective_cache_size='4GB', random_page_cost=1.1, work_mem='16MB',
-- effective_io_concurrency=200. Máquina: 7.6GB RAM, 4 cores, SSD.
-- ---------------------------------------------------------------------------
