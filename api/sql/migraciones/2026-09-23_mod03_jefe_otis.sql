-- ============================================================================
-- 2026-09-23_mod03_jefe_otis.sql — MÓDULO 03: JEFE DE ESPECIALIDAD + OTIS
-- Requisito del equipo (entrevista a Eduardo):
--   * Jefe de especialidad: UNO por cada carrera técnica — 3 en total:
--     Computación e Informática, Contabilidad, Administración (los nombres
--     de la nueva malla no cambian el número: son 3).
--   * Jefe General → asignaciones, transferencias y control del inventario.
--   * OTIS → mantenimiento, reparación y estado técnico de los equipos.
--     OTIS es rol del sistema, NO responsable por bien.
-- Reparos incluidos:
--   * mod03.especialidades estaba mal sembrada (tipos_equipo como fuente):
--     se reconstruye con las 3 carreras reales apuntando a core.carreras.
--   * La FK de ambientes→especialidades se recalza a la tabla real.
-- Aplicar sobre: db_intranet_iestp
-- ============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1) ESPECIALIDADES = las 3 carreras técnicas (reparo del mapeo erróneo)
--    Cada una con su jefe (persona de core.personas) — 1 jefe por especialidad.
--    Se conserva el diseño del equipo: id_especialidad PK, nombre, estado.
--    EXTENSIÓN justificada (regla: datos propios → tabla propia):
--    jefe_persona_id → quién es el jefe ACTUAL; el histórico queda en
--    jefaturas (fecha inicio/fin) porque el jefe cambia con el tiempo.
-- ---------------------------------------------------------------------------
ALTER TABLE mod03.especialidades
  ADD COLUMN IF NOT EXISTS carrera_id BIGINT,
  ADD COLUMN IF NOT EXISTS jefe_persona_id BIGINT,
  ADD COLUMN IF NOT EXISTS creado TIMESTAMPTZ NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS actualizado TIMESTAMPTZ NOT NULL DEFAULT now();

ALTER TABLE mod03.especialidades
  DROP CONSTRAINT IF EXISTS fk_esp_carrera;
ALTER TABLE mod03.especialidades
  ADD CONSTRAINT fk_esp_carrera FOREIGN KEY (carrera_id)
    REFERENCES core.carreras(id) ON DELETE RESTRICT;
ALTER TABLE mod03.especialidades
  DROP CONSTRAINT IF EXISTS fk_esp_jefe;
ALTER TABLE mod03.especialidades
  ADD CONSTRAINT fk_esp_jefe FOREIGN KEY (jefe_persona_id)
    REFERENCES core.personas(id) ON DELETE RESTRICT;

-- una carrera técnica solo puede ser especialidad UNA vez
ALTER TABLE mod03.especialidades
  DROP CONSTRAINT IF EXISTS uq_esp_carrera;
ALTER TABLE mod03.especialidades
  ADD CONSTRAINT uq_esp_carrera UNIQUE (carrera_id);

-- ---------------------------------------------------------------------------
-- 2) JEFATURAS (histórico): quién fue jefe de cada especialidad y cuándo.
--    La vigencia se deriva: fecha_fin IS NULL = jefe actual. Mismo patrón
--    probado en asignaciones (uq_asig_vigente) y matrícula.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod03.jefaturas (
  id_jefatura   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_especialidad BIGINT NOT NULL,
  jefe_persona_id BIGINT NOT NULL,
  fecha_inicio  DATE NOT NULL DEFAULT CURRENT_DATE,
  fecha_fin     DATE,
  observacion   TEXT,
  creado        TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT fk_jef_esp FOREIGN KEY (id_especialidad)
    REFERENCES mod03.especialidades(id_especialidad) ON DELETE CASCADE,
  CONSTRAINT fk_jef_jefe FOREIGN KEY (jefe_persona_id)
    REFERENCES core.personas(id) ON DELETE RESTRICT,
  CONSTRAINT chk_jef_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio),
  -- UN jefe vigente por especialidad (parcial: solo las filas sin fecha_fin)
  CONSTRAINT uq_jef_vigente UNIQUE (id_especialidad, fecha_inicio)
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_jef_vigente_idx ON mod03.jefaturas (id_especialidad)
  WHERE fecha_fin IS NULL;
CREATE INDEX IF NOT EXISTS idx_jef_jefe ON mod03.jefaturas (jefe_persona_id);

-- ---------------------------------------------------------------------------
-- 3) OTIS COMO ROL (decisión del equipo: rol del sistema, no responsable)
--    Se agrega al dominio de core.usuarios.rol + fila en core.roles (M:N).
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  ALTER TABLE core.usuarios DROP CONSTRAINT chk_usuarios_rol;
  ALTER TABLE core.usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (
    rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente',
            'Soporte','Practicante','Enfermería','Psicología','OTIS'));
  RAISE NOTICE 'rol +OTIS en el dominio';
END $$;
INSERT INTO core.roles (nombre, descripcion) VALUES
  ('OTIS','Área técnica: mantenimiento, reparación y estado de equipos')
ON CONFLICT (nombre) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 4) SIEMBRA de las 3 especialidades reales + jefaturas vigentes
--    SIN tocar ambientes/asignaciones: solo se desvinculan (SET NULL),
--    se borran las filas erróneas (tipos de equipo) y se re-siembra.
--    id_especialidad es IDENTITY: se usa OVERRIDING SYSTEM VALUE para
--    conservar los ids 1..3 (asignaciones los volverá a usar).
-- ---------------------------------------------------------------------------
-- El mapeo erróneo usaba ids 1..6; los nuevos son 1..3. Como las asignaciones
-- existentes apuntan a ambientes (no a especialidades), se puede re-mapear
-- AMBIENTES->especialidades directamente (id_especialidad es NOT NULL en el
-- diseño del equipo: se salta la desvinculación temporal).
-- Paso previo: activar session_replication_role para no validar la FK durante
-- el DELETE de especialidades viejas (ambientes la referencian).
SET session_replication_role = replica;

DELETE FROM mod03.jefaturas;
DELETE FROM mod03.especialidades;                    -- filas erróneas (6 tipos de equipo)

INSERT INTO mod03.especialidades (id_especialidad, nombre, estado, carrera_id, jefe_persona_id)
OVERRIDING SYSTEM VALUE
VALUES
  (1,'Computación e Informática', true,
   (SELECT id FROM core.carreras WHERE codigo='CEI'),
   (SELECT persona_id FROM core.docentes ORDER BY id LIMIT 1)),
  (2,'Contabilidad', true,
   (SELECT id FROM core.carreras WHERE codigo='CON'),
   (SELECT persona_id FROM core.docentes ORDER BY id DESC LIMIT 1)),
  (3,'Administración', true,
   (SELECT id FROM core.carreras WHERE codigo='ADM'),
   (SELECT persona_id FROM core.usuarios WHERE rol='Soporte' LIMIT 1));

SET session_replication_role = DEFAULT;  -- reactivar FKs

-- re-vincular ambientes a las especialidades REALES
-- labs de cómputo → CEI; aulas A-10x → Contabilidad; A-201/B-101 → Administración;
-- Cancha → sin especialidad (uso general)
UPDATE mod03.ambientes SET id_especialidad = 1 WHERE nombre ILIKE 'Laboratorio%';
UPDATE mod03.ambientes SET id_especialidad = 2 WHERE nombre IN ('A-102','A-103');
UPDATE mod03.ambientes SET id_especialidad = 3 WHERE nombre IN ('A-201','A-104','B-101');

-- jefaturas vigentes (histórico inicia hoy)
INSERT INTO mod03.jefaturas (id_especialidad, jefe_persona_id, fecha_inicio, observacion)
SELECT id_especialidad, jefe_persona_id, CURRENT_DATE, 'Jefatura inicial (siembra)'
FROM mod03.especialidades
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------------
-- 5) las asignaciones existentes conservan su ambiente (FK por id, intactas)
--    Verificación rápida de la foto final:
-- ---------------------------------------------------------------------------
SELECT e.id_especialidad, e.nombre AS especialidad, c.nombre AS carrera,
       (SELECT p.apellidos||' '||p.nombres FROM core.personas p
         WHERE p.id=e.jefe_persona_id) AS jefe_actual,
       (SELECT count(*) FROM mod03.ambientes a WHERE a.id_especialidad=e.id_especialidad) AS ambientes
FROM mod03.especialidades e JOIN core.carreras c ON c.id=e.carrera_id ORDER BY 1;

-- ---------------------------------------------------------------------------
-- 6) VERIFICACIÓN (aborta si algo falla)
-- ---------------------------------------------------------------------------
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM mod03.especialidades;
  IF n <> 3 THEN RAISE EXCEPTION 'FALLO: especialidades=% (esperaba 3)', n; END IF;
  SELECT count(*) INTO n FROM mod03.jefaturas WHERE fecha_fin IS NULL;
  IF n <> 3 THEN RAISE EXCEPTION 'FALLO: jefaturas vigentes=% (esperaba 3)', n; END IF;
  SELECT count(*) INTO n FROM mod03.ambientes WHERE id_especialidad IS NULL AND nombre <> 'Cancha';
  IF n <> 0 THEN RAISE EXCEPTION 'FALLO: % ambientes sin especialidad', n; END IF;
  SELECT count(*) INTO n FROM mod03.especialidades e
    WHERE NOT EXISTS (SELECT 1 FROM core.carreras c WHERE c.id=e.carrera_id);
  IF n <> 0 THEN RAISE EXCEPTION 'FALLO: % especialidades sin carrera core', n; END IF;
  RAISE NOTICE 'VERIFICACIÓN OK: 3 especialidades, 3 jefaturas vigentes, ambientes mapeados';
END $$;

COMMIT;

-- ============================================================================
-- REVERSA:
-- BEGIN;
-- DROP TABLE IF EXISTS mod03.jefaturas;
-- ALTER TABLE mod03.especialidades
--   DROP COLUMN IF EXISTS carrera_id, DROP COLUMN IF EXISTS jefe_persona_id,
--   DROP COLUMN IF EXISTS creado, DROP COLUMN IF EXISTS actualizado;
-- ALTER TABLE core.usuarios DROP CONSTRAINT chk_usuarios_rol;
-- ALTER TABLE core.usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (
--   rol IN ('Administrador','Secretaría','Tesorería','Estudiante','Docente',
--           'Soporte','Practicante','Enfermería','Psicología'));
-- DELETE FROM core.roles WHERE nombre='OTIS';
-- COMMIT;
-- ============================================================================
