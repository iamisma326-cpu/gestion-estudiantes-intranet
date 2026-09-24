-- ============================================================================
-- 🗄️ ESQUEMA SOBERANO mod03: INVENTARIO Y EQUIPOS (Equipo 03)
-- Portado desde db_intranet_iestp local (schema 3.2.0) a las reglas del
-- proyecto: FKs INT al core de Felipe, DDL idempotente, snake_case.
-- Historia: diseño del equipo 03 (entrevista a Eduardo) — BIEN como activo
-- patrimonial, ASIGNACION con responsable, MOVIMIENTO con trazabilidad,
-- INVENTARIO anual, jefe de especialidad 1 por carrera, jefaturas históricas.
-- Verificado con 11 negativas en gestion-estudiantes-intranet.
-- ============================================================================

-- 1. Especialidades: las 3 carreras técnicas con su jefe actual
--    (uno por carrera: Computación e Informática, Contabilidad, Administración)
CREATE TABLE IF NOT EXISTS mod03.especialidades (
    id_especialidad SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    estado BOOLEAN NOT NULL DEFAULT TRUE,
    carrera_id INT NOT NULL REFERENCES core.carreras(id) ON DELETE RESTRICT,
    -- jefe ACTUAL (el histórico vive en jefaturas)
    jefe_persona_id INT NULL REFERENCES core.personas(id) ON DELETE SET NULL,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (carrera_id)   -- 1 especialidad por carrera (3 en total)
);

-- 2. Jefaturas: histórico de quién fue jefe de cada especialidad y cuándo
--    (el jefe cambia con el tiempo; la historia queda)
CREATE TABLE IF NOT EXISTS mod03.jefaturas (
    id_jefatura SERIAL PRIMARY KEY,
    id_especialidad INT NOT NULL REFERENCES mod03.especialidades(id_especialidad) ON DELETE CASCADE,
    jefe_persona_id INT NOT NULL REFERENCES core.personas(id) ON DELETE RESTRICT,
    fecha_inicio DATE NOT NULL DEFAULT CURRENT_DATE,
    fecha_fin DATE NULL,
    observacion TEXT NULL,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_jef_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_inicio)
);
-- UN jefe VIGENTE por especialidad (índice parcial — regla del negocio)
CREATE UNIQUE INDEX IF NOT EXISTS uq_jef_vigente_idx
  ON mod03.jefaturas (id_especialidad) WHERE fecha_fin IS NULL;
CREATE INDEX IF NOT EXISTS idx_jef_jefe ON mod03.jefaturas (jefe_persona_id);

-- 3. Ambientes: espacios físicos propios del módulo (NO core.aulas: ese
--    catálogo es de Felipe; el inventario gestiona sus ambientes con
--    especialidad asignada)
CREATE TABLE IF NOT EXISTS mod03.ambientes (
    id_ambiente SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    id_especialidad INT NOT NULL REFERENCES mod03.especialidades(id_especialidad) ON DELETE RESTRICT,
    estado BOOLEAN NOT NULL DEFAULT TRUE
);

-- 4. BIEN: el activo patrimonial (RAE / Mobiliario) con código CBI único
CREATE TABLE IF NOT EXISTS mod03.bienes (
    id_bien SERIAL PRIMARY KEY,
    cbi VARCHAR(50) NOT NULL UNIQUE,
    descripcion VARCHAR(150) NOT NULL,
    tipo VARCHAR(50) NOT NULL CHECK (tipo IN ('RAE','Mobiliario')),
    marca VARCHAR(100),
    modelo VARCHAR(100),
    serie VARCHAR(100) UNIQUE,   -- detecta el mismo equipo registrado 2 veces
    procedencia VARCHAR(50) CHECK (procedencia IS NULL OR procedencia IN ('Donación','Adquisición')),
    estado VARCHAR(50) NOT NULL DEFAULT 'Operativo' CHECK (estado IN ('Operativo','Inoperativo','Mantenimiento','Baja')),
    observacion TEXT,
    fecha_registro DATE NOT NULL DEFAULT CURRENT_DATE,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actualizado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_bienes_estado ON mod03.bienes (estado);

-- 5. ASIGNACION: quién responde por el bien y en qué ambiente (histórico;
--    la vigente es fecha_fin IS NULL)
CREATE TABLE IF NOT EXISTS mod03.asignaciones (
    id_asignacion SERIAL PRIMARY KEY,
    id_bien INT NOT NULL REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE,
    id_ambiente INT NOT NULL REFERENCES mod03.ambientes(id_ambiente) ON DELETE RESTRICT,
    responsable_id INT NOT NULL REFERENCES core.usuarios(id) ON DELETE RESTRICT,
    fecha_asignacion DATE NOT NULL DEFAULT CURRENT_DATE,
    fecha_fin DATE NULL,
    observacion TEXT,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_asig_fechas CHECK (fecha_fin IS NULL OR fecha_fin >= fecha_asignacion)
);
-- UNA asignación VIGENTE por bien (índice parcial)
CREATE UNIQUE INDEX IF NOT EXISTS uq_asig_vigente
  ON mod03.asignaciones (id_bien) WHERE fecha_fin IS NULL;
CREATE INDEX IF NOT EXISTS idx_asig_ambiente ON mod03.asignaciones (id_ambiente);
CREATE INDEX IF NOT EXISTS idx_asig_responsable ON mod03.asignaciones (responsable_id);

-- 6. MOVIMIENTO_BIEN: traslados/transferencias con trazabilidad
--    (origen y destino texto libre — decisión del dueño del módulo)
CREATE TABLE IF NOT EXISTS mod03.movimientos_bien (
    id_movimiento SERIAL PRIMARY KEY,
    id_bien INT NOT NULL REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE,
    tipo_movimiento VARCHAR(50) NOT NULL CHECK (tipo_movimiento IN ('Transferencia','Cambio de ubicación')),
    origen VARCHAR(150) NOT NULL,
    destino VARCHAR(150) NOT NULL,
    fecha_movimiento DATE NOT NULL DEFAULT CURRENT_DATE,
    documento VARCHAR(100),
    observacion TEXT,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_mov_bien ON mod03.movimientos_bien (id_bien);

-- 7. INVENTARIO: verificación física anual (un bien, una vez por año)
CREATE TABLE IF NOT EXISTS mod03.inventarios (
    id_inventario SERIAL PRIMARY KEY,
    id_bien INT NOT NULL REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE,
    anio SMALLINT NOT NULL CHECK (anio BETWEEN 2000 AND 2100),
    fecha_verificacion DATE NOT NULL DEFAULT CURRENT_DATE,
    resultado VARCHAR(50) NOT NULL CHECK (resultado IN ('Físico','Faltante','Sobrante')),
    observacion TEXT,
    creado_en TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (id_bien, anio)
);
CREATE INDEX IF NOT EXISTS idx_inv_bien ON mod03.inventarios (id_bien);

-- ============================================================================
-- SEMILLA: 3 especialidades = las 3 carreras del core de Felipe
-- ============================================================================
INSERT INTO mod03.especialidades (nombre, estado, carrera_id)
SELECT c.nombre, TRUE, c.id FROM core.carreras c
WHERE c.codigo IN ('DSI','CONT','ADM')
ON CONFLICT DO NOTHING;

-- jefaturas vigentes: la persona Admin de TI del seed queda como interino
-- de las 3 especialidades hasta que el instituto asigne los jefes reales
-- (el módulo registra el cambio cerrando fecha_fin y creando la nueva)
INSERT INTO mod03.jefaturas (id_especialidad, jefe_persona_id, fecha_inicio, observacion)
SELECT e.id_especialidad,
       (SELECT id FROM core.personas WHERE dni='00000001'),
       CURRENT_DATE, 'Jefatura interina (Admin TI — por asignar jefe real)'
FROM mod03.especialidades e
ON CONFLICT DO NOTHING;
