-- ============================================================================
-- EGRESADO COMO ESTADO, NO COMO ROL (2026-09-11)
-- ----------------------------------------------------------------------------
-- Decisión de modelo: "egresado" es un estado del alumno (EXISTS en egresos),
-- no otro usuario ni otro login. El alumno, tras la verificación completa
-- (confirmar egreso), conserva SU MISMO usuario con rol 'Estudiante' y su
-- portal desbloquea "Mi Egreso" por flag (usuario.egresado en login/me).
--
-- Antes: confirmar() hacía UPDATE usuarios SET rol='Egresado' (flip) y
-- existía una tarjeta de login "Egresado" + usuarios con ese rol. Problemas:
-- el flip le robaba al egresado sus vistas de estudiante (matrículas,
-- académica, trámites, pagos gateados a rol Estudiante) y la identidad se
-- duplicaba (anti-patrón que la raíz personas eliminó en la 3NF).
--
-- NOTA: avisos.rol_destino MANTIENE 'Egresado' — ahí es una AUDIENCIA
-- ("enviar aviso a los egresados"), no un rol de usuario. El fan-out de
-- AvisosHandler entrega por EXISTS(egresos).
--
-- REVERSA (el CHECK va PRIMERO: el UPDATE a 'Egresado' dispara el CHECK vigente):
--   ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol;
--   ALTER TABLE usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN
--     ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante','Egresado'));
--   UPDATE usuarios u JOIN estudiantes e ON e.persona_id = u.persona_id
--     JOIN egresos eg ON eg.estudiante = e.codigo
--     SET u.rol = 'Egresado';
-- ============================================================================

USE gestion_estudiantes;

-- (1) Gate de conteo: solo usuarios de personas con egreso deben tener rol
--     'Egresado' ahora (si hay otros, revisar antes de migrar).
SELECT u.codigo, u.usuario, e.codigo AS estudiante
FROM usuarios u
LEFT JOIN estudiantes e ON e.persona_id = u.persona_id
LEFT JOIN egresos eg ON eg.estudiante = e.codigo
WHERE u.rol = 'Egresado' AND eg.codigo IS NULL;

-- (2) Datos: egresados vuelven a ser Estudiante (mismo login, mismo usuario)
UPDATE usuarios u
JOIN estudiantes e ON e.persona_id = u.persona_id
JOIN egresos eg ON eg.estudiante = e.codigo
SET u.rol = 'Estudiante'
WHERE u.rol = 'Egresado';

-- (3) Contrato: el CHECK de roles ya no admite 'Egresado'
--     (MariaDB: DROP CONSTRAINT, no DROP CHECK)
ALTER TABLE usuarios DROP CONSTRAINT chk_usuarios_rol;
ALTER TABLE usuarios ADD CONSTRAINT chk_usuarios_rol CHECK (rol IN
  ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'));

-- ============================================================================
-- Verificación post-migración:
--   SELECT COUNT(*) FROM usuarios WHERE rol='Egresado';   -- 0
--   INSERT INTO usuarios (codigo,persona_id,usuario,clave_hash,rol,nombre)
--     VALUES ('T',1,'t','x','Egresado','T');             -- ERROR 4025 ✓
--   La egresada demo sigue entrando: 71893456 con rol Estudiante + flag.
-- ============================================================================
