# Instituto Argentina — Sistema Web de Gestión de Estudiantes

Sistema administrativo para el Instituto Argentina (Instituto Superior Tecnológico, Lima — Perú), enfocado en **matrículas, trámites del estudiante y pagos**.

Carreras: Computación e Informática (CEI) · Contabilidad (CON) · Administración de Empresas (ADM)

> El registro de notas lo realizan los docentes en el sistema del MINEDU (SIGA/SIA). Este sistema cubre exclusivamente la gestión administrativa.

## Características

- **Matrículas** por semestre/carrera/ciclo/turno (Mañana y Noche), con tipos (Ordinaria, Extemporánea, Extraordinaria, Traslados), condiciones (Ingresante, Promovido, Repitente, Reingresante, Traslado), estados (Matriculado / Reservada / Anulada) y control de vacantes en tiempo real
- **Trámites** con flujo de estados (Pendiente → En proceso → Aprobado → Listo para recojo): Carné de Medio Pasaje (exige matrícula vigente, emisión Nueva/Renovación semestral), Cambio de Turno (valida vacantes), constancias, certificados, traslados, reingreso, reserva de matrícula
- **Pagos** con conceptos configurables y recibos
- **Documentos imprimibles**: Ficha de Matrícula, Nómina de Matrícula (formato MINEDU), Recibo de Pago, Constancias, Carné de Medio Pasaje
- **Reportes**: nóminas por carrera/ciclo/turno y estadísticas de vacantes
- **Roles**: Administrador, Secretaría, Tesorería, Jefe de Departamento, Estudiante (menú y permisos por rol)
- **Bitácora** de operaciones y **diseño responsive** (escritorio, tablet y móvil)

## Tecnología

HTML5 + CSS3 + JavaScript vanilla (sin frameworks). Los datos se simulan con `localStorage` (capa de datos desacoplada, lista para migrar a PHP + MySQL). Basado en el modelo de negocio de la tesis "Implementación de un Sistema de Gestión Académica bajo plataforma Web" (Díaz Vidarte, USS), adaptado al Instituto Argentina.

## Cómo usarlo

Abrir `sistema/index.html` directamente en el navegador, o servir la carpeta:

```bash
python -m http.server 8899
# → http://localhost:8899
```

### Cuentas demo

| Usuario | Contraseña | Rol |
|---|---|---|
| admin | admin123 | Administrador |
| secretaria | sec123 | Secretaría |
| tesoreria | tes123 | Tesorería |
| jefe | jefe123 | Jefe de Departamento Académico (solo lectura, su carrera) |
| estudiante | est123 | Estudiante |

> Flujo de prueba: pagar matrícula como Tesorería → matricular como Secretaría → solicitar carné de medio pasaje como Estudiante → aprobar como Secretaría → ver el carné emitido.

## Estructura

```
index.html            # punto de entrada
css/                  # base (tokens), layout, componentes, print
js/
├── datos/            # esquema, store (localStorage), semillas
├── negocio/          # autenticación, pagos, matrículas, trámites
└── ui/               # componentes, documentos imprimibles, router, vistas
tests/
└── pruebas-logicas.js   # 18 pruebas de negocio (node tests/pruebas-logicas.js)
```

## Verificación

```bash
node tests/pruebas-logicas.js
```
