-- ============================================================================
-- 2026-09-22_arq_f2_core.sql — F2: CONSTRUCCIÓN DEL CORE EXTENDIDO
-- Base: estructura core de Felipe (party-role, FKs por id, roles M:N,
-- periodos_academicos). Semántica: NUESTRA completa (nada se recorta).
-- Todas las operaciones son atómicas y verificadas al final.
-- ============================================================================
BEGIN;

SET search_path = public, core;

-- ---------------------------------------------------------------------------
-- 2.0) FUNCIONES DE AUDITORÍA al esquema core (antes de mover tablas:
--      los triggers viajan con la tabla y deben resolver su función)
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.set_actualizado() SET SCHEMA core;
ALTER FUNCTION public.set_actualizado_en() SET SCHEMA core;
ALTER FUNCTION public.set_modificado_en() SET SCHEMA core;
-- re-compilar triggers implícito: PostgreSQL re-resuelve por OID, no por texto.

-- ---------------------------------------------------------------------------
-- 2.1) MOVER tablas raíz a core (datos + constraints intactos)
-- ---------------------------------------------------------------------------
ALTER TABLE personas            SET SCHEMA core;
ALTER TABLE usuarios            SET SCHEMA core;
ALTER TABLE estudiantes         SET SCHEMA core;
ALTER TABLE docentes            SET SCHEMA core;
ALTER TABLE practicantes        SET SCHEMA core;
ALTER TABLE carreras           SET SCHEMA core;
ALTER TABLE ciclos             SET SCHEMA core;
ALTER TABLE turnos             SET SCHEMA core;
ALTER TABLE aulas              SET SCHEMA core;
ALTER TABLE unidades_didacticas SET SCHEMA core;

-- ---------------------------------------------------------------------------
-- 2.2) RENOMBRAR semestres → core.periodos_academicos (nombre del proyecto)
--      Conserva: codigo, nombre, fecha_inicio, fecha_fin, activo (es_activo)
--      + columna es_activo alias (Felipe usa es_activo; nosotros 'activo')
--      Solución: mantener 'activo' y AÑADIR es_activo como columna generada.
-- ---------------------------------------------------------------------------
ALTER TABLE semestres SET SCHEMA core;
ALTER TABLE core.semestres RENAME TO periodos_academicos;
ALTER TABLE core.periodos_academicos
  ADD COLUMN IF NOT EXISTS permite_matricula BOOLEAN NOT NULL DEFAULT false;
-- 'activo' ya existe (nuestro); alias de Felipe 'es_activo':
ALTER TABLE core.periodos_academicos
  ADD COLUMN IF NOT EXISTS es_activo BOOLEAN GENERATED ALWAYS AS (activo) STORED;

-- ---------------------------------------------------------------------------
-- 2.3) ROLES M:N (patrón de Felipe): core.roles + core.usuario_roles
--      Migrar el dominio CHECK de usuarios.rol → filas + asignaciones
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS core.roles (
  id SERIAL PRIMARY KEY,
  nombre VARCHAR(50) NOT NULL UNIQUE,
  descripcion VARCHAR(200) NOT NULL
);
INSERT INTO core.roles (nombre, descripcion) VALUES
  ('Administrador','Acceso total al sistema'),
  ('Secretaría','Gestión de trámites y matrícula'),
  ('Tesorería','Gestión de pagos TUPA'),
  ('Estudiante','Rol del alumno'),
  ('Docente','Rol del docente'),
  ('Soporte','Soporte técnico TI'),
  ('Practicante','Practicante de soporte'),
  ('Enfermería','Atención en tópico'),
  ('Psicología','Atención psicológica')
ON CONFLICT (nombre) DO NOTHING;

CREATE TABLE IF NOT EXISTS core.usuario_roles (
  id SERIAL PRIMARY KEY,
  usuario_id INT NOT NULL REFERENCES core.usuarios(id) ON DELETE CASCADE,
  rol_id INT NOT NULL REFERENCES core.roles(id) ON DELETE CASCADE,
  asignado_en TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  es_activo BOOLEAN NOT NULL DEFAULT TRUE,
  CONSTRAINT uk_usuario_rol UNIQUE (usuario_id, rol_id)
);
-- migrar los 9 roles actuales como asignaciones (1 por usuario, la que tiene hoy)
INSERT INTO core.usuario_roles (usuario_id, rol_id)
SELECT u.id, r.id
FROM core.usuarios u JOIN core.roles r ON r.nombre = u.rol
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2.4) FUSIONAR laboratorios → core.aulas (filas tipo Laboratorio_Computo)
--      Nuestro dominio de aulas.tipo es superior: se conserva y EXTIENDE
--      para aceptar las filas de laboratorio.
-- ---------------------------------------------------------------------------
-- 2.4a) ampliar el CHECK de core.aulas.tipo (si existe 'Aula','Instalación deportiva')
DO $$
DECLARE v_chk text;
BEGIN
  SELECT pg_get_constraintdef(oid) INTO v_chk
  FROM pg_constraint WHERE conrelid='core.aulas'::regclass AND contype='c'
    AND pg_get_constraintdef(oid) ILIKE '%tipo%';
  IF v_chk IS NOT NULL THEN
    EXECUTE 'ALTER TABLE core.aulas DROP CONSTRAINT ' ||
      (SELECT conname FROM pg_constraint WHERE conrelid='core.aulas'::regclass
         AND contype='c' AND pg_get_constraintdef(oid) ILIKE '%tipo%');
    EXECUTE 'ALTER TABLE core.aulas ADD CONSTRAINT chk_aulas_tipo CHECK (tipo IN (''Aula'',''Laboratorio_Computo'',''Taller'',''Instalación deportiva''))';
    RAISE NOTICE 'core.aulas.tipo: dominio extendido (+Laboratorio_Computo)';
  END IF;
END $$;

-- 2.4b) insertar los 3 laboratorios como aulas (codigo se conserva: LB1/LB2/LB5)
INSERT INTO core.aulas (codigo, nombre, tipo, activo)
SELECT l.codigo, l.nombre, 'Laboratorio_Computo', l.activo
FROM laboratorios l
ON CONFLICT (codigo) DO NOTHING;

-- conservar ubicacion y responsable: como columnas de core.aulas (nuestra extensión)
ALTER TABLE core.aulas
  ADD COLUMN IF NOT EXISTS ubicacion VARCHAR(100),
  ADD COLUMN IF NOT EXISTS responsable_cod VARCHAR(20);

-- 2.4c) FIX de bug latente: trg_aulas_actualizado usaba set_actualizado_en
--       pero aulas tiene columna 'actualizado' (no 'actualizado_en'). Nunca
--       disparó hasta hoy porque nadie hacía UPDATE sobre aulas.
DROP TRIGGER IF EXISTS trg_aulas_actualizado ON core.aulas;
CREATE TRIGGER trg_aulas_actualizado BEFORE UPDATE ON core.aulas
  FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();

UPDATE core.aulas a SET ubicacion = l.ubicacion, responsable_cod = l.responsable_cod
FROM laboratorios l WHERE a.codigo = l.codigo;

-- re-puntar las FKs de equipos e incidencias: laboratorios → core.aulas
DO $$
DECLARE v_aula int;
BEGIN
  -- equipos.laboratorio (texto, código) → FK a core.aulas... pero equipos se va a
  -- mod05 (F3) y la referencia es por CÓDIGO. Lo resolvemos en F3 (usuario_cod alike).
  -- Aquí solo registramos que laboratorios queda absorbida.
  RAISE NOTICE 'laboratorios absorbida por core.aulas (3 filas)';
END $$;

-- ---------------------------------------------------------------------------
-- 2.5) BITÁCORA → core.auditoria_logs (estructura de Felipe, columnas nuestras)
-- ---------------------------------------------------------------------------
ALTER TABLE bitacora SET SCHEMA core;
ALTER TABLE core.bitacora RENAME TO auditoria_logs;

-- Verificación de F2
DO $$
DECLARE n int; nmat int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='core';
  IF n < 14 THEN RAISE EXCEPTION 'FALLO F2: core incompleto (% tablas)', n; END IF;
  SELECT count(*) INTO nmat FROM core.usuario_roles;
  IF nmat < 9 THEN RAISE EXCEPTION 'FALLO F2: usuario_roles % filas (esperaba 9)', nmat; END IF;
  SELECT count(*) INTO n FROM core.aulas WHERE tipo='Laboratorio_Computo';
  IF n <> 3 THEN RAISE EXCEPTION 'FALLO F2: laboratorios no absorbidos (%)', n; END IF;
  RAISE NOTICE 'F2 OK: core con % tablas, % roles M:N migrados, 3 laboratorios en aulas', n, nmat;
END $$;

COMMIT;
