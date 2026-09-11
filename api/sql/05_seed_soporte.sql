-- ============================================================================
-- SEED MÓDULO SOPORTE (v1) — datos demo de laboratorios, inventario,
-- practicantes, reservas, incidencias y proyectos. Re-ejecutable.
-- Credenciales nuevas: soporte/soporte123  71112233/71112233 (practicante)
-- ============================================================================

USE gestion_estudiantes;

SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE proyectos_categorias; TRUNCATE TABLE proyectos;
TRUNCATE TABLE incidencias; TRUNCATE TABLE reservas_equipos;
TRUNCATE TABLE mantenimientos; TRUNCATE TABLE equipos;
TRUNCATE TABLE practicantes; TRUNCATE TABLE laboratorios; TRUNCATE TABLE tipos_equipo;
TRUNCATE TABLE prestamos_equipos; TRUNCATE TABLE asistencia_emergencia;
TRUNCATE TABLE justificaciones; TRUNCATE TABLE asistencias_practicantes;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- secuencias del módulo prácticas (reset coherente con los seeds) ----------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('asistenciasPracticantes','ASP-',4,5),
('justificaciones','JUS-',4,4),
('asistenciaEmergencia','AEM-',4,4),
('prestamosEquipos','PRE-',4,4)
ON DUPLICATE KEY UPDATE prefijo = VALUES(prefijo), ancho = VALUES(ancho), siguiente = VALUES(siguiente);

-- ---------- personas nuevas: jefe de soporte + practicante ----------
INSERT INTO personas (id, tipo_documento, numero_documento, apellidos, nombres, sexo, fecha_nac, direccion, distrito, telefono, correo) VALUES
(18,'DNI','74561111','Ríos Torres','Javier','M',NULL,NULL,NULL,'94561111','jrios@istpargentina.edu.pe'),
(19,'DNI','71112233','García Torres','Ana María','F','2004-05-12','Av. Argentina 123','Cercado de Lima','91112233','agarcia@istpargentina.edu.pe')
ON DUPLICATE KEY UPDATE apellidos=VALUES(apellidos);

-- ---------- usuarios: Soporte (jefe) + Practicante ----------
INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado) VALUES
('U006',18,'soporte',    '$2y$12$8TD9ybMv2vNc1tDxm622yuIjaMNhP7Hlp.iqKYPaW26t0NkYCtB/W','Soporte',     'Javier Ríos Torres','Activo'),
('U007',19,'71112233',   '$2y$12$mJx3esWB9CdSESm4qRGaE.Tex7q8uN2M0JLnXMRnZbYqvHQ5yOqWa','Practicante', 'Ana María García Torres','Activo')
ON DUPLICATE KEY UPDATE rol=VALUES(rol);

-- ---------- catálogo tipos de equipo ----------
INSERT INTO tipos_equipo (codigo, nombre) VALUES
('TPE','Tipo de equipo genérico'),
('PCE','PC de escritorio'),
('LAP','Laptop'),
('PRO','Proyector'),
('IMP','Impresora');

-- ---------- laboratorios (3) ----------
INSERT INTO laboratorios (codigo, nombre, ubicacion, responsable_cod, activo) VALUES
('LB1','Laboratorio de Cómputo 1','Pabellón A - 1er piso','U006',1),
('LB2','Laboratorio de Cómputo 2','Pabellón A - 2do piso','U006',1),
('LB5','Laboratorio de Cómputo 5','Pabellón B - 1er piso','U006',1);

-- ---------- practicante (rol tabla; persona 19, usuario U007) ----------
INSERT INTO practicantes (codigo, persona_id, area, horario_entrada, horario_salida, estado, supervisor_cod) VALUES
('P001',19,'Soporte Técnico','08:00:00','15:00:00','Activo','U006');

-- ---------- inventario: 12 equipos (8 PCs fijas, 3 laptops prestables, 1 proyector) ----------
INSERT INTO equipos (codigo, tipo_equipo, laboratorio, nombre, marca, modelo, serie, es_prestable, estado) VALUES
('EQ-0001','PCE','LB1','PC Dell OptiPlex 3080','Dell','OptiPlex 3080','DLX3080A01',0,'Operativo'),
('EQ-0002','PCE','LB1','PC Dell OptiPlex 3080','Dell','OptiPlex 3080','DLX3080A02',0,'Operativo'),
('EQ-0003','PCE','LB1','PC HP EliteDesk 800','HP','EliteDesk 800 G6','HP800C01',0,'Mantenimiento'),
('EQ-0004','PCE','LB2','PC Lenovo ThinkCentre','Lenovo','M720q','LNVM720Q04',0,'Operativo'),
('EQ-0005','PCE','LB2','PC Lenovo ThinkCentre','Lenovo','M720q','LNVM720Q05',0,'Operativo'),
('EQ-0006','PCE','LB2','PC HP EliteDesk 800','HP','EliteDesk 800 G6','HP800C06',0,'Operativo'),
('EQ-0007','PCE','LB5','PC Dell OptiPlex 3090','Dell','OptiPlex 3090','DLX3090B01',0,'Operativo'),
('EQ-0008','PCE','LB5','PC Dell OptiPlex 3090','Dell','OptiPlex 3090','DLX3090B02',0,'Operativo'),
('LAP-0001','LAP',NULL,'Laptop Dell Latitude 5420','Dell','Latitude 5420','DLL5420L01',1,'Operativo'),
('LAP-0002','LAP',NULL,'Laptop HP ProBook 450 G9','HP','ProBook 450 G9','HPPB450L02',1,'Operativo'),
('LAP-0003','LAP',NULL,'Laptop Lenovo ThinkPad T14','Lenovo','ThinkPad T14','LNTPT14L03',1,'Operativo'),
('PRO-0001','PRO','LB1','Proyector Epson PowerLite','Epson','PowerLite E20','EPSN001',1,'Operativo');

-- ---------- mantenimientos demo (2) ----------
INSERT INTO mantenimientos (codigo, equipo, fecha, tipo, descripcion, realizado_cod, costo) VALUES
('MT-0001','EQ-0003','2026-09-02','Correctivo','No encendía: se reemplazó fuente de poder.','U006',180.00),
('MT-0002','LAP-0003','2026-08-28','Preventivo','Limpieza interna y cambio de pasta térmica.','U007',NULL);

-- ---------- reservas demo (3) ----------
INSERT INTO reservas_equipos (codigo, equipo, solicitante_cod, fecha, hora_inicio, hora_fin, motivo, estado, resuelto_cod, fecha_resolucion, observaciones) VALUES
('RES-0001','LAP-0001','U004','2026-09-05','10:00:00','12:00:00','Práctica de programación','Devuelta','U007','2026-09-05','Devuelta en buen estado'),
('RES-0002','LAP-0002','U005','2026-09-12','14:00:00','16:00:00','Exposición de proyecto','Aprobada','U006','2026-09-10',NULL),
('RES-0003','LAP-0001','U004','2026-09-15','09:00:00','11:00:00','Trabajo de fin de ciclo','Pendiente',NULL,NULL,NULL);

-- ---------- incidencias demo (3) ----------
INSERT INTO incidencias (codigo, equipo, laboratorio, reportado_cod, tipo, gravedad, descripcion, estado, asignado_cod, solucion, fecha_solucion) VALUES
('INC-0001','EQ-0003','LB1','U004','Hardware','Alta','La PC 3 del Lab 1 no enciende.','Resuelta','U007','Se reemplazó la fuente de poder.','2026-09-02'),
('INC-0002','EQ-0007','LB5','U005','Red','Media','No hay conexión a internet en la PC 1 del Lab 5.','En atención','U007',NULL,NULL),
('INC-0003',NULL,'LB2','U004','Software','Baja','El Visual Studio Code no abre en la PC 4 del Lab 2.','Reportada',NULL,NULL,NULL);

-- ---------- proyectos demo (3) ----------
INSERT INTO proyectos (codigo, titulo, descripcion, carrera, semestre, autor_cod, autores_ext, estado, aprobado_cod, fecha_aprobacion, vistas) VALUES
('PRJ-0001','Sistema de inventario con PHP y MySQL','Sistema web de control de inventario para pequeños comercios con login por roles, generado en el curso de Backend.','CEI','2026-I','U004','María Flores (E0002)','Publicado','U002','2026-08-15',12),
('PRJ-0002','App de asistencia con QR','Aplicación móvil de registro de asistencia mediante códigos QR para eventos académicos.','CEI','2026-I','U004',NULL,'Publicado','U002','2026-08-20',8),
('PRJ-0003','Análisis de datos de matrícula','Dashboard de visualización de datos de matrícula por carrera usando Python y Plotly.','CEI','2026-I','U005','Luis Torres (E0005)','Pendiente',NULL,NULL,0);

INSERT INTO proyectos_categorias (proyecto, categoria) VALUES
('PRJ-0001','Web'),('PRJ-0001','Datos'),
('PRJ-0002','Móvil'),
('PRJ-0003','Datos'),('PRJ-0003','IA');

-- ---------- archivo demo de proyecto (PDF mínimo vía tabla archivos) ----------
INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod) VALUES
('proyectos','PRJ-0001','proyecto','application/pdf', 478, FROM_BASE64('JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIDIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iaiAzIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqIDQgMCBvYmo8PC9MZW5ndGggOTA+PnN0cmVhbSBCVCAvRjEgMTQgVGYgNzIgNzIwIFRkIChQUk9ZRUNUTyBERSBURU1QTyAtIFNJU1RFTUEgQVJHRU5USU5BKSAgVCBFVCBlbmRzdHJlYW0gZW5kb2JqIDUgMCBvYmo8PC9UeXBlL0ZvbnQvU3VidHlwZS9UeXBlMS9CYXNlRm9udC9IZWx2ZXRpY2E+PmVuZG9iaiB0cmFpbGVyPDwvUm9vdCAxIDAgUj4+'),'U004');

-- ============================================================================
-- MÓDULO DE PRÁCTICAS (labcontrol-style, 2026-09-11): asistencias del
-- practicante P001, justificaciones, emergencias y préstamos a alumnos.
-- ============================================================================

-- ---------- asistencias del practicante P001 (entrada/salida diaria) ----------
INSERT INTO asistencias_practicantes (codigo, practicante, fecha, hora_entrada, hora_salida, estado, observaciones) VALUES
('ASP-0001','P001','2026-09-08','08:02:00','15:05:00','Completa',NULL),
('ASP-0002','P001','2026-09-09','08:00:00','15:00:00','Completa',NULL),
('ASP-0003','P001','2026-09-10','08:25:00','15:10:00','Tardanza','Llegó tarde por transporte'),
('ASP-0004','P001',CURDATE(),'08:05:00',NULL,'Presente',NULL);

-- ---------- justificaciones del practicante ----------
INSERT INTO justificaciones (codigo, practicante, fecha_falta, tipo, motivo, estado, revisado_por, revisado_en) VALUES
('JUS-0001','P001','2026-09-05','Tardanza','Llegué 20 minutos tarde por tráfico en la Av. Argentina.','Aprobada','U006','2026-09-06 10:00:00'),
('JUS-0002','P001','2026-08-28','Inasistencia','Inasistencia por cita médica; adjunté certificado.','Aprobada','U006','2026-08-29 09:30:00'),
('JUS-0003','P001','2026-09-11','Salida temprana','Salida anticipada por emergencia familiar.','Pendiente',NULL,NULL);

-- ---------- asistencias de emergencia (cuando el jefe no está) ----------
INSERT INTO asistencia_emergencia (codigo, practicante, fecha, hora, motivo, estado, validado_por, validado_en) VALUES
('AEM-0001','P001','2026-09-03','08:10:00','El jefe de soporte no llegó a tiempo; marqué mi entrada manualmente.','Validada','U006','2026-09-03 15:00:00'),
('AEM-0002','P001','2026-09-07','08:12:00','El sistema de marcación facial no funcionaba.','Validada','U006','2026-09-07 15:00:00'),
('AEM-0003','P001',CURDATE(),'08:20:00','Jefe en reunión; registro mi entrada en espera de validación.','Pendiente',NULL,NULL);

-- ---------- préstamos de equipos a alumnos ----------
-- Nota: LAP-0001 prestado (vigente), LAP-0002 ya devuelto, LAP-0003 prestado hoy.
INSERT INTO prestamos_equipos (codigo, equipo, estudiante, fecha_prestamo, hora_prestamo, fecha_devolucion, hora_devolucion, estado, observaciones, registrado_por) VALUES
('PRE-0001','LAP-0002','E0001','2026-09-09','10:00:00','2026-09-09','13:30:00','Devuelto','Devuelto en buen estado','U007'),
('PRE-0002','LAP-0001','E0002','2026-09-10','09:00:00',NULL,NULL,'Prestado','Práctica de laboratorio','U006'),
('PRE-0003','LAP-0003','E0003',CURDATE(),'08:30:00',NULL,NULL,'Prestado','Trabajo de investigación','U007');
