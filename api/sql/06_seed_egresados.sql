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
TRUNCATE TABLE avisos_destinatarios; TRUNCATE TABLE avisos;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- secuencias del módulo (reset coherente con seeds) ----------
-- 'avisos' avanza a 5: este seed inserta AVI-0004 (03_seed deja la secuencia en 4)
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('egresos','EGR-',4,3),
('seguimientoEgresados','SEG-',4,5),
('avisos','AVI-',4,5)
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
-- mismo login de siempre (usuario = DNI); clave inicial = DNI (bcrypt).
-- Desde 2026-09-11 "egresado" es ESTADO (EXISTS en egresos), no rol:
-- el usuario nace/queda Estudiante y su portal desbloquea "Mi Egreso" por flag.
INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado) VALUES
('U008', 2, '71893456', '$2y$12$VZLcla2e/NXKtVW0gapTM.xSB9C8Q4blULR7DXHAiXxs/cwkYBcja', 'Estudiante', 'María Flores Soto', 'Activo')
ON DUPLICATE KEY UPDATE rol = 'Estudiante', clave_hash = VALUES(clave_hash);

-- ---------- aviso demo a la audiencia "Egresados" (fan-out por EXISTS) ----------
INSERT INTO avisos (codigo, titulo, mensaje, categoria, rol_destino, vigencia_hasta, remitente_cod) VALUES
('AVI-0004','Carrera de egresados 2026','Egresados: la feria laboral anual es el 20 de octubre en el auditorio. Actualicen su situación laboral en Mi Egreso.','Académico','Egresado',NULL,'U002');
INSERT INTO avisos_destinatarios (aviso, destinatario_cod, leida)
SELECT 'AVI-0004', u.codigo, 0 FROM usuarios u
JOIN estudiantes e ON e.persona_id = u.persona_id
JOIN egresos eg ON eg.estudiante = e.codigo;

-- ---------- candidato pleno para el semáforo: E0006 culmina CEI ----------
-- (así la pestaña "Candidatos a egreso" siempre tiene un listo para confirmar en la
--  demo. E0006 no interfiere con el E2E (que usa E0001/E0005 para otras pruebas).)
INSERT INTO matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha)
VALUES ('MAT-DEMO-EGR', '2026-I', 'E0006', 'CEI', 'C3', 'N', 'TM1', 'Promovido', 'Matriculado', 'Matriculado', 1, 1, CURDATE())
ON DUPLICATE KEY UPDATE estado = 'Matriculado', etapa = 'Matriculado';

INSERT INTO notas (codigo, estudiante, unidad, semestre, nota, estado, veces) VALUES
('NT-DEMO-ING', 'E0006', 'ING01', '2026-I', 15.00, 'Aprobado', 1),
('NT-DEMO-COM', 'E0006', 'COM01', '2026-I', 16.00, 'Aprobado', 1),
('NT-DEMO-CFD', 'E0006', 'CFD01', '2026-I', 14.00, 'Aprobado', 1),
('NT-DEMO-ADS', 'E0006', 'ADS01', '2026-I', 17.00, 'Aprobado', 1),
('NT-DEMO-MAT', 'E0006', 'MAT01', '2026-I', 15.00, 'Aprobado', 1),
('NT-DEMO-PR2', 'E0006', 'PR02', '2026-I', 14.00, 'Aprobado', 1)
ON DUPLICATE KEY UPDATE nota = VALUES(nota), estado = 'Aprobado';

-- Verificación de coherencia del seed (modelo: egresado = ESTADO, no rol)
SELECT 'usuarios_con_rol_egresado' paso, COUNT(*) total
FROM usuarios WHERE rol = 'Egresado';   -- esperado: 0 (el rol ya no existe)

SELECT 'usuarios_en_estado_egresado' paso, COUNT(*) total
FROM usuarios u JOIN estudiantes e ON e.persona_id = u.persona_id
JOIN egresos eg ON eg.estudiante = e.codigo;   -- esperado: 1 (U008 de E0002, rol Estudiante)

SELECT 'seguimiento_con_egreso' paso, COUNT(*) total
FROM seguimiento_egresados s JOIN egresos e ON e.codigo = s.egreso;   -- esperado: 5