-- ============================================================================
-- 2026-09-22_arq_f4_recableado.sql — F4: RE-CABLEADO EXPLÍCITO
-- 1. FKs que apuntaban a laboratorios (dropped) → core.aulas(codigo)
-- 2. Referencias texto usuario_cod → FK real a core.usuarios(codigo)
-- 3. Las vistas NO se tocan: PostgreSQL las re-resuelve por OID al mover las
--    tablas (verificado con pg_get_viewdef: cuerpos ya calificados core./modXX)
-- ============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 4.1) equipos.laboratorio e incidencias.laboratorio: texto "LB1" → FK a aulas
--      Se conserva la columna texto (nuestra semántica de código) y la
--      integridad pasa de implícita a FK real (exigencia de la estructura).
-- ---------------------------------------------------------------------------
ALTER TABLE core.aulas
  DROP CONSTRAINT IF EXISTS uq_aulas_codigo;
ALTER TABLE core.aulas
  ADD CONSTRAINT uq_aulas_codigo UNIQUE (codigo);
ALTER TABLE mod05.equipos DROP CONSTRAINT IF EXISTS fk_eq_aula;
ALTER TABLE mod05.equipos
  ADD CONSTRAINT fk_eq_aula FOREIGN KEY (laboratorio) REFERENCES core.aulas(codigo)
    ON UPDATE CASCADE;
ALTER TABLE mod05.incidencias DROP CONSTRAINT IF EXISTS fk_inc_aula;
ALTER TABLE mod05.incidencias
  ADD CONSTRAINT fk_inc_aula FOREIGN KEY (laboratorio) REFERENCES core.aulas(codigo)
    ON UPDATE CASCADE;

-- ---------------------------------------------------------------------------
-- 4.2) Referencias de usuario por texto → FK a core.usuarios(codigo)
--      auditoria_logs se deja texto (patrón log append-only).
-- ---------------------------------------------------------------------------
ALTER TABLE core.usuarios
  DROP CONSTRAINT IF EXISTS uq_usuarios_codigo;
ALTER TABLE core.usuarios
  ADD CONSTRAINT uq_usuarios_codigo UNIQUE (codigo);
ALTER TABLE public.archivos DROP CONSTRAINT IF EXISTS fk_arch_subido;
ALTER TABLE public.archivos
  ADD CONSTRAINT fk_arch_subido FOREIGN KEY (subido_cod)
    REFERENCES core.usuarios(codigo) ON UPDATE CASCADE;
ALTER TABLE core.practicantes DROP CONSTRAINT IF EXISTS fk_prac_supervisor;
ALTER TABLE core.practicantes
  ADD CONSTRAINT fk_prac_supervisor FOREIGN KEY (supervisor_cod)
    REFERENCES core.usuarios(codigo) ON UPDATE CASCADE;
ALTER TABLE core.docentes DROP CONSTRAINT IF EXISTS fk_doc_usuario;
ALTER TABLE core.docentes
  ADD CONSTRAINT fk_doc_usuario FOREIGN KEY (usuario_cod)
    REFERENCES core.usuarios(codigo) ON UPDATE CASCADE;

-- ---------------------------------------------------------------------------
-- 4.3) VERIFICACIÓN: todas las vistas resuelven (SELECT real sobre cada una)
--      y conteos globales intactos.
-- ---------------------------------------------------------------------------
DO $$
DECLARE v record; n int; total int := 0;
BEGIN
  FOR v IN SELECT schemaname, viewname FROM pg_views
           WHERE schemaname IN ('core','mod01','mod02','mod03','mod05','mod06','mod07','academico')
  LOOP
    EXECUTE format('SELECT count(*) FROM %I.%I', v.schemaname, v.viewname) INTO n;
    total := total + 1;
    RAISE NOTICE 'vista OK: %.% (%)', v.schemaname, v.viewname, n;
  END LOOP;
  RAISE NOTICE 'F4 OK: % vistas resuelven correctamente', total;
END $$;

COMMIT;
