-- ============================================================================
-- 2026-09-22_arq_f1_esquemas.sql — ARQUITECTURA MODULAR (F1)
-- Proyecto: estructura de intranet-institucional-modular (Felipe) aplicada a
-- nuestra BD db_intranet_iestp, CONSERVANDO toda nuestra semántica.
-- Esquemas: core (solo lectura para módulos), mod01..mod10 (soberanos),
-- academico (notas/evaluaciones/silabos sin dueño aún — pregunta del jueves).
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS core;
CREATE SCHEMA IF NOT EXISTS mod01; -- Matrícula y Admisión (Ismael)
CREATE SCHEMA IF NOT EXISTS mod02; -- Asistencia 18 semanas & DPI (Sheyla)
CREATE SCHEMA IF NOT EXISTS mod03; -- Inventario y Equipos (Brenda)
CREATE SCHEMA IF NOT EXISTS mod04; -- Horarios, Aulas y Turnos (Morales)
CREATE SCHEMA IF NOT EXISTS mod05; -- Incidencias (Oliva)
CREATE SCHEMA IF NOT EXISTS mod06; -- Egresados y Titulación (Sandra)
CREATE SCHEMA IF NOT EXISTS mod07; -- Encuestas y Calidad Docente (Brayan)
CREATE SCHEMA IF NOT EXISTS mod08; -- Login, Seguridad y Roles (Toro)
CREATE SCHEMA IF NOT EXISTS mod09; -- Tesorería, Trámites y Pagos TUPA (Ismael)
CREATE SCHEMA IF NOT EXISTS mod10; -- Repositorio de Proyectos (Jimmy) — nuestra adición
CREATE SCHEMA IF NOT EXISTS academico; -- notas/evaluaciones/silabos: sin dueño, no se pierden

-- Verificación
SELECT nspname AS esquemas_creados FROM pg_namespace
WHERE nspname IN ('core','mod01','mod02','mod03','mod04','mod05','mod06','mod07',
                  'mod08','mod09','mod10','academico')
ORDER BY 1;
