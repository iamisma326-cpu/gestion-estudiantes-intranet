-- ============================================================================
-- 12_expedientes.sql — MariaDB/MySQL port (la app aún corre sobre MariaDB).
-- Equivalente funcional del archivo PostgreSQL (api/sql/12_expedientes.sql):
--   - timestamptz → datetime (igual que el resto del esquema)
--   - IDENTITY → AUTO_INCREMENT + UNIQUE(expediente, requisito) de negocio
--   - FILTER (WHERE) → SUM(estado = 'x') (MariaDB no tiene FILTER)
--   - índice único parcial → columna generada vigente_exp (patrón prestamos)
--   - un trigger por evento (MariaDB no admite INSERT OR UPDATE OR DELETE
--     en una sola cláusula) → cuerpo compartido en un PROCEDURE
-- Aplicar: mariadb -u root gestion_estudiantes < api/sql/mariadb/12_expedientes.sql
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1) CATÁLOGO DE REQUISITOS (categoría + ROL AUTORIZADO a evaluar)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS requisitos_catalogo (
  codigo           VARCHAR(10)  NOT NULL PRIMARY KEY,          -- RQ01
  categoria        VARCHAR(40)  NOT NULL,
  nombre_requisito VARCHAR(100) NOT NULL,
  rol_autorizado   VARCHAR(20)  NOT NULL,
  activo           TINYINT(1)   NOT NULL DEFAULT 1,
  creado           DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_reqcat_nombre (nombre_requisito),
  KEY idx_reqcat_categoria (categoria),
  KEY idx_reqcat_rol (rol_autorizado),
  CONSTRAINT chk_reqcat_categoria CHECK (categoria IN
    ('Documentos administrativos','Documentos académicos','Pagos')),
  CONSTRAINT chk_reqcat_rol CHECK (rol_autorizado IN
    ('Administrador','Secretaría','Tesorería','Estudiante','Docente','Soporte','Practicante'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 2) EXPEDIENTES — un expediente VIGENTE por (estudiante, carrera).
--    vigente_exp = columna generada (MariaDB no tiene índice parcial):
--    NULL cuando Completo → el UNIQUE la ignora (múltiples NULL ok).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expedientes (
  codigo         VARCHAR(20)  NOT NULL PRIMARY KEY,             -- EXP-0001
  estudiante     VARCHAR(20)  NOT NULL,
  carrera        VARCHAR(10)  NOT NULL,
  estado_general VARCHAR(20)  NOT NULL DEFAULT 'Pendiente',
  fecha_apertura DATE         NOT NULL,
  vigente_exp    TINYINT      GENERATED ALWAYS AS
                   (IF(estado_general <> 'Completo', 1, NULL)) STORED,
  creado         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  actualizado    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_exp_vigente (estudiante, carrera, vigente_exp),
  KEY idx_expedientes_estudiante (estudiante),
  KEY idx_expedientes_estado (estado_general),
  KEY idx_expedientes_carrera (carrera),
  CONSTRAINT fk_exp_estudiante FOREIGN KEY (estudiante) REFERENCES estudiantes (codigo),
  CONSTRAINT fk_exp_carrera FOREIGN KEY (carrera) REFERENCES carreras (codigo),
  CONSTRAINT chk_exp_estado CHECK (estado_general IN
    ('Pendiente','En revisión','Observado','Completo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- MariaDB no permite CURDATE() en CHECK (como matriculas/egresos): la fecha
-- no futura la validará el handler.

-- ---------------------------------------------------------------------------
-- 3) DETALLE — requisito por expediente. AUTO_INCREMENT + UNIQUE de negocio.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS expedientes_detalle (
  id_detalle     BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  expediente     VARCHAR(20) NOT NULL,
  requisito      VARCHAR(10) NOT NULL,
  estado         VARCHAR(20) NOT NULL DEFAULT 'Pendiente',
  observacion    VARCHAR(500) NULL,
  evaluado_por   VARCHAR(20)  NULL,
  evaluado_en    DATETIME     NULL,
  actualizado    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_expdet (expediente, requisito),
  KEY idx_expdet_expediente (expediente),
  KEY idx_expdet_requisito (requisito),
  CONSTRAINT fk_expdet_expediente FOREIGN KEY (expediente)
    REFERENCES expedientes (codigo) ON DELETE CASCADE,
  CONSTRAINT fk_expdet_requisito FOREIGN KEY (requisito)
    REFERENCES requisitos_catalogo (codigo),
  CONSTRAINT chk_expdet_estado CHECK (estado IN ('Pendiente','Validado','Observado')),
  CONSTRAINT chk_expdet_eval CHECK (
    (estado = 'Pendiente' AND evaluado_por IS NULL AND evaluado_en IS NULL)
    OR (estado <> 'Pendiente' AND evaluado_por IS NOT NULL AND evaluado_en IS NOT NULL)
  )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 4) TRIGGER DE ESTADO — mismo cálculo que expdet_sincroniza_estado() en PG.
--    MariaDB: un trigger por evento → cuerpo compartido en un PROCEDURE
--    (misma técnica que el DO $$ del archivo PG).
-- ---------------------------------------------------------------------------
DELIMITER //
DROP PROCEDURE IF EXISTS expdet_sincroniza//
CREATE PROCEDURE expdet_sincroniza(IN p_exp VARCHAR(20))
BEGIN
  DECLARE v_pend INT DEFAULT 0; DECLARE v_obs INT DEFAULT 0;
  DECLARE v_val INT DEFAULT 0;   DECLARE v_total INT DEFAULT 0;
  DECLARE v_estado VARCHAR(20);
  SELECT SUM(estado = 'Pendiente'), SUM(estado = 'Observado'),
         SUM(estado = 'Validado'), COUNT(*)
    INTO v_pend, v_obs, v_val, v_total
    FROM expedientes_detalle WHERE expediente = p_exp;
  IF v_total = 0 THEN SET v_estado = 'Pendiente';
  ELSEIF v_obs > 0 THEN SET v_estado = 'Observado';
  ELSEIF v_pend = 0 THEN SET v_estado = 'Completo';
  ELSEIF v_val = 0 THEN SET v_estado = 'Pendiente';
  ELSE SET v_estado = 'En revisión';
  END IF;
  UPDATE expedientes SET estado_general = v_estado WHERE codigo = p_exp;
END//

DROP TRIGGER IF EXISTS trg_expdet_ins//
CREATE TRIGGER trg_expdet_ins AFTER INSERT ON expedientes_detalle FOR EACH ROW
  CALL expdet_sincroniza(NEW.expediente)//
DROP TRIGGER IF EXISTS trg_expdet_upd//
CREATE TRIGGER trg_expdet_upd AFTER UPDATE ON expedientes_detalle FOR EACH ROW
  CALL expdet_sincroniza(NEW.expediente)//
-- DELETE: solo queda Pendiente si era el único detalle; el cuerpo maneja v_total=0
DROP TRIGGER IF EXISTS trg_expdet_del//
CREATE TRIGGER trg_expdet_del AFTER DELETE ON expedientes_detalle FOR EACH ROW
  CALL expdet_sincroniza(OLD.expediente)//
DELIMITER ;

-- ---------------------------------------------------------------------------
-- 5) VISTA — DNI por JOIN a personas (no denormalizado), igual que vw_expedientes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_expedientes AS
SELECT e.codigo, e.estudiante, p.numero_documento AS dni,
       p.apellidos, p.nombres, e.carrera, c.nombre AS carrera_nombre,
       e.estado_general, e.fecha_apertura,
       (SELECT COUNT(*) FROM expedientes_detalle d WHERE d.expediente = e.codigo) AS total_requisitos,
       SUM(d.estado = 'Validado') AS validados,
       SUM(d.estado <> 'Validado') AS pendientes
FROM expedientes e
JOIN estudiantes es ON es.codigo = e.estudiante
JOIN personas p ON p.id = es.persona_id
JOIN carreras c ON c.codigo = e.carrera
LEFT JOIN expedientes_detalle d ON d.expediente = e.codigo
GROUP BY e.codigo, e.estudiante, p.numero_documento, p.apellidos, p.nombres,
         e.carrera, c.nombre, e.estado_general, e.fecha_apertura;

-- ================= SEED demo (re-ejecutable) =================
-- Coherente con el seed PG (mismos 4 expedientes y 24 detalles).
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE expedientes_detalle;
TRUNCATE TABLE expedientes;
TRUNCATE TABLE requisitos_catalogo;
SET FOREIGN_KEY_CHECKS = 1;
ALTER TABLE expedientes_detalle AUTO_INCREMENT = 1;

INSERT INTO requisitos_catalogo (codigo, categoria, nombre_requisito, rol_autorizado) VALUES
('RQ01','Documentos administrativos','Copia de DNI','Secretaría'),
('RQ02','Documentos administrativos','Foto tamaño carnet','Secretaría'),
('RQ03','Documentos administrativos','Solicitud dirigida a la Dirección','Secretaría'),
('RQ04','Documentos académicos','Récord de notas completo','Secretaría'),
('RQ05','Pagos','Voucher del derecho de certificado','Tesorería'),
('RQ06','Pagos','Constancia de no adeudo de laboratorio','Tesorería');

INSERT INTO secuencias_codigo (entidad, prefijo, ancho, siguiente) VALUES
('expedientes','EXP-',4,5)
ON DUPLICATE KEY UPDATE prefijo=VALUES(prefijo), ancho=VALUES(ancho), siguiente=VALUES(siguiente);

INSERT INTO expedientes (codigo, estudiante, carrera, fecha_apertura) VALUES
('EXP-0001','E0002','CON', DATE_SUB(CURDATE(), INTERVAL 20 DAY)),
('EXP-0002','E0005','CEI', DATE_SUB(CURDATE(), INTERVAL 12 DAY)),
('EXP-0003','E0012','CON', DATE_SUB(CURDATE(), INTERVAL 4 DAY)),
('EXP-0004','E0001','CEI', DATE_SUB(CURDATE(), INTERVAL 2 DAY));

-- EXP-0001 → Observado (RQ06 adeudo de laboratorio)
INSERT INTO expedientes_detalle (expediente, requisito, estado, observacion, evaluado_por, evaluado_en) VALUES
('EXP-0001','RQ01','Validado',NULL,'U002', DATE_SUB(NOW(), INTERVAL 18 DAY)),
('EXP-0001','RQ02','Validado',NULL,'U002', DATE_SUB(NOW(), INTERVAL 18 DAY)),
('EXP-0001','RQ03','Validado',NULL,'U002', DATE_SUB(NOW(), INTERVAL 17 DAY)),
('EXP-0001','RQ04','Validado',NULL,'U002', DATE_SUB(NOW(), INTERVAL 15 DAY)),
('EXP-0001','RQ05','Validado',NULL,'U003', DATE_SUB(NOW(), INTERVAL 14 DAY)),
('EXP-0001','RQ06','Observado','Adeudo pendiente de laboratorio: falta enviar el voucher del último mes por correo','U003', DATE_SUB(NOW(), INTERVAL 13 DAY)),

-- EXP-0002 → En revisión (2 validados + 4 pendientes)
('EXP-0002','RQ01','Validado',NULL,'U002', DATE_SUB(NOW(), INTERVAL 10 DAY)),
('EXP-0002','RQ02','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ03','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ04','Pendiente',NULL,NULL,NULL),
('EXP-0002','RQ05','Validado',NULL,'U003', DATE_SUB(NOW(), INTERVAL 9 DAY)),
('EXP-0002','RQ06','Pendiente',NULL,NULL,NULL),

-- EXP-0003 / EXP-0004 → Pendiente (nada evaluado aún)
('EXP-0003','RQ01','Pendiente',NULL,NULL,NULL),
('EXP-0003','RQ02','Pendiente',NULL,NULL,NULL),
('EXP-0003','RQ03','Pendiente',NULL,NULL,NULL),
('EXP-0003','RQ04','Pendiente',NULL,NULL,NULL),
('EXP-0003','RQ05','Pendiente',NULL,NULL,NULL),
('EXP-0003','RQ06','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ01','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ02','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ03','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ04','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ05','Pendiente',NULL,NULL,NULL),
('EXP-0004','RQ06','Pendiente',NULL,NULL,NULL);
