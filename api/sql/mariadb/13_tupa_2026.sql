-- ============================================================================
-- 13_tupa_2026.sql — MariaDB/MySQL port (la app aún corre sobre MariaDB).
-- Equivalente funcional del archivo PostgreSQL (api/sql/13_tupa_2026.sql):
--   - WITHOUT ROWID n/a · ON CONFLICT → ON DUPLICATE KEY UPDATE
--   - BOOLEAN → TINYINT(1) · ADD COLUMN IF NOT EXISTS no existe → verificación por information_schema
--   - fecha_limite_tupa() → PROCEDURE que calcula días hábiles
-- Aplicar: mariadb -u root gestion_estudiantes < api/sql/mariadb/13_tupa_2026.sql
-- ============================================================================

-- ===========================================================================
-- F1. CARRERAS
-- ===========================================================================

-- 1.1) columnas nuevas (idempotente por information_schema)
SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'carreras' AND column_name = 'admite_ingreso');
SET @sql := IF(@col = 0, 'ALTER TABLE carreras ADD COLUMN admite_ingreso TINYINT(1) NOT NULL DEFAULT 1',
               'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'carreras' AND column_name = 'carrera_predecesora');
SET @sql := IF(@col = 0, 'ALTER TABLE carreras ADD COLUMN carrera_predecesora VARCHAR(10) NULL',
               'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @idx := (SELECT COUNT(*) FROM information_schema.statistics
              WHERE table_schema = DATABASE() AND table_name = 'carreras' AND index_name = 'idx_carreras_admite');
SET @sql := IF(@idx = 0, 'ALTER TABLE carreras ADD INDEX idx_carreras_admite (admite_ingreso)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 1.2) carreras de la malla NUEVA (PEI 2026-2031)
INSERT INTO carreras (codigo, nombre, descripcion, admite_ingreso, carrera_predecesora) VALUES
  ('DSI','Desarrollo de Sistemas de Información','Programa de estudios vigente según PEI 2026-2031 (ex Computación e Informática)',1,'CEI'),
  ('GA','Gestión Administrativa','Programa de estudios vigente según PEI 2026-2031 (ex Administración de Empresas)',1,'ADM')
ON DUPLICATE KEY UPDATE nombre=VALUES(nombre), descripcion=VALUES(descripcion),
  admite_ingreso=VALUES(admite_ingreso), carrera_predecesora=VALUES(carrera_predecesora);

-- 1.3) la malla antigua sigue (alumnos activos/historial) pero sin nuevo ingreso
UPDATE carreras SET admite_ingreso = 0 WHERE codigo IN ('CEI','ADM');
UPDATE carreras SET admite_ingreso = 1 WHERE codigo = 'CON';

-- 1.4) unidades didácticas: tipo_ud (RI Art. 79)
SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'unidades_didacticas' AND column_name = 'tipo_ud');
SET @sql := IF(@col = 0, "ALTER TABLE unidades_didacticas ADD COLUMN tipo_ud VARCHAR(25) NOT NULL DEFAULT 'Técnico Profesional'",
               'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- (sin CHECK nombrado: MariaDB 10.2+ soporta CHECK pero no IF NOT EXISTS en constraints;
--  el dominio lo valida el handler/Validador)

UPDATE unidades_didacticas SET tipo_ud = 'Transversal' WHERE codigo IN ('COM01','MAT01','ING01','CFD01');
UPDATE unidades_didacticas SET tipo_ud = 'Técnico Profesional' WHERE codigo IN ('ADS01','PR02','CON01');

-- 1.5) MALLA PROVISIONAL DSI/GA (NO viene en los documentos oficiales — marcada
--      para confirmación contra el plan de estudios de cada programa)
INSERT INTO unidades_didacticas (codigo, nombre, carrera, ciclo, creditos, tipo_ud, estado) VALUES
  ('DSI01','Fundamentos de Programación','DSI','C1',4,'Técnico Profesional','Activo'),
  ('DSI02','Bases de Datos Relacionales','DSI','C2',4,'Técnico Profesional','Activo'),
  ('DSI03','Desarrollo Web Full Stack','DSI','C3',4,'Técnico Profesional','Activo'),
  ('DSI04','Desarrollo de Aplicaciones Móviles','DSI','C4',4,'Técnico Profesional','Activo'),
  ('DSI05','Ciberseguridad y Redes','DSI','C5',4,'Técnico Profesional','Activo'),
  ('DSI06','Proyecto de Investigación Aplicada','DSI','C6',4,'Técnico Profesional','Activo'),
  ('GA01','Gestión Empresarial','GA','C1',4,'Técnico Profesional','Activo'),
  ('GA02','Logística Integral','GA','C2',4,'Técnico Profesional','Activo'),
  ('GA03','Gestión de Recursos Humanos','GA','C3',4,'Técnico Profesional','Activo'),
  ('GA04','Analítica de Datos para la Gestión','GA','C4',4,'Técnico Profesional','Activo'),
  ('GA05','Transformación Digital Organizacional','GA','C5',4,'Técnico Profesional','Activo'),
  ('GA06','Proyecto de Emprendimiento','GA','C6',4,'Técnico Profesional','Activo')
ON DUPLICATE KEY UPDATE nombre=VALUES(nombre), carrera=VALUES(carrera), ciclo=VALUES(ciclo),
  creditos=VALUES(creditos), tipo_ud=VALUES(tipo_ud), estado=VALUES(estado);

-- 1.6) turnos reales (RI Art. 101) — códigos M/N intactos
UPDATE turnos SET nombre = 'Diurno',   horario = '08:10 - 14:10' WHERE codigo = 'M';
UPDATE turnos SET nombre = 'Nocturno', horario = '16:30 - 22:30' WHERE codigo = 'N';

-- 1.7) vacantes 2026-I para carreras nuevas
INSERT INTO vacantes (codigo, semestre, carrera, turno, total) VALUES
  ('2026-I-DSI-M','2026-I','DSI','M',24),
  ('2026-I-DSI-N','2026-I','DSI','N',24),
  ('2026-I-GA-M','2026-I','GA','M',24),
  ('2026-I-GA-N','2026-I','GA','N',24)
ON DUPLICATE KEY UPDATE total=VALUES(total);

-- ===========================================================================
-- F2. TUPA 2026
-- ===========================================================================

-- 2.1) tipos_tramite: columnas TUPA
ALTER TABLE tipos_tramite
  MODIFY tipo VARCHAR(120) NOT NULL;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'codigo_tupa');
SET @sql := IF(@col = 0, 'ALTER TABLE tipos_tramite ADD COLUMN codigo_tupa VARCHAR(10) NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'categoria');
SET @sql := IF(@col = 0, "ALTER TABLE tipos_tramite ADD COLUMN categoria VARCHAR(40) NOT NULL DEFAULT 'Otros'", 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'plazo_dias');
SET @sql := IF(@col = 0, 'ALTER TABLE tipos_tramite ADD COLUMN plazo_dias INT NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'calificacion');
SET @sql := IF(@col = 0, "ALTER TABLE tipos_tramite ADD COLUMN calificacion VARCHAR(30) NOT NULL DEFAULT 'Evaluación Previa'", 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'autoridad');
SET @sql := IF(@col = 0, "ALTER TABLE tipos_tramite ADD COLUMN autoridad VARCHAR(40) NOT NULL DEFAULT 'Secretaría Académica'", 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'aplica_a');
SET @sql := IF(@col = 0, "ALTER TABLE tipos_tramite ADD COLUMN aplica_a VARCHAR(20) NOT NULL DEFAULT 'Estudiante'", 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'concepto_pago');
SET @sql := IF(@col = 0, 'ALTER TABLE tipos_tramite ADD COLUMN concepto_pago VARCHAR(10) NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tipos_tramite' AND column_name = 'activo');
SET @sql := IF(@col = 0, 'ALTER TABLE tipos_tramite ADD COLUMN activo TINYINT(1) NOT NULL DEFAULT 1', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 2.2) conceptos_pago reales del TUPA
SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'conceptos_pago' AND column_name = 'activo');
SET @sql := IF(@col = 0, 'ALTER TABLE conceptos_pago ADD COLUMN activo TINYINT(1) NOT NULL DEFAULT 1', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

UPDATE conceptos_pago SET nombre='Derecho de matrícula ingresante', monto=200.00, tipo_pago='TPM', activo=1 WHERE codigo='CP01';
UPDATE conceptos_pago SET activo=0 WHERE codigo='CP02';
UPDATE conceptos_pago SET monto=30.00, activo=1 WHERE codigo='CP03';
UPDATE conceptos_pago SET monto=15.00, activo=1 WHERE codigo='CP04';
UPDATE conceptos_pago SET monto=20.00, activo=1 WHERE codigo='CP05';

INSERT INTO conceptos_pago (codigo, nombre, monto, tipo_pago, activo) VALUES
  ('CT01','Carpeta de postulante (prospecto)','20.00','TRA',1),
  ('CT02','Examen de admisión ordinario','130.00','TRA',1),
  ('CT03','Examen de admisión exonerados/traslado','130.00','TRA',1),
  ('CT04','Traslado interno (de carrera)','200.00','TRA',1),
  ('CT05','Traslado interno (cambio de turno)','120.00','TRA',1),
  ('CT06','Traslado externo','250.00','TRA',1),
  ('CT07','Matrícula ingresante','200.00','TRA',1),
  ('CT08','Matrícula traslado externo e interno','100.00','TRA',1),
  ('CT09','Ratificación de matrícula','200.00','TRA',1),
  ('CT10','Fraccionamiento de matrícula','100.00','TRA',1),
  ('CT11','Ratificación media beca 50% (rendimiento)','100.00','TRA',1),
  ('CT12','Ratificación media beca 50% (trabajador/familiar)','100.00','TRA',1),
  ('CT13','Reserva de matrícula','30.00','TRA',1),
  ('CT14','Derecho de convalidación de estudios','100.00','TRA',1),
  ('CT15','Repitencia de unidad didáctica (estudiante)','50.00','TRA',1),
  ('CT16','Repitencia de unidad didáctica (egresado)','70.00','TRA',1),
  ('CT17','Repitencia de módulo','200.00','TRA',1),
  ('CT18','Reingreso','50.00','TRA',1),
  ('CT19','Evaluación extraordinaria','25.00','TRA',1),
  ('CT20','Reporte record de notas (hasta 1998)','60.00','TRA',1),
  ('CT21','Reporte record de notas (desde 1999)','60.00','TRA',1),
  ('CT22','Constancia de ingreso','20.00','TRA',1),
  ('CT23','Constancia de estudios (hasta 1998)','60.00','TRA',1),
  ('CT24','Constancia de estudios (desde 1999)','60.00','TRA',1),
  ('CT25','Constancia de primera matrícula','30.00','TRA',1),
  ('CT26','Constancia de egresado','60.00','TRA',1),
  ('CT27','Constancia de título en trámite','60.00','TRA',1),
  ('CT28','Constancia de tercio superior o conducta','30.00','TRA',1),
  ('CT29','Carta de presentación','15.00','TRA',1),
  ('CT30','Certificado de estudios (6 semestres) 2ª o más veces','180.00','TRA',1),
  ('CT31','Formato de certificado de estudios','15.00','TRA',1),
  ('CT32','Certificado de estudios (1 semestre)','30.00','TRA',1),
  ('CT33','Carpeta de prácticas preprofesionales','30.00','TRA',1),
  ('CT34','Constancia de prácticas preprofesionales por módulo','30.00','TRA',1),
  ('CT35','Certificado por módulo','50.00','TRA',1),
  ('CT36','Certificado por 3 módulos','120.00','TRA',1),
  ('CT37','Carpeta de titulación (egresados del instituto)','50.00','TRA',1),
  ('CT38','Carpeta de titulación (egresados de otros institutos)','70.00','TRA',1),
  ('CT39','Examen de suficiencia de inglés','100.00','TRA',1),
  ('CT40','Titulación egresados del instituto (derecho de examen)','150.00','TRA',1),
  ('CT41','Titulación egresados de otros institutos','250.00','TRA',1),
  ('CT42','Expedición de título profesional','250.00','TRA',1),
  ('CT43','Expedición de título (egresados de otros institutos)','300.00','TRA',1),
  ('CT44','Duplicado de título profesional técnico','250.00','TRA',1),
  ('CT45','Diploma de egresado','50.00','TRA',1),
  ('CT46','Sílabos (egresado del instituto)','50.00','TRA',1),
  ('CT47','Sílabos (egresado de otro instituto)','60.00','TRA',1),
  ('CT48','Duplicado de recibo caja','15.00','TRA',1),
  ('CT49','Duplicado de boleta de notas','15.00','TRA',1),
  ('CT50','Rectificación de nombre y apellido','30.00','TRA',1),
  ('CT51','Fedateo de documentos','0.00','TRA',1),
  ('CT52','Copia simple de documento por hoja','0.00','TRA',1),
  ('CT53','Venta de bases para licitación','60.00','TRA',1)
ON DUPLICATE KEY UPDATE nombre=VALUES(nombre), monto=VALUES(monto),
  tipo_pago=VALUES(tipo_pago), activo=VALUES(activo);

-- 2.3) TUPA 2026: ~56 procedimientos con ficha completa
INSERT INTO tipos_tramite
  (codigo, tipo, orden, codigo_tupa, categoria, plazo_dias, calificacion, autoridad, aplica_a, concepto_pago, activo)
VALUES
  ('TA01','Carpeta de postulante (prospecto) — inscripción al examen',  10,'1.1','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT01',1),
  ('TA02','Examen de admisión — modalidad ordinario',                  11,'2.1','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT02',1),
  ('TA03','Examen de admisión — modalidad exonerados / traslado',      12,'2.2','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT03',1),
  ('TA04','Traslado interno (de una carrera a otra)',                  13,'3.1','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT04',1),
  ('TA05','Traslado interno (cambio de turno)',                        14,'3.2','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT05',1),
  ('TA06','Traslado externo',                                           15,'3.3','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT06',1),
  ('TA07','Matrícula ingresante',                                       16,'4.1','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT07',1),
  ('TA08','Matrícula traslado externo e interno',                       17,'4.2','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT08',1),
  ('TA09','Ratificación de matrícula',                                  18,'4.3','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT09',1),
  ('TA10','Fraccionamiento de matrícula (ingresantes)',                19,'4.4','Matrícula',1,'Previa Solicitud','Tesorería','Estudiante','CT10',1),
  ('TA11','Fraccionamiento de matrícula (alumnos regulares)',           20,'4.5','Matrícula',1,'Previa Solicitud','Tesorería','Estudiante','CT10',1),
  ('TA12','Ratificación media beca 50% por rendimiento académico',     21,'4.6','Matrícula',NULL,'Resolución Administrativa','Dirección','Estudiante','CT11',1),
  ('TA13','Ratificación media beca 50% por trabajador o familiar',     22,'4.7','Matrícula',NULL,'Resolución Administrativa','Dirección','Estudiante','CT12',1),
  ('TA14','Reserva de matrícula',                                       23,'4.8','Matrícula',5,'Previa Evaluación','Secretaría Académica','Estudiante','CT13',1),
  ('TA15','Convalidación de estudios',                                  24,'7.1','Convalidación',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT14',1),
  ('TA16','Repitencia de unidad didáctica (estudiante)',                25,'8.1','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Estudiante','CT15',1),
  ('TA17','Repitencia de unidad didáctica (egresado)',                  26,'8.2','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Egresado','CT16',1),
  ('TA18','Repitencia de módulo',                                       27,'8.3','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Estudiante','CT17',1),
  ('TA19','Reingreso',                                                  28,'8.4','Repitencia y Reingreso',NULL,'Previa Evaluación','Secretaría Académica','Estudiante','CT18',1),
  ('TA20','Evaluación extraordinaria',                                  29,'9.1','Evaluación',15,'Previa Evaluación','Secretaría Académica / Unidad Académica','Estudiante','CT19',1),
  ('TA21','Reporte record de notas (hasta 1998)',                      30,'10.1','Constancias',10,'Previa Evaluación','Secretaría Académica','Egresado','CT20',1),
  ('TA22','Reporte record de notas (desde 1999)',                       31,'10.2','Constancias',10,'Previa Evaluación','Secretaría Académica','Egresado','CT21',1),
  ('TA23','Constancia de ingreso',                                      32,'11.1','Constancias',15,'Previa Verificación','Unidad Administrativa','Egresado','CT22',1),
  ('TA24','Constancia de estudios (hasta 1998)',                       33,'11.2','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT23',1),
  ('TA25','Constancia de estudios (desde 1999)',                       34,'11.3','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT24',1),
  ('TA26','Constancia de primera matrícula',                            35,'11.4','Constancias',15,'Previa Verificación','Secretaría Académica','Estudiante','CT25',1),
  ('TA27','Constancia de egresado',                                     36,'11.5','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT26',1),
  ('TA28','Constancia de título en trámite',                            37,'11.7','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT27',1),
  ('TA29','Constancia de tercio superior o conducta',                  38,'11.8','Constancias',15,'Previa Verificación','Secretaría Académica','Estudiante','CT28',1),
  ('TA30','Carta de presentación',                                      39,'11.9','Constancias',10,'Previa Verificación','Secretaría Académica','Estudiante','CT29',1),
  ('TA31','Certificado de estudios (6 semestres) — primera vez',       40,'12.1','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado',NULL,1),
  ('TA32','Formato de certificado de estudios',                         41,'12.2','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT31',1),
  ('TA33','Certificado de estudios + formato (2ª o más veces)',       42,'12.3','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT30',1),
  ('TA34','Certificado de estudios (por 1 semestre)',                   43,'12.4','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT32',1),
  ('TA35','Carpeta de prácticas preprofesionales',                      44,'13.1','Prácticas',1,'Aprobación Automática','Tesorería','Estudiante','CT33',1),
  ('TA36','Constancia de prácticas preprofesionales por módulo',        45,'13.2','Prácticas',10,'Previa Verificación','Coordinador Académico','Estudiante','CT34',1),
  ('TA37','Certificado por módulo',                                     46,'13.3','Certificados',30,'Previa Verificación','Secretaría Académica / Unidad Académica','Estudiante','CT35',1),
  ('TA38','Certificado por 3 módulos',                                  47,'13.4','Certificados',30,'Previa Evaluación','Secretaría Académica / Unidad Académica','Egresado','CT36',1),
  ('TA39','Carpeta de titulación (egresados del instituto)',            48,'14.1','Titulación',1,'Aprobación Automática','Tesorería','Egresado','CT37',1),
  ('TA40','Carpeta de titulación (egresados de otros institutos)',      49,'14.2','Titulación',1,'Aprobación Automática','Tesorería','Egresado','CT38',1),
  ('TA41','Examen de suficiencia de inglés',                            50,'15.1','Titulación',NULL,'Previa Verificación','Secretaría Académica / Unidad Académica','Egresado','CT39',1),
  ('TA42','Titulación de egresados del instituto',                      51,'16.1','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT40',1),
  ('TA43','Titulación de egresados de otros institutos',                52,'16.2','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT41',1),
  ('TA44','Pago por expedición de título',                              53,'17.1','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT42',1),
  ('TA45','Expedición de título para egresados de otros institutos',    54,'17.2','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT43',1),
  ('TA46','Duplicado de título técnico profesional',                    55,'18.1','Duplicados',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT44',1),
  ('TA47','Diploma de egresado',                                        56,'19.1','Duplicados',15,'Previa Evaluación','Secretaría Académica','Egresado','CT45',1),
  ('TA48','Sílabos (egresado del instituto)',                           57,'19.2','Duplicados',7,'Aprobación Automática','Tesorería','Egresado','CT46',1),
  ('TA49','Sílabos (egresado de otro instituto)',                       58,'19.3','Duplicados',7,'Aprobación Automática','Tesorería','Público','CT47',1),
  ('TA50','Duplicado de recibo caja',                                   59,'20.1','Duplicados',2,'Aprobación Automática','Tesorería','Estudiante','CT48',1),
  ('TA51','Duplicado de boleta de notas',                               60,'20.2','Duplicados',2,'Aprobación Automática','Secretaría Académica','Estudiante','CT49',1),
  ('TA52','Fedateo de documentos',                                      61,'21.1','Otros',5,'Aprobación Automática','Secretaría Académica','Público','CT51',1),
  ('TA53','Rectificación de nombre y apellido',                        62,'21.2','Otros',5,'Aprobación Automática','Secretaría General','Estudiante','CT50',1),
  ('TA54','Copia simple de documento (por hoja)',                      63,'22.1','Otros',1,'Previa Verificación','Dirección','Público','CT52',1),
  ('TA55','Venta de bases para licitación',                             64,'23.1','Otros',1,'Previa Verificación','Dirección','Público','CT53',1)
ON DUPLICATE KEY UPDATE tipo=VALUES(tipo), orden=VALUES(orden), codigo_tupa=VALUES(codigo_tupa),
  categoria=VALUES(categoria), plazo_dias=VALUES(plazo_dias), calificacion=VALUES(calificacion),
  autoridad=VALUES(autoridad), aplica_a=VALUES(aplica_a), concepto_pago=VALUES(concepto_pago), activo=VALUES(activo);

-- 2.4) tipos internos
UPDATE tipos_tramite SET categoria='Otros', aplica_a='Estudiante', activo=1,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica' WHERE codigo='TT01';
UPDATE tipos_tramite SET categoria='Traslados', codigo_tupa='3.2', plazo_dias=NULL,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica',
       aplica_a='Estudiante', concepto_pago='CT05', activo=1 WHERE codigo='TT02';
UPDATE tipos_tramite SET categoria='Constancias', aplica_a='Estudiante', activo=1,
       calificacion='Previa Verificación', autoridad='Secretaría Académica' WHERE codigo='TT03';
UPDATE tipos_tramite SET categoria='Duplicados', aplica_a='Estudiante', activo=1,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica' WHERE codigo='TT04';

-- 2.5) requisitos TUPA (estudiantes)
DELETE FROM requisitos_tipos_tramite WHERE tipo_tramite LIKE 'TA%';
INSERT INTO requisitos_tipos_tramite (tipo_tramite, orden, requisito) VALUES
  ('TA05',1,'Solicitud dirigida al Director General'),
  ('TA05',2,'Copia de boleta de notas'),
  ('TA05',3,'Documento sustentatorio para cambio de turno'),
  ('TA05',4,'Recibo de pago (previa aceptación)'),
  ('TA14',1,'Declaración jurada'),
  ('TA14',2,'Recibo de pago'),
  ('TA15',1,'Solicitud dirigida al Director General'),
  ('TA15',2,'Certificados de estudios original'),
  ('TA15',3,'Recibos originales'),
  ('TA15',4,'Recibo de pago'),
  ('TA16',1,'Previa verificación de horarios (sábana)'),
  ('TA16',2,'Boleta de notas'),
  ('TA19',1,'Solicitud dirigida al Director General'),
  ('TA19',2,'Copia de boleta de notas'),
  ('TA19',3,'Recibo de pago (previa aceptación)'),
  ('TA23',1,'Verificación de ingreso en el listado oficial de admisión'),
  ('TA23',2,'Recibo de pago'),
  ('TA27',1,'Solicitud dirigida al Director General'),
  ('TA27',2,'02 fotos tamaño carné'),
  ('TA27',3,'Recibo de pago'),
  ('TA27',4,'No debe tener ninguna UD desaprobada'),
  ('TA29',1,'Solicitud dirigida al Director General'),
  ('TA29',2,'Recibo de pago'),
  ('TA29',3,'01 foto tamaño carné'),
  ('TA29',4,'Debe estar dentro de los 10 primeros del aula'),
  ('TA30',1,'Solicitud dirigida al Director General'),
  ('TA30',2,'Recibo de pago'),
  ('TA31',1,'Solicitud dirigida al Director General (vestimenta formal)'),
  ('TA31',2,'01 foto tamaño carné (vestimenta formal)'),
  ('TA31',3,'Recibo de pago por el formato'),
  ('TA33',1,'Solicitud dirigida al Director General'),
  ('TA33',2,'01 foto tamaño carné (vestimenta formal)'),
  ('TA33',3,'Recibo de pago');

-- ===========================================================================
-- F3. REGLAS RI
-- ===========================================================================

-- 3.1) notas: Aprobado ⇒ nota ≥ 13 (RI Art. 83); veces 1..3 (Art. 27)
SET @chk := (SELECT COUNT(*) FROM information_schema.table_constraints
             WHERE table_schema = DATABASE() AND table_name = 'notas'
               AND constraint_name = 'chk_notas_aprobado');
SET @sql := IF(@chk = 0, "ALTER TABLE notas ADD CONSTRAINT chk_notas_aprobado CHECK (estado <> 'Aprobado' OR nota >= 13)", 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @chk := (SELECT COUNT(*) FROM information_schema.table_constraints
             WHERE table_schema = DATABASE() AND table_name = 'notas'
               AND constraint_name = 'chk_notas_veces_tupa');
SET @sql := IF(@chk = 0, 'ALTER TABLE notas ADD CONSTRAINT chk_notas_veces_tupa CHECK (veces >= 1 AND veces <= 3)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 3.2) TM6 Reserva (TUPA 4.8)
INSERT INTO tipos_matricula (codigo, nombre, recargo) VALUES ('TM6','Reserva',0)
ON DUPLICATE KEY UPDATE nombre=VALUES(nombre), recargo=VALUES(recargo);

-- 3.3) TOPE 24 CRÉDITOS (RI Art. 26) — trigger sobre matricula_cursos
DELIMITER //
DROP PROCEDURE IF EXISTS validar_creditos//
CREATE PROCEDURE validar_creditos(IN p_matricula VARCHAR(20))
BEGIN
  DECLARE v_total INT;
  SELECT COALESCE(SUM(ud.creditos),0) INTO v_total
    FROM matricula_cursos mc
    JOIN unidades_didacticas ud ON ud.codigo = mc.unidad
   WHERE mc.matricula = p_matricula;
  IF v_total > 24 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT =
      'La matrícula supera el tope de 24 créditos por periodo académico (RI Art. 26)';
  END IF;
END//

DROP TRIGGER IF EXISTS trg_creditos_matricula//
CREATE TRIGGER trg_creditos_matricula AFTER INSERT ON matricula_cursos
FOR EACH ROW CALL validar_creditos(NEW.matricula)//
DELIMITER ;

-- ===========================================================================
-- F4a. FERIADOS + FECHA LÍMITE
-- ===========================================================================

CREATE TABLE IF NOT EXISTS feriados (
  fecha        DATE PRIMARY KEY,
  descripcion  VARCHAR(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO feriados (fecha, descripcion) VALUES
  ('2026-01-01','Año Nuevo'),
  ('2026-05-01','Día del Trabajo'),
  ('2026-06-29','San Pedro y San Pablo'),
  ('2026-07-28','Fiestas Patrias (28 jul)'),
  ('2026-07-29','Fiestas Patrias (29 jul)'),
  ('2026-08-30','Santa Rosa de Lima'),
  ('2026-10-08','Combate de Angamos'),
  ('2026-11-01','Todos los Santos'),
  ('2026-12-08','Inmaculada Concepción'),
  ('2026-12-25','Navidad')
ON DUPLICATE KEY UPDATE descripcion=VALUES(descripcion);

-- 4.1) tramites.fecha_limite
SET @col := (SELECT COUNT(*) FROM information_schema.columns
              WHERE table_schema = DATABASE() AND table_name = 'tramites' AND column_name = 'fecha_limite');
SET @sql := IF(@col = 0, 'ALTER TABLE tramites ADD COLUMN fecha_limite DATE NULL', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;
SET @idx := (SELECT COUNT(*) FROM information_schema.statistics
              WHERE table_schema = DATABASE() AND table_name = 'tramites' AND index_name = 'idx_tramites_fecha_limite');
SET @sql := IF(@idx = 0, 'ALTER TABLE tramites ADD INDEX idx_tramites_fecha_limite (fecha_limite)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- función días hábiles como PROCEDURE (MariaDB no tiene funciones con loop libre
-- en SQL puro; el handler de PHP calcula al crear y este PROCEDURE sirve para backfill)
DELIMITER //
DROP PROCEDURE IF EXISTS fecha_limite_tupa//
CREATE PROCEDURE fecha_limite_tupa(IN p_inicio DATE, IN p_dias INT, OUT p_resultado DATE)
BEGIN
  DECLARE d DATE DEFAULT p_inicio;
  DECLARE n INT DEFAULT 0;
  IF p_dias IS NULL THEN SET p_resultado = NULL;
  ELSE
    WHILE n < p_dias DO
      SET d = d + INTERVAL 1 DAY;
      IF WEEKDAY(d) < 5 AND NOT EXISTS (SELECT 1 FROM feriados f WHERE f.fecha = d) THEN
        SET n = n + 1;
      END IF;
    END WHILE;
    SET p_resultado = d;
  END IF;
END//
DELIMITER ;

-- backfill de trámites existentes (solo tipos con plazo)
DELIMITER //
DROP PROCEDURE IF EXISTS backfill_fecha_limite//
CREATE PROCEDURE backfill_fecha_limite()
BEGIN
  DECLARE done INT DEFAULT 0;
  DECLARE v_cod, v_tt VARCHAR(20);
  DECLARE v_fecha DATE;
  DECLARE v_dias INT;
  DECLARE cur CURSOR FOR
    SELECT t.codigo, t.tipo_tramite, t.fecha_solicitud, tt.plazo_dias
      FROM tramites t JOIN tipos_tramite tt ON tt.codigo = t.tipo_tramite
     WHERE tt.plazo_dias IS NOT NULL AND t.fecha_limite IS NULL;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;
  OPEN cur;
  loop_cur: LOOP
    FETCH cur INTO v_cod, v_tt, v_fecha, v_dias;
    IF done THEN LEAVE loop_cur; END IF;
    CALL fecha_limite_tupa(v_fecha, v_dias, @lim);
    UPDATE tramites SET fecha_limite = @lim WHERE codigo = v_cod;
  END LOOP loop_cur;
  CLOSE cur;
END//
DELIMITER ;
CALL backfill_fecha_limite();
DROP PROCEDURE IF EXISTS backfill_fecha_limite;
