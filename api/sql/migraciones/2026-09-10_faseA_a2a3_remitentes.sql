-- ============================================================================
-- FASE A (2NF→3NF remitentes) — A2 estructura puente + A3 migración de datos
-- Toda columna "quién" texto → *_cod FK a usuarios.codigo
-- bitacora CONSERVA usuario texto (forense) + usuario_cod como referencia cruzada
-- ============================================================================

USE gestion_estudiantes;

-- ---------- A2: columnas puente NULL ----------
ALTER TABLE pagos ADD COLUMN validado_cod VARCHAR(20) NULL;
ALTER TABLE silabos ADD COLUMN subido_cod VARCHAR(20) NULL;
ALTER TABLE matriculas ADD COLUMN conformidad_cod VARCHAR(20) NULL;
ALTER TABLE evaluaciones ADD COLUMN creado_por_cod VARCHAR(20) NULL;
ALTER TABLE archivos ADD COLUMN subido_cod VARCHAR(20) NULL;
ALTER TABLE auto_asistencia_ventanas ADD COLUMN creado_por_cod VARCHAR(20) NULL;
ALTER TABLE bitacora ADD COLUMN usuario_cod VARCHAR(20) NULL, ADD KEY idx_bitacora_ucod (usuario_cod);

-- ---------- A3: migración de datos (transacción + verificación) ----------
START TRANSACTION;

UPDATE pagos p JOIN usuarios u ON u.usuario = p.validado_por SET p.validado_cod = u.codigo;
UPDATE silabos s JOIN usuarios u ON u.usuario = s.subido_por SET s.subido_cod = u.codigo;
UPDATE matriculas m JOIN usuarios u ON u.usuario = m.conformidad_por SET m.conformidad_cod = u.codigo;
UPDATE evaluaciones e JOIN usuarios u ON u.usuario = e.creado_por SET e.creado_por_cod = u.codigo;
UPDATE archivos a JOIN usuarios u ON u.usuario = a.subido_por SET a.subido_cod = u.codigo;
UPDATE auto_asistencia_ventanas v JOIN usuarios u ON u.usuario = v.creado_por SET v.creado_por_cod = u.codigo;
UPDATE bitacora b LEFT JOIN usuarios u ON u.usuario = b.usuario SET b.usuario_cod = u.codigo;

-- ---------- CONTROLES (deben abortar si fallan) ----------
SELECT 'pagos sin mapear' paso, COUNT(*) total FROM pagos
  WHERE validado_por IS NOT NULL AND validado_cod IS NULL;
SELECT 'silabos sin mapear' paso, COUNT(*) total FROM silabos
  WHERE subido_por IS NOT NULL AND subido_cod IS NULL;
SELECT 'matriculas sin mapear' paso, COUNT(*) total FROM matriculas
  WHERE conformidad_por IS NOT NULL AND conformidad_cod IS NULL;
SELECT 'evaluaciones sin mapear' paso, COUNT(*) total FROM evaluaciones
  WHERE creado_por IS NOT NULL AND creado_por_cod IS NULL;
SELECT 'archivos sin mapear' paso, COUNT(*) total FROM archivos
  WHERE subido_por IS NOT NULL AND subido_cod IS NULL;
SELECT 'ventanas sin mapear' paso, COUNT(*) total FROM auto_asistencia_ventanas
  WHERE creado_por IS NOT NULL AND creado_por_cod IS NULL;
SELECT 'bitacora sin mapear (esperado: solo sistema/anónimo)' paso,
       GROUP_CONCAT(DISTINCT usuario) usuarios_sin_mapa, COUNT(*) total
  FROM bitacora WHERE usuario_cod IS NULL AND usuario <> 'sistema';

COMMIT;
