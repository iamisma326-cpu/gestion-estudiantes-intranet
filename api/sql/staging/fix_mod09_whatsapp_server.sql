-- ============================================================================
-- ADICIÓN mod09 en SERVIDOR de Felipe: las 4 tablas WHATSAPP del diseño
-- (omisión detectada al revisar el proyecto WebForms del equipo: la pantalla
--  WhatsApp.aspx existe y las tablas son parte integral del diseño mod09)
-- Ejecutado por user_equipo09. Transaccional con guards. Idempotente.
-- ============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1) PLANTILLAS (catálogo: código PK, evento×rol único)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.whatsapp_plantillas (
    codigo VARCHAR(30) PRIMARY KEY,
    evento VARCHAR(50) NOT NULL CHECK (evento ~ '^[a-z_]+$'),
    rol_destinatario VARCHAR(20) NOT NULL CHECK (rol_destinatario IN
        ('Administrador','Secretaría','Tesorería','Soporte','Docente')),
    texto TEXT NOT NULL,
    activa BOOLEAN NOT NULL DEFAULT TRUE,
    creado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (evento, rol_destinatario)
);

-- ---------------------------------------------------------------------------
-- 2) REGISTRADOS (números de WhatsApp del personal)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.whatsapp_registrados (
    id SERIAL PRIMARY KEY,
    telefono VARCHAR(15) NOT NULL UNIQUE CHECK (telefono ~ '^[0-9]{8,15}$'),
    persona_id INT NOT NULL REFERENCES core.personas(id) ON DELETE CASCADE,
    rol VARCHAR(20) NOT NULL CHECK (rol IN
        ('Administrador','Secretaría','Tesorería','Soporte','Docente')),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_wa_registrados_persona ON mod09.whatsapp_registrados (persona_id);

-- ---------------------------------------------------------------------------
-- 3) MENSAJES (log bidireccional entrada/salida)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.whatsapp_mensajes (
    id SERIAL PRIMARY KEY,
    direccion VARCHAR(10) NOT NULL CHECK (direccion IN ('entrada','salida')),
    telefono VARCHAR(15) NOT NULL CHECK (telefono ~ '^[0-9]{8,15}$'),
    registrado_id INT NULL REFERENCES mod09.whatsapp_registrados(id) ON DELETE SET NULL,
    mensaje TEXT NOT NULL,
    waha_id VARCHAR(50) NULL UNIQUE,
    tramite VARCHAR(20) NULL REFERENCES mod09.tramites(codigo) ON DELETE SET NULL,
    creado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_wa_mensajes_telefono ON mod09.whatsapp_mensajes (telefono);
CREATE INDEX IF NOT EXISTS idx_wa_mensajes_tramite ON mod09.whatsapp_mensajes (tramite);
CREATE INDEX IF NOT EXISTS idx_wa_mensajes_registrado ON mod09.whatsapp_mensajes (registrado_id);

-- ---------------------------------------------------------------------------
-- 4) DESPACHOS (cola de salida hacia WAHA con reintentos)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mod09.whatsapp_despachos (
    id SERIAL PRIMARY KEY,
    plantilla VARCHAR(30) NOT NULL REFERENCES mod09.whatsapp_plantillas(codigo),
    telefono VARCHAR(15) NOT NULL CHECK (telefono ~ '^[0-9]{8,15}$'),
    tramite VARCHAR(20) NULL REFERENCES mod09.tramites(codigo) ON DELETE SET NULL,
    estado VARCHAR(12) NOT NULL DEFAULT 'pendiente' CHECK (estado IN
        ('pendiente','enviado','error','descartado')),
    intentos SMALLINT NOT NULL DEFAULT 0 CHECK (intentos >= 0 AND intentos <= 20),
    ultimo_error VARCHAR(300) NULL,
    enviado TIMESTAMP WITH TIME ZONE NULL,
    creado TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_wa_despachos_estado ON mod09.whatsapp_despachos (estado);
CREATE INDEX IF NOT EXISTS idx_wa_despachos_plantilla ON mod09.whatsapp_despachos (plantilla);

-- ---------------------------------------------------------------------------
-- 5) SEMILLAS: las 6 plantillas del diseño original
-- ---------------------------------------------------------------------------
INSERT INTO mod09.whatsapp_plantillas (codigo, evento, rol_destinatario, texto) VALUES
  ('PLT-MATRICULA-VALIDADA','matricula_validada','Tesorería',
   'La matrícula de {estudiante} fue validada. Ya puede pasar por caja.'),
  ('PLT-MATRICULA-OBSERVADA','matricula_observada','Secretaría',
   'La matrícula de {estudiante} tiene una observación: {motivo}.'),
  ('PLT-TRAMITE-CREADO','tramite_creado','Secretaría',
   'Nuevo trámite {codigo} de {estudiante}: {tipo}.'),
  ('PLT-TRAMITE-RESUELTO','tramite_resuelto','Secretaría',
   'El trámite {codigo} fue resuelto.'),
  ('PLT-PAGO-VALIDADO','pago_validado','Tesorería',
   'Se validó el pago {recibo} de {estudiante} por S/.{monto}.'),
  ('PLT-PAGO-RECHAZADO','pago_rechazado','Tesorería',
   'El pago {recibo} de {estudiante} fue rechazado: {motivo}.')
ON CONFLICT (codigo) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 6) VERIFICACIÓN
-- ---------------------------------------------------------------------------
DO $$
DECLARE n int;
BEGIN
  SELECT count(*) INTO n FROM information_schema.tables
  WHERE table_schema='mod09' AND table_name LIKE 'whatsapp%';
  IF n <> 4 THEN RAISE EXCEPTION 'FALLO: % tablas whatsapp (esperaba 4)', n; END IF;
  -- registrados queda vacío (los números reales los carga cada instituto)
  SELECT count(*) INTO n FROM mod09.whatsapp_registrados;
  IF n <> 0 THEN RAISE EXCEPTION 'FALLO: registrados % (esperaba 0: sin sembrar)', n; END IF;
  SELECT count(*) INTO n FROM mod09.whatsapp_plantillas;
  IF n <> 6 THEN RAISE EXCEPTION 'FALLO: plantillas % (esperaba 6)', n; END IF;
  RAISE NOTICE 'WHATSAPP OK: 4 tablas + 6 plantillas sembradas';
END $$;

COMMIT;
