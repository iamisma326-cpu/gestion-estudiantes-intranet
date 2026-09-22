-- ============================================================================
-- 2026-09-22_inv_f4_vista.sql — F4: VISTA DE REPORTES (paso final del proceso
-- del equipo: Ingreso→Registro→Asignación→Movimiento→Estado→Inventario→REPORTES)
-- v_bienes_situacion: la situación patrimonial completa de cada bien:
-- dónde está, quién responde, su última verificación y alertas.
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- ============================================================================

CREATE OR REPLACE VIEW v_bienes_situacion AS
SELECT
  b.id_bien,
  b.cbi,
  b.descripcion,
  b.tipo,
  b.marca,
  b.modelo,
  b.serie,
  b.procedencia,
  b.estado,
  amb.nombre                  AS ambiente_actual,
  esp.nombre                  AS especialidad,
  u.nombre                    AS responsable_actual,
  asg.fecha_asignacion,
  i.anio                      AS ultimo_inventario_anio,
  i.fecha_verificacion        AS ultima_verificacion,
  i.resultado                 AS ultimo_resultado,
  mv.fecha_movimiento         AS ultimo_movimiento,
  mv.tipo_movimiento,
  mv.destino                  AS ultimo_destino,
  -- alertas de gestión
  CASE
    WHEN i.id_inventario IS NULL THEN 'Sin verificar este año'
    WHEN i.resultado <> 'Físico'  THEN 'Revisar: último inventario ' || i.resultado
    WHEN b.estado IN ('Inoperativo','Mantenimiento') THEN 'Atención: estado ' || b.estado
    ELSE 'OK'
  END                         AS alerta
FROM bienes b
LEFT JOIN LATERAL (
  SELECT a.* FROM asignaciones a
  WHERE a.id_bien = b.id_bien AND a.fecha_fin IS NULL
  ORDER BY a.fecha_asignacion DESC LIMIT 1
) asg ON true
LEFT JOIN ambientes amb ON amb.id_ambiente = asg.id_ambiente
LEFT JOIN especialidades esp ON esp.id_especialidad = amb.id_especialidad
LEFT JOIN usuarios u ON u.id = asg.responsable
LEFT JOIN LATERAL (
  SELECT inv.* FROM inventarios inv
  WHERE inv.id_bien = b.id_bien
  ORDER BY inv.anio DESC LIMIT 1
) i ON true
LEFT JOIN LATERAL (
  SELECT m.* FROM movimientos_bien m
  WHERE m.id_bien = b.id_bien
  ORDER BY m.fecha_movimiento DESC LIMIT 1
) mv ON true;

-- verificación F4
SELECT count(*) AS filas_vista FROM v_bienes_situacion;
