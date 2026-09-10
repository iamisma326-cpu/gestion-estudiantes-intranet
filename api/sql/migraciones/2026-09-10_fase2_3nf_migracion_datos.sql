-- ============================================================================
-- FASE 2 (Normalización 3NF) — Migración de datos [EJECUTADA 2026-09-10]
-- NOTA: script re-documentado post-ejecución. El seed v2.0.0 (03_seed.sql)
-- instala desde cero el resultado equivalente de esta migración. No re-ejecutar
-- sobre una BD ya migrada (haría duplicados protegidos por NOT EXISTS).
-- ============================================================================
-- Resultado verificado al ejecutarlo:
--   personas = 17 (12 DNI estudiantes + 2 Email docentes + 3 Usuario admins)
--   estudiantes/docentes/usuarios sin persona_id = 0
--   personas duplicadas por documento = 0
--   E0001 + U004 (74296138) fusionados en una sola persona
-- ============================================================================

USE gestion_estudiantes;

START TRANSACTION;

-- (a) personas desde ESTUDIANTES (fuente canónica: DNI)
INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres, sexo, fecha_nac, direccion, distrito, telefono, correo)
SELECT 'DNI', e.dni, e.apellidos, e.nombres, e.sexo, e.fecha_nac, e.direccion, e.distrito, e.telefono, e.correo
FROM estudiantes e
WHERE NOT EXISTS (SELECT 1 FROM personas p WHERE p.numero_documento = e.dni);

-- (b) personas desde DOCENTES (documento provisional = email institucional)
INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres, telefono, correo)
SELECT 'Email', d.email, d.apellido, d.nombre, d.telefono, d.email
FROM docentes d
WHERE NOT EXISTS (
  SELECT 1 FROM personas p
  WHERE (d.email IS NOT NULL AND p.numero_documento = d.email)
     OR (d.email IS NOT NULL AND p.correo = d.email)
);

-- (c) personas desde USUARIOS administrativos (documento provisional = login)
INSERT INTO personas (tipo_documento, numero_documento, apellidos, nombres)
SELECT 'Usuario',
       u.usuario,
       TRIM(SUBSTRING_INDEX(u.nombre, ' ', -2)),   -- "Ramírez Soto" de "Carlos Ramírez Soto"
       TRIM(SUBSTRING_INDEX(u.nombre, ' ', 1))     -- "Carlos"
FROM usuarios u
WHERE u.rol IN ('Administrador','Secretaría','Tesorería')
  AND NOT EXISTS (SELECT 1 FROM personas p WHERE p.numero_documento = u.usuario);

-- Respaldo de remitentes originales (auditoría/reversión)
INSERT INTO datos_remitente (entidad, registro, remitente)
SELECT 'estudiantes', e.codigo, e.dni FROM estudiantes e;

UPDATE estudiantes e
JOIN personas p ON p.tipo_documento = 'DNI' AND p.numero_documento = e.dni
SET e.persona_id = p.id;

INSERT INTO datos_remitente (entidad, registro, remitente)
SELECT 'docentes', d.codigo, COALESCE(d.email, d.codigo) FROM docentes d;

UPDATE docentes d
JOIN personas p ON p.numero_documento = d.email
SET d.persona_id = p.id;

INSERT INTO datos_remitente (entidad, registro, remitente)
SELECT 'usuarios', u.codigo, u.usuario FROM usuarios u;

-- usuarios: Estudiante→persona DNI | Docente→persona docente | admin→persona login
UPDATE usuarios u
LEFT JOIN personas p_dni ON p_dni.tipo_documento = 'DNI' AND p_dni.numero_documento = u.usuario
LEFT JOIN docentes d ON d.usuario_cod = u.codigo
LEFT JOIN personas p_doc ON p_doc.numero_documento = d.email
LEFT JOIN personas p_adm ON p_adm.tipo_documento = 'Usuario' AND p_adm.numero_documento = u.usuario
SET u.persona_id = COALESCE(p_dni.id, p_doc.id, p_adm.id);

-- Catálogos 3NF (mismos valores que instala el seed v2.0.0)
INSERT INTO tipos_tramite (codigo, tipo, orden) VALUES
('TT01','Carné de Medio Pasaje', 1),('TT02','Cambio de Turno', 2),
('TT03','Constancia de Matrícula',3),('TT04','Duplicado de Carné', 4);

INSERT INTO requisitos_tipos_tramite (tipo_tramite, orden, requisito) VALUES
('TT01',1,'Copia de DNI'),('TT01',2,'Foto tamaño carnet'),('TT01',3,'Ficha de matrícula vigente'),
('TT02',1,'Solicitud escrita'),('TT02',2,'Ficha de matrícula vigente'),
('TT03',1,'Copia de DNI'),
('TT04',1,'Copia de DNI'),('TT04',2,'Pago de derecho (recibo)');

INSERT INTO tipos_pago (codigo, nombre) VALUES
('TPM','Matrícula'),('MEN','Mensual'),('TRA','Trámite'),('OTR','Otro');

-- Verificaciones de integridad (todos deben ser 0/17)
SELECT 'personas creadas' AS paso, COUNT(*) AS total FROM personas;
SELECT 'estudiantes sin persona' AS paso, COUNT(*) AS total FROM estudiantes WHERE persona_id IS NULL;
SELECT 'docentes sin persona' AS paso, COUNT(*) AS total FROM docentes WHERE persona_id IS NULL;
SELECT 'usuarios sin persona' AS paso, COUNT(*) AS total FROM usuarios WHERE persona_id IS NULL;
SELECT 'personas duplicadas' AS paso, COUNT(*) AS total
FROM (SELECT numero_documento FROM personas
      GROUP BY tipo_documento, numero_documento HAVING COUNT(*) > 1) dup;

COMMIT;
