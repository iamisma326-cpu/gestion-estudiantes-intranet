-- ============================================================================
-- SEED v2.1.0 — 3NF COMPLETA (Fase 3: FKs + columnas espejo eliminadas)
-- Credenciales: admin/admin123 secretaria/sec123 tesoreria/tes123
--               docente/doc123 74296138/74296138
-- Requiere: 01_schema.sql (3NF) + 02_views.sql ya aplicados
-- ============================================================================

USE gestion_estudiantes;

-- Re-ejecutable: limpia datos de un seed previo (FK-safe durante el truncate)
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE bitacora; TRUNCATE TABLE notificaciones; TRUNCATE TABLE avisos_destinatarios; TRUNCATE TABLE avisos; TRUNCATE TABLE archivos;
TRUNCATE TABLE certificados_externos; TRUNCATE TABLE cursos_externos; TRUNCATE TABLE silabos;
TRUNCATE TABLE evaluaciones; TRUNCATE TABLE encuestas_respuestas; TRUNCATE TABLE encuestas;
TRUNCATE TABLE auto_asistencia_ventanas; TRUNCATE TABLE asistencias; TRUNCATE TABLE notas;
TRUNCATE TABLE carnes; TRUNCATE TABLE tramite_requisitos; TRUNCATE TABLE tramites;
TRUNCATE TABLE pagos; TRUNCATE TABLE matricula_cursos; TRUNCATE TABLE matriculas;
TRUNCATE TABLE vacantes; TRUNCATE TABLE estudiantes; TRUNCATE TABLE unidades_prerequisitos;
TRUNCATE TABLE unidades_didacticas; TRUNCATE TABLE horarios; TRUNCATE TABLE docentes;
TRUNCATE TABLE tipos_matricula; TRUNCATE TABLE conceptos_pago; TRUNCATE TABLE semestres;
TRUNCATE TABLE ciclos; TRUNCATE TABLE turnos; TRUNCATE TABLE carreras;
TRUNCATE TABLE secuencias_codigo; TRUNCATE TABLE meta; TRUNCATE TABLE sesiones;
TRUNCATE TABLE usuarios;
TRUNCATE TABLE datos_remitente; TRUNCATE TABLE tipos_pago;
TRUNCATE TABLE requisitos_tipos_tramite; TRUNCATE TABLE tipos_tramite;
TRUNCATE TABLE personas;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------- personas (raíz; ids determinísticos) ----------
-- 1-12: estudiantes (DNI) | 13-14: docentes (Email provisional) | 15-17: admins (Usuario provisional)
INSERT INTO personas (id, tipo_documento, numero_documento, apellidos, nombres, sexo, fecha_nac, direccion, distrito, telefono, correo) VALUES
(1,'DNI','74296138','Espinoza','Carlos Ismael','M','1998-03-15','Av. Los Próceres 1250','San Juan de Lurigancho','97429613','carlosismael.espinoza@gmail.com'),
(2,'DNI','71893456','Flores Soto','María','F','1999-07-22','Jr. Lima 455','Cercado de Lima','97189345','maria.flores@gmail.com'),
(3,'DNI','70456123','Rojas Vega','Carlos','M','2000-11-02','Av. Brasil 2100','Magdalena del Mar','97045612','carlos.rojas@gmail.com'),
(4,'DNI','73451209','Huamán Ccahuana','Rosa','F','1997-01-30','Calle Las Begonias 320','Jesús María','97345120','rosa.huaman@gmail.com'),
(5,'DNI','74567890','Torres Apaza','Luis','M','2001-05-18','Av. Aviación 3500','San Borja','97456789','luis.torres@gmail.com'),
(6,'DNI','75678901','Mendoza Ríos','Ana','F','2000-09-09','Jr. Huancavelica 210','Cercado de Lima','97567890','ana.mendoza@gmail.com'),
(7,'DNI','76789012','Cruz Ramos','Diego','M','1999-12-25','Av. Túpac Amaru 890','Comas','97678901','diego.cruz@gmail.com'),
(8,'DNI','77890123','Paredes Linares','Gabriela','F','2002-02-14','Av. Universitaria 1500','San Miguel','97789012','gabriela.paredes@gmail.com'),
(9,'DNI','78901234','Salazar Choque','Pedro','M','1998-08-08','Av. Del Aire 445','San Luis','97890123','pedro.salazar@gmail.com'),
(10,'DNI','79012345','Ramírez Nina','Sofía','F','2001-06-21','Jr. Lampa 780','Cercado de Lima','97901234','sofia.ramirez@gmail.com'),
(11,'DNI','70123456','Castillo Tello','Marco','M','2000-04-03','Av. Sucre 560','Los Olivos','97012345','marco.castillo@gmail.com'),
(12,'DNI','71234590','Espinoza Cueto','Valeria','F','2002-10-17','Av. Bolívar 1215','Pueblo Libre','97123459','valeria.espinoza@gmail.com'),
(13,'Email','rquispe@istpargentina.edu.pe','Quispe Mamani','Roberto',NULL,NULL,NULL,NULL,'987654321','rquispe@istpargentina.edu.pe'),
(14,'Email','evargas@istpargentina.edu.pe','Vargas Ccama','Elena',NULL,NULL,NULL,NULL,'987654322','evargas@istpargentina.edu.pe'),
(15,'Usuario','admin','Ramírez Soto','Carlos',NULL,NULL,NULL,NULL,NULL,NULL),
(16,'Usuario','secretaria','Fernández Rojas','Lucía',NULL,NULL,NULL,NULL,NULL,NULL),
(17,'Usuario','tesoreria','Quispe Alanoca','Marta',NULL,NULL,NULL,NULL,NULL,NULL),
(18,'DNI','74561111','Ríos Torres','Javier','M',NULL,NULL,NULL,'94561111','jrios@istpargentina.edu.pe'),
(19,'DNI','71112233','García Torres','Ana María','F','2004-05-12','Av. Argentina 123','Cercado de Lima','91112233','agarcia@istpargentina.edu.pe');

-- ---------- usuarios (bcrypt) ----------
INSERT INTO usuarios (codigo, persona_id, usuario, clave_hash, rol, nombre, estado) VALUES
('U001',15,'admin',      '$2y$12$PjsqPfxJvw9B8tlzO6Sxs.03vfHslRhHW36z02FWT5kXKNfXrWAk.','Administrador','Carlos Ramírez Soto','Activo'),
('U002',16,'secretaria', '$2y$12$7C5v5qUWFjaijLZGWIlIUuqMwZyXPpoF3S5M4yaqsFQ3Y5txb5Bxu','Secretaría',   'Lucía Fernández Rojas','Activo'),
('U003',17,'tesoreria',  '$2y$12$HUI2cMjNmcwJc3sqYPvnI.q15n8nONtBM8o1gUDmxTXR5/Wvf7K/2','Tesorería',    'Marta Quispe Alanoca','Activo'),
('U004',1,'74296138',   '$2y$12$ymET3IOXZ6so4JHx4HBYS.PPSg6zoSGCkBliev3IEDxc9nnEQmRpu','Estudiante',   'Carlos Ismael Espinoza','Activo'),
('U005',13,'docente',    '$2y$12$Dbww0dgEUBB0xPQBYv99ZOTaR048z82jUVDfKT1ayZ4/jLShvCqcq','Docente',      'Roberto Quispe Mamani','Activo'),
('U006',18,'soporte',    '$2y$12$8TD9ybMv2vNc1tDxm622yuIjaMNhP7Hlp.iqKYPaW26t0NkYCtB/W','Soporte',     'Javier Ríos Torres','Activo'),
('U007',19,'71112233',   '$2y$12$mJx3esWB9CdSESm4qRGaE.Tex7q8uN2M0JLnXMRnZbYqvHQ5yOqWa','Practicante', 'Ana María García Torres','Activo');

-- ---------- catálogos 3NF ----------
INSERT INTO tipos_tramite (codigo, tipo, orden) VALUES
('TT01','Carné de Medio Pasaje', 1),
('TT02','Cambio de Turno',        2),
('TT03','Constancia de Matrícula',3),
('TT04','Duplicado de Carné',     4);

INSERT INTO requisitos_tipos_tramite (tipo_tramite, orden, requisito) VALUES
('TT01', 1, 'Copia de DNI'),
('TT01', 2, 'Foto tamaño carnet'),
('TT01', 3, 'Ficha de matrícula vigente'),
('TT02', 1, 'Solicitud escrita'),
('TT02', 2, 'Ficha de matrícula vigente'),
('TT03', 1, 'Copia de DNI'),
('TT04', 1, 'Copia de DNI'),
('TT04', 2, 'Pago de derecho (recibo)');

INSERT INTO tipos_pago (codigo, nombre) VALUES
('TPM','Matrícula'),('MEN','Mensual'),('TRA','Trámite'),('OTR','Otro');

-- ---------- catálogos ----------
INSERT INTO carreras (codigo, nombre, descripcion) VALUES
('CEI','Computación e Informática','Carrera tecnológica de sistemas y software'),
('CON','Contabilidad','Carrera de contabilidad y finanzas'),
('ADM','Administración de Empresas','Carrera de gestión y negocios');

INSERT INTO turnos (codigo, nombre, horario) VALUES
('M','Mañana','08:00 - 12:30'),
('N','Noche','18:00 - 22:30');

INSERT INTO ciclos (codigo, nombre) VALUES
('C1','1° ciclo'),('C2','2° ciclo'),('C3','3° ciclo'),
('C4','4° ciclo'),('C5','5° ciclo'),('C6','6° ciclo');

INSERT INTO semestres (codigo, nombre, fecha_inicio, fecha_fin, activo) VALUES
('2025-II','2025 - II','2025-09-15','2026-03-06',0),
('2026-I','2026 - I','2026-04-06','2026-08-28',1),
('2026-II','2026 - II','2026-09-14','2027-02-05',0);

INSERT INTO conceptos_pago (codigo, nombre, monto, tipo_pago) VALUES
('CP01','Derecho de matrícula',80.00,'TPM'),
('CP02','Mensualidad laboratorio',50.00,'MEN'),
('CP03','Carné de medio pasaje',15.00,'TRA'),
('CP04','Duplicado de carné',10.00,'TRA'),
('CP05','Cargo por matrícula extemporánea',20.00,'TPM');

INSERT INTO tipos_matricula (codigo, nombre, recargo) VALUES
('TM1','Ordinaria',0),('TM2','Extemporánea',25),('TM3','Extraordinaria',0),
('TM4','Traslado Interno',0),('TM5','Traslado Externo',0);

INSERT INTO vacantes (codigo, semestre, carrera, turno, total) VALUES
('2026-I-CEI-M','2026-I','CEI','M',30),
('2026-I-CEI-N','2026-I','CEI','N',30),
('2026-I-CON-M','2026-I','CON','M',30),
('2026-I-CON-N','2026-I','CON','N',30),
('2026-I-ADM-M','2026-I','ADM','M',30),
('2026-I-ADM-N','2026-I','ADM','N',30);

INSERT INTO docentes (codigo, persona_id, usuario_cod, especialidad) VALUES
('D001',13,'U005','Desarrollo de Software'),
('D002',14,NULL,'Matemática');

INSERT INTO unidades_didacticas (codigo, nombre, carrera, ciclo, creditos, estado) VALUES
('ADS01','Algorítmica y Estructura de Datos','CEI','C2',4,'Activo'),
('PR02','Programación II','CEI','C2',4,'Activo'),
('MAT01','Matemática Básica','CEI','C1',3,'Activo'),
('COM01','Comunicación','CEI','C1',3,'Activo'),
('ING01','Inglés I','CEI','C1',2,'Activo'),
('CFD01','Cultura Física y Deportes','CEI','C1',2,'Activo'),
('CON01','Contabilidad General','CON','C1',4,'Activo');

INSERT INTO unidades_prerequisitos (unidad, prerequisito) VALUES
('ADS01','MAT01'),('PR02','ADS01');

INSERT INTO horarios (codigo, unidad, carrera, ciclo, turno, seccion, dia, hora_inicio, hora_fin, aula, docente, cupo_total) VALUES
('H0001','ADS01','CEI','C2','M','AB','LU','08:00:00','10:30:00','A-201','D001',30),
('H0002','ADS01','CEI','C2','M','AB','JU','08:00:00','10:30:00','A-201','D001',30),
('H0003','MAT01','CEI','C1','M','AB','MA','10:45:00','13:15:00','A-102','D002',42),
('H0004','COM01','CEI','C1','M','AB','MI','08:00:00','10:30:00','A-103',NULL,35),
('H0005','ING01','CEI','C1','M','AB','VI','14:00:00','16:00:00','A-104',NULL,30),
('H0006','CFD01','CEI','C1','M','AB','SA','08:00:00','10:00:00','Cancha',NULL,50),
('H0007','CON01','CON','C1','N','AB','LU','18:00:00','21:00:00','B-101','D002',40);

-- ---------- estudiantes (solo datos del rol; lo personal vive en personas) ----------
INSERT INTO estudiantes (codigo, persona_id, estado_civil, ocupacion, foto_estado) VALUES
('E0001',1,'Soltero(a)','Estudiante','Sin foto'),
('E0002',2,'Soltero(a)','Trabaja','Sin foto'),
('E0003',3,'Soltero(a)','Trabaja','Sin foto'),
('E0004',4,'Soltero(a)','Estudiante','Pendiente'),
('E0005',5,'Soltero(a)','Trabaja','Sin foto'),
('E0006',6,'Soltero(a)','Estudiante','Sin foto'),
('E0007',7,'Soltero(a)','Trabaja','Sin foto'),
('E0008',8,'Soltero(a)','Estudiante','Sin foto'),
('E0009',9,'Soltero(a)','Trabaja','Sin foto'),
('E0010',10,'Soltero(a)','Estudiante','Sin foto'),
('E0011',11,'Soltero(a)','Trabaja','Sin foto'),
('E0012',12,'Soltero(a)','Estudiante','Sin foto');

-- ---------- matrículas demo (3, flujo V2 completo) ----------
INSERT INTO matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha_conformidad, conformidad_cod, fecha, observaciones_cursos) VALUES
('MAT-2026I-001','2026-I','E0001','CEI','C1','M','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-11','U002','2026-03-11',''),
('MAT-2026I-002','2026-I','E0002','CON','C1','N','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-12','U002','2026-03-12',''),
('MAT-2026I-003','2026-I','E0003','CEI','C1','N','TM1','Ingresante','Matriculado','Matriculado',1,1,'2026-03-13','U002','2026-03-13','');

-- ---------- pagos demo (6) ----------
INSERT INTO pagos (codigo, estudiante, concepto, monto, fecha, semestre, tipo_pago, voucher_estado, motivo_rechazo, fecha_validacion, validado_cod, intentos) VALUES
('R0001','E0001','CP01',80.00,'2026-03-11','2026-I','TPM','Aprobado',NULL,'2026-03-11','U003',0),
('R0002','E0002','CP01',80.00,'2026-03-12','2026-I','TPM','Aprobado',NULL,'2026-03-12','U003',0),
('R0003','E0003','CP01',80.00,'2026-03-13','2026-I','TPM','Aprobado',NULL,'2026-03-13','U003',0),
('R0004','E0002','CP02',50.00,'2026-04-10','2026-I','MEN','Aprobado',NULL,'2026-04-10','U003',0),
('R0005','E0003','CP03',15.00,'2026-04-12','2026-I','TRA','Aprobado',NULL,'2026-04-12','U003',0),
('R0006','E0004','CP02',50.00,'2026-04-14','2026-I','MEN','Aprobado',NULL,'2026-04-14','U003',0);

-- ---------- trámites demo (5) ----------
INSERT INTO tramites (codigo, tipo_tramite, estudiante, semestre, fecha_solicitud, estado, datos, resolucion, fecha_resolucion) VALUES
('T0001','TT01','E0001','2026-I','2026-03-20','Listo para recojo','{"tipoEmision":"Nueva"}','Carné emitido. Recojar en Secretaría con DNI.','2026-03-22'),
('T0002','TT03','E0002','2026-I','2026-03-25','Aprobado','{"detalle":"Para trámite de transporte"}','Constancia generada.','2026-03-26'),
('T0003','TT02','E0003','2026-I','2026-04-02','Pendiente','{"turnoActual":"N","turnoDeseado":"M","carrera":"CEI","ciclo":"C1"}',NULL,NULL),
('T0004','TT04','E0004','2026-I','2026-04-05','En proceso','{"detalle":"Carné extraviado"}',NULL,NULL),
('T0005','TT01','E0005','2026-I','2026-04-08','Rechazado','{"tipoEmision":"Nueva"}','Sin matrícula vigente al momento de la solicitud.','2026-04-09');

INSERT INTO tramite_requisitos (tramite, requisito_cat, orden_cat, entregado, validado) VALUES
('T0001','TT01',1,1,1),('T0001','TT01',2,1,1),('T0001','TT01',3,1,1),
('T0002','TT03',1,1,1),
('T0003','TT02',1,0,0),('T0003','TT02',2,0,0),
('T0004','TT04',1,0,0),('T0004','TT04',2,0,0),
('T0005','TT01',1,0,0),('T0005','TT01',2,0,0),('T0005','TT01',3,0,0);

-- ---------- carné demo ----------
INSERT INTO carnes (codigo, tramite, estudiante, semestre, tipo_emision, fecha_emision, vigencia_hasta, estado) VALUES
('CMP-2026I-001','T0001','E0001','2026-I','Nueva','2026-03-22','2026-08-28','Emitido');

-- ---------- notas demo (récord 2025-II) ----------
INSERT INTO notas (codigo, estudiante, unidad, semestre, nota, estado, veces) VALUES
('N0001','E0001','MAT01','2025-II',16.00,'Aprobado',1),
('N0002','E0001','COM01','2025-II',15.00,'Aprobado',1),
('N0003','E0001','ING01','2025-II',14.00,'Aprobado',1),
('N0004','E0001','CFD01','2025-II',12.00,'Desaprobado',1),
('N0005','E0002','MAT01','2025-II',9.00,'Desaprobado',2),
('N0006','E0002','COM01','2025-II',14.00,'Aprobado',1),
('N0007','E0003','MAT01','2025-II',13.00,'Aprobado',1);

-- ---------- asistencias demo (2026-I) ----------
INSERT INTO asistencias (codigo, estudiante, unidad, semestre, fecha, estado) VALUES
('A0001','E0001','ADS01','2026-I','2026-03-09','Presente'),
('A0002','E0001','ADS01','2026-I','2026-03-12','Presente'),
('A0003','E0001','ADS01','2026-I','2026-03-16','Tardanza'),
('A0004','E0001','ADS01','2026-I','2026-03-19','Ausente'),
('A0005','E0001','ADS01','2026-I','2026-03-23','Presente'),
('A0006','E0002','ADS01','2026-I','2026-03-09','Presente'),
('A0007','E0002','ADS01','2026-I','2026-03-12','Ausente'),
('A0008','E0002','ADS01','2026-I','2026-03-16','Presente');

-- ---------- ventana de auto-asistencia (activa hoy para demo) ----------
INSERT INTO auto_asistencia_ventanas (codigo, unidad, turno, fecha, hora_inicio, hora_fin, activa, creado_por_cod) VALUES
('V0001','ADS01','M',CURDATE(),'00:00:00','23:59:59',1,'U005');

-- ---------- encuestas ----------
INSERT INTO encuestas (codigo, titulo, semestre, curso, docente, preguntas, activa) VALUES
('ENC01','Evaluación docente — Algorítmica y Estructura de Datos','2026-I','ADS01','D001',
'["Domina el tema que enseña","Explica con claridad","Cumple el horario de clases","Evalúa conforme a lo enseñado","Fomenta la participación"]',1);

-- ---------- evaluaciones (calendario) ----------
INSERT INTO evaluaciones (codigo, unidad, semestre, tipo, fecha, hora_inicio, hora_fin, peso, observaciones, creado_por_cod) VALUES
('EV0001','ADS01','2026-I','Parcial 1','2026-05-15','08:00:00','10:00:00',20.00,'Tema 1-4','U005'),
('EV0002','ADS01','2026-I','Parcial 2','2026-06-20','08:00:00','10:00:00',20.00,'Tema 5-8','U005'),
('EV0003','ADS01','2026-I','Examen Final','2026-07-15','08:00:00','11:00:00',30.00,'','U005'),
('EV0004','ADS01','2026-I','Proyecto Final','2026-07-10',NULL,NULL,30.00,'Entrega en grupo de 3','U005'),
('EV0005','COM01','2026-I','Parcial 1','2026-05-16','10:00:00','12:00:00',20.00,'','U005'),
('EV0006','COM01','2026-I','Parcial 2','2026-06-21','10:00:00','12:00:00',20.00,'','U005'),
('EV0007','COM01','2026-I','Examen Final','2026-07-16','10:00:00','13:00:00',30.00,'','U005'),
('EV0008','COM01','2026-I','Proyecto Final','2026-07-11',NULL,NULL,30.00,'Ensayo argumentativo','U005');

-- ---------- sílabos (PDFs demo, mismo contenido que semillas.js) ----------
INSERT INTO silabos (codigo, curso, semestre, nombre_archivo, subido_cod) VALUES
('SIL001','MAT01','2026-I','silabo_matematica_basica.pdf','U002'),
('SIL002','COM01','2026-I','silabo_comunicacion.pdf','U002');

-- blobs de los sílabos (PDF mínimo válido, idéntico al de semillas.js)
INSERT INTO archivos (entidad, registro, tipo_documento, mime, tamano, datos, subido_cod) VALUES
('silabos','SIL001','silabo','application/pdf', 478, FROM_BASE64('JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIDIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iaiAzIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqIDQgMCBvYmo8PC9MZW5ndGggOTA+PnN0cmVhbSBCVCAvRjEgMTQgVGYgNzIgNzIwIFRkIChTSUxBQk8gLSBNYXRlbWF0aWNhIEJhc2ljYSAtIElFU1RQIEFyZ2VudGluYSAtIDIwMjYtSSkgVGogRVQgZW5kc3RyZWFtIGVuZG9iaiA1IDAgb2JqPDwvVHlwZS9Gb250L1N1YnR5cGUvVHlwZTEvQmFzZUZvbnQvSGVsdmV0aWNhPj5lbmRvYmogdHJhaWxlcjw8L1Jvb3QgMSAwIFI+Pg=='),'U002'),
('silabos','SIL002','silabo','application/pdf', 476, FROM_BASE64('JVBERi0xLjQgMSAwIG9iajw8L1R5cGUvQ2F0YWxvZy9QYWdlcyAyIDAgUj4+ZW5kb2JqIDIgMCBvYmo8PC9UeXBlL1BhZ2VzL0tpZHNbMyAwIFJdL0NvdW50IDE+PmVuZG9iaiAzIDAgb2JqPDwvVHlwZS9QYWdlL1BhcmVudCAyIDAgUi9NZWRpYUJveFswIDAgNjEyIDc5Ml0vQ29udGVudHMgNCAwIFIvUmVzb3VyY2VzPDwvRm9udDw8L0YxIDUgMCBSPj4+Pj4+ZW5kb2JqIDQgMCBvYmo8PC9MZW5ndGggOTA+PnN0cmVhbSBCVCAvRjEgMTQgVGYgNzIgNzIwIFRkIChTSUxBQk8gLSBDb211bmljYWNpb24gLSBJRVNUUCBBcmdlbnRpbmEgLSAyMDI2LUkpIFRqIEVUIGVuZHN0cmVhbSBlbmRvYmogNSAwIG9iPC9UeXBlL0ZvbnQvU3VidHlwZS9UeXBlMS9CYXNlRm9udC9IZWx2ZXRpY2E+PmVuZG9iaiB0cmFpbGVyPDwvUm9vdCAxIDAgUj4+'),'U002');

-- ---------- cursos externos (8) ----------
INSERT INTO cursos_externos (codigo, nombre, entidad, url, categoria, duracion, certificado, activo) VALUES
('CE001','Portal de Capacitación Laboral (200+ cursos: Excel, Python, marketing, ofimática y más)','MTPE — Ministerio de Trabajo','https://capacitacionlaboral.trabajo.gob.pe/cursos/','Otro','Variada',1,1),
('CE002','Becas Grupo Romero — emprendimiento y empleabilidad','Fundación Romero','https://www.becasgruporomero.pe','Emprendimiento','Variada',1,1),
('CE003','Cursos MOOC del Estado (ENAP)','SERVIR — Plataforma del Estado Peruano','https://www.gob.pe/cursosmooc','Otro','4-8 sem',1,1),
('CE004','Formación digital de Google (ex Actívate)','Grow with Google','https://grow.google/intl/es_la/','Tecnología','Variada',1,1),
('CE005','Ciberseguridad, redes y programación','Cisco Networking Academy','https://www.netacad.com/es','Tecnología','15-30 h',1,1),
('CE006','IA, nube y datos (rutas con insignias)','Microsoft Learn','https://learn.microsoft.com/es-es/training/','Tecnología','Variada',1,1),
('CE007','Habilidades digitales y datos con credenciales','IBM SkillsBuild','https://skillsbuild.org/','Tecnología','Variada',1,1),
('CE008','Agregador de cursos, becas y voluntariados','Formate.pe','https://www.formate.pe/','Otro','Variada',1,1);

-- ---------- notificaciones demo ----------
INSERT INTO notificaciones (destinatario, tipo, mensaje, leida, email_simulado) VALUES
('E0001','Bienvenida','Bienvenido(a) al Portal de Matrícula Integrada. Su matrícula 2026-I está confirmada.',0,1),
('E0001','Carné listo','Su Carné de Medio Pasaje está listo para recojo en Secretaría.',0,1);

-- ---------- avisos de Secretaría demo (buzón) ----------
-- 1 a TODOS los roles (aviso general), 1 urgente a Docentes, 1 a Practicantes
INSERT INTO avisos (codigo, titulo, mensaje, categoria, rol_destino, vigencia_hasta, remitente_cod) VALUES
('AVI-0001','Inicio del semestre 2026-II','Las clases del semestre 2026-II inician el lunes 14 de septiembre. Los horarios ya están publicados en su portal.','Informativo',NULL,'2026-09-30','U002'),
('AVI-0002','Entrega de sílabos','Docentes: subir el sílabo de sus unidades didácticas en Recursos Académicos antes del viernes 18.','Urgente','Docente','2026-09-18','U002'),
('AVI-0003','Ventana de auto-asistencia','Practicantes: la marcación de asistencia está habilitada de 07:30 a 09:00. Las justificaciones se revisan los viernes.','Prácticas','Practicante',NULL,'U002');

INSERT INTO avisos_destinatarios (aviso, destinatario_cod, leida) VALUES
('AVI-0001','U001',0),('AVI-0001','U002',0),('AVI-0001','U003',0),('AVI-0001','U004',1),
('AVI-0001','U005',0),('AVI-0001','U006',0),('AVI-0001','U007',0),
('AVI-0002','U005',0),
('AVI-0003','U007',0);
UPDATE avisos_destinatarios SET leida_en = NOW() WHERE leida = 1;


-- ---------- bitácora inicial ----------
INSERT INTO bitacora (usuario, rol, accion, detalle) VALUES
('sistema','—','Instalación','Datos iniciales cargados (seed v2.1.0 — 3NF personas)');

-- ---------- secuencias de códigos (siguiente = max actual + 1) ----------
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('matriculas','MAT-',3,4),
('estudiantes','E',4,13),
('pagos','R',4,7),
('tramites','T',4,6),
('carnes','CMP-',3,2),
('notas','N',4,8),
('asistencias','A',4,9),
('horarios','H',4,8),
('docentes','D',3,3),
('encuestas','ENC',3,2),
('encuestasRespuestas','ER',3,1),
('evaluaciones','EV',4,9),
('silabos','SIL',3,3),
('certificadosExternos','CX',3,1),
('cursosExternos','CE',3,9),
('autoAsistenciaVentanas','V',4,2),
('personas','P',1,18),
('laboratorios','LB',1,4),
('equipos','EQ-',4,13),
('mantenimientos','MT-',4,3),
('practicantes','P',3,2),
('reservasEquipos','RES-',4,4),
('incidencias','INC-',4,4),
('proyectos','PRJ-',4,4),
('avisos','AVI-',4,4);

INSERT INTO meta (clave, valor) VALUES
('seed_version','2.1.0'),
('schema_version','2.0.0'),
('denormalizaciones_aceptadas','carnes.estudiante+semestre<-tramites | horarios.carrera+ciclo<-unidades_didacticas | asistencias.semestre<-dimension_corte | usuarios.nombre<-personas (lectura auth) | bitacora.usuario forense');
