-- ============================================================================
-- 2026-09-21_dpi_f4_contract.sql — FASE 4 (contract) + VISTA del equipo
-- Solo se ejecuta con F3 en verde. Elimina los legados migrados y crea
-- v_resumen_asistencia_estudiante (ítem 7 del diseño del equipo) con la
-- lógica DPI contra configuracion (límite, semáforo, horas disponibles).
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- 4.1) VISTA del equipo: consolidado DPI por estudiante × clase
-- ------------------------------------------------------------------
CREATE OR REPLACE VIEW v_resumen_asistencia_estudiante AS
WITH base AS (
  SELECT
    a.estudiante_id,
    cd.unidad_didactica_id,
    cd.periodo_id,
    ud.nombre            AS unidad_didactica_nombre,
    ca.nombre            AS carrera_nombre,
    cd.ciclo,
    cd.turno,
    -- horas de cada sesión según el estado registrado
    SUM(s.horas_pedagogicas) FILTER (WHERE a.estado = 'Presente')                          AS h_presente,
    SUM(s.horas_pedagogicas) FILTER (WHERE a.estado = 'Tardanza')                         AS h_tardanza,
    SUM(s.horas_pedagogicas) FILTER (WHERE a.estado = 'Ausente')                          AS h_falta_injustificada,
    SUM(s.horas_pedagogicas) FILTER (WHERE a.estado = 'Falta justificada')                AS h_falta_justificada,
    COUNT(*) FILTER (WHERE a.estado = 'Presente')                                         AS cant_presentes,
    COUNT(*) FILTER (WHERE a.estado = 'Tardanza')                                         AS cant_tardanzas,
    COUNT(*) FILTER (WHERE a.estado = 'Ausente')                                          AS cant_faltas_injustificadas,
    COUNT(*) FILTER (WHERE a.estado = 'Falta justificada')                                AS cant_faltas_justificadas,
    COUNT(*)                                                                             AS total_sesiones_registradas,
    SUM(s.horas_pedagogicas)                                                              AS total_horas_semestre
  FROM asistencias a
  JOIN sesiones_clase s  ON s.id = a.sesion_clase_id
  JOIN clases_docente cd ON cd.id = s.clase_docente_id
  JOIN unidades_didacticas ud ON ud.id = cd.unidad_didactica_id
  JOIN carreras ca           ON ca.id = cd.carrera_id
  GROUP BY a.estudiante_id, cd.unidad_didactica_id, cd.periodo_id,
           ud.nombre, ca.nombre, cd.ciclo, cd.turno
)
SELECT
  b.estudiante_id,
  b.unidad_didactica_id,
  b.periodo_id,
  b.unidad_didactica_nombre,
  b.carrera_nombre,
  b.ciclo,
  b.turno,
  COALESCE(b.total_horas_semestre, 0)::bigint                       AS total_horas_semestre,
  COALESCE(b.cant_presentes, 0)::bigint                              AS cant_presentes,
  COALESCE(b.cant_tardanzas, 0)::bigint                              AS cant_tardanzas,
  COALESCE(b.cant_faltas_justificadas, 0)::bigint                    AS cant_faltas_justificadas,
  COALESCE(b.cant_faltas_injustificadas, 0)::bigint                  AS cant_faltas_injustificadas,
  COALESCE(b.h_falta_justificada, 0)::bigint                         AS horas_falta_justificada,
  -- asistidas: presente + tardanza (asistió, con atraso)
  (COALESCE(b.h_presente, 0) + COALESCE(b.h_tardanza, 0))::bigint    AS horas_asistidas,
  COALESCE(b.total_sesiones_registradas, 0)::bigint                 AS total_sesiones_registradas,
  ROUND(
    CASE WHEN COALESCE(b.total_horas_semestre, 0) = 0 THEN 0
         ELSE 100.0 * (COALESCE(b.h_presente,0) + COALESCE(b.h_tardanza,0))
              / NULLIF(b.total_horas_semestre, 0)
    END, 2)                                                         AS porcentaje_asistencia,
  -- semáforo DPI contra el límite de configuracion
  CASE
    WHEN COALESCE(b.total_horas_semestre, 0) = 0 THEN 'Sin datos'
    WHEN 100.0 * (COALESCE(b.h_presente,0) + COALESCE(b.h_tardanza,0)) / b.total_horas_semestre
         < cfg.limite_porcentaje_dpi THEN 'Rojo'
    WHEN 100.0 * (COALESCE(b.h_presente,0) + COALESCE(b.h_tardanza,0)) / b.total_horas_semestre
         < cfg.limite_porcentaje_dpi + 5 THEN 'Amarillo'
    ELSE 'Verde'
  END                                                              AS semaforo_estado,
  -- horas de falta que le quedan disponibles antes de caer del DPI
  GREATEST(0,
    CEIL(b.total_horas_semestre * (100 - cfg.limite_porcentaje_dpi) / 100.0)
    - COALESCE(b.h_falta_injustificada, 0)
  )::bigint                                                        AS horas_falta_disponibles
FROM base b
CROSS JOIN (SELECT limite_porcentaje_dpi FROM configuracion ORDER BY id LIMIT 1) cfg;

-- ------------------------------------------------------------------
-- 4.2) CONTRACT: eliminar legados YA migrados y verificados (F3 verde)
-- ------------------------------------------------------------------
DROP TABLE IF EXISTS asistencias_legacy CASCADE;
DROP TABLE IF EXISTS horarios CASCADE;

COMMIT;

-- ------------------------------------------------------------------
-- VERIFICACIÓN F4
-- ------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_views WHERE schemaname='public'
             AND viewname='v_resumen_asistencia_estudiante') THEN
    RAISE NOTICE 'F4 OK: vista del equipo creada; legados eliminados';
  ELSE
    RAISE EXCEPTION 'FALLO F4: la vista no existe';
  END IF;
END $$;

-- ============================================================================
-- REVERSA F4 (restaura legados desde el backup F0 y borra la vista):
--   psql -U postgres -d "IstArgentina" < api/sql/backups/2026-09-21_pre_dpi.sql
--   (restaura TODO el estado pre-DPI; F1..F4 quedan anulados)
-- ============================================================================
