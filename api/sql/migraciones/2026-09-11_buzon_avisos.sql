-- ============================================================================
-- BUZÓN DE AVISOS DE SECRETARÍA ACADÉMICA (2026-09-11)
-- ----------------------------------------------------------------------------
-- Requisito: apartado de buzón para practicantes, docentes, alumnos y todos
-- los usuarios, donde Secretaría Académica notifica cosas importantes.
--
-- Diseño (fan-out): 1 fila en avisos (el mensaje) + 1 fila por destinatario
-- en avisos_destinatarios. Por qué no un aviso compartido con flag por rol:
--   - "leída" es INDIVIDUAL — no se puede saber quién leyó un row compartido
--   - Secretaría ve stats reales ("12 de 15 docentes lo leyeron")
--   - Consistente con notificaciones (1 row por destinatario) y con la
--     escala del instituto (cientos de usuarios, no millones)
--
-- Las notificaciones actuales (workflows: voucher aprobado, carné listo…)
-- NO se tocan: son otra familia de mensajes (origen automático vs origen
-- humano). La tabla avisos_destinatarios SÍ usa usuarios.codigo con FK real
-- (la tabla notificaciones es polimórfica por compat y no puede llevarla).
--
-- REVERSA:
--   DROP TABLE avisos_destinatarios;
--   DROP TABLE avisos;
--   DELETE FROM secuencias_codigo WHERE entidad='avisos';
-- ============================================================================

USE gestion_estudiantes;

-- (1) El aviso (mensaje + metadatos de envío)
CREATE TABLE avisos (
  codigo            VARCHAR(20) NOT NULL,          -- AVI-0001 (secuencias_codigo)
  titulo            VARCHAR(150) NOT NULL,
  mensaje           VARCHAR(1000) NOT NULL,
  categoria         VARCHAR(20) NOT NULL DEFAULT 'Informativo',
  rol_destino       VARCHAR(20) NULL,              -- auditoría: rol objetivo del envío (NULL = individual)
  vigencia_hasta    DATE NULL,                    -- el aviso expira solo de la vista del buzón
  remitente_cod     VARCHAR(20) NOT NULL,          -- FK usuarios (quién de Secretaría envió)
  creado            DATETIME NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado       DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (codigo),
  KEY idx_avisos_remitente (remitente_cod),
  CONSTRAINT fk_avisos_remitente FOREIGN KEY (remitente_cod) REFERENCES usuarios (codigo),
  CONSTRAINT chk_avisos_categoria CHECK (categoria IN ('Informativo','Urgente','Fechas','Académico','Pagos','Prácticas')),
  CONSTRAINT chk_avisos_roldestino CHECK (rol_destino IS NULL OR rol_destino IN
    ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante','Egresado'))
) COMMENT='Buzón de Secretaría Académica: 1 aviso + fan-out a avisos_destinatarios (leída individual)' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- (2) La entrega (a quién le llegó — 1 fila por destinatario)
CREATE TABLE avisos_destinatarios (
  aviso             VARCHAR(20) NOT NULL,          -- FK avisos
  destinatario_cod  VARCHAR(20) NOT NULL,           -- FK usuarios
  leida             TINYINT(1) NOT NULL DEFAULT 0,
  leida_en          DATETIME NULL,
  PRIMARY KEY (aviso, destinatario_cod),
  KEY idx_buzon (destinatario_cod, leida),          -- hot path: "mi buzón, no leídas primero"
  CONSTRAINT fk_ad_aviso FOREIGN KEY (aviso) REFERENCES avisos (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_ad_destinatario FOREIGN KEY (destinatario_cod) REFERENCES usuarios (codigo) ON DELETE CASCADE
) COMMENT='Fan-out del buzón: entrega individual por usuario con leída individual' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- (3) Secuencia de códigos legibles
INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente)
VALUES ('avisos', 'AVI-', 4, 1)
ON DUPLICATE KEY UPDATE prefijo='AVI-', ancho=4;

-- ============================================================================
-- Verificación post-migración:
--   SELECT COUNT(*) FROM avisos;                    -- 0 (hasta el seed)
--   SELECT COUNT(*) FROM avisos_destinatarios;      -- 0
--   INSERT INTO avisos (codigo,titulo,mensaje,remitente_cod) VALUES ('T','x','x','U002'),
--     luego DELETE FROM avisos WHERE codigo='T';    -- CASCADE prueba
--   INSERT INTO avisos_destinatarios VALUES ('T','NOEXISTE',0,NULL);
--     → ERROR 1452 (fk_ad_destinatario) ✓
-- ============================================================================
