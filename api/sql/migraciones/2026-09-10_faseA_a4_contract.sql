-- ============================================================================
-- FASE A (A4 CONTRACT) — FKs de remitentes + DROP columnas texto
-- bitacora CONSERVA usuario texto (forense) + usuario_cod NULLable
-- ============================================================================

USE gestion_estudiantes;

ALTER TABLE pagos
  ADD CONSTRAINT fk_pagos_validador FOREIGN KEY (validado_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN validado_por;

ALTER TABLE silabos
  ADD CONSTRAINT fk_silabos_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN subido_por;

ALTER TABLE matriculas
  ADD CONSTRAINT fk_mat_conformidad FOREIGN KEY (conformidad_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN conformidad_por;

ALTER TABLE evaluaciones
  ADD CONSTRAINT fk_eval_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN creado_por;

ALTER TABLE archivos
  ADD CONSTRAINT fk_arch_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN subido_por;

ALTER TABLE auto_asistencia_ventanas
  ADD CONSTRAINT fk_ventanas_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios (codigo) ON DELETE SET NULL,
  DROP COLUMN creado_por;

-- bitacora: usuario_cod como referencia cruzada (forense, sin FK obligatoria)
-- (usuario texto permanece por diseño: el rastro histórico sobrevive a DELETE de usuarios)

-- ---------- verificación: 0 referencias texto, todas FK ----------
SELECT 'remitentes FK' paso, COUNT(*) total FROM information_schema.TABLE_CONSTRAINTS
WHERE CONSTRAINT_SCHEMA='gestion_estudiantes' AND CONSTRAINT_TYPE='FOREIGN KEY'
  AND CONSTRAINT_NAME IN ('fk_pagos_validador','fk_silabos_subidor','fk_mat_conformidad',
                          'fk_eval_creador','fk_arch_subidor','fk_ventanas_creador');
