-- ============================================================================
-- SEED SEGUIMIENTO DE EGRESADOS (v1, 2026-09-11) — datos demo re-ejecutables.
-- Coherente con 03_seed:
--   E0001 (CEI): 5/6 unidades aprobadas, le falta PR02 → CANDIDATO VIVO del
--                semáforo (la detección lo muestra, Secretaría ve el faltante).
--   E0002 (CON): matriculada en CON pero su única nota aprobada COM01 es de
--                CEI (curso extracurricular del seed) → NO es candidata.
--   E0005: egresado histórico 2025-II (dashboard de inserción laboral).
-- Cuentas: la EGRESADA de demo es E0002 con usuario nuevo U008 (DNI 71893456)
-- y clave = DNI; E0001 se respeta como Estudiante (cuenta demo del E2E).
-- ============================================================================

USE gestion_estudiantes;

SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE seguimiento_egresados;
TRUNCATE TABLE egresos;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- secuencias del módulo (reset coherente con seeds) ----------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('egresos','EGR-',4,3),
('seguimientoEgresados','SEG-',4,5)
ON DUPLICATE KEY UPDATE prefijo=VALUES(prefijo), ancho=VALUES(ancho), siguiente=VALUES(siguiente);

-- ---------- egresos demo ----------
INSERT INTO egresos (codigo, estudiante, carrera, semestre_fin, promedio, fecha_egreso, confirmado_por, obs) VALUES
('EGR-0001','E0002','CON','2026-I',14.00,CURDATE() - INTERVAL 30 DAY,'U002','Egresó al aprobar la única unidad de Contabilidad'),
('EGR-0002','E0005','CEI','2025-II',15.20,'2025-12-20','U002','Egresado histórico demo (dashboard de inserción)');

-- ---------- seguimiento demo ----------
INSERT INTO seguimiento_egresados (codigo, egreso, fecha, situacion, empresa, cargo, fecha_ingreso, rango_salarial, relacion_carrera, nivel_estudios, estudios_desc, comentario) VALUES
('SEG-0001','EGR-0001',CURDATE() - INTERVAL 25 DAY,'Trabajando','Estudio Contable Flores','Asistente de contabilidad',CURDATE() - INTERVAL 22 DAY,'S/1000-2500','Sí','Ninguno',NULL,'Mi primer trabajo tras el egreso'),
('SEG-0002','EGR-0001',CURDATE(),'Trabajando','Estudio Contable Flores','Asistente senior de contabilidad',CURDATE() - INTERVAL 22 DAY,'S/2500-4000','Sí','Técnico',NULL,'Ascendí tras 3 meses'),
('SEG-0003','EGR-0002','2026-01-15','Buscando',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'Sin ofertas al inicio'),
('SEG-0004','EGR-0002','2026-04-20','Trabajando','TechSoft SAC','Soporte técnico',CURDATE() - INTERVAL 140 DAY,'S/2500-4000','Sí','Ninguno',NULL,'Colocado en abril'),
('SEG-0004b','EGR-0002',CURDATE(),'Estudiando',NULL,NULL,NULL,NULL,NULL,'Universitario','Ingeniería de Sistemas en UNMSM','Dejé el trabajo para continuar estudios');

-- ---------- usuario de la egresada E0002 (persona 2, DNI 71893456) ----------
-- mismo login de siempre (usuario = DNI); clave inicial = DNI (bcrypt)
INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado) VALUES
('U008', 2, '71893456', '$2y$12$8RqrG7a1FNPRKD0j66/V3.8d99fa3jqLqdGoEKxhPp6BfHbZLmJy2', 'Egresado', 'María Flores Soto', 'Activo')
ON DUPLICATE KEY UPDATE rol = 'Egresado', clave_hash = VALUES(clave_hash);

-- ---------- guardián: E0001 es la cuenta demo de ESTUDIANTE (74296138) ----------
UPDATE usuarios u
  JOIN estudiantes e ON e.persona_id = u.persona_id
  SET u.rol = 'Estudiante'
  WHERE e.codigo = 'E0001' AND u.rol = 'Egresado';

-- Verificación de coherencia del seed
SELECT 'usuarios_egresados' paso, COUNT(*) total
FROM usuarios WHERE rol = 'Egresado';   -- esperado: 1 (U008 de E0002)

SELECT 'seguimiento_con_egreso' paso, COUNT(*) total
FROM seguimiento_egresados s JOIN egresos e ON e.codigo = s.egreso;   -- esperado: 5