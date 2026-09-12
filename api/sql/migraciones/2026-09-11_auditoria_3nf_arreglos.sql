-- ============================================================================
-- AUDITORÍA 3NF (2026-09-11) — Arreglo 1: matriculas.tipo → catálogo
-- ----------------------------------------------------------------------------
-- Hallazgo: matriculas.tipo guardaba el NOMBRE del tipo ('Ordinaria'...) con un
-- CHECK que duplicaba hardcodeados los valores del catálogo tipos_matricula
-- (TM1–TM5). Dos fuentes de verdad para lo mismo + recargo desconectado de las
-- matrículas reales. Es la única dependencia transitiva de facto del esquema.
--
-- Arreglo (patrón idéntico a pagos.tipo_pago → tipos_pago):
--   1. UPDATE matriculas.tipo: nombre → código (Ordinaria → TM1, ...)
--   2. CHECK chk_mat_tipo se reduce a FK fk_mat_tipo → tipos_matricula(codigo)
--   3. La app sigue leyendo el nombre vía JOIN/Store (contrato de API intacto).
--
-- Arreglo 2 (misma auditoría): DROP de 2 índices redundantes detectados
-- (prefijo izquierdo de un UNIQUE que ya cubre la FK):
--   - matriculas.idx_matriculas_estudiante(estudiante) ⊆ uq_mat_vigente(estudiante,...)
--   - reservas_equipos.idx_res_equipo_fecha(equipo,fecha) ⊆ uq_res_equipo_fecha_hora(equipo,fecha,...)
--
-- Arreglo 3: COMMENT en pagos documentando la denormalización tipo_pago
-- (derivable de conceptos_pago; mantenida por performance, igual que
-- asistencias.semestre).
--
-- REVERSA (verificada en BD de prueba antes de ejecutar esto en la real):
--   ALTER TABLE matriculas DROP FOREIGN KEY fk_mat_tipo;
--   ALTER TABLE matriculas MODIFY tipo VARCHAR(30) NOT NULL;
--   UPDATE matriculas m JOIN tipos_matricula tm ON tm.codigo = m.tipo
--     SET m.tipo = tm.nombre;
--   ALTER TABLE matriculas ADD CONSTRAINT chk_mat_tipo CHECK (tipo IN
--     ('Ordinaria','Extemporánea','Extraordinaria','Traslado Interno','Traslado Externo'));
--   ALTER TABLE matriculas ADD KEY idx_matriculas_estudiante (estudiante);
--   ALTER TABLE reservas_equipos ADD KEY idx_res_equipo_fecha (equipo, fecha);
--   ALTER TABLE pagos COMMENT='';
-- ============================================================================

USE gestion_estudiantes;

START TRANSACTION;

-- (1) Verificación previa: todo valor actual DEBE existir en el catálogo.
--     Si devuelve filas, ABORTAR (no migrar a ciegas).
SELECT m.codigo, m.tipo
FROM matriculas m
LEFT JOIN tipos_matricula tm ON tm.nombre = m.tipo
WHERE tm.codigo IS NULL;

-- Solo ejecutar lo siguiente si la query anterior devolvió 0 filas.
-- (No se puede abortar condicionalmente en SQL puro; el script de la app
--  lo verifica antes de correr este archivo.)

-- (2) Quitar el CHECK duplicado PRIMERO (si no, el UPDATE a código dispara
--     chk_mat_tipo: 'TM1' no está en la lista de NOMBRES).
--     Nota MariaDB: DROP CHECK no existe (es MySQL 8); aquí es DROP CONSTRAINT.
ALTER TABLE matriculas DROP CONSTRAINT chk_mat_tipo;

-- (3) nombre → código (el gate de arriba garantiza 0 filas sin match;
--     el UPDATE es determinista y la reversa lo restaura)
UPDATE matriculas m
JOIN tipos_matricula tm ON tm.nombre = m.tipo
SET m.tipo = tm.codigo;

-- (3b) ancho: los códigos (TM1..TM5) son de 3 chars; VARCHAR(10) igual que
--      tipos_matricula.codigo (los tipos de columnas FK deben coincidir)
ALTER TABLE matriculas MODIFY tipo VARCHAR(10) NOT NULL;

-- (4) Contrato: FK al catálogo en lugar del CHECK duplicado
ALTER TABLE matriculas
  ADD CONSTRAINT fk_mat_tipo FOREIGN KEY (tipo) REFERENCES tipos_matricula (codigo);

-- (4) Índices redundantes (la FK queda cubierta por el UNIQUE que la contiene)
ALTER TABLE matriculas DROP INDEX idx_matriculas_estudiante;
ALTER TABLE reservas_equipos DROP INDEX idx_res_equipo_fecha;

-- (5) Documentar la denormalización de pagos.tipo_pago
ALTER TABLE pagos
  COMMENT='tipo_pago denormalizado: derivable de conceptos_pago.tipo_pago; duplicación estable (el tipo no cambia tras crear el pago), evita JOIN en hot path de tesorería';

COMMIT;

-- ============================================================================
-- Verificación post-migración (todas deben devolver 0 / valores esperados):
-- ============================================================================
-- FK viva:
--   INSERT INTO matriculas (codigo,semestre,estudiante,carrera,ciclo,turno,tipo,condicion,estado)
--   VALUES ('TEST-FK','2026-I','E0001','CEI','C1','M','ZZZ','Ingresante','Matriculado');
--   → ERROR 1452 (fk_mat_tipo) ✓
-- Valores migrados (debe ser 6 filas, ninguna 'Ordinaria' como texto):
--   SELECT codigo, tipo FROM matriculas;
-- Índices dropeados (debe devolver 0 filas):
--   SELECT INDEX_NAME FROM information_schema.STATISTICS
--   WHERE TABLE_SCHEMA='gestion_estudiantes'
--     AND ((TABLE_NAME='matriculas' AND INDEX_NAME='idx_matriculas_estudiante')
--      OR (TABLE_NAME='reservas_equipos' AND INDEX_NAME='idx_res_equipo_fecha'));
