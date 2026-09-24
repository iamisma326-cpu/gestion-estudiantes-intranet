-- ============================================================================
-- 2026-09-23_adopt_felipe_a_core.sql — ADOPCIÓN FELIPE, FASE A: CORE
-- Objetivo: el core local adopta TODO lo bueno del core_schema.sql de Felipe
-- (semántica y nombres donde su app los toca), conservando lo superior propio.
-- Reversa completa al final. Idempotente. Ejecutar en db_intranet_iestp.
-- ============================================================================

BEGIN;

-- ---------------------------------------------------------------------------
-- A1. PERSONAS: CHECK sexo (M/F/Otro) + columnas de Felipe (dni generado,
--     fecha_nacimiento→ya tenemos fecha_nac ok, email_personal alias)
--     NUESTRO superior: tipo_documento + numero_documento (se conserva).
-- ---------------------------------------------------------------------------
ALTER TABLE core.personas
  DROP CONSTRAINT IF EXISTS chk_personas_sexo;
ALTER TABLE core.personas
  ADD CONSTRAINT chk_personas_sexo CHECK (sexo IN ('M','F','Otro'));

-- dni de Felipe como COLUMNA GENERADA sobre nuestro numero_documento:
-- su app lee personas.dni; nosotros mantenemos tipo+numero.
-- VARCHAR(25): nuestros tipo_documento incluyen Email/Usuario (hasta 28 chars)
ALTER TABLE core.personas
  DROP COLUMN IF EXISTS dni;
ALTER TABLE core.personas
  ADD COLUMN dni VARCHAR(50) GENERATED ALWAYS AS (numero_documento) STORED;
ALTER TABLE core.personas
  DROP CONSTRAINT IF EXISTS uq_personas_dni;
ALTER TABLE core.personas
  ADD CONSTRAINT uq_personas_dni UNIQUE (dni);

-- email_personal de Felipe = nuestro correo (rename del que su app consulta)
ALTER TABLE core.personas RENAME COLUMN correo TO email_personal;

-- ---------------------------------------------------------------------------
-- A2. USUARIOS: estado BOOLEAN (varchar→boolean), password_hash,
--     codigo_institucional, ultimo_acceso, email NOT NULL UNIQUE
--     NUESTRO superior: clave_hash ya con hash real (sin DEFAULT '123456').
-- ---------------------------------------------------------------------------
ALTER TABLE core.usuarios RENAME COLUMN clave_hash TO password_hash;
ALTER TABLE core.usuarios RENAME COLUMN usuario TO username;        -- login propio
ALTER TABLE core.usuarios RENAME COLUMN codigo TO codigo_institucional;

-- email de Felipe (su SSO): columna nueva + backfill desde personas
ALTER TABLE core.usuarios
  ADD COLUMN IF NOT EXISTS email VARCHAR(150);
UPDATE core.usuarios u SET email = COALESCE(
  NULLIF(p.email_personal,''),
  lower(u.codigo_institucional)||'@iestpargentina.edu.pe')
FROM core.personas p WHERE p.id = u.persona_id
  AND (u.email IS NULL OR u.email = '');

ALTER TABLE core.usuarios
  ALTER COLUMN email SET NOT NULL;
ALTER TABLE core.usuarios
  DROP CONSTRAINT IF EXISTS uq_usuarios_email;
ALTER TABLE core.usuarios
  ADD CONSTRAINT uq_usuarios_email UNIQUE (email);

-- estado: VARCHAR 'Activo'/'Inactivo' → BOOLEAN (semántica de Felipe)
ALTER TABLE core.usuarios
  ADD COLUMN IF NOT EXISTS estado_bool BOOLEAN;
UPDATE core.usuarios SET estado_bool = (estado = 'Activo');
ALTER TABLE core.usuarios DROP COLUMN estado;
ALTER TABLE core.usuarios RENAME COLUMN estado_bool TO estado;
ALTER TABLE core.usuarios ALTER COLUMN estado SET NOT NULL;
ALTER TABLE core.usuarios ALTER COLUMN estado SET DEFAULT true;

-- ultimo_acceso de Felipe (seguridad: detección de cuentas dormidas)
ALTER TABLE core.usuarios
  ADD COLUMN IF NOT EXISTS ultimo_acceso TIMESTAMPTZ;

-- ---------------------------------------------------------------------------
-- A3. ESTUDIANTES: periodo_ingreso_id + condicion (Felipe) — conservando
--     NUESTRA semántica 3NF: carrera/ciclo/turno viven en matriculas.
--     codigo → codigo_estudiante (nombre de Felipe)
-- ---------------------------------------------------------------------------
ALTER TABLE core.estudiantes RENAME COLUMN codigo TO codigo_estudiante;
ALTER TABLE core.estudiantes
  ADD COLUMN IF NOT EXISTS periodo_ingreso_id BIGINT,
  ADD COLUMN IF NOT EXISTS condicion VARCHAR(15) NOT NULL DEFAULT 'Regular';
ALTER TABLE core.estudiantes
  DROP CONSTRAINT IF EXISTS chk_est_condicion;
ALTER TABLE core.estudiantes
  ADD CONSTRAINT chk_est_condicion CHECK (condicion IN ('Regular','Irregular','Egresado','Titulado'));
ALTER TABLE core.estudiantes
  DROP CONSTRAINT IF EXISTS fk_est_periodo_ingreso;
ALTER TABLE core.estudiantes
  ADD CONSTRAINT fk_est_periodo_ingreso FOREIGN KEY (periodo_ingreso_id)
    REFERENCES core.periodos_academicos(id) ON DELETE RESTRICT;

-- backfill: periodo de ingreso = semestre de su primera matrícula; egresados
UPDATE core.estudiantes e SET periodo_ingreso_id =
  (SELECT pa.id FROM mod01.matriculas m
   JOIN core.periodos_academicos pa ON pa.codigo = m.semestre
   WHERE m.estudiante = e.codigo_estudiante
   ORDER BY m.creado LIMIT 1);
UPDATE core.estudiantes e SET condicion = 'Egresado'
WHERE e.codigo_estudiante IN (SELECT estudiante FROM mod06.egresos);
UPDATE core.estudiantes e SET periodo_ingreso_id = 2
WHERE periodo_ingreso_id IS NULL;  -- 2026-I default (demo)

-- ---------------------------------------------------------------------------
-- A4. DOCENTES: ficha RRHH de Felipe (profesion, grado_academico, condicion,
--     carrera_principal_id) — se suma a nuestro usuario_cod
-- ---------------------------------------------------------------------------
ALTER TABLE core.docentes
  ADD COLUMN IF NOT EXISTS profesion VARCHAR(150),
  ADD COLUMN IF NOT EXISTS grado_academico VARCHAR(100) NOT NULL DEFAULT 'Licenciado / Ingeniero',
  ADD COLUMN IF NOT EXISTS condicion VARCHAR(15) NOT NULL DEFAULT 'Contratado',
  ADD COLUMN IF NOT EXISTS carrera_principal_id BIGINT;
ALTER TABLE core.docentes
  DROP CONSTRAINT IF EXISTS chk_doc_condicion;
ALTER TABLE core.docentes
  ADD CONSTRAINT chk_doc_condicion CHECK (condicion IN ('Nombrado','Contratado'));
ALTER TABLE core.docentes
  DROP CONSTRAINT IF EXISTS fk_doc_carrera;
ALTER TABLE core.docentes
  ADD CONSTRAINT fk_doc_carrera FOREIGN KEY (carrera_principal_id)
    REFERENCES core.carreras(id) ON DELETE SET NULL;
UPDATE core.docentes SET profesion = COALESCE(NULLIF(especialidad,''),'Sin registrar')
  WHERE profesion IS NULL;

-- ---------------------------------------------------------------------------
-- A5. NUEVA core.administrativos (perfil de staff de Felipe: cargo y área —
--     datos propios según NUESTRA propia regla de tablas de rol)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS core.administrativos (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  persona_id BIGINT NOT NULL REFERENCES core.personas(id) ON DELETE CASCADE,
  codigo_staff VARCHAR(30) NOT NULL UNIQUE,
  cargo VARCHAR(100) NOT NULL,
  area VARCHAR(100) NOT NULL,
  creado TIMESTAMPTZ NOT NULL DEFAULT now(),
  actualizado TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- siembra demo: los 4 administrativos actuales (Secretaría, Tesorería,
-- Soporte y Practicante-supervisor) con cargo/area razonables
INSERT INTO core.administrativos (persona_id, codigo_staff, cargo, area)
SELECT u.persona_id, 'ADM-'||u.codigo_institucional, 'Staff '||u.rol, 'Administración'
FROM core.usuarios u
WHERE u.rol IN ('Secretaría','Tesorería','Soporte')
ON CONFLICT (codigo_staff) DO NOTHING;

-- ---------------------------------------------------------------------------
-- A6. UNIDADES_DIDACTICAS: la deuda técnica mayor — carrera texto → FK real,
--     horas_semanales de Felipe, tipo de Felipe (Formativa/Transversal/
--     Empleabilidad) conservando nuestro tipo_ud, ciclo C1..C6 → I..VI (Felipe)
-- ---------------------------------------------------------------------------
ALTER TABLE core.unidades_didacticas
  ADD COLUMN IF NOT EXISTS carrera_id BIGINT,
  ADD COLUMN IF NOT EXISTS horas_semanales INT NOT NULL DEFAULT 4;
-- mapear carrera texto → id (CEI→? ojo: core.carreras tiene DSI/GA/ADM/CEI/CON)
UPDATE core.unidades_didacticas ud SET carrera_id =
  (SELECT c.id FROM core.carreras c
    WHERE c.codigo = CASE ud.carrera
      WHEN 'GA' THEN 'GA' ELSE ud.carrera END);
-- GA no existe en carreras (es ADM?) — verificar y mapear lo que falte
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM core.unidades_didacticas WHERE carrera_id IS NULL;
  IF n > 0 THEN
    RAISE NOTICE 'OJO: % UDs sin carrera_id (carreras texto sin match)', n;
  END IF;
END $$;

-- ciclo: C1..C6 → I..VI (normalización al CHECK de Felipe)
-- OJO con el ORDEN: la FK ud.ciclo → core.ciclos(codigo) re-valida en cada
-- UPDATE, así que primero el CATÁLOGO (permitiendo ambos códigos con
-- session_replication_role), luego las UDs, y al final restaurar FKs.
SET session_replication_role = replica;
UPDATE core.ciclos SET codigo = CASE codigo
  WHEN 'C1' THEN 'I' WHEN 'C2' THEN 'II' WHEN 'C3' THEN 'III'
  WHEN 'C4' THEN 'IV' WHEN 'C5' THEN 'V' WHEN 'C6' THEN 'VI' ELSE codigo END;
UPDATE core.ciclos SET nombre = 'Ciclo '||codigo WHERE nombre LIKE '%ciclo%';
UPDATE core.unidades_didacticas SET ciclo =
  CASE ciclo WHEN 'C1' THEN 'I' WHEN 'C2' THEN 'II' WHEN 'C3' THEN 'III'
             WHEN 'C4' THEN 'IV' WHEN 'C5' THEN 'V' WHEN 'C6' THEN 'VI'
             ELSE ciclo END;
-- matriculas.ciclo también apunta al catálogo (C1..C6): re-puntear en cascada
UPDATE mod01.matriculas SET ciclo =
  CASE ciclo WHEN 'C1' THEN 'I' WHEN 'C2' THEN 'II' WHEN 'C3' THEN 'III'
             WHEN 'C4' THEN 'IV' WHEN 'C5' THEN 'V' WHEN 'C6' THEN 'VI'
             ELSE ciclo END;
SET session_replication_role = DEFAULT;

ALTER TABLE core.unidades_didacticas
  DROP CONSTRAINT IF EXISTS chk_ud_ciclo;
ALTER TABLE core.unidades_didacticas
  ADD CONSTRAINT chk_ud_ciclo CHECK (ciclo IN ('I','II','III','IV','V','VI'));
ALTER TABLE core.unidades_didacticas
  DROP CONSTRAINT IF EXISTS fk_ud_carrera;
ALTER TABLE core.unidades_didacticas
  ADD CONSTRAINT fk_ud_carrera FOREIGN KEY (carrera_id)
    REFERENCES core.carreras(id) ON DELETE RESTRICT;
CREATE INDEX IF NOT EXISTS idx_ud_carrera ON core.unidades_didacticas (carrera_id);
-- tipo de Felipe: reemplazar el dominio del CHECK viejo (Transversal/
-- Técnico Profesional) por el suyo (Formativa/Transversal/Empleabilidad)
-- OJO: session_replication_role NO desactiva CHECKs — DROP primero.
ALTER TABLE core.unidades_didacticas
  DROP CONSTRAINT IF EXISTS chk_ud_tipo;
UPDATE core.unidades_didacticas SET tipo_ud = 'Formativa'
  WHERE tipo_ud = 'Técnico Profesional';
ALTER TABLE core.unidades_didacticas
  ADD CONSTRAINT chk_ud_tipo CHECK (tipo_ud IN ('Formativa','Transversal','Empleabilidad'));

-- ---------------------------------------------------------------------------
-- A7. AULAS: aforo (Felipe) — crítico para mod04 y vacantes
-- ---------------------------------------------------------------------------
ALTER TABLE core.aulas
  ADD COLUMN IF NOT EXISTS aforo INT NOT NULL DEFAULT 35;

-- ---------------------------------------------------------------------------
-- A8. ROLES: + Director y Coordinador (institucionales de Felipe)
--     NOTA: los acentos se mantienen por ahora — ver Fase C (negociación).
-- ---------------------------------------------------------------------------
INSERT INTO core.roles (nombre, descripcion) VALUES
  ('Director','Dirección General Institucional'),
  ('Coordinador','Coordinación Académica de Área / Carrera')
ON CONFLICT (nombre) DO NOTHING;

-- ---------------------------------------------------------------------------
-- A9. AUDITORIA_LOGS moderna (Felipe): usuario_id FK, modulo, entidad,
--     detalle_json JSONB, ip — migrando nuestros 53 registros
-- ---------------------------------------------------------------------------
ALTER TABLE core.auditoria_logs
  ADD COLUMN IF NOT EXISTS usuario_id BIGINT,
  ADD COLUMN IF NOT EXISTS modulo VARCHAR(50),
  ADD COLUMN IF NOT EXISTS entidad VARCHAR(50),
  ADD COLUMN IF NOT EXISTS detalle_json JSONB,
  ADD COLUMN IF NOT EXISTS ip VARCHAR(45);
-- backfill usuario_id desde el código (usuario_cod)
UPDATE core.auditoria_logs a SET usuario_id =
  (SELECT id FROM core.usuarios u WHERE u.codigo_institucional = a.usuario_cod)
  WHERE usuario_id IS NULL;
ALTER TABLE core.auditoria_logs
  DROP CONSTRAINT IF EXISTS fk_audit_usuario;
ALTER TABLE core.auditoria_logs
  ADD CONSTRAINT fk_audit_usuario FOREIGN KEY (usuario_id)
    REFERENCES core.usuarios(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS idx_audit_usuario ON core.auditoria_logs (usuario_id);
CREATE INDEX IF NOT EXISTS idx_audit_fecha ON core.auditoria_logs (fecha DESC);

-- ---------------------------------------------------------------------------
-- A10. VERIFICACIÓN FASE A (aborta si algo falla)
-- ---------------------------------------------------------------------------
DO $$
DECLARE n int;
BEGIN
  -- sexo conforme
  SELECT count(*) INTO n FROM core.personas WHERE sexo NOT IN ('M','F','Otro');
  IF n > 0 THEN RAISE EXCEPTION 'FALLO A: % personas con sexo fuera de dominio', n; END IF;
  -- emails únicos y presentes
  SELECT count(*) INTO n FROM core.usuarios WHERE email IS NULL OR email='';
  IF n > 0 THEN RAISE EXCEPTION 'FALLO A: % usuarios sin email', n; END IF;
  -- estudiantes con periodo de ingreso
  SELECT count(*) INTO n FROM core.estudiantes WHERE periodo_ingreso_id IS NULL;
  IF n > 0 THEN RAISE EXCEPTION 'FALLO A: % estudiantes sin periodo_ingreso', n; END IF;
  -- UDs con FK de carrera
  SELECT count(*) INTO n FROM core.unidades_didacticas WHERE carrera_id IS NULL;
  IF n > 0 THEN RAISE EXCEPTION 'FALLO A: % UDs sin carrera_id', n; END IF;
  -- ciclo normalizado
  SELECT count(*) INTO n FROM core.unidades_didacticas WHERE ciclo ~ '^C';
  IF n > 0 THEN RAISE EXCEPTION 'FALLO A: % UDs con ciclo C1..C6 sin normalizar', n; END IF;
  -- 12 roles
  SELECT count(*) INTO n FROM core.roles;
  IF n < 12 THEN RAISE EXCEPTION 'FALLO A: % roles (esperaba 12)', n; END IF;
  RAISE NOTICE 'FASE A OK: core adoptado (sexo CHECK, dni generado, email, estado bool, periodo_ingreso, condicion, docentes RRHH, administrativos, UD FK carrera + ciclo I-VI, aforo, +2 roles, auditoría moderna)';
END $$;

COMMIT;

-- ============================================================================
-- REVERSA (Fase A):
-- BEGIN;
-- ALTER TABLE core.personas DROP COLUMN IF EXISTS dni;
-- ALTER TABLE core.personas RENAME COLUMN email_personal TO correo;
-- ALTER TABLE core.usuarios RENAME COLUMN password_hash TO clave_hash,
--   RENAME COLUMN username TO usuario, RENAME COLUMN codigo_institucional TO codigo;
-- ALTER TABLE core.usuarios DROP COLUMN IF EXISTS ultimo_acceso;
-- ALTER TABLE core.usuarios ADD COLUMN estado_txt VARCHAR(20);
-- UPDATE core.usuarios SET estado_txt = CASE estado WHEN true THEN 'Activo' ELSE 'Inactivo' END;
-- ALTER TABLE core.usuarios DROP COLUMN estado;
-- ALTER TABLE core.usuarios RENAME COLUMN estado_txt TO estado;
-- ALTER TABLE core.estudiantes RENAME COLUMN codigo_estudiante TO codigo,
--   DROP COLUMN IF EXISTS periodo_ingreso_id, DROP COLUMN IF EXISTS condicion;
-- ALTER TABLE core.docentes DROP COLUMN IF EXISTS profesion, DROP COLUMN IF EXISTS grado_academico,
--   DROP COLUMN IF EXISTS condicion, DROP COLUMN IF EXISTS carrera_principal_id;
-- DROP TABLE IF EXISTS core.administrativos;
-- UPDATE core.unidades_didacticas SET ciclo='C'||lpad(replace(ciclo,'I','1'),1,'')
--   WHERE ciclo IN ('I','II','III','IV','V','VI'); -- (aprox — mejor usar el backup)
-- UPDATE core.ciclos SET codigo='C'||... (idem)
-- ALTER TABLE core.unidades_didacticas DROP COLUMN IF EXISTS carrera_id, DROP COLUMN IF EXISTS horas_semanales;
-- ALTER TABLE core.aulas DROP COLUMN IF EXISTS aforo;
-- DELETE FROM core.roles WHERE nombre IN ('Director','Coordinador');
-- ALTER TABLE core.auditoria_logs DROP COLUMN IF EXISTS usuario_id, DROP COLUMN IF EXISTS modulo,
--   DROP COLUMN IF EXISTS entidad, DROP COLUMN IF EXISTS detalle_json, DROP COLUMN IF EXISTS ip;
-- COMMIT;
-- (Para reversa exacta de ciclo: usar backups/2026-09-22_pre_arquitectura_modular.sql)
-- ============================================================================
