# Instituto Argentina — Sistema Web de Gestión de Estudiantes

Sistema administrativo para el Instituto Argentina (Instituto Superior Tecnológico, Lima — Perú), enfocado en **matrículas, trámites del estudiante y pagos**.

Carreras: Computación e Informática (CEI) · Contabilidad (CON) · Administración de Empresas (ADM)

> El registro de notas lo realizan los docentes en el sistema del MINEDU (SIGA/SIA). Este sistema cubre exclusivamente la gestión administrativa.

## Características

- **Matrículas** por semestre/carrera/ciclo/turno (Mañana y Noche), con tipos (Ordinaria, Extemporánea, Extraordinaria, Traslados), condiciones (Ingresante, Promovido, Repitente, Reingresante, Traslado), estados (Matriculado / Reservada / Anulada) y control de vacantes en tiempo real
- **Portal Matrícula 2.0 "Cero Filas"**: el estudiante inicia su trámite en línea, sube voucher y fotografía; Tesorería valida el voucher, Secretaría aprueba la foto y da la conformidad final — la vacante se reserva con transacción anti-sobreventa
- **Trámites** con flujo de estados (Pendiente → En proceso → Aprobado → Listo para recojo): Carné de Medio Pasaje (exige matrícula vigente, emisión Nueva/Renovación semestral), Cambio de Turno (valida vacantes), Constancia de Matrícula, Duplicado de Carné — con requisitos adjuntos por trámite (PDF obligatorio para DNI)
- **Pagos** con conceptos configurables, recibos y validación de vouchers
- **Intranet académica**: horarios, notas (docente), asistencias con ventanas de auto-asistencia, encuestas docente/curso que desbloquean notas, calendario de evaluaciones, sílabos y cursos externos certificados
- **Documentos imprimibles**: Ficha de Matrícula, Nómina de Matrícula (formato MINEDU), Recibo de Pago, Constancias, Carné de Medio Pasaje
- **Roles** (Administrador, Secretaría, Tesorería, Docente, Estudiante) con menú y permisos por rol en cada endpoint
- **Bitácora** de operaciones (persistida en BD) y **diseño responsive** (escritorio, tablet y móvil)

## Tecnología

**Frontend**: HTML5 + CSS3 + JavaScript vanilla (sin frameworks) — capa de datos `js/datos/api.js` (caché en memoria + fetch).

**Backend**: PHP 8 (PDO, sin framework) + **MySQL/MariaDB**. API REST JSON en `api/` con autenticación por token Bearer, contraseñas bcrypt, transacciones y validación espejo del esquema. Los archivos (fotos, vouchers, sílabos, certificados) se guardan como BLOB en la tabla `archivos`.

Basado en el modelo de negocio de la tesis "Implementación de un Sistema de Gestión Académica bajo plataforma Web" (Díaz Vidarte, USS), adaptado al Instituto Argentina.

## Cómo usarlo

Requisitos: PHP 8 con `pdo_mysql`, MariaDB/MySQL.

```bash
# 1. Importar la base de datos (phpMyAdmin → Importar, o CLI)
mariadb -u root < api/sql/01_schema.sql
mariadb -u root < api/sql/02_views.sql
mariadb -u root < api/sql/03_seed.sql

# 2. Servir la app (el router sirve la UI y la API)
php -S 127.0.0.1:8870 api/router.php
# → http://localhost:8870
```

### Cuentas demo

| Usuario | Contraseña | Rol |
|---|---|---|
| admin | admin123 | Administrador |
| secretaria | sec123 | Secretaría |
| tesoreria | tes123 | Tesorería |
| docente | doc123 | Docente |
| 74296138 | 74296138 | Estudiante (usuario y clave = DNI) |

> Flujo de prueba: el estudiante inicia su trámite y sube voucher y foto → Tesorería valida el voucher → Secretaría aprueba la foto → conformidad final (Matriculado) → solicitar carné de medio pasaje como Estudiante.

## Estructura

```
index.html            # punto de entrada
css/                  # base (tokens), layout, componentes, print
api/                  # backend PHP + MySQL
├── index.php         # front controller (API REST JSON)
├── router.php        # router del PHP built-in server
├── config/           # credenciales BD
├── src/              # Database, Auth, Validador, Codigos, Tablas, Responder
├── handlers/         # auth, entidades, estudiantes, matrículas, pagos, trámites, académico, recursos
├── sql/              # 01_schema, 02_views, 03_seed
└── tests/            # e2e.py (32 pruebas), check_js, check_await
js/
├── datos/            # esquema (validación cliente), api.js (capa de datos)
├── negocio/          # autenticación, pagos, matrículas, trámites, académico, recursos
└── ui/               # componentes, documentos imprimibles, router, vistas
```

## Verificación

```bash
# API: 32 pruebas E2E (login 5 roles, flujo Cero Filas, trámites, académico, permisos)
python3 api/tests/e2e.py

# Sintaxis del frontend
python3 api/tests/check_js.py && node api/tests/check_await.js
```
