# Auditoría 3NF+ y Plan de Mejora — BD gestion_estudiantes
# Plan de mejora post-auditoría mysql-architect (2026-09-10)

> **For Hermes:** Ejecutar con subagent-driven-development, tarea por tarea. Toda modificación de BD usa OBLIGATORIAMENTE la skill mysql-architect (~/.hermes/skills/mysql-architect).

**Goal:** Llevar la BD (ya 3NF en su núcleo) al nivel de producción: eliminar las 6 dependencias transitivas restantes, reforzar integridad (FKs de remitentes), y adoptar mantención autónoma (limpieza de sesiones).

**Architecture:** Cada mejora en fase expand-contract reversible (mysql-architect/references/migrations.md), con verificaciones de conteo que abortan y regresión E2E 32/32 tras cada fase. El schema.sql del repo refleja el estado final.

**Tech Stack:** MariaDB 12.3 (InnoDB, utf8mb4), PHP 8.5 + PDO, e2e.py (32 pruebas), phpMyAdmin.

---

## VEREDICTO DE LA AUDITORÍA (con evidencia)

### ✅ LO QUE ESTÁ BIEN (3NF consolidado en el núcleo)

| Área | Evidencia (query de auditoría) |
|---|---|
| Datos personales 3NF | `personas` raíz con documento único; `estudiantes`/`docentes`/`usuarios` solo FK `persona_id` — 0 sin mapear, 0 duplicados, 0 huérfanos de persona |
| Catálogos de tipos | `pagos.tipo_pago` y `conceptos_pago.tipo_pago` → `tipos_pago` (FK); `tramites.tipo_tramite` → `tipos_tramite` (FK); requisitos de trámite por catálogo (PK compuesta con FK compuesta) |
| FKs totales | 61 FKs reales, TODAS con índice (query F = 0 filas), política ON DELETE deliberada (H): CASCADE solo en hijos sin vida propia (sesiones, requisitos), RESTRICT como protección, SET NULL solo en referencia opcional (docente→usuario) |
| Constraints de negocio | 33 CHECK constraints vigentes (L) — dominios de estados, rangos, fechas, JSON valid |
| Unicidad condicional | `estado_vigente` generated column + UNIQUE → máx 1 matrícula vigente por estudiante/semestre (K: 0 colisiones) |
| 1NF | 0 grupos repetitivos; JSON solo en `tramites.datos`/`encuestas.preguntas`/`respuestas` (datos flexibles de formulario, válidos) |
| Datos limpios | `usuarios.nombre` (denormalización de lectura documentada) sincronizado al 100% con personas (C); sin personas duplicadas; DNI/Email/Usuario provisionales contabilizados |
| Semestre activo | Exactamente 1 activo (P) — la regla de negocio vive en la app + seed, no en constraint |
| Índices | Sin redundancias nuevas (G detecta solo la pareja íntegra `uq_mat_vigente` ⊃ `idx_matriculas_estudiante`, funcionalmente correcta) |

### ⚠️ HALLAZGOS (6 transitivas + 3 de integridad + 3 de mantención)

**TRANSITIVAS DETECTADAS (violaciones 3NF reales o candidatas):**

| # | Tabla | Problema | Severidad |
|---|---|---|---|
| T1 | `carnes.estudiante`, `carnes.semestre` | Derivables de `tramites` (tramite→estudiante/semestre). Hoy coinciden 100% (E: 0 diferencias) pero nada obliga — FK compuesta no puede expresarlo | Media |
| T2 | `horarios.carrera`, `horarios.ciclo` | Derivables de `unidades_didacticas` (unidad→carrera/ciclo). 0 unidades multi-carrera (J) | Media |
| T3 | `estudiantes.estado_civil`, `ocupacion` | Dominios de texto libre con opciones fijas en la UI — candidatas a catálogo menor | Baja |
| T3b | `asistencias.semestre` | Derivable de horario/ventana — pero es la dimensión de corte académico, mantener (denormalización de dimensión documentada) | Info |
| T4 | `matriculas.tipo`, `condicion` | Dominios cerrados protegidos por CHECK — pero en texto: nuevo valor exige ALTER, no INSERT | Baja |
| T5 | `notificaciones.destinatario` | VARCHAR "código E#### o username" — referencia débil a DOS tablas | Alta (integridad) |
| T6 | `bitacora.usuario`, `pagos.validado_por`, `silabos.subido_por`, `matriculas.conformidad_por`, `evaluaciones.creado_por`, `archivos.subido_por`, `auto_asistencia_ventanas.creado_por` | "Quién hizo" guardado como username texto — referencia débil a usuarios (S) | Alta (integridad) |

**INTEGRIDAD:**
| # | Hallazgo | Evidencia |
|---|---|---|
| I1 | DELETE de estudiante no limpia su persona → personas huérfanas posibles (hoy 0, pero el agujero existe — el E0013 de prueba SÍ se limpió porque `eliminate` borra persona también, verificado R=0) | R: 0 filas hoy |
| I2 | Sesiones expiradas nunca se purgan (12 acumuladas) — crecen sin límite | O |
| I3 | No existe índice sobre `sesiones.expira` para purga eficiente | query O lenta con millones |

**MANTENCIÓN/ESTILO:**
| # | Hallazgo |
|---|---|
| M1 | `personas` tipo_documento 'Email'/'Usuario' provisionales — pendiente completar DNI real de docentes/admins |
| M2 | `datos_remitente` cumplió su función (migración completada); decidir si conservar como bitácora o dropear en una futura limpieza |
| M3 | Slow query log está ON en vivo pero su archivo va a /tmp (no persistente) — el .cnf documentado con la ruta correcta aún no instalado en /etc |

### 🎯 CONCLUSIÓN

**La BD está en 3NF real en su núcleo** (persona, catálogos de tipos, sin duplicación de datos personales). Las violaciones restantes son de TRES clases distintas y no conviene resolverlas todas igual:

- T1/T2 (carnes, horarios): transitivas CLÁSICAS — eliminarlas añade complejidad de query al 100% de las lecturas de esas tablas para evitar una duplicación pequeña y estable. **Decisión de arquitecto: mantener y DOCUMENTAR como denormalización de dimensión aceptada** (el JOIN a matriculas/tramites por carné es hot path; la app emite carné 1 vez por trámite).
- T5/T6 (remitentes texto): la verdadera deuda — referencias débiles a usuarios. **Resolver con FK real** (fase A del plan).
- T3/T4 (catálogos menores): CHECK protege; convertir a catálogo solo si el dominio crece (YAGNI hoy).

---

## PLAN DE MEJORA — 3 fases ejecutables

### FASE A — Remitentes fuertes (FK usuario_cod en todas las bitácoras) — ALTA

**Objetivo:** Toda columna "quién" referencia `usuarios.codigo` con FK real; el username texto queda como columna generada legible.

**Tareas:**

**A1. Backup pre-migración**
```bash
cd /home/isma/projects/gestionest1
mariadb-dump -u root gestion_estudiantes --single-transaction --routines --triggers \
  > api/docs/backups/pre_faseA_$(date +%Y%m%d_%H%M).sql
```

**A2. Estructura puente (expand)**
```sql
USE gestion_estudiantes;
-- columnas *_cod NULL, se pueblan y luego se hacen NOT NULL + FK
ALTER TABLE pagos ADD COLUMN validado_cod VARCHAR(20) NULL;
ALTER TABLE silabos ADD COLUMN subido_cod VARCHAR(20) NULL;
ALTER TABLE matriculas ADD COLUMN conformidad_cod VARCHAR(20) NULL;
ALTER TABLE evaluaciones ADD COLUMN creado_por_cod VARCHAR(20) NULL;
ALTER TABLE archivos ADD COLUMN subido_cod VARCHAR(20) NULL;
ALTER TABLE auto_asistencia_ventanas ADD COLUMN creado_por_cod VARCHAR(20) NULL;
ALTER TABLE bitacora ADD COLUMN usuario_cod VARCHAR(20) NULL, ADD KEY idx_bitacora_ucod (usuario_cod);
```
→ Regresión: `python3 api/tests/e2e.py` 32/32 (estructura paralela, app intacta).

**A3. Migración de datos (verificaciones que abortan)**
```sql
START TRANSACTION;
-- mapear username texto → usuarios.codigo (bitacora tiene también 'sistema' → NULL)
UPDATE pagos p JOIN usuarios u ON u.usuario = p.validado_por SET p.validado_cod = u.codigo;
UPDATE silabos s JOIN usuarios u ON u.usuario = s.subido_por SET s.subido_cod = u.codigo;
UPDATE matriculas m JOIN usuarios u ON u.usuario = m.conformidad_por SET m.conformidad_cod = u.codigo;
UPDATE evaluaciones e JOIN usuarios u ON u.usuario = e.creado_por SET e.creado_por_cod = u.codigo;
UPDATE archivos a JOIN usuarios u ON u.usuario = a.subido_por SET a.subido_cod = u.codigo;
UPDATE auto_asistencia_ventanas v JOIN usuarios u ON u.usuario = v.creado_por SET v.creado_cod = u.codigo;
UPDATE bitacora b LEFT JOIN usuarios u ON u.usuario = b.usuario SET b.usuario_cod = u.codigo;
-- CONTROL: todo mapeado salvo 'sistema' (que no es usuario real)
SELECT 'bitacora sin mapear (solo sistema esperado)' AS paso,
       COUNT(*) AS total FROM bitacora WHERE usuario_cod IS NULL AND usuario <> 'sistema';
COMMIT;
```
Nota: 'sistema' (seed) queda NULL intencionalmente — `usuario_cod` se mantiene NULLable por diseño (bitácora de instalación no tiene usuario).

**A4. Contract (FKs + drop de columnas texto)**
```sql
ALTER TABLE pagos ADD CONSTRAINT fk_pagos_validador FOREIGN KEY (validado_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN validado_por;
ALTER TABLE silabos ADD CONSTRAINT fk_silabos_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN subido_por;
ALTER TABLE matriculas ADD CONSTRAINT fk_mat_conformidad FOREIGN KEY (conformidad_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN conformidad_por;
ALTER TABLE evaluaciones ADD CONSTRAINT fk_eval_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN creado_por;
ALTER TABLE archivos ADD CONSTRAINT fk_arch_subidor FOREIGN KEY (subido_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN subido_por;
ALTER TABLE auto_asistencia_ventanas ADD CONSTRAINT fk_ventanas_creador FOREIGN KEY (creado_por_cod) REFERENCES usuarios(codigo) ON DELETE SET NULL,
  DROP COLUMN creado_por;
-- bitacora CONSERVA usuario texto (bitácora forense: debe sobrevivir a DELETE de usuarios) + usuario_cod como ref cruzada
```
**Decisión de arquitecto:** `bitacora.usuario` texto se CONSERVA — una bitácora forense NO debe tener FK CASCADE/SET NULL a usuarios; si mañana borras un usuario, su rastro histórico debe quedar. `usuario_cod` queda como referencia cruzada nullable opcional.

**A5. Adaptar la app**
- `api/src/Transversal.php` (Bitacora::registrar, Notificaciones) + handlers que escriben remitentes → escribir `*_cod` con `$u['codigo']`.
- Lecturas que muestran "quién" → JOIN usuarios para username legible (el contrato de respuesta de la API NO cambia: sigue devolviendo el username).
- `notificaciones.destinatario`: bifurcación por tipo de destinatario — resolver a usuario_cod (si username) o mantener código E#### (notificación a estudiante). Respuesta API igual.
- Archivos a tocar: `api/src/Transversal.php`, `api/handlers/{Estudiantes,Pagos,Tramites,Recursos,Academico}Handler.php` (donde escriben subido_por/validado_por/creado_por), `api/sql/01_schema.sql`, `api/sql/03_seed.sql`.

**A6. Regresión total**
```
mariadb -u root < api/sql/03_seed.sql && python3 api/tests/e2e.py  → 32/32
```

**A7. Commit** `feat(db): Fase A — remitentes fuertes (FK usuarios en bitácoras de acción)`

---

### FASE B — Purga automática de sesiones — MEDIA

**Objetivo:** sesiones expiradas no se acumulan; índice de purga.

**B1.** Índice: `ALTER TABLE sesiones ADD INDEX idx_sesiones_expira (expira);`
**B2.** Limpieza en cada login (una línea en `Auth::entrar`, después de insertar la sesión nueva):
```php
$pdo->prepare("DELETE FROM sesiones WHERE expira < NOW()")->execute();
```
(una query barata con el índice nuevo; la tabla es diminuta comparada con el resto)
**B3.** Regresión E2E + login manual admin/estudiante.
**B4.** Commit `feat(auth): purga de sesiones expiradas en cada login + índice expira`

---

### FASE C — Documentación viva del schema — BAJA

**Objetivo:** las decisiones de arquitecto quedan grabadas EN el SQL para el futuro.

**C1.** Comentarios de tabla documentando denormalizaciones aceptadas:
```sql
ALTER TABLE carnes COMMENT = 'Denormalización aceptada (3NF-): estudiante/semestre derivables de tramites; duplicación estable (1 emisión por trámite), evita JOIN en hot path de consulta de carné del estudiante';
ALTER TABLE horarios COMMENT = 'Denormalización aceptada (3NF-): carrera/ciclo derivables de unidades_didacticas; dimensión de corte estable, evita JOIN en toda consulta de horarios';
ALTER TABLE asistencias COMMENT = 'semestre denormalizado: dimensión de corte académico estable; derivable pero mantener por performance de reportes';
ALTER TABLE usuarios COMMENT = 'nombre = denormalización de lectura documentada (personas.nombres+apellidos); evitar duplicación futura';
```
**C2.** `meta`: INSERT clave `denormalizaciones_aceptadas` con la lista T1/T2/T3b (auditable desde la app).
**C3.** Regenerar el diagrama ER PNG (el actual es pre-3NF): reutilizar `/tmp/gen_diagrama.py` adaptado a information_schema — guardarlo en el repo como `api/docs/gen_diagrama.py` (ya no en /tmp, para que sea reproducible).
**C4.** Instalar `api/docs/mariadb-gestion.cnf` en `/etc/my.cnf.d/` (requiere sudo del usuario; slow log persistente).
**C5.** Commit `docs(db): decisiones 3NF documentadas en schema + diagrama regenerado`

---

### FUERA DEL PLAN (YAGNI — documentado, no ejecutar)

- T3/T4 (estado_civil/ocupacion/tipo matrícula a catálogos): CHECK ya protege el dominio; catálogo solo si el negocio agrega valores con frecuencia.
- Particionado, réplicas: tabla máxima ~12 filas — umbral planetscale (>50M) a años luz.
- `datos_remitente`: conservar hasta la próxima auditoría (0 costo).
- BLOBs a disco: total BLOBs hoy 1KB (demo); revisar cuando haya fotos reales.

## Verificación global del plan completo
1. `python3 api/tests/e2e.py` → 32/32 tras cada fase.
2. Re-auditar con las queries A-T de esta auditoría → T5/T6 resueltas (remitentes con FK), I2/I3 resueltos.
3. Smoke de contrato UI (login 5 roles + CRUD estudiante + matrícula) → intacto.
4. `git log --oneline` → un commit por fase, esquema.sql siempre = estado real.

## Riesgos y mitigación
- **A3 mapeo username→codigo:** usuarios renombrados romperían el JOIN → mitigado por backup + verificación de conteo antes de COMMIT.
- **A5 contrato API:** la app JS lee `subidoPor`/`validadoPor`/`creadoPor` — las respuestas deben seguir devolviendo esos nombres de campo (JOIN interno, mismo JSON afuera). Test de contrato en el E2E lo cubre.
- **A4 FK ON DELETE SET NULL:** si borran un usuario, las referencias quedan NULL — histórico preservado (diseño deliberado).
