-- ============================================================================
-- 2026-09-22_top_f2_vista.sql — F2: VISTA que recompone el diseño del equipo
-- v_atenciones_topico_completa: la atención + la ficha de salud de la persona
-- en una sola fila (es_alergico, detalle_alergia, seguro_salud visibles como
-- en el diseño original del equipo, pero viviendo una sola vez en la BD).
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

CREATE OR REPLACE VIEW v_atenciones_topico_completa AS
SELECT
  t.id_atencion_top,
  t.persona_id,
  p.numero_documento            AS dni,
  p.apellidos || ' ' || p.nombres AS persona,
  t.atendido_por_id,
  u.nombre                       AS atendido_por,
  u.rol                          AS atendido_rol,
  t.fecha_hora,
  t.motivo,
  t.adm_medicamentos,
  s.es_alergico,
  s.detalle_alergia,
  s.seguro_salud,
  t.observacion
FROM atenciones_topico t
JOIN personas p ON p.id = t.persona_id
JOIN usuarios u ON u.id = t.atendido_por_id
LEFT JOIN datos_salud_persona s ON s.persona_id = t.persona_id;

-- lo mismo para psicología (sin datos de salud: confidencialidad clínica
-- propia; la ficha queda disponible por persona cuando el psicólogo la requiera)
CREATE OR REPLACE VIEW v_atenciones_psicologia AS
SELECT
  ps.id_atencion_psico,
  ps.persona_id,
  p.numero_documento            AS dni,
  p.apellidos || ' ' || p.nombres AS persona,
  ps.psicologo_id,
  u.nombre                       AS psicologo,
  ps.fecha_hora,
  ps.motivo_consulta,
  ps.estado_atencion,
  -- notas clínicas NO se exponen en la vista general: se consultan por
  -- registro individual con el permiso del rol Psicología en la app
  CASE WHEN ps.observacion_notas IS NULL THEN NULL ELSE '(notas clínicas: ver registro)' END AS notas
FROM atenciones_psicologia ps
JOIN personas p ON p.id = ps.persona_id
JOIN usuarios u ON u.id = ps.psicologo_id;

-- verificación
SELECT count(*) AS filas_vista_topico FROM v_atenciones_topico_completa;
SELECT count(*) AS filas_vista_psico FROM v_atenciones_psicologia;
