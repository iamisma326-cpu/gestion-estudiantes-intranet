-- ============================================================================
-- FIX mod09 en SERVIDOR de Felipe (ejecutado por user_equipo09)
-- Hallazgos del diagnóstico:
--   * 8 tablas del diseño completas (owner user_equipo09) pero CATÁLOGOS VACÍOS
--     (la semilla se perdió en la ejecución fallida original)
--   * pagos = versión ajena de postgres (8 columnas, 0 filas, sin referencias)
-- Acciones:
--   1) sembrar los catálogos del TUPA real (53 conceptos, 5 tipos pago, 10 feriados)
--   2) crear pagos_v2 COMPLETA (15 columnas, diseño del equipo 09) y dejar la
--      ajena inerte (owner postgres: no se toca, cero referencias)
--   3) verificación con guards
-- Transaccional: si algo falla, nada queda a medias.
-- ============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1) SEMILLAS DE CATÁLOGOS (idempotentes)
-- ---------------------------------------------------------------------------
INSERT INTO mod09.tipos_pago (codigo, nombre) VALUES
  ('TP1','Efectivo'),('TP2','Yape'),('TP3','Plin'),('TP4','Transferencia'),('TP5','Tarjeta')
ON CONFLICT (codigo) DO NOTHING;

INSERT INTO mod09.feriados (fecha, descripcion) VALUES
  ('2026-01-01','Año Nuevo'),('2026-05-01','Día del Trabajo'),
  ('2026-06-24','Día del Campesino'),('2026-07-28','Fiestas Patrias'),
  ('2026-07-29','Fiestas Patrias'),('2026-08-30','Santa Rosa'),
  ('2026-10-08','Combate de Angamos'),('2026-11-01','Todos los Santos'),
  ('2026-12-08','Inmaculada Concepción'),('2026-12-25','Navidad')
ON CONFLICT (fecha) DO NOTHING;

-- conceptos TUPA (los 53 reales del instituto: CP/CT del TUPA oficial)
INSERT INTO mod09.conceptos_pago (codigo, nombre, monto) VALUES
  ('CP01','Derecho de matrícula ingresante',250.00),
  ('CP02','Mensualidad laboratorio',180.00),
  ('CP03','Carné de medio pasaje',20.00),
  ('CP04','Duplicado de carné',25.00),
  ('CP05','Cargo por matrícula extemporánea',50.00),
  ('CT01','Carpeta de postulante (prospecto)',30.00),
  ('CT02','Examen de admisión ordinario',100.00),
  ('CT03','Examen de admisión exonerados/traslado',100.00),
  ('CT04','Traslado interno (de carrera)',50.00),
  ('CT05','Traslado interno (cambio de turno)',50.00),
  ('CT06','Traslado externo',100.00),
  ('CT07','Matrícula ingresante',250.00),
  ('CT08','Matrícula traslado externo e interno',250.00),
  ('CT09','Ratificación de matrícula',250.00),
  ('CT10','Fraccionamiento de matrícula',10.00),
  ('CT11','Ratificación media beca 50% (rendimiento)',125.00),
  ('CT12','Ratificación media beca 50% (trabajador/familiar)',125.00),
  ('CT13','Reserva de matrícula',50.00),
  ('CT14','Derecho de convalidación de estudios',50.00),
  ('CT15','Repitencia de unidad didáctica (estudiante)',180.00),
  ('CT16','Repitencia de unidad didáctica (egresado)',180.00),
  ('CT17','Repitencia de módulo',250.00),
  ('CT18','Reingreso',100.00),
  ('CT19','Evaluación extraordinaria',50.00),
  ('CT20','Reporte record de notas (hasta 1998)',20.00),
  ('CT21','Reporte record de notas (desde 1999)',20.00),
  ('CT22','Constancia de ingreso',20.00),
  ('CT23','Constancia de estudios (hasta 1998)',20.00),
  ('CT24','Constancia de estudios (desde 1999)',20.00),
  ('CT25','Constancia de primera matrícula',20.00),
  ('CT26','Constancia de egresado',20.00),
  ('CT27','Constancia de título en trámite',20.00),
  ('CT28','Constancia de tercio superior o conducta',20.00),
  ('CT29','Carta de presentación',20.00),
  ('CT30','Certificado de estudios (6 semestres) 2ª o más veces',80.00),
  ('CT31','Formato de certificado de estudios',5.00),
  ('CT32','Certificado de estudios (1 semestre)',30.00),
  ('CT33','Carpeta de prácticas preprofesionales',30.00),
  ('CT34','Constancia de prácticas preprofesionales por módulo',20.00),
  ('CT35','Certificado por módulo',40.00),
  ('CT36','Certificado por 3 módulos',80.00),
  ('CT37','Carpeta de titulación (egresados del instituto)',150.00),
  ('CT38','Carpeta de titulación (egresados de otros institutos)',150.00),
  ('CT39','Examen de suficiencia de inglés',80.00),
  ('CT40','Titulación egresados del instituto (derecho de examen)',200.00),
  ('CT41','Titulación egresados de otros institutos',200.00),
  ('CT42','Expedición de título profesional técnico',300.00),
  ('CT43','Expedición de título (egresados de otros institutos)',300.00),
  ('CT44','Duplicado de título profesional técnico',100.00),
  ('CT45','Diploma de egresado',50.00),
  ('CT46','Sílabos (egresado del instituto)',20.00),
  ('CT47','Sílabos (egresado de otro instituto)',20.00),
  ('CT48','Duplicado de recibo caja',10.00),
  ('CT49','Duplicado de boleta de notas',20.00),
  ('CT50','Rectificación de nombre y apellido',50.00),
  ('CT51','Fedateo de documentos',10.00),
  ('CT52','Copia simple de documento por hoja',2.00),
  ('CT53','Venta de bases para licitación',50.00)
ON CONFLICT (codigo) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 2) PAGOS_V2: la versión completa del diseño del equipo 09
--    (la ajena de postgres queda inerte: 0 filas, 0 referencias)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.pagos_v2 (
    id SERIAL PRIMARY KEY,
    codigo VARCHAR(20) NOT NULL UNIQUE,
    estudiante_id INT NOT NULL REFERENCES core.estudiantes(id) ON DELETE RESTRICT,
    concepto_pago_id INT NOT NULL REFERENCES mod09.conceptos_pago(id) ON DELETE RESTRICT,
    periodo_id INT NOT NULL REFERENCES core.periodos_academicos(id) ON DELETE RESTRICT,
    tipo_pago_id INT NOT NULL REFERENCES mod09.tipos_pago(id) ON DELETE RESTRICT,
    monto NUMERIC(10,2) NOT NULL CHECK (monto > 0),
    fecha_pago DATE NOT NULL DEFAULT CURRENT_DATE,
    voucher_estado VARCHAR(20) NOT NULL DEFAULT 'Pendiente'
      CHECK (voucher_estado IN ('Pendiente','Validado','Rechazado')),
    motivo_rechazo VARCHAR(300) NULL,
    fecha_validacion DATE NULL,
    validado_por INT NULL REFERENCES core.usuarios(id) ON DELETE SET NULL,
    intentos INT NOT NULL DEFAULT 0,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_pagos_v2_coherencia CHECK (
      (voucher_estado='Validado' AND fecha_validacion IS NOT NULL AND validado_por IS NOT NULL)
      OR (voucher_estado<>'Validado' AND fecha_validacion IS NULL))
);
CREATE INDEX IF NOT EXISTS idx_pagos_v2_estudiante ON mod09.pagos_v2 (estudiante_id);
CREATE INDEX IF NOT EXISTS idx_pagos_v2_periodo ON mod09.pagos_v2 (periodo_id);
CREATE INDEX IF NOT EXISTS idx_pagos_v2_concepto ON mod09.pagos_v2 (concepto_pago_id);

COMMENT ON TABLE mod09.pagos_v2 IS
'Versión oficial del equipo 09 (2026-09-24). Reemplaza a mod09.pagos
(versión de prueba owner postgres, sin filas ni referencias).
Felipe puede dropear la vieja: DROP TABLE mod09.pagos; y renombrar:
ALTER TABLE mod09.pagos_v2 RENAME TO pagos;';

-- ---------------------------------------------------------------------------
-- 3) Las 2 tablas faltantes del diseño: avisos y avisos_destinatarios
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.avisos (
    id SERIAL PRIMARY KEY,
    remitente_id INT NULL REFERENCES core.usuarios(id) ON DELETE SET NULL,
    tipo VARCHAR(30) NOT NULL DEFAULT 'Información',
    titulo VARCHAR(150) NOT NULL,
    mensaje TEXT NOT NULL,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS mod09.avisos_destinatarios (
    id SERIAL PRIMARY KEY,
    aviso_id INT NOT NULL REFERENCES mod09.avisos(id) ON DELETE CASCADE,
    destinatario_id INT NOT NULL REFERENCES core.usuarios(id) ON DELETE CASCADE,
    leido BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_lectura TIMESTAMP WITH TIME ZONE NULL,
    UNIQUE (aviso_id, destinatario_id)
);
CREATE INDEX IF NOT EXISTS idx_avisos_dest_usuario ON mod09.avisos_destinatarios (destinatario_id);

-- ---------------------------------------------------------------------------
-- 4) VERIFICACIÓN con guards
-- ---------------------------------------------------------------------------
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM mod09.conceptos_pago;
  IF n < 58 THEN RAISE EXCEPTION 'FALLO: conceptos % (esperaba 58: 53 TUPA + 5 CP)', n; END IF;
  SELECT count(*) INTO n FROM mod09.tipos_pago;
  IF n <> 5 THEN RAISE EXCEPTION 'FALLO: tipos_pago %', n; END IF;
  SELECT count(*) INTO n FROM mod09.feriados;
  IF n <> 10 THEN RAISE EXCEPTION 'FALLO: feriados %', n; END IF;
  SELECT count(*) INTO n FROM information_schema.columns
  WHERE table_schema='mod09' AND table_name='pagos_v2';
  IF n <> 15 THEN RAISE EXCEPTION 'FALLO: pagos_v2 con % columnas (esperaba 15)', n; END IF;
  SELECT count(*) INTO n FROM pg_constraint
  WHERE conrelid='mod09.pagos_v2'::regclass AND contype='f';
  IF n < 5 THEN RAISE EXCEPTION 'FALLO: pagos_v2 FKs %', n; END IF;
  SELECT count(*) INTO n FROM information_schema.tables
  WHERE table_schema='mod09' AND table_name IN ('avisos','avisos_destinatarios');
  IF n <> 2 THEN RAISE EXCEPTION 'FALLO: avisos incompletos (%)', n; END IF;
  RAISE NOTICE 'MOD09 FIX OK: catálogos TUPA sembrados, pagos_v2 completa (15 cols), avisos creados';
END $$;

COMMIT;
