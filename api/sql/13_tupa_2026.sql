-- ============================================================================
-- 13_tupa_2026.sql — ALINEACIÓN A DOCUMENTACIÓN OFICIAL (PostgreSQL, 2026-09-14)
-- Fuentes: TUPA 2026 (RD 107-V-DIR-2025, Anexo 01) · PEI 2026-2031
-- (RD 007-V-DIR-2026) · Reglamento Institucional (RD 030-2024 + RD 005-2025)
-- · Políticas de Calidad v1 (2025).
--
-- F1: carreras DSI/GA (malla vigente, PEI 1.4) + admite_ingreso (CEI/ADM
--     dejan de admitir, siguen para ratificación) + tipo_ud (RI Art. 79)
--     + turnos reales (RI Art. 101) + vacantes DSI/GA.
-- F2: TUPA 2026 COMPLETO en tipos_tramite (código TUPA, categoría, plazo,
--     calificación, autoridad, aplica_a, precio por FK a conceptos_pago).
-- F3: reglas RI como constraints: Aprobado⇒nota≥13 (Art. 83), veces 1..3
--     (Art. 27 máx 2 repitencias), tope 24 créditos (Art. 26, trigger),
--     TM6 Reserva (TUPA 4.8) + estado 'Reservada' ya existente.
-- F4a: tabla feriados + tramites.fecha_limite (plazo TUPA en días hábiles).
--
-- Aplicar: psql -U postgres -d "IstArgentina" -f api/sql/13_tupa_2026.sql
-- Re-ejecutable: sí (todo con IF EXISTS/IF NOT EXISTS o upserts).
-- Reversa: api/sql/migraciones/2026-09-14_tupa_2026_reversa.sql
-- ============================================================================

BEGIN;

-- ===========================================================================
-- F1. CARRERAS: malla vigente del PEI + vigencia de admisión
-- ===========================================================================

-- 1.1) columnas nuevas
ALTER TABLE carreras
  ADD COLUMN IF NOT EXISTS admite_ingreso BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS carrera_predecesora VARCHAR(10);

-- FK suave (predecesora → carreras); NO se añade FK dura para permitir
-- el orden de carga en instalaciones nuevas (el CHECK de existencia lo
-- garantiza el handler de catálogo).
CREATE INDEX IF NOT EXISTS idx_carreras_admite ON carreras (admite_ingreso);

-- 1.2) las DOS carreras de la malla NUEVA (PEI 2026-2031, sección 1.4:
--      "Computación e Informática y Administración de Empresas fueron
--      actualizados a las denominaciones vigentes")
INSERT INTO carreras (codigo, nombre, descripcion, admite_ingreso, carrera_predecesora)
VALUES
  ('DSI', 'Desarrollo de Sistemas de Información',
   'Programa de estudios vigente según PEI 2026-2031 (ex Computación e Informática)',
   true, 'CEI'),
  ('GA',  'Gestión Administrativa',
   'Programa de estudios vigente según PEI 2026-2031 (ex Administración de Empresas)',
   true, 'ADM')
ON CONFLICT (codigo) DO UPDATE
  SET nombre = EXCLUDED.nombre, descripcion = EXCLUDED.descripcion,
      admite_ingreso = EXCLUDED.admite_ingreso,
      carrera_predecesora = EXCLUDED.carrera_predecesora;

-- 1.3) la malla ANTIGUA sigue existiendo (alumnos activos, historial,
--      expedientes de egresados) pero YA NO admite ingreso (tu decisión)
UPDATE carreras SET admite_ingreso = false WHERE codigo IN ('CEI', 'ADM');
UPDATE carreras SET admite_ingreso = true  WHERE codigo = 'CON';  -- Contabilidad intacta

-- 1.4) unidades didácticas: clasificación de la malla (RI Art. 79:
--      módulos transversales + técnico profesionales)
ALTER TABLE unidades_didacticas
  ADD COLUMN IF NOT EXISTS tipo_ud VARCHAR(25) DEFAULT 'Técnico Profesional';

DO $$ BEGIN
  ALTER TABLE unidades_didacticas
    ADD CONSTRAINT chk_ud_tipo CHECK (tipo_ud IN ('Transversal','Técnico Profesional'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- clasificación de las UD existentes (RI Art. 30: transversales =
-- Comunicación, Sociedad y Economía, Matemática, Investigación, Actividades, OBE)
UPDATE unidades_didacticas SET tipo_ud = 'Transversal'
 WHERE codigo IN ('COM01','MAT01','ING01','CFD01');   -- comunic., matem., inglés, cultura física
UPDATE unidades_didacticas SET tipo_ud = 'Técnico Profesional'
 WHERE codigo IN ('ADS01','PR02','CON01');

-- 1.5) MALLA PROVISIONAL DSI/GA — NO viene en los 4 documentos oficiales.
--      Semilla mínima y marcada para que el flujo demo (matrícula → notas →
--      detección de egresados) funcione de punta a punta. Pendiente de
--      confirmación contra el plan de estudios oficial de cada programa.
INSERT INTO unidades_didacticas (codigo, nombre, carrera, ciclo, creditos, tipo_ud, estado)
VALUES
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
ON CONFLICT (codigo) DO UPDATE
  SET nombre = EXCLUDED.nombre, carrera = EXCLUDED.carrera, ciclo = EXCLUDED.ciclo,
      creditos = EXCLUDED.creditos, tipo_ud = EXCLUDED.tipo_ud, estado = EXCLUDED.estado;

-- 1.6) turnos con los nombres/horarios REALES del RI (Art. 101):
--      Diurno 8:10–14:10 / Nocturno 16:30–22:30 (códigos M/N intactos por FKs)
UPDATE turnos SET nombre = 'Diurno',   horario = '08:10 - 14:10' WHERE codigo = 'M';
UPDATE turnos SET nombre = 'Nocturno', horario = '16:30 - 22:30' WHERE codigo = 'N';

-- 1.7) vacantes 2026-I para las carreras nuevas (PEI 1.4: DSI 16 secciones,
--      CON 36, GA 18 → proporción por turno según secciones diurno/nocturno)
INSERT INTO vacantes (codigo, semestre, carrera, turno, total)
VALUES
  ('2026-I-DSI-M','2026-I','DSI','M',24),
  ('2026-I-DSI-N','2026-I','DSI','N',24),
  ('2026-I-GA-M','2026-I','GA','M',24),
  ('2026-I-GA-N','2026-I','GA','N',24)
ON CONFLICT (codigo) DO UPDATE SET total = EXCLUDED.total;

-- ===========================================================================
-- F2. TUPA 2026 COMPLETO (RD 107-V-DIR-2025, Anexo 01)
-- ===========================================================================

-- 2.1) tipos_tramite: columnas del TUPA
ALTER TABLE tipos_tramite
  ALTER COLUMN tipo TYPE VARCHAR(120),                        -- denominaciones TUPA completas (hasta ~57 chars)
  ADD COLUMN IF NOT EXISTS codigo_tupa   VARCHAR(10),            -- '4.3' (NULL = interno del sistema)
  ADD COLUMN IF NOT EXISTS categoria      VARCHAR(40) NOT NULL DEFAULT 'Otros',
  ADD COLUMN IF NOT EXISTS plazo_dias     INT,                    -- días hábiles TUPA
  ADD COLUMN IF NOT EXISTS calificacion   VARCHAR(30) NOT NULL DEFAULT 'Evaluación Previa',
  ADD COLUMN IF NOT EXISTS autoridad      VARCHAR(40) NOT NULL DEFAULT 'Secretaría Académica',
  ADD COLUMN IF NOT EXISTS aplica_a       VARCHAR(20) NOT NULL DEFAULT 'Estudiante',
  ADD COLUMN IF NOT EXISTS concepto_pago  VARCHAR(10),            -- FK suave a conceptos_pago (importes ahí)
  ADD COLUMN IF NOT EXISTS activo         BOOLEAN NOT NULL DEFAULT true;

DO $$ BEGIN
  ALTER TABLE tipos_tramite
    ADD CONSTRAINT chk_tt_categoria CHECK (categoria IN
      ('Admisión','Matrícula','Traslados','Convalidación','Repitencia y Reingreso',
       'Evaluación','Constancias','Certificados','Prácticas','Titulación',
       'Duplicados','Otros'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE tipos_tramite
    ADD CONSTRAINT chk_tt_calificacion CHECK (calificacion IN
      ('Aprobación Automática','Evaluación Previa','Previa Verificación',
       'Previa Evaluación','Resolución Administrativa','Previa Solicitud'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE tipos_tramite
    ADD CONSTRAINT chk_tt_autoridad CHECK (autoridad IN
      ('Comisión Central','Secretaría Académica','Secretaría General','Tesorería',
       'Dirección','Unidad Administrativa','Coordinador Académico',
       'Secretaría Académica / Unidad Académica'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE tipos_tramite
    ADD CONSTRAINT chk_tt_aplica CHECK (aplica_a IN
      ('Postulante','Estudiante','Egresado','Público'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- FK real concepto_pago → conceptos_pago (una sola fuente de dinero)
DO $$ BEGIN
  ALTER TABLE tipos_tramite
    ADD CONSTRAINT fk_tt_concepto_pago FOREIGN KEY (concepto_pago)
      REFERENCES conceptos_pago (codigo);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE INDEX IF NOT EXISTS idx_tt_categoria ON tipos_tramite (categoria);

-- 2.2) conceptos_pago: los importes REALES del TUPA 2026 (fuente única)
ALTER TABLE conceptos_pago ADD COLUMN IF NOT EXISTS activo BOOLEAN NOT NULL DEFAULT true;

-- actualizar los existentes a precio TUPA real
UPDATE conceptos_pago SET nombre = 'Derecho de matrícula ingresante', monto = 200.00,
       tipo_pago = 'TPM', activo = true  WHERE codigo = 'CP01';
UPDATE conceptos_pago SET activo = false WHERE codigo = 'CP02';  -- "mensualidad": RI Art.161.e SIN pensión
UPDATE conceptos_pago SET monto = 30.00, activo = true WHERE codigo = 'CP03';  -- TUPA no lo lista: se mantiene interno
UPDATE conceptos_pago SET monto = 15.00, activo = true WHERE codigo = 'CP04';  -- interno (no TUPA)
UPDATE conceptos_pago SET monto = 20.00, activo = true WHERE codigo = 'CP05';  -- interno

-- catálogo TUPA completo (importe → conceptos_pago; tipos_tramite lo referencia)
INSERT INTO conceptos_pago (codigo, nombre, monto, tipo_pago, activo) VALUES
  -- 1. Admisión
  ('CT01','Carpeta de postulante (prospecto)','20.00','TRA',true),
  ('CT02','Examen de admisión ordinario','130.00','TRA',true),
  ('CT03','Examen de admisión exonerados/traslado','130.00','TRA',true),
  -- 3. Traslados
  ('CT04','Traslado interno (de carrera)','200.00','TRA',true),
  ('CT05','Traslado interno (cambio de turno)','120.00','TRA',true),
  ('CT06','Traslado externo','250.00','TRA',true),
  -- 4. Matrícula
  ('CT07','Matrícula ingresante','200.00','TRA',true),
  ('CT08','Matrícula traslado externo e interno','100.00','TRA',true),
  ('CT09','Ratificación de matrícula','200.00','TRA',true),
  ('CT10','Fraccionamiento de matrícula','100.00','TRA',true),
  ('CT11','Ratificación media beca 50% (rendimiento)','100.00','TRA',true),
  ('CT12','Ratificación media beca 50% (trabajador/familiar)','100.00','TRA',true),
  -- 4.8 / 7. Reserva / convalidación
  ('CT13','Reserva de matrícula','30.00','TRA',true),
  ('CT14','Derecho de convalidación de estudios','100.00','TRA',true),
  -- 8. Repitencia y reingreso
  ('CT15','Repitencia de unidad didáctica (estudiante)','50.00','TRA',true),
  ('CT16','Repitencia de unidad didáctica (egresado)','70.00','TRA',true),
  ('CT17','Repitencia de módulo','200.00','TRA',true),
  ('CT18','Reingreso','50.00','TRA',true),
  -- 9. Evaluación extraordinaria
  ('CT19','Evaluación extraordinaria','25.00','TRA',true),
  -- 10. Record de notas
  ('CT20','Reporte record de notas (hasta 1998)','60.00','TRA',true),
  ('CT21','Reporte record de notas (desde 1999)','60.00','TRA',true),
  -- 11. Constancias y otros
  ('CT22','Constancia de ingreso','20.00','TRA',true),
  ('CT23','Constancia de estudios (hasta 1998)','60.00','TRA',true),
  ('CT24','Constancia de estudios (desde 1999)','60.00','TRA',true),
  ('CT25','Constancia de primera matrícula','30.00','TRA',true),
  ('CT26','Constancia de egresado','60.00','TRA',true),
  ('CT27','Constancia de título en trámite','60.00','TRA',true),
  ('CT28','Constancia de tercio superior o conducta','30.00','TRA',true),
  ('CT29','Carta de presentación','15.00','TRA',true),
  -- 12. Certificados
  ('CT30','Certificado de estudios (6 semestres) 2ª o más veces','180.00','TRA',true),
  ('CT31','Formato de certificado de estudios','15.00','TRA',true),
  ('CT32','Certificado de estudios (1 semestre)','30.00','TRA',true),
  -- 13. Prácticas y certificación modular
  ('CT33','Carpeta de prácticas preprofesionales','30.00','TRA',true),
  ('CT34','Constancia de prácticas preprofesionales por módulo','30.00','TRA',true),
  ('CT35','Certificado por módulo','50.00','TRA',true),
  ('CT36','Certificado por 3 módulos','120.00','TRA',true),
  -- 14-18. Titulación
  ('CT37','Carpeta de titulación (egresados del instituto)','50.00','TRA',true),
  ('CT38','Carpeta de titulación (egresados de otros institutos)','70.00','TRA',true),
  ('CT39','Examen de suficiencia de inglés','100.00','TRA',true),
  ('CT40','Titulación egresados del instituto (derecho de examen)','150.00','TRA',true),
  ('CT41','Titulación egresados de otros institutos','250.00','TRA',true),
  ('CT42','Expedición de título profesional','250.00','TRA',true),
  ('CT43','Expedición de título (egresados de otros institutos)','300.00','TRA',true),
  ('CT44','Duplicado de título profesional técnico','250.00','TRA',true),
  -- 19. Diplomas / sílabos
  ('CT45','Diploma de egresado','50.00','TRA',true),
  ('CT46','Sílabos (egresado del instituto)','50.00','TRA',true),
  ('CT47','Sílabos (egresado de otro instituto)','60.00','TRA',true),
  -- 20-22. Otros
  ('CT48','Duplicado de recibo caja','15.00','TRA',true),
  ('CT49','Duplicado de boleta de notas','15.00','TRA',true),
  ('CT50','Rectificación de nombre y apellido','30.00','TRA',true),
  ('CT51','Fedateo de documentos','0.00','TRA',true),
  ('CT52','Copia simple de documento por hoja','0.00','TRA',true),
  ('CT53','Venta de bases para licitación','60.00','TRA',true)
ON CONFLICT (codigo) DO UPDATE
  SET nombre = EXCLUDED.nombre, monto = EXCLUDED.monto,
      tipo_pago = EXCLUDED.tipo_pago, activo = EXCLUDED.activo;

-- 2.3) TUPA 2026: los ~50 procedimientos con su ficha completa
INSERT INTO tipos_tramite
  (codigo, tipo, orden, codigo_tupa, categoria, plazo_dias, calificacion,
   autoridad, aplica_a, concepto_pago, activo)
VALUES
  -- ===== 1. DERECHO DE EXAMEN ADMISIÓN =====
  ('TA01','Carpeta de postulante (prospecto) — inscripción al examen',  10,'1.1','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT01',true),
  ('TA02','Examen de admisión — modalidad ordinario',                  11,'2.1','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT02',true),
  ('TA03','Examen de admisión — modalidad exonerados / traslado',      12,'2.2','Admisión',1,'Aprobación Automática','Comisión Central','Postulante','CT03',true),
  -- ===== 3. TRASLADOS =====
  ('TA04','Traslado interno (de una carrera a otra)',                  13,'3.1','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT04',true),
  ('TA05','Traslado interno (cambio de turno)',                        14,'3.2','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT05',true),
  ('TA06','Traslado externo',                                           15,'3.3','Traslados',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT06',true),
  -- ===== 4. MATRÍCULA =====
  ('TA07','Matrícula ingresante',                                       16,'4.1','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT07',true),
  ('TA08','Matrícula traslado externo e interno',                       17,'4.2','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT08',true),
  ('TA09','Ratificación de matrícula',                                  18,'4.3','Matrícula',1,'Aprobación Automática','Secretaría Académica','Estudiante','CT09',true),
  ('TA10','Fraccionamiento de matrícula (ingresantes)',                19,'4.4','Matrícula',1,'Previa Solicitud','Tesorería','Estudiante','CT10',true),
  ('TA11','Fraccionamiento de matrícula (alumnos regulares)',           20,'4.5','Matrícula',1,'Previa Solicitud','Tesorería','Estudiante','CT10',true),
  ('TA12','Ratificación media beca 50% por rendimiento académico',     21,'4.6','Matrícula',NULL,'Resolución Administrativa','Dirección','Estudiante','CT11',true),
  ('TA13','Ratificación media beca 50% por trabajador o familiar',     22,'4.7','Matrícula',NULL,'Resolución Administrativa','Dirección','Estudiante','CT12',true),
  ('TA14','Reserva de matrícula',                                       23,'4.8','Matrícula',5,'Previa Evaluación','Secretaría Académica','Estudiante','CT13',true),
  -- ===== 7. CONVALIDACIÓN =====
  ('TA15','Convalidación de estudios',                                  24,'7.1','Convalidación',NULL,'Evaluación Previa','Secretaría Académica','Estudiante','CT14',true),
  -- ===== 8. REPITENCIA Y REINGRESO =====
  ('TA16','Repitencia de unidad didáctica (estudiante)',                25,'8.1','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Estudiante','CT15',true),
  ('TA17','Repitencia de unidad didáctica (egresado)',                  26,'8.2','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Egresado','CT16',true),
  ('TA18','Repitencia de módulo',                                       27,'8.3','Repitencia y Reingreso',1,'Previa Evaluación','Secretaría Académica','Estudiante','CT17',true),
  ('TA19','Reingreso',                                                  28,'8.4','Repitencia y Reingreso',NULL,'Previa Evaluación','Secretaría Académica','Estudiante','CT18',true),
  -- ===== 9. EVALUACIÓN EXTRAORDINARIA =====
  ('TA20','Evaluación extraordinaria',                                  29,'9.1','Evaluación',15,'Previa Evaluación','Secretaría Académica / Unidad Académica','Estudiante','CT19',true),
  -- ===== 10. RECORD DE NOTAS =====
  ('TA21','Reporte record de notas (hasta 1998)',                      30,'10.1','Constancias',10,'Previa Evaluación','Secretaría Académica','Egresado','CT20',true),
  ('TA22','Reporte record de notas (desde 1999)',                       31,'10.2','Constancias',10,'Previa Evaluación','Secretaría Académica','Egresado','CT21',true),
  -- ===== 11. CONSTANCIAS =====
  ('TA23','Constancia de ingreso',                                      32,'11.1','Constancias',15,'Previa Verificación','Unidad Administrativa','Egresado','CT22',true),
  ('TA24','Constancia de estudios (hasta 1998)',                       33,'11.2','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT23',true),
  ('TA25','Constancia de estudios (desde 1999)',                       34,'11.3','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT24',true),
  ('TA26','Constancia de primera matrícula',                            35,'11.4','Constancias',15,'Previa Verificación','Secretaría Académica','Estudiante','CT25',true),
  ('TA27','Constancia de egresado',                                     36,'11.5','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT26',true),
  ('TA28','Constancia de título en trámite',                            37,'11.7','Constancias',15,'Previa Verificación','Secretaría Académica','Egresado','CT27',true),
  ('TA29','Constancia de tercio superior o conducta',                  38,'11.8','Constancias',15,'Previa Verificación','Secretaría Académica','Estudiante','CT28',true),
  ('TA30','Carta de presentación',                                      39,'11.9','Constancias',10,'Previa Verificación','Secretaría Académica','Estudiante','CT29',true),
  -- ===== 12. CERTIFICADOS =====
  ('TA31','Certificado de estudios (6 semestres) — primera vez',       40,'12.1','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado',NULL,true),   -- GRATUITO 1ª vez
  ('TA32','Formato de certificado de estudios',                         41,'12.2','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT31',true),
  ('TA33','Certificado de estudios + formato (2ª o más veces)',       42,'12.3','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT30',true),
  ('TA34','Certificado de estudios (por 1 semestre)',                   43,'12.4','Certificados',15,'Previa Verificación','Secretaría Académica','Egresado','CT32',true),
  -- ===== 13. PRÁCTICAS Y CERTIFICACIÓN MODULAR =====
  ('TA35','Carpeta de prácticas preprofesionales',                      44,'13.1','Prácticas',1,'Aprobación Automática','Tesorería','Estudiante','CT33',true),
  ('TA36','Constancia de prácticas preprofesionales por módulo',        45,'13.2','Prácticas',10,'Previa Verificación','Coordinador Académico','Estudiante','CT34',true),
  ('TA37','Certificado por módulo',                                     46,'13.3','Certificados',30,'Previa Verificación','Secretaría Académica / Unidad Académica','Estudiante','CT35',true),
  ('TA38','Certificado por 3 módulos',                                  47,'13.4','Certificados',30,'Previa Evaluación','Secretaría Académica / Unidad Académica','Egresado','CT36',true),
  -- ===== 14-18. TITULACIÓN =====
  ('TA39','Carpeta de titulación (egresados del instituto)',            48,'14.1','Titulación',1,'Aprobación Automática','Tesorería','Egresado','CT37',true),
  ('TA40','Carpeta de titulación (egresados de otros institutos)',      49,'14.2','Titulación',1,'Aprobación Automática','Tesorería','Egresado','CT38',true),
  ('TA41','Examen de suficiencia de inglés',                            50,'15.1','Titulación',NULL,'Previa Verificación','Secretaría Académica / Unidad Académica','Egresado','CT39',true),
  ('TA42','Titulación de egresados del instituto',                      51,'16.1','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT40',true),
  ('TA43','Titulación de egresados de otros institutos',                52,'16.2','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT41',true),
  ('TA44','Pago por expedición de título',                              53,'17.1','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT42',true),
  ('TA45','Expedición de título para egresados de otros institutos',    54,'17.2','Titulación',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT43',true),
  ('TA46','Duplicado de título técnico profesional',                    55,'18.1','Duplicados',NULL,'Previa Verificación','Secretaría Académica','Egresado','CT44',true),
  ('TA47','Diploma de egresado',                                        56,'19.1','Duplicados',15,'Previa Evaluación','Secretaría Académica','Egresado','CT45',true),
  -- ===== 19-20. SÍLABOS / DUPLICADOS DE RECIBOS =====
  ('TA48','Sílabos (egresado del instituto)',                           57,'19.2','Duplicados',7,'Aprobación Automática','Tesorería','Egresado','CT46',true),
  ('TA49','Sílabos (egresado de otro instituto)',                       58,'19.3','Duplicados',7,'Aprobación Automática','Tesorería','Público','CT47',true),
  ('TA50','Duplicado de recibo caja',                                   59,'20.1','Duplicados',2,'Aprobación Automática','Tesorería','Estudiante','CT48',true),
  ('TA51','Duplicado de boleta de notas',                               60,'20.2','Duplicados',2,'Aprobación Automática','Secretaría Académica','Estudiante','CT49',true),
  -- ===== 21-22. FEDATEO / RECTIFICACIÓN / COPIAS =====
  ('TA52','Fedateo de documentos',                                      61,'21.1','Otros',5,'Aprobación Automática','Secretaría Académica','Público','CT51',true),
  ('TA53','Rectificación de nombre y apellido',                        62,'21.2','Otros',5,'Aprobación Automática','Secretaría General','Estudiante','CT50',true),
  ('TA54','Copia simple de documento (por hoja)',                      63,'22.1','Otros',1,'Previa Verificación','Dirección','Público','CT52',true),
  ('TA55','Venta de bases para licitación',                             64,'23.1','Otros',1,'Previa Verificación','Dirección','Público','CT53',true)
ON CONFLICT (codigo) DO UPDATE
  SET tipo = EXCLUDED.tipo, orden = EXCLUDED.orden, codigo_tupa = EXCLUDED.codigo_tupa,
      categoria = EXCLUDED.categoria, plazo_dias = EXCLUDED.plazo_dias,
      calificacion = EXCLUDED.calificacion, autoridad = EXCLUDED.autoridad,
      aplica_a = EXCLUDED.aplica_a, concepto_pago = EXCLUDED.concepto_pago,
      activo = EXCLUDED.activo;

-- 2.4) los 4 tipos internos existentes se mantienen (flujo carné/cambio turno
--      en producción, E2E depende de ellos) — categorizados y sin precio TUPA
UPDATE tipos_tramite SET categoria='Otros', aplica_a='Estudiante', activo=true,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica' WHERE codigo='TT01';
UPDATE tipos_tramite SET categoria='Traslados',  codigo_tupa='3.2', plazo_dias=NULL,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica',
       aplica_a='Estudiante', concepto_pago='CT05', activo=true          WHERE codigo='TT02';
UPDATE tipos_tramite SET categoria='Constancias', aplica_a='Estudiante', activo=true,
       calificacion='Previa Verificación', autoridad='Secretaría Académica' WHERE codigo='TT03';
UPDATE tipos_tramite SET categoria='Duplicados', aplica_a='Estudiante', activo=true,
       calificacion='Evaluación Previa', autoridad='Secretaría Académica' WHERE codigo='TT04';

-- 2.5) requisitos TUPA para los procedimientos más usados por ESTUDIANTES
--      (los trámites de egresado/postulante se gestionan con expediente propio)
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
-- F3. REGLAS DEL RI COMO CONSTRAINTS (la BD como última línea de defensa)
-- ===========================================================================

-- 3.1) notas: Aprobado exige nota mínima 13 (RI Art. 83) y veces 1..3
--      (Art. 27: repetir máximo 2 veces → 3 intentos)
DO $$ BEGIN
  ALTER TABLE notas DROP CONSTRAINT IF EXISTS chk_notas_aprobado;
  ALTER TABLE notas
    ADD CONSTRAINT chk_notas_aprobado CHECK (estado <> 'Aprobado' OR nota >= 13);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE notas DROP CONSTRAINT IF EXISTS chk_notas_veces_tupa;
  ALTER TABLE notas
    ADD CONSTRAINT chk_notas_veces_tupa CHECK (veces >= 1 AND veces <= 3);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 3.2) tipo de matrícula Reserva (TUPA 4.8) — matriculas.estado ya admite
--      'Reservada' en el CHECK existente (chk_mat_estado)
INSERT INTO tipos_matricula (codigo, nombre, recargo) VALUES ('TM6','Reserva',0)
ON CONFLICT (codigo) DO UPDATE SET nombre = EXCLUDED.nombre, recargo = EXCLUDED.recargo;

-- 3.3) TOPE 24 CRÉDITOS por periodo (RI Art. 26) — trigger sobre
--      matricula_cursos: rechaza si la suma de créditos de la matrícula
--      pasaría de 24
CREATE OR REPLACE FUNCTION validar_creditos_matricula() RETURNS trigger AS $$
DECLARE
  v_matricula text;
  v_total int;
BEGIN
  v_matricula := NEW.matricula;
  SELECT COALESCE(SUM(ud.creditos),0) INTO v_total
    FROM matricula_cursos mc
    JOIN unidades_didacticas ud ON ud.codigo = mc.unidad
   WHERE mc.matricula = v_matricula;
  IF v_total > 24 THEN
    RAISE EXCEPTION 'La matrícula % supera el tope de 24 créditos por periodo académico (RI Art. 26): % créditos', v_matricula, v_total;
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_creditos_matricula ON matricula_cursos;
CREATE TRIGGER trg_creditos_matricula
  AFTER INSERT ON matricula_cursos
  FOR EACH ROW EXECUTE FUNCTION validar_creditos_matricula();

-- ===========================================================================
-- F4a. FERIADOS + FECHA LÍMITE TUPA
-- ===========================================================================

CREATE TABLE IF NOT EXISTS feriados (
  fecha      DATE PRIMARY KEY,
  descripcion VARCHAR(100) NOT NULL
);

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
ON CONFLICT (fecha) DO UPDATE SET descripcion = EXCLUDED.descripcion;
-- NOTA: feriados móviles (Semana Santa, Carnaval) se registran por año.

ALTER TABLE tramites
  ADD COLUMN IF NOT EXISTS fecha_limite DATE;

CREATE INDEX IF NOT EXISTS idx_tramites_fecha_limite ON tramites (fecha_limite);

-- función reutilizable: fecha_solicitud + N días HÁBILES (excluye fines de
-- semana y feriados registrados; el handler de PHP replica esta lógica)
CREATE OR REPLACE FUNCTION fecha_limite_tupa(p_inicio DATE, p_dias INT)
RETURNS DATE AS $$
DECLARE
  d DATE := p_inicio;
  n INT := 0;
BEGIN
  IF p_dias IS NULL THEN RETURN NULL; END IF;
  WHILE n < p_dias LOOP
    d := d + 1;
    IF EXTRACT(ISODOW FROM d) < 6
       AND NOT EXISTS (SELECT 1 FROM feriados f WHERE f.fecha = d) THEN
      n := n + 1;
    END IF;
  END LOOP;
  RETURN d;
END;
$$ LANGUAGE plpgsql;

-- fecha_limite de los trámites EXISTENTES (solo tipos con plazo definido)
UPDATE tramites t
   SET fecha_limite = fecha_limite_tupa(t.fecha_solicitud, tt.plazo_dias)
  FROM tipos_tramite tt
 WHERE tt.codigo = t.tipo_tramite
   AND tt.plazo_dias IS NOT NULL
   AND t.fecha_limite IS NULL;

COMMIT;
