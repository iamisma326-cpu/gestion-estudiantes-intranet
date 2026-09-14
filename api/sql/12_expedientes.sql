-- ============================================================================
-- 12_expedientes.sql — EXPEDIENTES DE EGRESADOS (PostgreSQL, 2026-09-14)
-- Módulo pedido por el encargado de gestión de estudiantes:
--   expedientes           (cabecera: quién, estado general, fecha apertura)
--   requisitos_catalogo   (catálogo: requisito + categoría + ROL AUTORIZADO a evaluar)
--   expedientes_detalle   (requisito por expediente: estado + observación)
--
-- Decisiones de diseño (skill postgresql-architect):
--   * FK a estudiantes(codigo) — "egresado" es un ESTADO del alumno en este
--     sistema (EXISTS en egresos), NO un rol: cubre activos y egresados.
--   * DNI NO se duplica: vive en personas.numero_documento (3NF, personas raíz).
--     La vista vw_expedientes lo sirve por JOIN.
--   * PK de expedientes = codigo de negocio EXP-0001 (secuencias_codigo),
--     igual que tramites/egresos. Detalle: IDENTITY BIGINT + UNIQUE(expediente,
--     requisito) como clave de negocio.
--   * rol_autorizado: CHECK contra los 7 roles reales de usuarios + trigger
--     trg_reqcat_rol_valido que impide delegar en un rol que no existe en la BD
--     (PG no admite subquery en CHECK).
--   * Estados detalle: Pendiente/Validado/Observado. Estados expediente:
--     Pendiente/En revisión/Observado/Completo.
--   * trg_expdet_estado: cuando TODOS los detalles están Validado → expediente
--     pasa a Completo solo (la BD es la última línea de defensa). Si algún
--     detalle queda Observado → expediente Observado.
--
-- Aplicar: psql -U postgres -d "IstArgentina" -f api/sql/12_expedientes.sql
-- REVERSA: api/sql/migraciones/2026-09-14_expedientes_egresados_reversa.sql
-- ============================================================================

BEGIN;

-- ---------------------------------------------------------------------------
-- 1) CATÁLOGO DE REQUISITOS (con categoría y ROL AUTORIZADO — la diferencia
--    clave vs requisitos_tipos_tramite, que no puede expresar delegación).
--    Baja lógica con `activo` (el historial en expedientes_detalle no se
--    rompe al retirar un requisito del catálogo).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS requisitos_catalogo (
  codigo           VARCHAR(10)  PRIMARY KEY,          -- RQ01 (hand-managed como TT01)
  categoria        VARCHAR(40)  NOT NULL,
  nombre_requisito VARCHAR(100) NOT NULL,
  rol_autorizado   VARCHAR(20)  NOT NULL,
  activo           BOOLEAN      NOT NULL DEFAULT true,
  creado           TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT uq_reqcat_nombre UNIQUE (nombre_requisito),
  CONSTRAINT chk_reqcat_categoria CHECK (categoria IN
    ('Documentos administrativos','Documentos académicos','Pagos')),
  CONSTRAINT chk_reqcat_rol CHECK (rol_autorizado IN
    ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'))
);

CREATE INDEX IF NOT EXISTS idx_reqcat_categoria ON requisitos_catalogo (categoria);
CREATE INDEX IF NOT EXISTS idx_reqcat_rol ON requisitos_catalogo (rol_autorizado);

-- Rol debe existir de verdad en usuarios (refuerzo del CHECK: la BD no admite
-- subquery en CHECK; trigger equivalente al patrón de usuarios.rol)
CREATE OR REPLACE FUNCTION reqcat_rol_valido() RETURNS trigger AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM usuarios u WHERE u.rol = NEW.rol_autorizado) THEN
    RAISE EXCEPTION 'rol_autorizado % no existe en usuarios (ningún usuario lo tiene asignado)', NEW.rol_autorizado
      USING ERRCODE = '23503';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_reqcat_rol_valido ON requisitos_catalogo;
CREATE TRIGGER trg_reqcat_rol_valido
  BEFORE INSERT OR UPDATE OF rol_autorizado ON requisitos_catalogo
  FOR EACH ROW EXECUTE FUNCTION reqcat_rol_valido();

-- ---------------------------------------------------------------------------
-- 2) EXPEDIENTES — cabecera del expediente del trámite de egresado.
--    Un expediente por (estudiante, carrera) como egresos: el alumno puede
--    egresar de dos carreras y abrir dos expedientes distintos.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expedientes (
  codigo         VARCHAR(20)  PRIMARY KEY,             -- EXP-0001
  estudiante     VARCHAR(20)  NOT NULL,                -- FK estudiantes (activos y egresados)
  carrera        VARCHAR(10)  NOT NULL,                -- FK carreras (ámbito del expediente)
  estado_general VARCHAR(20)  NOT NULL DEFAULT 'Pendiente',
  fecha_apertura DATE         NOT NULL,
  creado         TIMESTAMPTZ  NOT NULL DEFAULT now(),
  actualizado    TIMESTAMPTZ  NOT NULL DEFAULT now(),
  CONSTRAINT fk_exp_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_exp_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT chk_exp_estado CHECK (estado_general IN
    ('Pendiente','En revisión','Observado','Completo')),
  CONSTRAINT chk_exp_fecha CHECK (fecha_apertura <= CURRENT_DATE)
);

CREATE INDEX IF NOT EXISTS idx_expedientes_estudiante ON expedientes (estudiante);
CREATE INDEX IF NOT EXISTS idx_expedientes_estado ON expedientes (estado_general);
CREATE INDEX IF NOT EXISTS idx_expedientes_carrera ON expedientes (carrera);

-- Un expediente VIGENTE por (estudiante, carrera): los anulados no cuentan
-- (índice único parcial — forma idiomática PG, sin columna generada extra)
CREATE UNIQUE INDEX IF NOT EXISTS uq_exp_vigente
  ON expedientes (estudiante, carrera)
  WHERE estado_general <> 'Completo';

-- ---------------------------------------------------------------------------
-- 3) DETALLE — requisito por requisito con estado y observación.
--    UNIQUE(expediente, requisito): cada requisito aparece UNA vez por
--    expediente (id_detalle es surrogate IDENTITY, no clave de negocio).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expedientes_detalle (
  id_detalle     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  expediente     VARCHAR(20) NOT NULL,
  requisito      VARCHAR(10) NOT NULL,
  estado         VARCHAR(20) NOT NULL DEFAULT 'Pendiente',
  observacion    VARCHAR(500),
  evaluado_por   VARCHAR(20),                         -- FK usuarios ( quién validó/observó )
  evaluado_en    TIMESTAMPTZ,                          -- auditoría de la evaluación
  actualizado    TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_expdet UNIQUE (expediente, requisito),
  CONSTRAINT fk_expdet_expediente FOREIGN KEY (expediente)
    REFERENCES expedientes (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_expdet_requisito FOREIGN KEY (requisito)
    REFERENCES requisitos_catalogo (codigo),
  CONSTRAINT fk_expdet_evaluador FOREIGN KEY (evaluado_por)
    REFERENCES usuarios (codigo),
  CONSTRAINT chk_expdet_estado CHECK (estado IN ('Pendiente','Validado','Observado')),
  -- coherencia de la evaluación: solo los estados evaluados llevan quién/cuándo
  CONSTRAINT chk_expdet_eval CHECK (
    (estado = 'Pendiente' AND evaluado_por IS NULL AND evaluado_en IS NULL)
    OR (estado <> 'Pendiente' AND evaluado_por IS NOT NULL AND evaluado_en IS NOT NULL)
  )
);

CREATE INDEX IF NOT EXISTS idx_expdet_expediente ON expedientes_detalle (expediente);
CREATE INDEX IF NOT EXISTS idx_expdet_requisito ON expedientes_detalle (requisito);
-- PG NO indexa FKs automáticamente (gotcha de la skill) → los 3 creados arriba.

-- ---------------------------------------------------------------------------
-- 4) TRIGGER DE ESTADO — la cabecera refleja al detalle (última línea de
--    defensa): todos Validado → Completo; alguno Observado → Observado;
--    en cualquier otro caso → En revisión (hay trabajo en curso).
--    Solo toca el expediente cuando el estado realmente cambia.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION expdet_sincroniza_estado() RETURNS trigger AS $$
DECLARE
  v_pend int; v_obs int; v_val int; v_total int; v_estado_nuevo expedientes.estado_general%TYPE;
  v_exp   expedientes.codigo%TYPE;
BEGIN
  v_exp := COALESCE(NEW.expediente, OLD.expediente);
  SELECT count(*) FILTER (WHERE estado = 'Pendiente'),
         count(*) FILTER (WHERE estado = 'Observado'),
         count(*) FILTER (WHERE estado = 'Validado'),
         count(*)
    INTO v_pend, v_obs, v_val, v_total
    FROM expedientes_detalle WHERE expediente = v_exp;

  IF v_total = 0 THEN
    v_estado_nuevo := 'Pendiente';                    -- expediente sin detalles aún
  ELSIF v_obs > 0 THEN
    v_estado_nuevo := 'Observado';                    -- una observación bloquea el expediente
  ELSIF v_pend = 0 THEN
    v_estado_nuevo := 'Completo';                     -- todos Validado
  ELSIF v_val = 0 THEN
    v_estado_nuevo := 'Pendiente';                    -- nada evaluado aún (recién abierto)
  ELSE
    v_estado_nuevo := 'En revisión';                  -- trabajo en curso: validados + pendientes
  END IF;

  UPDATE expedientes SET estado_general = v_estado_nuevo
    WHERE codigo = v_exp AND estado_general <> v_estado_nuevo;
  RETURN NULL;                                        -- trigger AFTER
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_expdet_estado ON expedientes_detalle;
CREATE TRIGGER trg_expdet_estado
  AFTER INSERT OR UPDATE OF estado, expediente OR DELETE ON expedientes_detalle
  FOR EACH ROW EXECUTE FUNCTION expdet_sincroniza_estado();

-- actualizado de expedientes (PG no tiene ON UPDATE CURRENT_TIMESTAMP)
DROP TRIGGER IF EXISTS trg_expedientes_actualizado ON expedientes;
CREATE TRIGGER trg_expedientes_actualizado
  BEFORE UPDATE ON expedientes
  FOR EACH ROW EXECUTE FUNCTION set_actualizado();

-- ---------------------------------------------------------------------------
-- 5) VISTA — el DNI que pidió el encargado SIN denormalizar (JOIN a personas):
--    expediente, alumno, DNI, carrera, estado, progreso N/M y pendientes.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_expedientes AS
SELECT e.codigo, e.estudiante,
       p.numero_documento AS dni, p.apellidos, p.nombres,
       e.carrera, c.nombre AS carrera_nombre,
       e.estado_general, e.fecha_apertura,
       (SELECT count(*) FROM expedientes_detalle d WHERE d.expediente = e.codigo) AS total_requisitos,
       (SELECT count(*) FROM expedientes_detalle d
         WHERE d.expediente = e.codigo AND d.estado = 'Validado') AS validados,
       (SELECT count(*) FROM expedientes_detalle d
         WHERE d.expediente = e.codigo AND d.estado <> 'Validado') AS pendientes
FROM expedientes e
JOIN estudiantes es ON es.codigo = e.estudiante
JOIN personas p ON p.id = es.persona_id
JOIN carreras c ON c.codigo = e.carrera;

-- ================= COMENTARIOS DE TABLA =================
COMMENT ON TABLE expedientes IS 'Expediente de egresado (módulo 2026-09-14): cabecera por (estudiante, carrera); el DNI NO se duplica — vive en personas (3NF) y lo sirve vw_expedientes';
COMMENT ON COLUMN expedientes.estado_general IS 'Sincronizado por trg_expdet_estado: todos Validado→Completo, alguno Observado→Observado, resto→En revisión; Pendiente solo al crear';
COMMENT ON TABLE requisitos_catalogo IS 'Catálogo con ROL AUTORIZADO por requisito (delegación que requisitos_tipos_tramite no expresa); baja lógica con activo';
COMMENT ON TABLE expedientes_detalle IS 'Requisito por expediente: UNIQUE(expediente,requisito); evaluado_por/evaluado_en obligatorios si estado<>Pendiente';

COMMIT;

-- ============================================================================
-- SEED demo (re-ejecutable, 2026-09-14). Coherente con 06_seed_egresados:
--   EXP-0001 E0002 (María Flores, EGR-0001)  → 5 validados + 1 OBSERVADO (Tesorería)
--   EXP-0002 E0005 (Luis Torres, EGR-0002)    → 2 validados + 4 pendientes → En revisión
--   EXP-0003 E0012 (Valeria Espinoza, EGR-0003) → recién abierto, todo Pendiente
--   EXP-0004 E0001 (candidato vivo, aún no egresa) → expediente en preparación
-- El estado_general NO se inserta a mano: lo deriva trg_expdet_estado.
-- ============================================================================
BEGIN;

TRUNCATE expedientes_detalle, expedientes, requisitos_catalogo RESTART IDENTITY;

-- Catálogo: 3 categorías, delegación Secretaría (4) y Tesorería (2)
INSERT INTO requisitos_catalogo (codigo, categoria, nombre_requisito, rol_autorizado) VALUES
('RQ01','Documentos administrativos','Copia de DNI','Secretaría'),
('RQ02','Documentos administrativos','Foto tamaño carnet','Secretaría'),
('RQ03','Documentos administrativos','Solicitud dirigida a la Dirección','Secretaría'),
('RQ04','Documentos académicos','Récord de notas completo','Secretaría'),
('RQ05','Pagos','Voucher del derecho de certificado','Tesorería'),
('RQ06','Pagos','Constancia de no adeudo de laboratorio','Tesorería');

-- Secuencia del módulo (pitfall del skill: el seed que inserta EXP-0004
-- DEBE dejar la secuencia en 5, si no el primer INSERT real duplica código)
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('expedientes','EXP-',4,5)
ON CONFLICT (entidad) DO UPDATE
  SET prefijo = EXCLUDED.prefijo, ancho = EXCLUDED.ancho, siguiente = EXCLUDED.siguiente;

INSERT INTO expedientes (codigo, estudiante, carrera, fecha_apertura) VALUES
('EXP-0001','E0002','CON', CURRENT_DATE - 20),
('EXP-0002','E0005','CEI', CURRENT_DATE - 12),
('EXP-0003','E0012','CON', CURRENT_DATE - 4),
('EXP-0004','E0001','CEI', CURRENT_DATE - 2);

-- EXP-0001 → quedará Observado por RQ06 (adeudo de laboratorio)
INSERT INTO expedientes_detalle (expediente, requisito, estado, observacion, evaluado_por, evaluado_en) VALUES
('EXP-0001','RQ01','Validado',NULL,'U002', now() - interval '18 days'),
('EXP-0001','RQ02','Validado',NULL,'U002', now() - interval '18 days'),
('EXP-0001','RQ03','Validado',NULL,'U002', now() - interval '17 days'),
('EXP-0001','RQ04','Validado',NULL,'U002', now() - interval '15 days'),
('EXP-0001','RQ05','Validado',NULL,'U003', now() - interval '14 days'),
('EXP-0001','RQ06','Observado','Adeudo pendiente de laboratorio: falta enviar el voucher del último mes por correo','U003', now() - interval '13 days');

-- EXP-0002 → En revisión (2 validados + 4 pendientes)
INSERT INTO expedientes_detalle (expediente, requisito, estado, observacion, evaluado_por, evaluado_en) VALUES
('EXP-0002','RQ01','Validado',NULL,'U002', now() - interval '10 days'),
('EXP-0002','RQ02','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ03','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ04','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ05','Validado',NULL,'U003', now() - interval '9 days'),
('EXP-0002','RQ06','Pendiente',NULL,NULL,NULL);

-- EXP-0003 / EXP-0004 → Pendiente (nada evaluado aún)
INSERT INTO expedientes_detalle (expediente, requisito, estado) VALUES
('EXP-0003','RQ01','Pendiente'),('EXP-0003','RQ02','Pendiente'),('EXP-0003','RQ03','Pendiente'),
('EXP-0003','RQ04','Pendiente'),('EXP-0003','RQ05','Pendiente'),('EXP-0003','RQ06','Pendiente'),
('EXP-0004','RQ01','Pendiente'),('EXP-0004','RQ02','Pendiente'),('EXP-0004','RQ03','Pendiente'),
('EXP-0004','RQ04','Pendiente'),('EXP-0004','RQ05','Pendiente'),('EXP-0004','RQ06','Pendiente');

COMMIT;
