-- ============================================================================
-- 2026-09-21_dpi_f2_estructura.sql — FASE 2 (expand) del módulo DPI
-- Renombra legados, libera nombres, crea las tablas del DISEÑO DEL EQUIPO
-- (fuente de verdad: columnas exactas según su especificación).
-- Aplicar: psql -U postgres -d "IstArgentina" -f <este archivo>
-- Re-ejecutable: parcial (guards IF NOT EXISTS); los RENAME solo corren 1 vez.
-- Reversa: sección final (ejecutar ANTES de la reversa de F1).
-- ============================================================================

BEGIN;

-- ------------------------------------------------------------------
-- 2.0) RENOMBRES para liberar los nombres del diseño del equipo
-- ------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_tables WHERE schemaname='public' AND tablename='justificaciones')
     AND NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname='public' AND tablename='justificaciones_practicantes') THEN
    ALTER TABLE justificaciones RENAME TO justificaciones_practicantes;
    RAISE NOTICE 'justificaciones (practicantes) -> justificaciones_practicantes';
  END IF;
  -- liberar el nombre ASISTENCIAS para la tabla del diseño del equipo
  IF EXISTS (SELECT 1 FROM pg_tables WHERE schemaname='public' AND tablename='asistencias')
     AND NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname='public' AND tablename='asistencias_legacy')
     AND NOT EXISTS (SELECT 1 FROM information_schema.columns
                     WHERE table_name='asistencias' AND column_name='sesion_clase_id') THEN
    ALTER TABLE asistencias RENAME TO asistencias_legacy;
    RAISE NOTICE 'asistencias (vieja, plana) -> asistencias_legacy';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_views WHERE schemaname='public' AND viewname='vw_asistencia_curso') THEN
    DROP VIEW vw_asistencia_curso;
    RAISE NOTICE 'vw_asistencia_curso eliminada (reemplazada por v_resumen_asistencia_estudiante)';
  END IF;
END $$;

-- ------------------------------------------------------------------
-- 2.1) AULAS — catálogo implícito en aula_id del diseño del equipo
--      (hoy vive como texto libre en horarios.aula)
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS aulas (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  codigo       VARCHAR(20)  NOT NULL,
  nombre       VARCHAR(60)  NOT NULL,
  tipo         VARCHAR(30)  NOT NULL DEFAULT 'Aula',
  activo       BOOLEAN      NOT NULL DEFAULT true,
  creado       TIMESTAMPTZ  NOT NULL DEFAULT now(),
  actualizado  TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT uq_aulas_codigo UNIQUE (codigo)
);

-- ------------------------------------------------------------------
-- 2.2) CLASES_DOCENTE — columnas del equipo:
--      id, unidad_didactica_id, docente_id, periodo_id, carrera_id,
--      ciclo, turno, seccion, aula_id, total_sesiones_semanales,
--      estado, creada_en
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS clases_docente (
  id                        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  unidad_didactica_id       BIGINT       NOT NULL,
  docente_id                BIGINT       NULL,
  periodo_id                BIGINT       NOT NULL,
  carrera_id                BIGINT       NOT NULL,
  ciclo                     VARCHAR(10)  NOT NULL,
  turno                     VARCHAR(10)  NOT NULL,
  seccion                   VARCHAR(10)  NOT NULL DEFAULT 'AB',
  aula_id                   BIGINT       NULL,
  total_sesiones_semanales  INTEGER      NOT NULL DEFAULT 1,
  estado                    VARCHAR(20)  NOT NULL DEFAULT 'Activa',
  creada_en                 TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT fk_clasedoc_ud      FOREIGN KEY (unidad_didactica_id) REFERENCES unidades_didacticas(id),
  CONSTRAINT fk_clasedoc_docente FOREIGN KEY (docente_id)         REFERENCES docentes(id),
  CONSTRAINT fk_clasedoc_periodo FOREIGN KEY (periodo_id)         REFERENCES semestres(id),
  CONSTRAINT fk_clasedoc_carrera FOREIGN KEY (carrera_id)         REFERENCES carreras(id),
  CONSTRAINT fk_clasedoc_aula     FOREIGN KEY (aula_id)           REFERENCES aulas(id),
  CONSTRAINT chk_clasedoc_estado  CHECK (estado IN ('Activa','Inactiva','Suspendida')),
  CONSTRAINT chk_clasedoc_sesiones CHECK (total_sesiones_semanales >= 1 AND total_sesiones_semanales <= 7)
  -- NOTA: la coherencia UD↔carrera↔ciclo NO puede ser CHECK (PG no admite
  -- subquery); la exige trg_clasedoc_coherencia (mismo patrón que
  -- trg_reqcat_rol_valido en 12_expedientes.sql).
);

-- ------------------------------------------------------------------
-- 2.3) CLASE_HORARIOS — columnas del equipo:
--      id, clase_docente_id, dia_semana, numero_sesion_dia,
--      hora_inicio, hora_fin, horas_pedagogicas, aula_id
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS clase_horarios (
  id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  clase_docente_id      BIGINT      NOT NULL,
  dia_semana            VARCHAR(15) NOT NULL,
  numero_sesion_dia     INTEGER     NOT NULL DEFAULT 1,
  hora_inicio           TIME        NOT NULL,
  hora_fin              TIME        NOT NULL,
  horas_pedagogicas     NUMERIC(4,2) NOT NULL,
  aula_id               BIGINT      NULL,
  CONSTRAINT fk_clhor_clase  FOREIGN KEY (clase_docente_id) REFERENCES clases_docente(id) ON DELETE CASCADE,
  CONSTRAINT fk_clhor_aula   FOREIGN KEY (aula_id)          REFERENCES aulas(id),
  CONSTRAINT chk_clhor_dia    CHECK (dia_semana IN ('Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo')),
  CONSTRAINT chk_clhor_horas  CHECK (hora_fin > hora_inicio),
  CONSTRAINT chk_clhor_hp     CHECK (horas_pedagogicas > 0),
  CONSTRAINT uq_clhor_sesion UNIQUE (clase_docente_id, dia_semana, numero_sesion_dia)
);
CREATE INDEX IF NOT EXISTS idx_clhor_clase ON clase_horarios (clase_docente_id);
CREATE INDEX IF NOT EXISTS idx_clhor_aula   ON clase_horarios (aula_id);

-- ------------------------------------------------------------------
-- 2.4) SESIONES_CLASE — columnas del equipo:
--      id, clase_docente_id, unidad_didactica_id, docente_id, periodo_id,
--      aula_id, fecha_clase, hora_inicio, hora_fin, horas_pedagogicas,
--      numero_semana, numero_sesion, es_semana_recuperacion,
--      tema_desarrollado, observaciones_docente, estado, cerrada_en, creada_en
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS sesiones_clase (
  id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  clase_docente_id        BIGINT        NOT NULL,
  unidad_didactica_id     BIGINT        NOT NULL,
  docente_id              BIGINT        NULL,
  periodo_id              BIGINT        NOT NULL,
  aula_id                 BIGINT        NULL,
  fecha_clase             DATE          NOT NULL,
  hora_inicio             TIME          NOT NULL,
  hora_fin                TIME          NOT NULL,
  horas_pedagogicas       NUMERIC(4,2)   NOT NULL,
  numero_semana           INTEGER       NOT NULL,
  numero_sesion           INTEGER       NOT NULL,
  es_semana_recuperacion  BOOLEAN        NOT NULL DEFAULT false,
  tema_desarrollado       TEXT           NULL,
  observaciones_docente   TEXT           NULL,
  estado                  VARCHAR(20)   NOT NULL DEFAULT 'Abierta',
  cerrada_en              TIMESTAMPTZ   NULL,
  creada_en               TIMESTAMPTZ   NOT NULL DEFAULT now(),
  CONSTRAINT fk_ses_clase    FOREIGN KEY (clase_docente_id)  REFERENCES clases_docente(id) ON DELETE CASCADE,
  CONSTRAINT fk_ses_ud       FOREIGN KEY (unidad_didactica_id) REFERENCES unidades_didacticas(id),
  CONSTRAINT fk_ses_docente  FOREIGN KEY (docente_id)        REFERENCES docentes(id),
  CONSTRAINT fk_ses_periodo  FOREIGN KEY (periodo_id)        REFERENCES semestres(id),
  CONSTRAINT fk_ses_aula     FOREIGN KEY (aula_id)           REFERENCES aulas(id),
  CONSTRAINT chk_ses_horas   CHECK (hora_fin > hora_inicio),
  CONSTRAINT chk_ses_estado  CHECK (estado IN ('Programada','Abierta','Cerrada','Cancelada')),
  CONSTRAINT chk_ses_semana  CHECK (numero_semana >= 1 AND numero_semana <= 20),
  CONSTRAINT chk_ses_cerrada CHECK (estado <> 'Cerrada' OR cerrada_en IS NOT NULL),
  CONSTRAINT uq_ses_clase_fecha UNIQUE (clase_docente_id, fecha_clase, numero_sesion)
);
CREATE INDEX IF NOT EXISTS idx_ses_clase   ON sesiones_clase (clase_docente_id);
CREATE INDEX IF NOT EXISTS idx_ses_ud      ON sesiones_clase (unidad_didactica_id);
CREATE INDEX IF NOT EXISTS idx_ses_docente ON sesiones_clase (docente_id);
CREATE INDEX IF NOT EXISTS idx_ses_periodo ON sesiones_clase (periodo_id);
CREATE INDEX IF NOT EXISTS idx_ses_aula    ON sesiones_clase (aula_id);
CREATE INDEX IF NOT EXISTS idx_ses_fecha   ON sesiones_clase (fecha_clase);

-- ------------------------------------------------------------------
-- 2.5) ASISTENCIAS (nueva, diseño del equipo):
--      id, sesion_clase_id, estudiante_id, estado, minutos_tardanza,
--      observacion, registrado_por_usuario_id, registrado_en, modificado_en
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS asistencias (
  id                        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  sesion_clase_id           BIGINT        NOT NULL,
  estudiante_id             BIGINT        NOT NULL,
  estado                    VARCHAR(20)   NOT NULL,
  minutos_tardanza          INTEGER       NOT NULL DEFAULT 0,
  observacion               TEXT          NULL,
  registrado_por_usuario_id BIGINT        NULL,
  registrado_en             TIMESTAMPTZ  NOT NULL DEFAULT now(),
  modificado_en             TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT fk_asis_sesion    FOREIGN KEY (sesion_clase_id)    REFERENCES sesiones_clase(id) ON DELETE CASCADE,
  CONSTRAINT fk_asis_est       FOREIGN KEY (estudiante_id)      REFERENCES estudiantes(id) ON DELETE CASCADE,
  CONSTRAINT fk_asis_regpor    FOREIGN KEY (registrado_por_usuario_id) REFERENCES usuarios(id),
  CONSTRAINT chk_asis_estado   CHECK (estado IN ('Presente','Tardanza','Ausente','Falta justificada')),
  CONSTRAINT chk_asis_minutos  CHECK (minutos_tardanza >= 0),
  CONSTRAINT chk_asis_tardanza CHECK (minutos_tardanza = 0 OR estado IN ('Tardanza','Ausente','Falta justificada')),
  CONSTRAINT uq_asis_sesion_est UNIQUE (sesion_clase_id, estudiante_id)
);
CREATE INDEX IF NOT EXISTS idx_asis_sesion ON asistencias (sesion_clase_id);
CREATE INDEX IF NOT EXISTS idx_asis_est    ON asistencias (estudiante_id);
CREATE INDEX IF NOT EXISTS idx_asis_regpor ON asistencias (registrado_por_usuario_id);

-- ------------------------------------------------------------------
-- 2.6) JUSTIFICACIONES (nueva, diseño del equipo):
--      id, asistencia_id, estudiante_id, motivo, descripcion,
--      documento_sustento_url, estado, revisado_por_docente_id,
--      respuesta_observacion, fecha_solicitud, fecha_resolucion
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS justificaciones (
  id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  asistencia_id           BIGINT        NOT NULL,
  estudiante_id           BIGINT        NOT NULL,
  motivo                  TEXT          NOT NULL,
  descripcion             TEXT          NULL,
  documento_sustento_url  TEXT          NULL,
  estado                  VARCHAR(20)   NOT NULL DEFAULT 'Pendiente',
  revisado_por_docente_id BIGINT        NULL,
  respuesta_observacion   TEXT          NULL,
  fecha_solicitud         DATE          NOT NULL DEFAULT CURRENT_DATE,
  fecha_resolucion        DATE          NULL,
  CONSTRAINT fk_jus_asistencia FOREIGN KEY (asistencia_id)         REFERENCES asistencias(id) ON DELETE CASCADE,
  CONSTRAINT fk_jus_estudiante FOREIGN KEY (estudiante_id)         REFERENCES estudiantes(id) ON DELETE CASCADE,
  CONSTRAINT fk_jus_docente     FOREIGN KEY (revisado_por_docente_id) REFERENCES docentes(id),
  CONSTRAINT chk_jus_estado     CHECK (estado IN ('Pendiente','Aprobada','Rechazada')),
  CONSTRAINT chk_jus_resolucion CHECK (estado = 'Pendiente' OR fecha_resolucion IS NOT NULL)
  -- NOTA: coherencia asistencia↔estudiante (estudiante_id derivable de
  -- asistencia_id según el diseño del equipo) la exige trigger
  -- trg_jus_coherencia: PG no admite subquery en CHECK.
);
CREATE INDEX IF NOT EXISTS idx_jus_asistencia ON justificaciones (asistencia_id);
CREATE INDEX IF NOT EXISTS idx_jus_est        ON justificaciones (estudiante_id);
CREATE INDEX IF NOT EXISTS idx_jus_docente     ON justificaciones (revisado_por_docente_id);

-- ------------------------------------------------------------------
-- 2.7) CONFIGURACION — columnas del equipo:
--      id, limite_porcentaje_dpi, minutos_tolerancia_tardanza,
--      tardanzas_por_falta, dias_limite_justificacion,
--      total_semanas_regulares, semana_recuperacion, actualizado_en
-- ------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS configuracion (
  id                         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  limite_porcentaje_dpi      NUMERIC(5,2) NOT NULL DEFAULT 70.00,
  minutos_tolerancia_tardanza INTEGER      NOT NULL DEFAULT 15,
  tardanzas_por_falta         INTEGER      NOT NULL DEFAULT 3,
  dias_limite_justificacion   INTEGER      NOT NULL DEFAULT 3,
  total_semanas_regulares     INTEGER      NOT NULL DEFAULT 17,
  semana_recuperacion         INTEGER      NOT NULL DEFAULT 18,
  actualizado_en              TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT chk_cfg_dpi    CHECK (limite_porcentaje_dpi >= 0 AND limite_porcentaje_dpi <= 100),
  CONSTRAINT chk_cfg_tard   CHECK (minutos_tolerancia_tardanza >= 0),
  CONSTRAINT chk_cfg_tfalta  CHECK (tardanzas_por_falta >= 1),
  CONSTRAINT chk_cfg_dias    CHECK (dias_limite_justificacion >= 0),
  CONSTRAINT chk_cfg_semanas CHECK (total_semanas_regulares >= 1 AND semana_recuperacion > total_semanas_regulares)
);

-- fila única de configuración (defaults aprobados; editables por el equipo)
INSERT INTO configuracion (id) VALUES (DEFAULT) ON CONFLICT DO NOTHING;

-- ------------------------------------------------------------------
-- 2.8) TRIGGERS de auditoría temporal (nombres de columna del equipo)
-- ------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_modificado_en() RETURNS TRIGGER AS $$
BEGIN NEW.modificado_en := now(); RETURN NEW; END $$ LANGUAGE plpgsql;
CREATE OR REPLACE FUNCTION set_actualizado_en() RETURNS TRIGGER AS $$
BEGIN NEW.actualizado_en := now(); RETURN NEW; END $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_asis_modificado ON asistencias;
CREATE TRIGGER trg_asis_modificado BEFORE UPDATE ON asistencias
  FOR EACH ROW EXECUTE FUNCTION set_modificado_en();
DROP TRIGGER IF EXISTS trg_jus_actualizado ON justificaciones;
CREATE TRIGGER trg_jus_actualizado BEFORE UPDATE ON justificaciones
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_cfg_actualizado ON configuracion;
CREATE TRIGGER trg_cfg_actualizado BEFORE UPDATE ON configuracion
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_aulas_actualizado ON aulas;
CREATE TRIGGER trg_aulas_actualizado BEFORE UPDATE ON aulas
  FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();
DROP TRIGGER IF EXISTS trg_clasedoc_creada ON clases_docente;
CREATE TRIGGER trg_clasedoc_creada BEFORE UPDATE ON clases_docente
  FOR EACH ROW WHEN (OLD.creada_en IS DISTINCT FROM NEW.creada_en)
  EXECUTE FUNCTION set_actualizado_en();

-- ------------------------------------------------------------------
-- 2.8b) TRIGGERS de coherencia (reglas que CHECK no puede expresar —
--        PG no admite subquery en CHECK; mismo patrón que
--        trg_reqcat_rol_valido en 12_expedientes.sql)
-- ------------------------------------------------------------------
-- clases_docente: la UD debe pertenecer a la carrera y ciclo declarados
CREATE OR REPLACE FUNCTION chk_clasedoc_coherencia() RETURNS TRIGGER AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM unidades_didacticas u
    JOIN carreras c ON c.id = NEW.carrera_id AND c.codigo = u.carrera
    WHERE u.id = NEW.unidad_didactica_id AND u.ciclo = NEW.ciclo) THEN
    RAISE EXCEPTION 'clases_docente: la UD no pertenece a la carrera/ciclo declarados';
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS trg_clasedoc_coherencia ON clases_docente;
CREATE TRIGGER trg_clasedoc_coherencia BEFORE INSERT OR UPDATE ON clases_docente
  FOR EACH ROW EXECUTE FUNCTION chk_clasedoc_coherencia();

-- justificaciones: estudiante_id debe coincidir con el estudiante de la
-- asistencia (columna derivable según el diseño del equipo — consistencia)
CREATE OR REPLACE FUNCTION chk_jus_coherencia() RETURNS TRIGGER AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM asistencias a
    WHERE a.id = NEW.asistencia_id AND a.estudiante_id = NEW.estudiante_id) THEN
    RAISE EXCEPTION 'justificaciones: estudiante_id no coincide con el estudiante de la asistencia';
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS trg_jus_coherencia ON justificaciones;
CREATE TRIGGER trg_jus_coherencia BEFORE INSERT OR UPDATE ON justificaciones
  FOR EACH ROW EXECUTE FUNCTION chk_jus_coherencia();

COMMIT;

-- ------------------------------------------------------------------
-- VERIFICACIÓN F2 (aborta si falta algo del diseño del equipo)
-- ------------------------------------------------------------------
DO $$
DECLARE n int; cols int;
BEGIN
  SELECT count(*) INTO n FROM pg_tables WHERE schemaname='public' AND tablename IN
    ('aulas','clases_docente','clase_horarios','sesiones_clase','asistencias','justificaciones','configuracion');
  IF n < 7 THEN RAISE EXCEPTION 'FALLO F2: % de 7 tablas nuevas', n; END IF;
  -- columnas exactas del equipo en asistencias
  SELECT count(*) INTO cols FROM information_schema.columns
  WHERE table_name='asistencias' AND column_name IN
    ('id','sesion_clase_id','estudiante_id','estado','minutos_tardanza','observacion',
     'registrado_por_usuario_id','registrado_en','modificado_en');
  IF cols < 9 THEN RAISE EXCEPTION 'FALLO F2: asistencias con % de 9 columnas del equipo', cols; END IF;
  RAISE NOTICE 'F2 OK: 7 tablas + columnas exactas del equipo presentes';
END $$;

-- ============================================================================
-- REVERSA F2 (restaura estado pre-DPI de estructura):
-- BEGIN;
-- DROP VIEW IF EXISTS v_resumen_asistencia_estudiante;
-- DROP TABLE IF EXISTS justificaciones CASCADE;      -- la del equipo
-- DROP TABLE IF EXISTS asistencias CASCADE;          -- la del equipo
-- DROP TABLE IF EXISTS sesiones_clase CASCADE;
-- DROP TABLE IF EXISTS clase_horarios CASCADE;
-- DROP TABLE IF EXISTS clases_docente CASCADE;
-- DROP TABLE IF EXISTS configuracion CASCADE;
-- DROP TABLE IF EXISTS aulas CASCADE;
-- DROP FUNCTION IF EXISTS set_modificado_en(); DROP FUNCTION IF EXISTS set_actualizado_en();
-- ALTER TABLE justificaciones_practicantes RENAME TO justificaciones;
-- COMMIT;
-- ============================================================================
