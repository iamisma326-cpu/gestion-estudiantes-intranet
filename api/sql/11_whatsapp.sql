-- 2026-09-12 · Migración v2.1.0 → v2.2.0: AUTOMATIZACIÓN WHATSAPP (trámites sin filas)
-- Requisito: sistema de alertas/consultas WhatsApp vía WAHA (docs/analisis_whatsapp_automatizacion_v5.md)
-- REVERSIBLE: cada CREATE tiene su DROP al final del archivo (sección ROLLBACK).
-- Diseño según skill postgresql-architect: 3NF, TIMESTAMPTZ, FK+índice, CHECK, catalogación.

BEGIN;

-- catálogo: qué eventos del sistema disparan qué notificación WhatsApp ==================
CREATE TABLE public.whatsapp_plantillas (
    codigo           varchar(30)  PRIMARY KEY,          -- ej. WP-TRAM-NUEVO
    evento           varchar(60)  NOT NULL,            -- tramite_nuevo, pago_validado...
    rol_destinatario varchar(20)  NOT NULL,            -- Tesorería, Secretaría...
    texto            varchar(500) NOT NULL,            -- plantilla con {marcadores}
    activa           boolean       NOT NULL DEFAULT true,
    creado           timestamptz  NOT NULL DEFAULT now(),
    actualizado      timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT uq_wplantillas_evento_rol UNIQUE (evento, rol_destinatario),
    CONSTRAINT chk_wplantillas_evento CHECK (evento ~ '^[a-z_]+$'),
    CONSTRAINT chk_wplantillas_rol CHECK (rol_destinatario IN ('Tesorería','Secretaría','Administrador','Soporte','Docente'))
);

-- whitelist: qué números de WhatsApp puede atender el bot ==============================
CREATE TABLE public.whatsapp_registrados (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    telefono    varchar(20)  NOT NULL,               -- 51987654321 (E.164 sin +)
    persona_id  bigint       NOT NULL,               -- personas.id (persona raíz 3FN)
    rol         varchar(20)  NOT NULL,               -- rol vigente de la persona
    activo      boolean      NOT NULL DEFAULT true,
    creado      timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT uq_wreg_telefono UNIQUE (telefono),
    CONSTRAINT fk_wreg_persona FOREIGN KEY (persona_id) REFERENCES public.personas(id) ON DELETE CASCADE,
    CONSTRAINT chk_wreg_telefono CHECK (telefono ~ '^[0-9]{8,15}$'),
    CONSTRAINT chk_wreg_rol CHECK (rol IN ('Administrador','Secretaría','Tesorería','Soporte','Docente'))
);
CREATE INDEX idx_wreg_persona ON public.whatsapp_registrados(persona_id);
CREATE INDEX idx_wreg_activo ON public.whatsapp_registrados(activo) WHERE activo;

-- registro de cada mensaje enviado/recibido por WhatsApp ===============================
CREATE TABLE public.whatsapp_mensajes (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    direccion      varchar(10)  NOT NULL,             -- entrada | salida
    telefono       varchar(20)  NOT NULL,             -- número con quien se conversa
    registrado_id  bigint,                            -- FK a whatsapp_registrados (NULL si desconocido)
    mensaje        text         NOT NULL,
    waha_id        varchar(120),                      -- id del mensaje en WAHA (dedupe webhook)
    tramite        varchar(20),                       -- trámite relacionado si aplica
    creado         timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT fk_wmsg_registrado FOREIGN KEY (registrado_id) REFERENCES public.whatsapp_registrados(id) ON DELETE SET NULL,
    CONSTRAINT fk_wmsg_tramite FOREIGN KEY (tramite) REFERENCES public.tramites(codigo) ON DELETE SET NULL,
    CONSTRAINT chk_wmsg_direccion CHECK (direccion IN ('entrada','salida')),
    CONSTRAINT chk_wmsg_telefono CHECK (telefono ~ '^[0-9]{8,15}$'),
    CONSTRAINT uq_wmsg_wahaid UNIQUE (waha_id)
);
CREATE INDEX idx_wmsg_telefono ON public.whatsapp_mensajes(telefono, creado DESC);
CREATE INDEX idx_wmsg_tramite ON public.whatsapp_mensajes(tramite);
CREATE INDEX idx_wmsg_creado ON public.whatsapp_mensajes(creado);
-- ON CONFLICT DO NOTHING con waha_id para dedupe de webhooks reintentados por WAHA

-- bitácora de despacho: la cola técnica de cada alerta (reintentos, estado, IA) ========
CREATE TABLE public.whatsapp_despachos (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plantilla     varchar(30)  NOT NULL,             -- whatsapp_plantillas.codigo
    telefono      varchar(20)  NOT NULL,
    tramite       varchar(20),                        -- contexto del negocio
    estado        varchar(20)  NOT NULL DEFAULT 'pendiente',  -- pendiente|enviado|error|descartado
    intentos      smallint     NOT NULL DEFAULT 0,
    ultimo_error  varchar(300),
    enviado       timestamptz,                        -- momento real del sendText OK
    creado        timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT fk_wdesp_plantilla FOREIGN KEY (plantilla) REFERENCES public.whatsapp_plantillas(codigo),
    CONSTRAINT fk_wdesp_tramite FOREIGN KEY (tramite) REFERENCES public.tramites(codigo) ON DELETE SET NULL,
    CONSTRAINT chk_wdesp_estado CHECK (estado IN ('pendiente','enviado','error','descartado')),
    CONSTRAINT chk_wdesp_intentos CHECK (intentos >= 0 AND intentos <= 20),
    CONSTRAINT chk_wdesp_telefono CHECK (telefono ~ '^[0-9]{8,15}$')
);
CREATE INDEX idx_wdesp_estado ON public.whatsapp_despachos(estado, creado) WHERE estado IN ('pendiente','error');
CREATE INDEX idx_wdesp_tramite ON public.whatsapp_despachos(tramite);
-- patrón cola sin race-condition (SKIP LOCKED) sobre idx_wdesp_estado

-- seeds del catálogo de plantillas (texto de cada alerta con {marcadores}) ==============
INSERT INTO public.whatsapp_plantillas (codigo, evento, rol_destinatario, texto) VALUES
('WP-TRAM-NUEVO',   'tramite_nuevo',      'Tesorería',  '🆕 Trámite {codigo} ({tipo}) de {alumno}. Revisa: {enlace}'),
('WP-PAGO-VALIDADO','pago_validado',      'Tesorería',  '✅ Pago {voucher} de {alumno} validado. Trámite listo para continuar.'),
('WP-TRAM-LISTO',   'tramite_listo',      'Tesorería',  '📦 Trámite {codigo} ({tipo}) de {alumno} quedó Listo para recojo.'),
('WP-MATR-OK',      'matricula_aprobada', 'Tesorería',  '🎓 Matrícula {matricula} de {alumno} conformada por Secretaría.'),
('WP-AYUDA',       'ayuda',              'Tesorería',  'Comandos: pendientes · validar T-XXXX · resumen. Reacciones: ✅=ok ❌=observación'),
('WP-UNKNOWN',      'desconocido',        'Tesorería',  'No entendí el mensaje. Escribe "ayuda" para ver comandos.');

-- version de schema
UPDATE public.meta SET valor = '2.2.0' WHERE clave = 'schema_version';

COMMIT;

-- ROLLBACK (v2.2.0 → v2.1.0): ==========================================================
-- BEGIN;
-- DROP TABLE IF EXISTS public.whatsapp_despachos CASCADE;
-- DROP TABLE IF EXISTS public.whatsapp_mensajes CASCADE;
-- DROP TABLE IF EXISTS public.whatsapp_registrados CASCADE;
-- DROP TABLE IF EXISTS public.whatsapp_plantillas CASCADE;
-- UPDATE public.meta SET valor = '2.1.0' WHERE clave = 'schema_version';
-- COMMIT;
