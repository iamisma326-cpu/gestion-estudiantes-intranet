-- 11_whatsapp.sql — MariaDB/MySQL port (la app aún corre sobre MariaDB).
-- Equivalente funcional del archivo PostgreSQL (api/sql/11_whatsapp.sql):
--  - MariaDB no tiene FILTER (WHERE) → SUM(CASE WHEN) ni partial index.
--  - MariaDB no tiene ON CONFLICT → dedupe por UNIQUE + INSERT IGNORE.
--  - timestamptz → datetime + trigger/DEFAULT CURRENT_TIMESTAMP.
-- Aplicar: mysql -u root gestion_estudiantes < api/sql/mariadb/11_whatsapp.sql

CREATE TABLE IF NOT EXISTS whatsapp_plantillas (
    codigo           varchar(30)  NOT NULL PRIMARY KEY,
    evento           varchar(60)  NOT NULL,
    rol_destinatario varchar(20)  NOT NULL,
    texto            varchar(500) NOT NULL,
    activa           tinyint(1)   NOT NULL DEFAULT 1,
    creado           datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado      datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_wplantillas_evento_rol (evento, rol_destinatario)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS whatsapp_registrados (
    id          int unsigned NOT NULL AUTO_INCREMENT PRIMARY KEY,
    telefono    varchar(20)  NOT NULL,
    persona_id  bigint unsigned NOT NULL COMMENT 'FK personas.id',
    rol         varchar(20)  NOT NULL,
    activo      tinyint(1)   NOT NULL DEFAULT 1,
    creado      datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_wreg_telefono (telefono),
    KEY idx_wreg_persona (persona_id),
    KEY idx_wreg_activo (activo),
    CONSTRAINT fk_wreg_persona FOREIGN KEY (persona_id) REFERENCES personas(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS whatsapp_mensajes (
    id             int unsigned NOT NULL AUTO_INCREMENT PRIMARY KEY,
    direccion      varchar(10)  NOT NULL COMMENT 'entrada|salida',
    telefono       varchar(20)  NOT NULL,
    registrado_id  int unsigned NULL,
    mensaje        text         NOT NULL,
    waha_id        varchar(120) NULL,
    tramite        varchar(20)  NULL,
    creado         datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_wmsg_wahaid (waha_id),
    KEY idx_wmsg_telefono (telefono, creado),
    KEY idx_wmsg_tramite (tramite),
    CONSTRAINT fk_wmsg_registrado FOREIGN KEY (registrado_id) REFERENCES whatsapp_registrados(id) ON DELETE SET NULL,
    CONSTRAINT fk_wmsg_tramite FOREIGN KEY (tramite) REFERENCES tramites(codigo) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS whatsapp_despachos (
    id            int unsigned NOT NULL AUTO_INCREMENT PRIMARY KEY,
    plantilla     varchar(30)  NOT NULL,
    telefono      varchar(20)  NOT NULL,
    tramite       varchar(20)  NULL,
    estado        varchar(20)  NOT NULL DEFAULT 'pendiente' COMMENT 'pendiente|enviado|error|descartado',
    intentos      smallint     NOT NULL DEFAULT 0,
    ultimo_error  varchar(300) NULL,
    enviado       datetime     NULL,
    creado        datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_wdesp_estado (estado, creado),
    KEY idx_wdesp_tramite (tramite),
    CONSTRAINT fk_wdesp_plantilla FOREIGN KEY (plantilla) REFERENCES whatsapp_plantillas(codigo),
    CONSTRAINT fk_wdesp_tramite FOREIGN KEY (tramite) REFERENCES tramites(codigo) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO whatsapp_plantillas (codigo, evento, rol_destinatario, texto) VALUES
('WP-TRAM-NUEVO',   'tramite_nuevo',      'Tesorería',  '🆕 Trámite {codigo} ({tipo}) de {alumno}. Revisa: {enlace}'),
('WP-PAGO-VALIDADO','pago_validado',      'Tesorería',  '✅ Pago {voucher} de {alumno} validado. Trámite listo para continuar.'),
('WP-TRAM-LISTO',   'tramite_listo',      'Tesorería',  '📦 Trámite {codigo} ({tipo}) de {alumno} quedó Listo para recojo.'),
('WP-MATR-OK',      'matricula_aprobada', 'Tesorería',  '🎓 Matrícula {matricula} de {alumno} conformada por Secretaría.'),
('WP-AYUDA',       'ayuda',              'Tesorería',  'Comandos: pendientes · validar T-XXXX · resumen. Reacciones: ✅=ok ❌=observación'),
('WP-UNKNOWN',      'desconocido',        'Tesorería',  'No entendí el mensaje. Escribe "ayuda" para ver comandos.');
