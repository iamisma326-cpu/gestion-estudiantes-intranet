/*M!999999\- enable the sandbox mode */ 
-- MariaDB dump 10.19-12.3.2-MariaDB, for Linux (x86_64)
--
-- Host: localhost    Database: gestion_estudiantes
-- ------------------------------------------------------
-- Server version	12.3.2-MariaDB

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*M!100616 SET @OLD_NOTE_VERBOSITY=@@NOTE_VERBOSITY, NOTE_VERBOSITY=0 */;

--
-- Table structure for table `archivos`
--

DROP TABLE IF EXISTS `archivos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `archivos` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `entidad` varchar(30) NOT NULL,
  `registro` varchar(20) NOT NULL,
  `tipo_documento` varchar(30) NOT NULL,
  `mime` varchar(100) NOT NULL,
  `tamano` int(10) unsigned NOT NULL,
  `datos` mediumblob NOT NULL,
  `subido_por` varchar(60) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_archivos_dueno` (`entidad`,`registro`,`tipo_documento`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `archivos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `archivos` WRITE;
/*!40000 ALTER TABLE `archivos` DISABLE KEYS */;
INSERT INTO `archivos` VALUES
(1,'silabos','SIL001','silabo','application/pdf',478,'%PDF-1.4 1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj 3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj 4 0 obj<</Length 90>>stream BT /F1 14 Tf 72 720 Td (SILABO - Matematica Basica - IESTP Argentina - 2026-I) Tj ET endstream endobj 5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj trailer<</Root 1 0 R>>','secretaria','2026-09-06 22:25:15','2026-09-06 22:25:15'),
(2,'silabos','SIL002','silabo','application/pdf',476,'%PDF-1.4 1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj 3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj 4 0 obj<</Length 90>>stream BT /F1 14 Tf 72 720 Td (SILABO - Comunicacion - IESTP Argentina - 2026-I) Tj ET endstream endobj 5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj trailer<</Root 1 0 R>>','secretaria','2026-09-06 22:25:15','2026-09-06 22:25:15'),
(3,'pagos','R0007','voucher','image/png',70,'�PNG\r\n\Z\n\0\0\0\rIHDR\0\0\0\0\0\0\0\0\0ĉ\0\0\0\rIDATx�cd`�_\0���G��\0\0\0\0IEND�B`�','secretaria','2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `archivos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `asistencias`
--

DROP TABLE IF EXISTS `asistencias`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `asistencias` (
  `codigo` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `fecha` date NOT NULL,
  `estado` varchar(20) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_asistencias_dia` (`estudiante`,`unidad`,`fecha`),
  KEY `idx_asistencias_unidad_sem` (`unidad`,`semestre`),
  KEY `fk_asistencias_semestre` (`semestre`),
  CONSTRAINT `fk_asistencias_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_asistencias_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_asistencias_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `chk_asistencias_estado` CHECK (`estado` in ('Presente','Ausente','Tardanza'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `asistencias`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `asistencias` WRITE;
/*!40000 ALTER TABLE `asistencias` DISABLE KEYS */;
INSERT INTO `asistencias` VALUES
('A0001','E0001','ADS01','2026-I','2026-03-09','Presente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0002','E0001','ADS01','2026-I','2026-03-12','Presente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0003','E0001','ADS01','2026-I','2026-03-16','Tardanza','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0004','E0001','ADS01','2026-I','2026-03-19','Ausente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0005','E0001','ADS01','2026-I','2026-03-23','Presente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0006','E0002','ADS01','2026-I','2026-03-09','Presente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0007','E0002','ADS01','2026-I','2026-03-12','Ausente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0008','E0002','ADS01','2026-I','2026-03-16','Presente','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('A0009','E0001','ADS01','2026-I','2026-09-06','Presente','2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `asistencias` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `auto_asistencia_ventanas`
--

DROP TABLE IF EXISTS `auto_asistencia_ventanas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `auto_asistencia_ventanas` (
  `codigo` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  `turno` varchar(10) NOT NULL,
  `fecha` date NOT NULL,
  `hora_inicio` time NOT NULL,
  `hora_fin` time NOT NULL,
  `activa` tinyint(1) NOT NULL DEFAULT 1,
  `creado_por` varchar(60) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `idx_ventanas_activas` (`activa`,`fecha`,`unidad`),
  KEY `fk_ventanas_unidad` (`unidad`),
  KEY `fk_ventanas_turno` (`turno`),
  CONSTRAINT `fk_ventanas_turno` FOREIGN KEY (`turno`) REFERENCES `turnos` (`codigo`),
  CONSTRAINT `fk_ventanas_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `chk_ventanas_horas` CHECK (`hora_inicio` < `hora_fin`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `auto_asistencia_ventanas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `auto_asistencia_ventanas` WRITE;
/*!40000 ALTER TABLE `auto_asistencia_ventanas` DISABLE KEYS */;
INSERT INTO `auto_asistencia_ventanas` VALUES
('V0001','ADS01','M','2026-09-06','00:00:00','23:59:59',1,'docente','2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `auto_asistencia_ventanas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `bitacora`
--

DROP TABLE IF EXISTS `bitacora`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `bitacora` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `fecha` datetime NOT NULL DEFAULT current_timestamp(),
  `usuario` varchar(60) NOT NULL,
  `rol` varchar(20) DEFAULT NULL,
  `accion` varchar(120) NOT NULL,
  `detalle` varchar(500) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_bitacora_fecha` (`fecha`),
  KEY `idx_bitacora_usuario` (`usuario`)
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `bitacora`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `bitacora` WRITE;
/*!40000 ALTER TABLE `bitacora` DISABLE KEYS */;
INSERT INTO `bitacora` VALUES
(1,'2026-09-06 22:25:15','sistema','—','Instalación','Datos iniciales cargados (seed v1.0.0 — backend MySQL)'),
(2,'2026-09-06 23:02:37','admin','Administrador','Iniciar sesión','Rol: Administrador'),
(3,'2026-09-06 23:02:37','secretaria','Secretaría','Iniciar sesión','Rol: Secretaría'),
(4,'2026-09-06 23:02:37','tesoreria','Tesorería','Iniciar sesión','Rol: Tesorería'),
(5,'2026-09-06 23:02:37','74296138','Estudiante','Iniciar sesión','Rol: Estudiante'),
(6,'2026-09-06 23:02:38','docente','Docente','Iniciar sesión','Rol: Docente'),
(7,'2026-09-06 23:02:38','secretaria','Secretaría','Iniciar trámite de matrícula','MAT-2026I-004 — E0004'),
(8,'2026-09-06 23:02:38','secretaria','Secretaría','Subir voucher','R0007 — E0004'),
(9,'2026-09-06 23:02:38','tesoreria','Tesorería','Aprobar voucher','R0007 — E0004'),
(10,'2026-09-06 23:02:38','secretaria','Secretaría','Aprobar foto','E0004'),
(11,'2026-09-06 23:02:38','secretaria','Secretaría','Conformidad final de matrícula','MAT-2026I-004'),
(12,'2026-09-06 23:02:38','secretaria','Secretaría','Cambio de turno aplicado','MAT-2026I-003: N → M'),
(13,'2026-09-06 23:02:38','secretaria','Secretaría','Actualizar trámite','T0003 → Aprobado'),
(14,'2026-09-06 23:02:38','secretaria','Secretaría','Solicitar trámite','T0006 — Carné de Medio Pasaje (E0001)'),
(15,'2026-09-06 23:02:38','secretaria','Secretaría','Emitir carné de medio pasaje','CMP-002 — E0001 (Renovación)'),
(16,'2026-09-06 23:02:38','secretaria','Secretaría','Actualizar trámite','T0006 → Aprobado'),
(17,'2026-09-06 23:02:38','docente','Docente','Guardar nota','N0008 E0001 ADS01 15'),
(18,'2026-09-06 23:02:38','docente','Docente','Guardar nota','N0009 E0002 ADS01 9'),
(19,'2026-09-06 23:02:38','74296138','Estudiante','Responder encuesta','ENC01'),
(20,'2026-09-06 23:02:38','docente','Docente','Actualizar evaluación','EV0001 Parcial 1 2026-05-20');
/*!40000 ALTER TABLE `bitacora` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `carnes`
--

DROP TABLE IF EXISTS `carnes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `carnes` (
  `codigo` varchar(20) NOT NULL,
  `tramite` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `tipo_emision` varchar(20) NOT NULL,
  `fecha_emision` date NOT NULL,
  `vigencia_hasta` date NOT NULL,
  `estado` varchar(20) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_carnes_tramite` (`tramite`),
  KEY `fk_carnes_estudiante` (`estudiante`),
  KEY `fk_carnes_semestre` (`semestre`),
  CONSTRAINT `fk_carnes_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_carnes_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_carnes_tramite` FOREIGN KEY (`tramite`) REFERENCES `tramites` (`codigo`),
  CONSTRAINT `chk_carnes_emision` CHECK (`tipo_emision` in ('Nueva','Renovación')),
  CONSTRAINT `chk_carnes_estado` CHECK (`estado` in ('Emitido','Entregado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `carnes`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `carnes` WRITE;
/*!40000 ALTER TABLE `carnes` DISABLE KEYS */;
INSERT INTO `carnes` VALUES
('CMP-002','T0006','E0001','2026-I','Renovación','2026-09-06','2026-08-28','Emitido','2026-09-06 23:02:38','2026-09-06 23:02:38'),
('CMP-2026I-001','T0001','E0001','2026-I','Nueva','2026-03-22','2026-08-28','Emitido','2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `carnes` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `carreras`
--

DROP TABLE IF EXISTS `carreras`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `carreras` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(120) NOT NULL,
  `descripcion` varchar(255) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `carreras`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `carreras` WRITE;
/*!40000 ALTER TABLE `carreras` DISABLE KEYS */;
INSERT INTO `carreras` VALUES
('ADM','Administración de Empresas','Carrera de gestión y negocios','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CEI','Computación e Informática','Carrera tecnológica de sistemas y software','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CON','Contabilidad','Carrera de contabilidad y finanzas','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `carreras` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `certificados_externos`
--

DROP TABLE IF EXISTS `certificados_externos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `certificados_externos` (
  `codigo` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `curso` varchar(20) NOT NULL,
  `nombre_archivo` varchar(255) DEFAULT NULL,
  `fecha_registro` date NOT NULL,
  `validado` tinyint(1) NOT NULL DEFAULT 0,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_certificados_est_curso` (`estudiante`,`curso`),
  KEY `fk_cert_curso` (`curso`),
  CONSTRAINT `fk_cert_curso` FOREIGN KEY (`curso`) REFERENCES `cursos_externos` (`codigo`),
  CONSTRAINT `fk_cert_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `certificados_externos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `certificados_externos` WRITE;
/*!40000 ALTER TABLE `certificados_externos` DISABLE KEYS */;
/*!40000 ALTER TABLE `certificados_externos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `ciclos`
--

DROP TABLE IF EXISTS `ciclos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `ciclos` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(60) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `ciclos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `ciclos` WRITE;
/*!40000 ALTER TABLE `ciclos` DISABLE KEYS */;
INSERT INTO `ciclos` VALUES
('C1','1° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('C2','2° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('C3','3° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('C4','4° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('C5','5° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('C6','6° ciclo','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `ciclos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `conceptos_pago`
--

DROP TABLE IF EXISTS `conceptos_pago`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `conceptos_pago` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(120) NOT NULL,
  `monto` decimal(10,2) NOT NULL,
  `tipo` varchar(20) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  CONSTRAINT `chk_conceptos_monto` CHECK (`monto` >= 0),
  CONSTRAINT `chk_conceptos_tipo` CHECK (`tipo` in ('Matrícula','Mensual','Trámite','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `conceptos_pago`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `conceptos_pago` WRITE;
/*!40000 ALTER TABLE `conceptos_pago` DISABLE KEYS */;
INSERT INTO `conceptos_pago` VALUES
('CP01','Derecho de matrícula',80.00,'Matrícula','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CP02','Mensualidad laboratorio',50.00,'Mensual','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CP03','Carné de medio pasaje',15.00,'Trámite','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CP04','Duplicado de carné',10.00,'Trámite','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CP05','Cargo por matrícula extemporánea',20.00,'Matrícula','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `conceptos_pago` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `cursos_externos`
--

DROP TABLE IF EXISTS `cursos_externos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `cursos_externos` (
  `codigo` varchar(20) NOT NULL,
  `nombre` varchar(255) NOT NULL,
  `entidad` varchar(150) NOT NULL,
  `url` varchar(500) NOT NULL,
  `categoria` varchar(30) NOT NULL,
  `duracion` varchar(60) DEFAULT NULL,
  `certificado` tinyint(1) NOT NULL DEFAULT 0,
  `activo` tinyint(1) NOT NULL DEFAULT 1,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  CONSTRAINT `chk_cursos_cat` CHECK (`categoria` in ('Tecnología','Ofimática','Idiomas','Soft skills','Emprendimiento','Otro'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `cursos_externos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `cursos_externos` WRITE;
/*!40000 ALTER TABLE `cursos_externos` DISABLE KEYS */;
INSERT INTO `cursos_externos` VALUES
('CE001','Portal de Capacitación Laboral (200+ cursos: Excel, Python, marketing, ofimática y más)','MTPE — Ministerio de Trabajo','https://capacitacionlaboral.trabajo.gob.pe/cursos/','Otro','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE002','Becas Grupo Romero — emprendimiento y empleabilidad','Fundación Romero','https://www.becasgruporomero.pe','Emprendimiento','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE003','Cursos MOOC del Estado (ENAP)','SERVIR — Plataforma del Estado Peruano','https://www.gob.pe/cursosmooc','Otro','4-8 sem',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE004','Formación digital de Google (ex Actívate)','Grow with Google','https://grow.google/intl/es_la/','Tecnología','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE005','Ciberseguridad, redes y programación','Cisco Networking Academy','https://www.netacad.com/es','Tecnología','15-30 h',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE006','IA, nube y datos (rutas con insignias)','Microsoft Learn','https://learn.microsoft.com/es-es/training/','Tecnología','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE007','Habilidades digitales y datos con credenciales','IBM SkillsBuild','https://skillsbuild.org/','Tecnología','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('CE008','Agregador de cursos, becas y voluntariados','Formate.pe','https://www.formate.pe/','Otro','Variada',1,1,'2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `cursos_externos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `docentes`
--

DROP TABLE IF EXISTS `docentes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `docentes` (
  `codigo` varchar(20) NOT NULL,
  `usuario_cod` varchar(20) DEFAULT NULL,
  `nombre` varchar(80) NOT NULL,
  `apellido` varchar(80) NOT NULL,
  `email` varchar(120) DEFAULT NULL,
  `telefono` varchar(30) DEFAULT NULL,
  `especialidad` varchar(120) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_docentes_email` (`email`),
  KEY `fk_docentes_usuario` (`usuario_cod`),
  CONSTRAINT `fk_docentes_usuario` FOREIGN KEY (`usuario_cod`) REFERENCES `usuarios` (`codigo`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `docentes`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `docentes` WRITE;
/*!40000 ALTER TABLE `docentes` DISABLE KEYS */;
INSERT INTO `docentes` VALUES
('D001','U005','Roberto','Quispe Mamani','rquispe@istpargentina.edu.pe','987654321','Desarrollo de Software','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('D002',NULL,'Elena','Vargas Ccama','evargas@istpargentina.edu.pe','987654322','Matemática','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `docentes` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `encuestas`
--

DROP TABLE IF EXISTS `encuestas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `encuestas` (
  `codigo` varchar(20) NOT NULL,
  `titulo` varchar(200) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `curso` varchar(10) NOT NULL,
  `docente` varchar(20) NOT NULL,
  `preguntas` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`preguntas`)),
  `activa` tinyint(1) NOT NULL DEFAULT 1,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `idx_encuestas_activas` (`activa`,`semestre`),
  KEY `fk_encuestas_semestre` (`semestre`),
  KEY `fk_encuestas_curso` (`curso`),
  KEY `fk_encuestas_docente` (`docente`),
  CONSTRAINT `fk_encuestas_curso` FOREIGN KEY (`curso`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `fk_encuestas_docente` FOREIGN KEY (`docente`) REFERENCES `docentes` (`codigo`),
  CONSTRAINT `fk_encuestas_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `encuestas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `encuestas` WRITE;
/*!40000 ALTER TABLE `encuestas` DISABLE KEYS */;
INSERT INTO `encuestas` VALUES
('ENC01','Evaluación docente — Algorítmica y Estructura de Datos','2026-I','ADS01','D001','[\"Domina el tema que enseña\",\"Explica con claridad\",\"Cumple el horario de clases\",\"Evalúa conforme a lo enseñado\",\"Fomenta la participación\"]',1,'2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `encuestas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `encuestas_respuestas`
--

DROP TABLE IF EXISTS `encuestas_respuestas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `encuestas_respuestas` (
  `codigo` varchar(20) NOT NULL,
  `encuesta` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `respuestas` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (json_valid(`respuestas`)),
  `fecha` date NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_respuestas_encuesta_est` (`encuesta`,`estudiante`),
  KEY `fk_respuestas_estudiante` (`estudiante`),
  CONSTRAINT `fk_respuestas_encuesta` FOREIGN KEY (`encuesta`) REFERENCES `encuestas` (`codigo`) ON DELETE CASCADE,
  CONSTRAINT `fk_respuestas_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `encuestas_respuestas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `encuestas_respuestas` WRITE;
/*!40000 ALTER TABLE `encuestas_respuestas` DISABLE KEYS */;
INSERT INTO `encuestas_respuestas` VALUES
('ER001','ENC01','E0001','[5,4,5,4,3]','2026-09-06','2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `encuestas_respuestas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `estudiantes`
--

DROP TABLE IF EXISTS `estudiantes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `estudiantes` (
  `codigo` varchar(20) NOT NULL,
  `apellidos` varchar(100) NOT NULL,
  `nombres` varchar(100) NOT NULL,
  `dni` char(8) NOT NULL,
  `fecha_nac` date NOT NULL,
  `sexo` char(1) NOT NULL,
  `direccion` varchar(255) NOT NULL,
  `distrito` varchar(100) NOT NULL,
  `telefono` varchar(30) DEFAULT NULL,
  `correo` varchar(120) DEFAULT NULL,
  `estado_civil` varchar(20) DEFAULT NULL,
  `ocupacion` varchar(100) DEFAULT NULL,
  `foto_estado` varchar(20) NOT NULL DEFAULT 'Sin foto',
  `motivo_rechazo_foto` varchar(255) DEFAULT NULL,
  `reintentos_foto` int(11) NOT NULL DEFAULT 0,
  `fecha_aprobacion_foto` date DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_estudiantes_dni` (`dni`),
  CONSTRAINT `chk_estudiantes_sexo` CHECK (`sexo` in ('M','F')),
  CONSTRAINT `chk_estudiantes_fotoestado` CHECK (`foto_estado` in ('Sin foto','Pendiente','Aprobada','Rechazada')),
  CONSTRAINT `chk_estudiantes_reintentos` CHECK (`reintentos_foto` >= 0 and `reintentos_foto` <= 3)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `estudiantes`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `estudiantes` WRITE;
/*!40000 ALTER TABLE `estudiantes` DISABLE KEYS */;
INSERT INTO `estudiantes` VALUES
('E0001','Espinoza','Carlos Ismael','74296138','1998-03-15','M','Av. Los Próceres 1250','San Juan de Lurigancho','97429613','carlosismael.espinoza@gmail.com','Soltero(a)','Estudiante','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0002','Flores Soto','María','71893456','1999-07-22','F','Jr. Lima 455','Cercado de Lima','97189345','maria.flores@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0003','Rojas Vega','Carlos','70456123','2000-11-02','M','Av. Brasil 2100','Magdalena del Mar','97045612','carlos.rojas@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0004','Huamán Ccahuana','Rosa','73451209','1997-01-30','F','Calle Las Begonias 320','Jesús María','97345120','rosa.huaman@gmail.com','Soltero(a)','Estudiante','Aprobada',NULL,0,'2026-09-06','2026-09-06 22:25:14','2026-09-06 23:02:38'),
('E0005','Torres Apaza','Luis','74567890','2001-05-18','M','Av. Aviación 3500','San Borja','97456789','luis.torres@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0006','Mendoza Ríos','Ana','75678901','2000-09-09','F','Jr. Huancavelica 210','Cercado de Lima','97567890','ana.mendoza@gmail.com','Soltero(a)','Estudiante','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0007','Cruz Ramos','Diego','76789012','1999-12-25','M','Av. Túpac Amaru 890','Comas','97678901','diego.cruz@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0008','Paredes Linares','Gabriela','77890123','2002-02-14','F','Av. Universitaria 1500','San Miguel','97789012','gabriela.paredes@gmail.com','Soltero(a)','Estudiante','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0009','Salazar Choque','Pedro','78901234','1998-08-08','M','Av. Del Aire 445','San Luis','97890123','pedro.salazar@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0010','Ramírez Nina','Sofía','79012345','2001-06-21','F','Jr. Lampa 780','Cercado de Lima','97901234','sofia.ramirez@gmail.com','Soltero(a)','Estudiante','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0011','Castillo Tello','Marco','70123456','2000-04-03','M','Av. Sucre 560','Los Olivos','97012345','marco.castillo@gmail.com','Soltero(a)','Trabaja','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('E0012','Espinoza Cueto','Valeria','71234590','2002-10-17','F','Av. Bolívar 1215','Pueblo Libre','97123459','valeria.espinoza@gmail.com','Soltero(a)','Estudiante','Sin foto',NULL,0,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `estudiantes` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `evaluaciones`
--

DROP TABLE IF EXISTS `evaluaciones`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `evaluaciones` (
  `codigo` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `tipo` varchar(20) NOT NULL,
  `fecha` date NOT NULL,
  `hora_inicio` time DEFAULT NULL,
  `hora_fin` time DEFAULT NULL,
  `peso` decimal(5,2) DEFAULT NULL,
  `observaciones` varchar(255) DEFAULT NULL,
  `creado_por` varchar(60) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_evaluaciones_ust` (`unidad`,`semestre`,`tipo`),
  KEY `fk_evaluaciones_semestre` (`semestre`),
  CONSTRAINT `fk_evaluaciones_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_evaluaciones_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `chk_evaluaciones_tipo` CHECK (`tipo` in ('Parcial 1','Parcial 2','Examen Final','Proyecto Final')),
  CONSTRAINT `chk_evaluaciones_peso` CHECK (`peso` is null or `peso` >= 0 and `peso` <= 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `evaluaciones`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `evaluaciones` WRITE;
/*!40000 ALTER TABLE `evaluaciones` DISABLE KEYS */;
INSERT INTO `evaluaciones` VALUES
('EV0001','ADS01','2026-I','Parcial 1','2026-05-20',NULL,NULL,25.00,'','D001','2026-09-06 22:25:15','2026-09-06 23:02:38'),
('EV0002','ADS01','2026-I','Parcial 2','2026-06-20','08:00:00','10:00:00',20.00,'Tema 5-8','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0003','ADS01','2026-I','Examen Final','2026-07-15','08:00:00','11:00:00',30.00,'','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0004','ADS01','2026-I','Proyecto Final','2026-07-10',NULL,NULL,30.00,'Entrega en grupo de 3','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0005','COM01','2026-I','Parcial 1','2026-05-16','10:00:00','12:00:00',20.00,'','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0006','COM01','2026-I','Parcial 2','2026-06-21','10:00:00','12:00:00',20.00,'','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0007','COM01','2026-I','Examen Final','2026-07-16','10:00:00','13:00:00',30.00,'','D001','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('EV0008','COM01','2026-I','Proyecto Final','2026-07-11',NULL,NULL,30.00,'Ensayo argumentativo','D001','2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `evaluaciones` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `horarios`
--

DROP TABLE IF EXISTS `horarios`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `horarios` (
  `codigo` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  `carrera` varchar(10) NOT NULL,
  `ciclo` varchar(10) NOT NULL,
  `turno` varchar(10) NOT NULL,
  `seccion` varchar(10) NOT NULL,
  `dia` varchar(4) NOT NULL,
  `hora_inicio` time NOT NULL,
  `hora_fin` time NOT NULL,
  `aula` varchar(60) DEFAULT NULL,
  `docente` varchar(20) DEFAULT NULL,
  `cupo_total` int(11) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `idx_horarios_ubic` (`carrera`,`ciclo`,`turno`),
  KEY `idx_horarios_docente` (`docente`),
  KEY `idx_horarios_unidad` (`unidad`),
  KEY `fk_horarios_ciclo` (`ciclo`),
  KEY `fk_horarios_turno` (`turno`),
  CONSTRAINT `fk_horarios_carrera` FOREIGN KEY (`carrera`) REFERENCES `carreras` (`codigo`),
  CONSTRAINT `fk_horarios_ciclo` FOREIGN KEY (`ciclo`) REFERENCES `ciclos` (`codigo`),
  CONSTRAINT `fk_horarios_docente` FOREIGN KEY (`docente`) REFERENCES `docentes` (`codigo`),
  CONSTRAINT `fk_horarios_turno` FOREIGN KEY (`turno`) REFERENCES `turnos` (`codigo`),
  CONSTRAINT `fk_horarios_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `chk_horarios_dia` CHECK (`dia` in ('LU','MA','MI','JU','VI','SA')),
  CONSTRAINT `chk_horarios_horas` CHECK (`hora_inicio` < `hora_fin`),
  CONSTRAINT `chk_horarios_cupo` CHECK (`cupo_total` >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `horarios`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `horarios` WRITE;
/*!40000 ALTER TABLE `horarios` DISABLE KEYS */;
INSERT INTO `horarios` VALUES
('H0001','ADS01','CEI','C2','M','AB','LU','08:00:00','10:30:00','A-201','D001',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0002','ADS01','CEI','C2','M','AB','JU','08:00:00','10:30:00','A-201','D001',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0003','MAT01','CEI','C1','M','AB','MA','10:45:00','13:15:00','A-102','D002',42,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0004','COM01','CEI','C1','M','AB','MI','08:00:00','10:30:00','A-103',NULL,35,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0005','ING01','CEI','C1','M','AB','VI','14:00:00','16:00:00','A-104',NULL,30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0006','CFD01','CEI','C1','M','AB','SA','08:00:00','10:00:00','Cancha',NULL,50,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('H0007','CON01','CON','C1','N','AB','LU','18:00:00','21:00:00','B-101','D002',40,'2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `horarios` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `matricula_cursos`
--

DROP TABLE IF EXISTS `matricula_cursos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `matricula_cursos` (
  `matricula` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  PRIMARY KEY (`matricula`,`unidad`),
  KEY `idx_mc_unidad` (`unidad`),
  CONSTRAINT `fk_mc_matricula` FOREIGN KEY (`matricula`) REFERENCES `matriculas` (`codigo`) ON DELETE CASCADE,
  CONSTRAINT `fk_mc_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `matricula_cursos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `matricula_cursos` WRITE;
/*!40000 ALTER TABLE `matricula_cursos` DISABLE KEYS */;
/*!40000 ALTER TABLE `matricula_cursos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `matriculas`
--

DROP TABLE IF EXISTS `matriculas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `matriculas` (
  `codigo` varchar(20) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `carrera` varchar(10) NOT NULL,
  `ciclo` varchar(10) NOT NULL,
  `turno` varchar(10) NOT NULL,
  `tipo` varchar(30) NOT NULL,
  `condicion` varchar(40) NOT NULL,
  `estado` varchar(20) NOT NULL,
  `etapa` varchar(30) DEFAULT NULL,
  `voucher_ok` tinyint(1) NOT NULL DEFAULT 0,
  `foto_ok` tinyint(1) NOT NULL DEFAULT 0,
  `fecha_conformidad` date DEFAULT NULL,
  `conformidad_por` varchar(60) DEFAULT NULL,
  `fecha` date DEFAULT NULL,
  `observaciones_cursos` varchar(500) DEFAULT NULL,
  `turno_origen` varchar(10) DEFAULT NULL,
  `estado_vigente` varchar(20) GENERATED ALWAYS AS (if(`estado` = 'Anulada',NULL,`estado`)) STORED,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_mat_vigente` (`estudiante`,`semestre`,`estado_vigente`),
  KEY `idx_matriculas_filtro` (`semestre`,`carrera`,`turno`,`estado`),
  KEY `idx_matriculas_estudiante` (`estudiante`),
  KEY `fk_mat_carrera` (`carrera`),
  KEY `fk_mat_ciclo` (`ciclo`),
  KEY `fk_mat_turno` (`turno`),
  CONSTRAINT `fk_mat_carrera` FOREIGN KEY (`carrera`) REFERENCES `carreras` (`codigo`),
  CONSTRAINT `fk_mat_ciclo` FOREIGN KEY (`ciclo`) REFERENCES `ciclos` (`codigo`),
  CONSTRAINT `fk_mat_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_mat_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_mat_turno` FOREIGN KEY (`turno`) REFERENCES `turnos` (`codigo`),
  CONSTRAINT `chk_mat_estado` CHECK (`estado` in ('En trámite','Matriculado','Reservada','Anulada')),
  CONSTRAINT `chk_mat_condicion` CHECK (`condicion` in ('Ingresante','Promovido','Promovido con curso a cargo','Repitente','Reingresante','Traslado')),
  CONSTRAINT `chk_mat_tipo` CHECK (`tipo` in ('Ordinaria','Extemporánea','Extraordinaria','Traslado Interno','Traslado Externo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `matriculas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `matriculas` WRITE;
/*!40000 ALTER TABLE `matriculas` DISABLE KEYS */;
INSERT INTO `matriculas` VALUES
('MAT-2026I-001','2026-I','E0001','CEI','C1','M','Ordinaria','Ingresante','Matriculado','Matriculado',1,1,'2026-03-11','secretaria','2026-03-11','',NULL,'Matriculado','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('MAT-2026I-002','2026-I','E0002','CON','C1','N','Ordinaria','Ingresante','Matriculado','Matriculado',1,1,'2026-03-12','secretaria','2026-03-12','',NULL,'Matriculado','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('MAT-2026I-003','2026-I','E0003','CEI','C1','M','Ordinaria','Ingresante','Matriculado','Matriculado',1,1,'2026-03-13','secretaria','2026-03-13','','N','Matriculado','2026-09-06 22:25:14','2026-09-06 23:02:38'),
('MAT-2026I-004','2026-I','E0004','CEI','C1','M','Ordinaria','Ingresante','Matriculado','Matriculado',1,1,'2026-09-06','secretaria','2026-09-06','',NULL,'Matriculado','2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `matriculas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `meta`
--

DROP TABLE IF EXISTS `meta`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `meta` (
  `clave` varchar(50) NOT NULL,
  `valor` varchar(255) NOT NULL,
  PRIMARY KEY (`clave`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `meta`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `meta` WRITE;
/*!40000 ALTER TABLE `meta` DISABLE KEYS */;
INSERT INTO `meta` VALUES
('schema_version','1.0.0'),
('seed_version','1.0.0');
/*!40000 ALTER TABLE `meta` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `notas`
--

DROP TABLE IF EXISTS `notas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `notas` (
  `codigo` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `unidad` varchar(10) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `nota` decimal(4,2) NOT NULL,
  `estado` varchar(20) NOT NULL,
  `veces` int(11) NOT NULL DEFAULT 1,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_notas_estudiante_unidad_sem` (`estudiante`,`unidad`,`semestre`),
  KEY `idx_notas_estudiante_sem` (`estudiante`,`semestre`),
  KEY `fk_notas_unidad` (`unidad`),
  KEY `fk_notas_semestre` (`semestre`),
  CONSTRAINT `fk_notas_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_notas_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_notas_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `chk_notas_rango` CHECK (`nota` >= 0 and `nota` <= 20),
  CONSTRAINT `chk_notas_estado` CHECK (`estado` in ('Pendiente','Aprobado','Desaprobado')),
  CONSTRAINT `chk_notas_veces` CHECK (`veces` >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `notas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `notas` WRITE;
/*!40000 ALTER TABLE `notas` DISABLE KEYS */;
INSERT INTO `notas` VALUES
('N0001','E0001','MAT01','2025-II',16.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0002','E0001','COM01','2025-II',15.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0003','E0001','ING01','2025-II',11.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0004','E0001','CFD01','2025-II',10.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0005','E0002','MAT01','2025-II',9.00,'Desaprobado',2,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0006','E0002','COM01','2025-II',14.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0007','E0003','MAT01','2025-II',13.00,'Aprobado',1,'2026-09-06 22:25:15','2026-09-06 22:25:15'),
('N0008','E0001','ADS01','2026-I',15.00,'Aprobado',1,'2026-09-06 23:02:38','2026-09-06 23:02:38'),
('N0009','E0002','ADS01','2026-I',9.00,'Desaprobado',1,'2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `notas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `notificaciones`
--

DROP TABLE IF EXISTS `notificaciones`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `notificaciones` (
  `id` bigint(20) unsigned NOT NULL AUTO_INCREMENT,
  `destinatario` varchar(60) NOT NULL,
  `tipo` varchar(60) NOT NULL,
  `mensaje` varchar(500) NOT NULL,
  `leida` tinyint(1) NOT NULL DEFAULT 0,
  `email_simulado` tinyint(1) NOT NULL DEFAULT 1,
  `fecha` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_notif_destinatario` (`destinatario`,`leida`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `notificaciones`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `notificaciones` WRITE;
/*!40000 ALTER TABLE `notificaciones` DISABLE KEYS */;
INSERT INTO `notificaciones` VALUES
(1,'E0001','Bienvenida','Bienvenido(a) al Portal de Matrícula Integrada. Su matrícula 2026-I está confirmada.',0,1,'2026-09-06 22:25:15'),
(2,'E0001','Carné listo','Su Carné de Medio Pasaje está listo para recojo en Secretaría.',0,1,'2026-09-06 22:25:15'),
(3,'E0004','Voucher recibido','Su voucher de matrícula fue recibido y está pendiente de validación por Tesorería (R0007).',0,1,'2026-09-06 23:02:38'),
(4,'E0004','Voucher aprobado','Su voucher de matrícula (R0007) fue aprobado por Tesorería.',0,1,'2026-09-06 23:02:38'),
(5,'E0004','Foto aprobada','Su fotografía fue aprobada por Secretaría Académica.',0,1,'2026-09-06 23:02:38'),
(6,'E0004','Matrícula finalizada','Su matrícula MAT-2026I-004 fue confirmada por Secretaría. Ya puede descargar su Ficha de Matrícula y solicitar su Carné de Medio Pasaje.',0,1,'2026-09-06 23:02:38'),
(7,'E0001','Asistencia registrada','Tu asistencia a Algorítmica y Estructura de Datos fue registrada (auto-asistencia).',0,1,'2026-09-06 23:02:38');
/*!40000 ALTER TABLE `notificaciones` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `pagos`
--

DROP TABLE IF EXISTS `pagos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `pagos` (
  `codigo` varchar(20) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `concepto` varchar(10) NOT NULL,
  `monto` decimal(10,2) NOT NULL,
  `fecha` date NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `tipo` varchar(20) NOT NULL,
  `voucher_estado` varchar(20) NOT NULL DEFAULT 'Sin voucher',
  `motivo_rechazo` varchar(255) DEFAULT NULL,
  `fecha_validacion` date DEFAULT NULL,
  `validado_por` varchar(60) DEFAULT NULL,
  `intentos` int(11) NOT NULL DEFAULT 0,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `idx_pagos_estudiante_sem` (`estudiante`,`semestre`,`tipo`),
  KEY `idx_pagos_voucher_pend` (`voucher_estado`),
  KEY `fk_pagos_concepto` (`concepto`),
  KEY `fk_pagos_semestre` (`semestre`),
  CONSTRAINT `fk_pagos_concepto` FOREIGN KEY (`concepto`) REFERENCES `conceptos_pago` (`codigo`),
  CONSTRAINT `fk_pagos_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_pagos_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `chk_pagos_monto` CHECK (`monto` >= 0.01),
  CONSTRAINT `chk_pagos_tipo` CHECK (`tipo` in ('Matrícula','Mensual','Trámite','Otro')),
  CONSTRAINT `chk_pagos_voucher` CHECK (`voucher_estado` in ('Sin voucher','Pendiente','Aprobado','Rechazado'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `pagos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `pagos` WRITE;
/*!40000 ALTER TABLE `pagos` DISABLE KEYS */;
INSERT INTO `pagos` VALUES
('R0001','E0001','CP01',80.00,'2026-03-11','2026-I','Matrícula','Aprobado',NULL,'2026-03-11','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0002','E0002','CP01',80.00,'2026-03-12','2026-I','Matrícula','Aprobado',NULL,'2026-03-12','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0003','E0003','CP01',80.00,'2026-03-13','2026-I','Matrícula','Aprobado',NULL,'2026-03-13','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0004','E0002','CP02',50.00,'2026-04-10','2026-I','Mensual','Aprobado',NULL,'2026-04-10','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0005','E0003','CP03',15.00,'2026-04-12','2026-I','Trámite','Aprobado',NULL,'2026-04-12','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0006','E0004','CP02',50.00,'2026-04-14','2026-I','Mensual','Aprobado',NULL,'2026-04-14','tesoreria',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('R0007','E0004','CP01',80.00,'2026-09-06','2026-I','Matrícula','Aprobado',NULL,'2026-09-06','tesoreria',1,'2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `pagos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `secuencias_codigo`
--

DROP TABLE IF EXISTS `secuencias_codigo`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `secuencias_codigo` (
  `entidad` varchar(30) NOT NULL,
  `prefijo` varchar(10) NOT NULL,
  `ancho` int(11) NOT NULL DEFAULT 3,
  `siguiente` int(10) unsigned NOT NULL DEFAULT 1,
  PRIMARY KEY (`entidad`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `secuencias_codigo`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `secuencias_codigo` WRITE;
/*!40000 ALTER TABLE `secuencias_codigo` DISABLE KEYS */;
INSERT INTO `secuencias_codigo` VALUES
('asistencias','A',4,10),
('autoAsistenciaVentanas','V',4,2),
('carnes','CMP-',3,3),
('certificadosExternos','CX',3,1),
('cursosExternos','CE',3,9),
('docentes','D',3,3),
('encuestas','ENC',3,2),
('encuestasRespuestas','ER',3,2),
('estudiantes','E',4,13),
('evaluaciones','EV',4,9),
('horarios','H',4,8),
('matriculas','MAT-',3,5),
('notas','N',4,10),
('pagos','R',4,8),
('silabos','SIL',3,3),
('tramites','T',4,7);
/*!40000 ALTER TABLE `secuencias_codigo` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `semestres`
--

DROP TABLE IF EXISTS `semestres`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `semestres` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(30) NOT NULL,
  `fecha_inicio` date NOT NULL,
  `fecha_fin` date NOT NULL,
  `activo` tinyint(1) NOT NULL DEFAULT 0,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  CONSTRAINT `chk_semestres_fechas` CHECK (`fecha_inicio` < `fecha_fin`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `semestres`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `semestres` WRITE;
/*!40000 ALTER TABLE `semestres` DISABLE KEYS */;
INSERT INTO `semestres` VALUES
('2025-II','2025 - II','2025-09-15','2026-03-06',0,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I','2026 - I','2026-04-06','2026-08-28',1,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-II','2026 - II','2026-09-14','2027-02-05',0,'2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `semestres` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `sesiones`
--

DROP TABLE IF EXISTS `sesiones`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `sesiones` (
  `token` char(64) NOT NULL,
  `usuario_cod` varchar(20) NOT NULL,
  `creado` datetime NOT NULL DEFAULT current_timestamp(),
  `expira` datetime NOT NULL,
  PRIMARY KEY (`token`),
  KEY `idx_sesiones_usuario` (`usuario_cod`),
  CONSTRAINT `fk_sesiones_usuario` FOREIGN KEY (`usuario_cod`) REFERENCES `usuarios` (`codigo`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sesiones`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `sesiones` WRITE;
/*!40000 ALTER TABLE `sesiones` DISABLE KEYS */;
INSERT INTO `sesiones` VALUES
('17b71d5c992d8472614e7eb1bd6349acca811293672b7e646bf296ef7196b2d3','U003','2026-09-06 23:02:37','2026-09-07 07:02:37'),
('5e90bffbf6e8d2d08bd1409a4161210dafe64b4d9a2e3888521b05feca42e993','U004','2026-09-06 23:02:37','2026-09-07 07:02:37'),
('8eb1cafbde7f08f13669416b88d7fb47a3a926a10264d874a74132ba40603f33','U002','2026-09-06 23:02:37','2026-09-07 07:02:37'),
('c3128fb5ed7ffe3912604247f148f10e399b1c26209259db2a353d9e8d039b2f','U001','2026-09-06 23:02:37','2026-09-07 07:02:37'),
('d2203f4dfe17ccd8f7e18d84210f1fdf902dc3536e0811850b18ca8283a52e43','U005','2026-09-06 23:02:38','2026-09-07 07:02:38');
/*!40000 ALTER TABLE `sesiones` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `silabos`
--

DROP TABLE IF EXISTS `silabos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `silabos` (
  `codigo` varchar(20) NOT NULL,
  `curso` varchar(10) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `nombre_archivo` varchar(255) DEFAULT NULL,
  `subido_por` varchar(60) DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_silabos_curso_sem` (`curso`,`semestre`),
  KEY `fk_silabos_semestre` (`semestre`),
  CONSTRAINT `fk_silabos_curso` FOREIGN KEY (`curso`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `fk_silabos_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `silabos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `silabos` WRITE;
/*!40000 ALTER TABLE `silabos` DISABLE KEYS */;
INSERT INTO `silabos` VALUES
('SIL001','MAT01','2026-I','silabo_matematica_basica.pdf','secretaria','2026-09-06 22:25:15','2026-09-06 22:25:15'),
('SIL002','COM01','2026-I','silabo_comunicacion.pdf','secretaria','2026-09-06 22:25:15','2026-09-06 22:25:15');
/*!40000 ALTER TABLE `silabos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `tipos_matricula`
--

DROP TABLE IF EXISTS `tipos_matricula`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `tipos_matricula` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(60) NOT NULL,
  `recargo` decimal(5,2) NOT NULL DEFAULT 0.00,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  CONSTRAINT `chk_tipos_recargo` CHECK (`recargo` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `tipos_matricula`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `tipos_matricula` WRITE;
/*!40000 ALTER TABLE `tipos_matricula` DISABLE KEYS */;
INSERT INTO `tipos_matricula` VALUES
('TM1','Ordinaria',0.00,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('TM2','Extemporánea',25.00,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('TM3','Extraordinaria',0.00,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('TM4','Traslado Interno',0.00,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('TM5','Traslado Externo',0.00,'2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `tipos_matricula` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `tramite_requisitos`
--

DROP TABLE IF EXISTS `tramite_requisitos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `tramite_requisitos` (
  `tramite` varchar(20) NOT NULL,
  `indice` int(11) NOT NULL,
  `nombre` varchar(100) NOT NULL,
  `entregado` tinyint(1) NOT NULL DEFAULT 0,
  `validado` tinyint(1) NOT NULL DEFAULT 0,
  `observacion` varchar(255) DEFAULT NULL,
  `nombre_archivo` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`tramite`,`indice`),
  CONSTRAINT `fk_tramites_req` FOREIGN KEY (`tramite`) REFERENCES `tramites` (`codigo`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `tramite_requisitos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `tramite_requisitos` WRITE;
/*!40000 ALTER TABLE `tramite_requisitos` DISABLE KEYS */;
INSERT INTO `tramite_requisitos` VALUES
('T0001',0,'Copia de DNI',1,1,NULL,NULL),
('T0001',1,'Foto tamaño carnet',1,1,NULL,NULL),
('T0001',2,'Ficha de matrícula vigente',1,1,NULL,NULL),
('T0002',0,'Copia de DNI',1,1,NULL,NULL),
('T0003',0,'Solicitud escrita',0,0,NULL,NULL),
('T0003',1,'Ficha de matrícula vigente',0,0,NULL,NULL),
('T0004',0,'Copia de DNI',0,0,NULL,NULL),
('T0004',1,'Pago de derecho (recibo)',0,0,NULL,NULL),
('T0005',0,'Copia de DNI',0,0,NULL,NULL),
('T0005',1,'Foto tamaño carnet',0,0,NULL,NULL),
('T0005',2,'Ficha de matrícula vigente',0,0,NULL,NULL),
('T0006',0,'Copia de DNI',0,0,NULL,NULL),
('T0006',1,'Foto tamaño carnet',0,0,NULL,NULL),
('T0006',2,'Ficha de matrícula vigente',0,0,NULL,NULL);
/*!40000 ALTER TABLE `tramite_requisitos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `tramites`
--

DROP TABLE IF EXISTS `tramites`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `tramites` (
  `codigo` varchar(20) NOT NULL,
  `tipo` varchar(40) NOT NULL,
  `estudiante` varchar(20) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `fecha_solicitud` date NOT NULL,
  `estado` varchar(30) NOT NULL DEFAULT 'Pendiente',
  `datos` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`datos`)),
  `resolucion` varchar(500) DEFAULT NULL,
  `fecha_resolucion` date DEFAULT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `idx_tramites_estado` (`estado`),
  KEY `idx_tramites_estudiante` (`estudiante`),
  KEY `fk_tramites_semestre` (`semestre`),
  CONSTRAINT `fk_tramites_estudiante` FOREIGN KEY (`estudiante`) REFERENCES `estudiantes` (`codigo`),
  CONSTRAINT `fk_tramites_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `chk_tramites_tipo` CHECK (`tipo` in ('Carné de Medio Pasaje','Cambio de Turno','Constancia de Matrícula','Duplicado de Carné')),
  CONSTRAINT `chk_tramites_estado` CHECK (`estado` in ('Pendiente','En proceso','Aprobado','Rechazado','Listo para recojo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `tramites`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `tramites` WRITE;
/*!40000 ALTER TABLE `tramites` DISABLE KEYS */;
INSERT INTO `tramites` VALUES
('T0001','Carné de Medio Pasaje','E0001','2026-I','2026-03-20','Listo para recojo','{\"tipoEmision\":\"Nueva\"}','Carné emitido. Recojar en Secretaría con DNI.','2026-03-22','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('T0002','Constancia de Matrícula','E0002','2026-I','2026-03-25','Aprobado','{\"detalle\":\"Para trámite de transporte\"}','Constancia generada.','2026-03-26','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('T0003','Cambio de Turno','E0003','2026-I','2026-04-02','Aprobado','{\"turnoActual\":\"N\",\"turnoDeseado\":\"M\",\"carrera\":\"CEI\",\"ciclo\":\"C1\"}',NULL,'2026-09-06','2026-09-06 22:25:14','2026-09-06 23:02:38'),
('T0004','Duplicado de Carné','E0004','2026-I','2026-04-05','En proceso','{\"detalle\":\"Carné extraviado\"}',NULL,NULL,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('T0005','Carné de Medio Pasaje','E0005','2026-I','2026-04-08','Rechazado','{\"tipoEmision\":\"Nueva\"}','Sin matrícula vigente al momento de la solicitud.','2026-04-09','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('T0006','Carné de Medio Pasaje','E0001','2026-I','2026-09-06','Aprobado','{\"tipoEmision\":\"Renovación\"}',NULL,'2026-09-06','2026-09-06 23:02:38','2026-09-06 23:02:38');
/*!40000 ALTER TABLE `tramites` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `turnos`
--

DROP TABLE IF EXISTS `turnos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `turnos` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(60) NOT NULL,
  `horario` varchar(60) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `turnos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `turnos` WRITE;
/*!40000 ALTER TABLE `turnos` DISABLE KEYS */;
INSERT INTO `turnos` VALUES
('M','Mañana','08:00 - 12:30','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('N','Noche','18:00 - 22:30','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `turnos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `unidades_didacticas`
--

DROP TABLE IF EXISTS `unidades_didacticas`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `unidades_didacticas` (
  `codigo` varchar(10) NOT NULL,
  `nombre` varchar(150) NOT NULL,
  `carrera` varchar(10) NOT NULL,
  `ciclo` varchar(10) NOT NULL,
  `creditos` int(11) NOT NULL,
  `estado` varchar(20) NOT NULL DEFAULT 'Activo',
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  KEY `fk_ud_carrera` (`carrera`),
  KEY `fk_ud_ciclo` (`ciclo`),
  CONSTRAINT `fk_ud_carrera` FOREIGN KEY (`carrera`) REFERENCES `carreras` (`codigo`),
  CONSTRAINT `fk_ud_ciclo` FOREIGN KEY (`ciclo`) REFERENCES `ciclos` (`codigo`),
  CONSTRAINT `chk_ud_creditos` CHECK (`creditos` >= 0),
  CONSTRAINT `chk_ud_estado` CHECK (`estado` in ('Activo','Inactivo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `unidades_didacticas`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `unidades_didacticas` WRITE;
/*!40000 ALTER TABLE `unidades_didacticas` DISABLE KEYS */;
INSERT INTO `unidades_didacticas` VALUES
('ADS01','Algorítmica y Estructura de Datos','CEI','C2',4,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CFD01','Cultura Física y Deportes','CEI','C1',2,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('COM01','Comunicación','CEI','C1',3,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('CON01','Contabilidad General','CON','C1',4,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('ING01','Inglés I','CEI','C1',2,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('MAT01','Matemática Básica','CEI','C1',3,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('PR02','Programación II','CEI','C2',4,'Activo','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `unidades_didacticas` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `unidades_prerequisitos`
--

DROP TABLE IF EXISTS `unidades_prerequisitos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `unidades_prerequisitos` (
  `unidad` varchar(10) NOT NULL,
  `prerequisito` varchar(10) NOT NULL,
  PRIMARY KEY (`unidad`,`prerequisito`),
  KEY `fk_up_prereq` (`prerequisito`),
  CONSTRAINT `fk_up_prereq` FOREIGN KEY (`prerequisito`) REFERENCES `unidades_didacticas` (`codigo`),
  CONSTRAINT `fk_up_unidad` FOREIGN KEY (`unidad`) REFERENCES `unidades_didacticas` (`codigo`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `unidades_prerequisitos`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `unidades_prerequisitos` WRITE;
/*!40000 ALTER TABLE `unidades_prerequisitos` DISABLE KEYS */;
INSERT INTO `unidades_prerequisitos` VALUES
('PR02','ADS01'),
('ADS01','MAT01');
/*!40000 ALTER TABLE `unidades_prerequisitos` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `usuarios`
--

DROP TABLE IF EXISTS `usuarios`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `usuarios` (
  `codigo` varchar(20) NOT NULL,
  `usuario` varchar(60) NOT NULL,
  `clave_hash` varchar(255) NOT NULL,
  `rol` varchar(20) NOT NULL,
  `nombre` varchar(120) NOT NULL,
  `estado` varchar(20) NOT NULL DEFAULT 'Activo',
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_usuarios_usuario` (`usuario`),
  CONSTRAINT `chk_usuarios_rol` CHECK (`rol` in ('Administrador','Secretaría','Tesorería','Estudiante','Docente')),
  CONSTRAINT `chk_usuarios_estado` CHECK (`estado` in ('Activo','Inactivo'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `usuarios`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `usuarios` WRITE;
/*!40000 ALTER TABLE `usuarios` DISABLE KEYS */;
INSERT INTO `usuarios` VALUES
('U001','admin','$2y$12$PjsqPfxJvw9B8tlzO6Sxs.03vfHslRhHW36z02FWT5kXKNfXrWAk.','Administrador','Carlos Ramírez Soto','Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('U002','secretaria','$2y$12$7C5v5qUWFjaijLZGWIlIUuqMwZyXPpoF3S5M4yaqsFQ3Y5txb5Bxu','Secretaría','Lucía Fernández Rojas','Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('U003','tesoreria','$2y$12$HUI2cMjNmcwJc3sqYPvnI.q15n8nONtBM8o1gUDmxTXR5/Wvf7K/2','Tesorería','Marta Quispe Alanoca','Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('U004','74296138','$2y$12$ymET3IOXZ6so4JHx4HBYS.PPSg6zoSGCkBliev3IEDxc9nnEQmRpu','Estudiante','Carlos Ismael Espinoza','Activo','2026-09-06 22:25:14','2026-09-06 22:25:14'),
('U005','docente','$2y$12$Dbww0dgEUBB0xPQBYv99ZOTaR048z82jUVDfKT1ayZ4/jLShvCqcq','Docente','Roberto Quispe Mamani','Activo','2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `usuarios` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Table structure for table `vacantes`
--

DROP TABLE IF EXISTS `vacantes`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8mb4 */;
CREATE TABLE `vacantes` (
  `codigo` varchar(30) NOT NULL,
  `semestre` varchar(10) NOT NULL,
  `carrera` varchar(10) NOT NULL,
  `turno` varchar(10) NOT NULL,
  `total` int(11) NOT NULL,
  `creado` datetime DEFAULT current_timestamp(),
  `actualizado` datetime DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`codigo`),
  UNIQUE KEY `uq_vacantes_sct` (`semestre`,`carrera`,`turno`),
  KEY `fk_vacantes_carrera` (`carrera`),
  KEY `fk_vacantes_turno` (`turno`),
  CONSTRAINT `fk_vacantes_carrera` FOREIGN KEY (`carrera`) REFERENCES `carreras` (`codigo`),
  CONSTRAINT `fk_vacantes_semestre` FOREIGN KEY (`semestre`) REFERENCES `semestres` (`codigo`),
  CONSTRAINT `fk_vacantes_turno` FOREIGN KEY (`turno`) REFERENCES `turnos` (`codigo`),
  CONSTRAINT `chk_vacantes_total` CHECK (`total` >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `vacantes`
--

SET @OLD_AUTOCOMMIT=@@AUTOCOMMIT, @@AUTOCOMMIT=0;
LOCK TABLES `vacantes` WRITE;
/*!40000 ALTER TABLE `vacantes` DISABLE KEYS */;
INSERT INTO `vacantes` VALUES
('2026-I-ADM-M','2026-I','ADM','M',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I-ADM-N','2026-I','ADM','N',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I-CEI-M','2026-I','CEI','M',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I-CEI-N','2026-I','CEI','N',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I-CON-M','2026-I','CON','M',30,'2026-09-06 22:25:14','2026-09-06 22:25:14'),
('2026-I-CON-N','2026-I','CON','N',30,'2026-09-06 22:25:14','2026-09-06 22:25:14');
/*!40000 ALTER TABLE `vacantes` ENABLE KEYS */;
UNLOCK TABLES;
COMMIT;
SET AUTOCOMMIT=@OLD_AUTOCOMMIT;

--
-- Temporary table structure for view `vw_asistencia_curso`
--

DROP TABLE IF EXISTS `vw_asistencia_curso`;
/*!50001 DROP VIEW IF EXISTS `vw_asistencia_curso`*/;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
/*!50001 CREATE VIEW `vw_asistencia_curso` AS SELECT
 NULL AS `estudiante`,
 NULL AS `unidad`,
 NULL AS `semestre`,
 NULL AS `total`,
 NULL AS `asistidas`,
 NULL AS `porcentaje` */;
SET character_set_client = @saved_cs_client;

--
-- Temporary table structure for view `vw_encuesta_participacion`
--

DROP TABLE IF EXISTS `vw_encuesta_participacion`;
/*!50001 DROP VIEW IF EXISTS `vw_encuesta_participacion`*/;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
/*!50001 CREATE VIEW `vw_encuesta_participacion` AS SELECT
 NULL AS `codigo`,
 NULL AS `curso`,
 NULL AS `semestre`,
 NULL AS `respuestas`,
 NULL AS `participacion` */;
SET character_set_client = @saved_cs_client;

--
-- Temporary table structure for view `vw_ocupadas`
--

DROP TABLE IF EXISTS `vw_ocupadas`;
/*!50001 DROP VIEW IF EXISTS `vw_ocupadas`*/;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
/*!50001 CREATE VIEW `vw_ocupadas` AS SELECT
 NULL AS `semestre`,
 NULL AS `carrera`,
 NULL AS `turno`,
 NULL AS `ocupadas` */;
SET character_set_client = @saved_cs_client;

--
-- Temporary table structure for view `vw_promedio_ponderado`
--

DROP TABLE IF EXISTS `vw_promedio_ponderado`;
/*!50001 DROP VIEW IF EXISTS `vw_promedio_ponderado`*/;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8mb4;
/*!50001 CREATE VIEW `vw_promedio_ponderado` AS SELECT
 NULL AS `estudiante`,
 NULL AS `semestre`,
 NULL AS `promedio` */;
SET character_set_client = @saved_cs_client;

--
-- Dumping routines for database 'gestion_estudiantes'
--

--
-- Final view structure for view `vw_asistencia_curso`
--

/*!50001 DROP VIEW IF EXISTS `vw_asistencia_curso`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_uca1400_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `vw_asistencia_curso` AS select `a`.`estudiante` AS `estudiante`,`a`.`unidad` AS `unidad`,`a`.`semestre` AS `semestre`,count(0) AS `total`,sum(`a`.`estado` in ('Presente','Tardanza')) AS `asistidas`,round(100 * sum(`a`.`estado` in ('Presente','Tardanza')) / count(0),0) AS `porcentaje` from `asistencias` `a` group by `a`.`estudiante`,`a`.`unidad`,`a`.`semestre` */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;

--
-- Final view structure for view `vw_encuesta_participacion`
--

/*!50001 DROP VIEW IF EXISTS `vw_encuesta_participacion`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_uca1400_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `vw_encuesta_participacion` AS select `e`.`codigo` AS `codigo`,`e`.`curso` AS `curso`,`e`.`semestre` AS `semestre`,count(`er`.`codigo`) AS `respuestas`,round(100 * count(`er`.`codigo`) / nullif((select count(0) from (`matricula_cursos` `mc` join `matriculas` `m` on(`m`.`codigo` = `mc`.`matricula`)) where `mc`.`unidad` = `e`.`curso` and `m`.`semestre` = `e`.`semestre` and `m`.`estado` <> 'Anulada'),0),0) AS `participacion` from (`encuestas` `e` left join `encuestas_respuestas` `er` on(`er`.`encuesta` = `e`.`codigo`)) group by `e`.`codigo`,`e`.`curso`,`e`.`semestre` */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;

--
-- Final view structure for view `vw_ocupadas`
--

/*!50001 DROP VIEW IF EXISTS `vw_ocupadas`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_uca1400_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `vw_ocupadas` AS select `matriculas`.`semestre` AS `semestre`,`matriculas`.`carrera` AS `carrera`,`matriculas`.`turno` AS `turno`,count(0) AS `ocupadas` from `matriculas` where `matriculas`.`estado` = 'Matriculado' group by `matriculas`.`semestre`,`matriculas`.`carrera`,`matriculas`.`turno` */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;

--
-- Final view structure for view `vw_promedio_ponderado`
--

/*!50001 DROP VIEW IF EXISTS `vw_promedio_ponderado`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_uca1400_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `vw_promedio_ponderado` AS select `n`.`estudiante` AS `estudiante`,`n`.`semestre` AS `semestre`,round(sum(`n`.`nota` * `u`.`creditos`) / nullif(sum(`u`.`creditos`),0),2) AS `promedio` from (`notas` `n` join `unidades_didacticas` `u` on(`u`.`codigo` = `n`.`unidad`)) where `n`.`estado` <> 'Pendiente' group by `n`.`estudiante`,`n`.`semestre` */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*M!100616 SET NOTE_VERBOSITY=@OLD_NOTE_VERBOSITY */;

-- Dump completed on 2026-09-10  0:25:54
