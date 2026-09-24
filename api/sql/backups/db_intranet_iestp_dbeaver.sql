--
-- PostgreSQL database dump
--


-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: academico; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA academico;


--
-- Name: SCHEMA academico; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA academico IS 'Módulo compartido de registro académico transversal: notas, evaluaciones,
silabos, prerrequisitos de malla, cursos y certificados externos. Sin dueño
único de equipo: cada módulo consume por nombre (academico.notas, ...).
Decisión: reunión 2026-09-23 (Opción 2 — módulo formal de largo plazo).';


--
-- Name: core; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA core;


--
-- Name: mod01; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod01;


--
-- Name: mod02; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod02;


--
-- Name: mod03; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod03;


--
-- Name: mod04; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod04;


--
-- Name: mod05; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod05;


--
-- Name: mod06; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod06;


--
-- Name: mod07; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod07;


--
-- Name: mod08; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod08;


--
-- Name: mod09; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod09;


--
-- Name: mod10; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA mod10;


--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--

-- *not* creating schema, since initdb creates it


--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA public IS '';


--
-- Name: citext; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS citext WITH SCHEMA public;


--
-- Name: EXTENSION citext; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION citext IS 'data type for case-insensitive character strings';


--
-- Name: set_actualizado(); Type: FUNCTION; Schema: core; Owner: -
--

CREATE FUNCTION core.set_actualizado() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.actualizado := now();
  RETURN NEW;
END;
$$;


--
-- Name: set_actualizado_en(); Type: FUNCTION; Schema: core; Owner: -
--

CREATE FUNCTION core.set_actualizado_en() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN NEW.actualizado_en := now(); RETURN NEW; END $$;


--
-- Name: set_modificado_en(); Type: FUNCTION; Schema: core; Owner: -
--

CREATE FUNCTION core.set_modificado_en() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN NEW.modificado_en := now(); RETURN NEW; END $$;


--
-- Name: chk_clasedoc_coherencia(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.chk_clasedoc_coherencia() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM unidades_didacticas u
    JOIN carreras c ON c.id = NEW.carrera_id AND c.codigo = u.carrera
    WHERE u.id = NEW.unidad_didactica_id AND u.ciclo = NEW.ciclo) THEN
    RAISE EXCEPTION 'clases_docente: la UD no pertenece a la carrera/ciclo declarados';
  END IF;
  RETURN NEW;
END $$;


--
-- Name: chk_jus_coherencia(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.chk_jus_coherencia() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM asistencias a
    WHERE a.id = NEW.asistencia_id AND a.estudiante_id = NEW.estudiante_id) THEN
    RAISE EXCEPTION 'justificaciones: estudiante_id no coincide con el estudiante de la asistencia';
  END IF;
  RETURN NEW;
END $$;


--
-- Name: chk_rol_atencion_psico(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.chk_rol_atencion_psico() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE v_rol varchar;
BEGIN
  SELECT rol INTO v_rol FROM usuarios WHERE id = NEW.psicologo_id;
  IF v_rol IS NULL THEN
    RAISE EXCEPTION 'atenciones_psicologia: el psicólogo indicado no existe';
  END IF;
  IF v_rol NOT IN ('Psicología','Administrador') THEN
    RAISE EXCEPTION 'atenciones_psicologia: solo rol Psicología o Administrador puede registrar (rol actual: %)', v_rol;
  END IF;
  RETURN NEW;
END $$;


--
-- Name: chk_rol_atencion_topico(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.chk_rol_atencion_topico() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE v_rol varchar;
BEGIN
  SELECT rol INTO v_rol FROM usuarios WHERE id = NEW.atendido_por_id;
  IF v_rol IS NULL THEN
    RAISE EXCEPTION 'atenciones_topico: el usuario que atiende no existe';
  END IF;
  IF v_rol NOT IN ('Enfermería','Administrador') THEN
    RAISE EXCEPTION 'atenciones_topico: solo rol Enfermería o Administrador puede atender (rol actual: %)', v_rol;
  END IF;
  RETURN NEW;
END $$;


--
-- Name: expdet_sincroniza_estado(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.expdet_sincroniza_estado() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_pend int; v_obs int; v_val int; v_total int; v_estado_nuevo expedientes.estado_general%TYPE;
  v_exp   expedientes.codigo%TYPE;
BEGIN
  v_exp := COALESCE(NEW.expediente, OLD.expediente);
  SELECT count(*) FILTER (WHERE estado = 'Pendiente'),
         count(*) FILTER (WHERE estado = 'Observado'),
         count(*) FILTER (WHERE estado = 'Validado'),
         count(*)
    INTO v_pend, v_obs, v_val, v_total
    FROM expedientes_detalle WHERE expediente = v_exp;

  IF v_total = 0 THEN
    v_estado_nuevo := 'Pendiente';                    -- expediente sin detalles aún
  ELSIF v_obs > 0 THEN
    v_estado_nuevo := 'Observado';                    -- una observación bloquea el expediente
  ELSIF v_pend = 0 THEN
    v_estado_nuevo := 'Completo';                     -- todos Validado
  ELSIF v_val = 0 THEN
    v_estado_nuevo := 'Pendiente';                    -- nada evaluado aún (recién abierto)
  ELSE
    v_estado_nuevo := 'En revisión';                  -- trabajo en curso: validados + pendientes
  END IF;

  UPDATE expedientes SET estado_general = v_estado_nuevo
    WHERE codigo = v_exp AND estado_general <> v_estado_nuevo;
  RETURN NULL;                                        -- trigger AFTER
END;
$$;


--
-- Name: fecha_limite_tupa(date, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fecha_limite_tupa(p_inicio date, p_dias integer) RETURNS date
    LANGUAGE plpgsql
    AS $$
DECLARE
  d DATE := p_inicio;
  n INT := 0;
BEGIN
  IF p_dias IS NULL THEN RETURN NULL; END IF;
  WHILE n < p_dias LOOP
    d := d + 1;
    IF EXTRACT(ISODOW FROM d) < 6
       AND NOT EXISTS (SELECT 1 FROM feriados f WHERE f.fecha = d) THEN
      n := n + 1;
    END IF;
  END LOOP;
  RETURN d;
END;
$$;


--
-- Name: reqcat_rol_valido(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reqcat_rol_valido() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM usuarios u WHERE u.rol = NEW.rol_autorizado) THEN
    RAISE EXCEPTION 'rol_autorizado % no existe en usuarios (ningún usuario lo tiene asignado)', NEW.rol_autorizado
      USING ERRCODE = '23503';
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: validar_creditos_matricula(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.validar_creditos_matricula() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_matricula text;
  v_total int;
BEGIN
  v_matricula := NEW.matricula;
  SELECT COALESCE(SUM(ud.creditos),0) INTO v_total
    FROM matricula_cursos mc
    JOIN unidades_didacticas ud ON ud.codigo = mc.unidad
   WHERE mc.matricula = v_matricula;
  IF v_total > 24 THEN
    RAISE EXCEPTION 'La matrícula % supera el tope de 24 créditos por periodo académico (RI Art. 26): % créditos', v_matricula, v_total;
  END IF;
  RETURN NULL;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: certificados_externos; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.certificados_externos (
    codigo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    curso character varying(20) NOT NULL,
    nombre_archivo character varying(255),
    fecha_registro date NOT NULL,
    validado boolean DEFAULT false NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: cursos_externos; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.cursos_externos (
    codigo character varying(20) NOT NULL,
    nombre character varying(255) NOT NULL,
    entidad character varying(150) NOT NULL,
    url character varying(500) NOT NULL,
    categoria character varying(30) NOT NULL,
    duracion character varying(60),
    certificado boolean DEFAULT false NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_cursos_cat CHECK (((categoria)::text = ANY (ARRAY[('Tecnología'::character varying)::text, ('Ofimática'::character varying)::text, ('Idiomas'::character varying)::text, ('Soft skills'::character varying)::text, ('Emprendimiento'::character varying)::text, ('Otro'::character varying)::text])))
);


--
-- Name: datos_remitente; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.datos_remitente (
    entidad character varying(30) NOT NULL,
    registro character varying(20) NOT NULL,
    remitente character varying(60) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: evaluaciones; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.evaluaciones (
    codigo character varying(20) NOT NULL,
    unidad character varying(10) NOT NULL,
    semestre character varying(10) NOT NULL,
    tipo character varying(20) NOT NULL,
    fecha date NOT NULL,
    hora_inicio time without time zone,
    hora_fin time without time zone,
    peso numeric(5,2),
    observaciones character varying(255),
    creado_por_cod character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_evaluaciones_peso CHECK (((peso IS NULL) OR ((peso >= (0)::numeric) AND (peso <= (100)::numeric)))),
    CONSTRAINT chk_evaluaciones_tipo CHECK (((tipo)::text = ANY (ARRAY[('Parcial 1'::character varying)::text, ('Parcial 2'::character varying)::text, ('Examen Final'::character varying)::text, ('Proyecto Final'::character varying)::text])))
);


--
-- Name: notas; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.notas (
    codigo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    unidad character varying(10) NOT NULL,
    semestre character varying(10) NOT NULL,
    nota numeric(4,2) NOT NULL,
    estado character varying(20) NOT NULL,
    veces integer DEFAULT 1 NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_notas_aprobado CHECK ((((estado)::text <> 'Aprobado'::text) OR (nota >= (13)::numeric))),
    CONSTRAINT chk_notas_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Aprobado'::character varying)::text, ('Desaprobado'::character varying)::text]))),
    CONSTRAINT chk_notas_rango CHECK (((nota >= (0)::numeric) AND (nota <= (20)::numeric))),
    CONSTRAINT chk_notas_veces CHECK ((veces >= 1)),
    CONSTRAINT chk_notas_veces_tupa CHECK (((veces >= 1) AND (veces <= 3)))
);


--
-- Name: silabos; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.silabos (
    codigo character varying(20) NOT NULL,
    curso character varying(10) NOT NULL,
    semestre character varying(10) NOT NULL,
    nombre_archivo character varying(255),
    subido_cod character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: unidades_prerequisitos; Type: TABLE; Schema: academico; Owner: -
--

CREATE TABLE academico.unidades_prerequisitos (
    unidad character varying(10) NOT NULL,
    prerequisito character varying(10) NOT NULL
);


--
-- Name: matriculas; Type: TABLE; Schema: mod01; Owner: -
--

CREATE TABLE mod01.matriculas (
    codigo character varying(20) NOT NULL,
    semestre character varying(10) NOT NULL,
    estudiante character varying(20) NOT NULL,
    carrera character varying(10) NOT NULL,
    ciclo character varying(10) NOT NULL,
    turno character varying(10) NOT NULL,
    tipo character varying(10) NOT NULL,
    condicion character varying(40) NOT NULL,
    estado character varying(20) NOT NULL,
    etapa character varying(30),
    voucher_ok boolean DEFAULT false NOT NULL,
    foto_ok boolean DEFAULT false NOT NULL,
    fecha_conformidad date,
    conformidad_cod character varying(20),
    fecha date,
    observaciones_cursos character varying(500),
    turno_origen character varying(10),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_mat_condicion CHECK (((condicion)::text = ANY (ARRAY[('Ingresante'::character varying)::text, ('Promovido'::character varying)::text, ('Promovido con curso a cargo'::character varying)::text, ('Repitente'::character varying)::text, ('Reingresante'::character varying)::text, ('Traslado'::character varying)::text]))),
    CONSTRAINT chk_mat_estado CHECK (((estado)::text = ANY (ARRAY[('En trámite'::character varying)::text, ('Matriculado'::character varying)::text, ('Reservada'::character varying)::text, ('Anulada'::character varying)::text])))
);


--
-- Name: vw_ocupadas; Type: VIEW; Schema: academico; Owner: -
--

CREATE VIEW academico.vw_ocupadas AS
 SELECT semestre,
    carrera,
    turno,
    count(*) AS ocupadas
   FROM mod01.matriculas
  WHERE ((estado)::text = 'Matriculado'::text)
  GROUP BY semestre, carrera, turno;


--
-- Name: unidades_didacticas; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.unidades_didacticas (
    codigo character varying(10) NOT NULL,
    nombre character varying(150) NOT NULL,
    carrera character varying(10) NOT NULL,
    ciclo character varying(10) NOT NULL,
    creditos integer NOT NULL,
    estado character varying(20) DEFAULT 'Activo'::character varying NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    tipo_ud character varying(25) DEFAULT 'Técnico Profesional'::character varying,
    id bigint NOT NULL,
    carrera_id bigint,
    horas_semanales integer DEFAULT 4 NOT NULL,
    CONSTRAINT chk_ud_ciclo CHECK (((ciclo)::text = ANY ((ARRAY['I'::character varying, 'II'::character varying, 'III'::character varying, 'IV'::character varying, 'V'::character varying, 'VI'::character varying])::text[]))),
    CONSTRAINT chk_ud_creditos CHECK ((creditos >= 0)),
    CONSTRAINT chk_ud_estado CHECK (((estado)::text = ANY (ARRAY[('Activo'::character varying)::text, ('Inactivo'::character varying)::text]))),
    CONSTRAINT chk_ud_tipo CHECK (((tipo_ud)::text = ANY ((ARRAY['Formativa'::character varying, 'Transversal'::character varying, 'Empleabilidad'::character varying])::text[])))
);


--
-- Name: vw_promedio_ponderado; Type: VIEW; Schema: academico; Owner: -
--

CREATE VIEW academico.vw_promedio_ponderado AS
 SELECT n.estudiante,
    n.semestre,
    round((sum((n.nota * (u.creditos)::numeric)) / (NULLIF(sum(u.creditos), 0))::numeric), 2) AS promedio
   FROM (academico.notas n
     JOIN core.unidades_didacticas u ON (((u.codigo)::text = (n.unidad)::text)))
  WHERE ((n.estado)::text <> 'Pendiente'::text)
  GROUP BY n.estudiante, n.semestre;


--
-- Name: administrativos; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.administrativos (
    id bigint NOT NULL,
    persona_id bigint NOT NULL,
    codigo_staff character varying(30) NOT NULL,
    cargo character varying(100) NOT NULL,
    area character varying(100) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: administrativos_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.administrativos ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.administrativos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: auditoria_logs; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.auditoria_logs (
    id bigint CONSTRAINT bitacora_id_not_null NOT NULL,
    fecha timestamp with time zone DEFAULT now() CONSTRAINT bitacora_fecha_not_null NOT NULL,
    usuario character varying(60) CONSTRAINT bitacora_usuario_not_null NOT NULL,
    usuario_cod character varying(20),
    rol character varying(20),
    accion character varying(120) CONSTRAINT bitacora_accion_not_null NOT NULL,
    detalle character varying(500),
    usuario_id bigint,
    modulo character varying(50),
    entidad character varying(50),
    detalle_json jsonb,
    ip character varying(45)
);


--
-- Name: TABLE auditoria_logs; Type: COMMENT; Schema: core; Owner: -
--

COMMENT ON TABLE core.auditoria_logs IS 'usuario texto = forense (sobrevive a DELETE de usuarios); usuario_cod = referencia cruzada opcional';


--
-- Name: aulas; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.aulas (
    id bigint NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(60) NOT NULL,
    tipo character varying(30) DEFAULT 'Aula'::character varying NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    ubicacion character varying(100),
    responsable_cod character varying(20),
    aforo integer DEFAULT 35 NOT NULL
);


--
-- Name: aulas_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.aulas ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.aulas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bitacora_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.auditoria_logs ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.bitacora_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: carreras; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.carreras (
    codigo character varying(10) NOT NULL,
    nombre character varying(120) NOT NULL,
    descripcion character varying(255),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    admite_ingreso boolean DEFAULT true NOT NULL,
    carrera_predecesora character varying(10),
    id bigint NOT NULL
);


--
-- Name: carreras_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.carreras ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.carreras_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ciclos; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.ciclos (
    codigo character varying(10) NOT NULL,
    nombre character varying(60) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: docentes; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.docentes (
    codigo character varying(20) NOT NULL,
    persona_id bigint NOT NULL,
    usuario_cod character varying(20),
    especialidad character varying(120),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    id bigint NOT NULL,
    profesion character varying(150),
    grado_academico character varying(100) DEFAULT 'Licenciado / Ingeniero'::character varying NOT NULL,
    condicion character varying(15) DEFAULT 'Contratado'::character varying NOT NULL,
    carrera_principal_id bigint,
    CONSTRAINT chk_doc_condicion CHECK (((condicion)::text = ANY ((ARRAY['Nombrado'::character varying, 'Contratado'::character varying])::text[])))
);


--
-- Name: docentes_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.docentes ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.docentes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: estudiantes; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.estudiantes (
    codigo_estudiante character varying(20) CONSTRAINT estudiantes_codigo_not_null NOT NULL,
    persona_id bigint NOT NULL,
    estado_civil character varying(20),
    ocupacion character varying(100),
    foto_estado character varying(20) DEFAULT 'Sin foto'::character varying NOT NULL,
    motivo_rechazo_foto character varying(255),
    reintentos_foto integer DEFAULT 0 NOT NULL,
    fecha_aprobacion_foto date,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    id bigint NOT NULL,
    periodo_ingreso_id bigint,
    condicion character varying(15) DEFAULT 'Regular'::character varying NOT NULL,
    CONSTRAINT chk_est_condicion CHECK (((condicion)::text = ANY ((ARRAY['Regular'::character varying, 'Irregular'::character varying, 'Egresado'::character varying, 'Titulado'::character varying])::text[]))),
    CONSTRAINT chk_estudiantes_fotoestado CHECK (((foto_estado)::text = ANY (ARRAY[('Sin foto'::character varying)::text, ('Pendiente'::character varying)::text, ('Aprobada'::character varying)::text, ('Rechazada'::character varying)::text]))),
    CONSTRAINT chk_estudiantes_reintentos CHECK (((reintentos_foto >= 0) AND (reintentos_foto <= 3)))
);


--
-- Name: estudiantes_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.estudiantes ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.estudiantes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: periodos_academicos; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.periodos_academicos (
    codigo character varying(10) CONSTRAINT semestres_codigo_not_null NOT NULL,
    nombre character varying(30) CONSTRAINT semestres_nombre_not_null NOT NULL,
    fecha_inicio date CONSTRAINT semestres_fecha_inicio_not_null NOT NULL,
    fecha_fin date CONSTRAINT semestres_fecha_fin_not_null NOT NULL,
    activo boolean DEFAULT false CONSTRAINT semestres_activo_not_null NOT NULL,
    creado timestamp with time zone DEFAULT now() CONSTRAINT semestres_creado_not_null NOT NULL,
    actualizado timestamp with time zone DEFAULT now() CONSTRAINT semestres_actualizado_not_null NOT NULL,
    id bigint CONSTRAINT semestres_id_not_null NOT NULL,
    permite_matricula boolean DEFAULT false NOT NULL,
    es_activo boolean GENERATED ALWAYS AS (activo) STORED,
    CONSTRAINT chk_semestres_fechas CHECK ((fecha_inicio < fecha_fin))
);


--
-- Name: personas; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.personas (
    id bigint NOT NULL,
    tipo_documento character varying(20) DEFAULT 'DNI'::character varying NOT NULL,
    numero_documento character varying(60) NOT NULL,
    apellidos character varying(100) NOT NULL,
    nombres character varying(100) NOT NULL,
    sexo text,
    fecha_nac date,
    direccion character varying(255),
    distrito character varying(100),
    telefono character varying(30),
    email_personal character varying(120),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    dni character varying(50) GENERATED ALWAYS AS (numero_documento) STORED,
    CONSTRAINT chk_personas_sexo CHECK ((sexo = ANY (ARRAY['M'::text, 'F'::text, 'Otro'::text])))
);


--
-- Name: TABLE personas; Type: COMMENT; Schema: core; Owner: -
--

COMMENT ON TABLE core.personas IS 'Raíz 3NF: datos personales UNA vez para todos los roles (estudiante/docente/usuario)';


--
-- Name: personas_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.personas ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.personas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: practicantes; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.practicantes (
    codigo character varying(20) NOT NULL,
    persona_id bigint NOT NULL,
    area character varying(60) DEFAULT 'Soporte Técnico'::character varying NOT NULL,
    horario_entrada time without time zone DEFAULT '08:00:00'::time without time zone NOT NULL,
    horario_salida time without time zone DEFAULT '15:00:00'::time without time zone NOT NULL,
    estado character varying(20) DEFAULT 'Activo'::character varying NOT NULL,
    supervisor_cod character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_practicantes_estado CHECK (((estado)::text = ANY (ARRAY[('Activo'::character varying)::text, ('Finalizado'::character varying)::text, ('Retirado'::character varying)::text]))),
    CONSTRAINT chk_practicantes_horas CHECK ((horario_entrada < horario_salida))
);


--
-- Name: roles; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.roles (
    id integer NOT NULL,
    nombre character varying(50) NOT NULL,
    descripcion character varying(200) NOT NULL
);


--
-- Name: roles_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

CREATE SEQUENCE core.roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: roles_id_seq; Type: SEQUENCE OWNED BY; Schema: core; Owner: -
--

ALTER SEQUENCE core.roles_id_seq OWNED BY core.roles.id;


--
-- Name: semestres_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.periodos_academicos ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.semestres_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: turnos; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.turnos (
    codigo character varying(10) NOT NULL,
    nombre character varying(60) NOT NULL,
    horario character varying(60) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: unidades_didacticas_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.unidades_didacticas ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.unidades_didacticas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: usuario_roles; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.usuario_roles (
    id integer NOT NULL,
    usuario_id integer NOT NULL,
    rol_id integer NOT NULL,
    asignado_en timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    es_activo boolean DEFAULT true NOT NULL
);


--
-- Name: usuario_roles_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

CREATE SEQUENCE core.usuario_roles_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: usuario_roles_id_seq; Type: SEQUENCE OWNED BY; Schema: core; Owner: -
--

ALTER SEQUENCE core.usuario_roles_id_seq OWNED BY core.usuario_roles.id;


--
-- Name: usuarios; Type: TABLE; Schema: core; Owner: -
--

CREATE TABLE core.usuarios (
    codigo_institucional character varying(20) CONSTRAINT usuarios_codigo_not_null NOT NULL,
    persona_id bigint NOT NULL,
    username public.citext CONSTRAINT usuarios_usuario_not_null NOT NULL,
    password_hash character varying(255) CONSTRAINT usuarios_clave_hash_not_null NOT NULL,
    rol character varying(20) NOT NULL,
    nombre character varying(120) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    id bigint NOT NULL,
    email character varying(150) NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    ultimo_acceso timestamp with time zone,
    CONSTRAINT chk_usuarios_rol CHECK (((rol)::text = ANY ((ARRAY['Administrador'::character varying, 'Secretaría'::character varying, 'Tesorería'::character varying, 'Estudiante'::character varying, 'Docente'::character varying, 'Soporte'::character varying, 'Practicante'::character varying, 'Enfermería'::character varying, 'Psicología'::character varying, 'OTIS'::character varying])::text[])))
);


--
-- Name: TABLE usuarios; Type: COMMENT; Schema: core; Owner: -
--

COMMENT ON TABLE core.usuarios IS 'nombre = denormalización de lectura documentada (personas.nombres + apellidos); evita JOIN en cada request de auth';


--
-- Name: usuarios_id_seq; Type: SEQUENCE; Schema: core; Owner: -
--

ALTER TABLE core.usuarios ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME core.usuarios_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: carnes; Type: TABLE; Schema: mod01; Owner: -
--

CREATE TABLE mod01.carnes (
    codigo character varying(20) NOT NULL,
    tramite character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    semestre character varying(10) NOT NULL,
    tipo_emision character varying(20) NOT NULL,
    fecha_emision date NOT NULL,
    vigencia_hasta date NOT NULL,
    estado character varying(20) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_carnes_emision CHECK (((tipo_emision)::text = ANY (ARRAY[('Nueva'::character varying)::text, ('Renovación'::character varying)::text]))),
    CONSTRAINT chk_carnes_estado CHECK (((estado)::text = ANY (ARRAY[('Emitido'::character varying)::text, ('Entregado'::character varying)::text])))
);


--
-- Name: TABLE carnes; Type: COMMENT; Schema: mod01; Owner: -
--

COMMENT ON TABLE mod01.carnes IS 'Denormalización aceptada (3NF-): estudiante/semestre derivables de tramites; duplicación estable (1 emisión por trámite), evita JOIN en hot path de consulta de carné';


--
-- Name: matricula_cursos; Type: TABLE; Schema: mod01; Owner: -
--

CREATE TABLE mod01.matricula_cursos (
    matricula character varying(20) NOT NULL,
    unidad character varying(10) NOT NULL
);


--
-- Name: tipos_matricula; Type: TABLE; Schema: mod01; Owner: -
--

CREATE TABLE mod01.tipos_matricula (
    codigo character varying(10) NOT NULL,
    nombre character varying(60) NOT NULL,
    recargo numeric(5,2) DEFAULT 0 NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_tipos_recargo CHECK ((recargo >= (0)::numeric))
);


--
-- Name: vacantes; Type: TABLE; Schema: mod01; Owner: -
--

CREATE TABLE mod01.vacantes (
    codigo character varying(30) NOT NULL,
    semestre character varying(10) NOT NULL,
    carrera character varying(10) NOT NULL,
    turno character varying(10) NOT NULL,
    total integer NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_vacantes_total CHECK ((total >= 0))
);


--
-- Name: asistencia_emergencia; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.asistencia_emergencia (
    codigo character varying(20) NOT NULL,
    practicante character varying(20) NOT NULL,
    fecha date NOT NULL,
    hora time without time zone NOT NULL,
    motivo character varying(500) NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    validado_por character varying(20),
    validado_en timestamp with time zone,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_aem_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Validada'::character varying)::text, ('Rechazada'::character varying)::text])))
);


--
-- Name: asistencias; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.asistencias (
    id bigint NOT NULL,
    sesion_clase_id bigint NOT NULL,
    estudiante_id bigint NOT NULL,
    estado character varying(20) CONSTRAINT asistencias_estado_not_null1 NOT NULL,
    minutos_tardanza integer DEFAULT 0 NOT NULL,
    observacion text,
    registrado_por_usuario_id bigint,
    registrado_en timestamp with time zone DEFAULT now() NOT NULL,
    modificado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_asis_estado CHECK (((estado)::text = ANY (ARRAY[('Presente'::character varying)::text, ('Tardanza'::character varying)::text, ('Ausente'::character varying)::text, ('Falta justificada'::character varying)::text]))),
    CONSTRAINT chk_asis_minutos CHECK ((minutos_tardanza >= 0)),
    CONSTRAINT chk_asis_tardanza CHECK (((minutos_tardanza = 0) OR ((estado)::text = ANY (ARRAY[('Tardanza'::character varying)::text, ('Ausente'::character varying)::text, ('Falta justificada'::character varying)::text]))))
);


--
-- Name: asistencias_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.asistencias ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.asistencias_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: asistencias_practicantes; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.asistencias_practicantes (
    codigo character varying(20) NOT NULL,
    practicante character varying(20) NOT NULL,
    fecha date NOT NULL,
    hora_entrada time without time zone NOT NULL,
    hora_salida time without time zone,
    estado character varying(20) DEFAULT 'Presente'::character varying NOT NULL,
    observaciones character varying(300),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_asp_estado CHECK (((estado)::text = ANY (ARRAY[('Presente'::character varying)::text, ('Completa'::character varying)::text, ('Tardanza'::character varying)::text, ('Salida'::character varying)::text])))
);


--
-- Name: auto_asistencia_ventanas; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.auto_asistencia_ventanas (
    codigo character varying(20) NOT NULL,
    unidad character varying(10) NOT NULL,
    turno character varying(10) NOT NULL,
    fecha date NOT NULL,
    hora_inicio time without time zone NOT NULL,
    hora_fin time without time zone NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    creado_por_cod character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_ventanas_horas CHECK ((hora_inicio < hora_fin))
);


--
-- Name: clase_horarios; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.clase_horarios (
    id bigint NOT NULL,
    clase_docente_id bigint NOT NULL,
    dia_semana character varying(15) NOT NULL,
    numero_sesion_dia integer DEFAULT 1 NOT NULL,
    hora_inicio time without time zone NOT NULL,
    hora_fin time without time zone NOT NULL,
    horas_pedagogicas numeric(4,2) NOT NULL,
    aula_id bigint,
    CONSTRAINT chk_clhor_dia CHECK (((dia_semana)::text = ANY (ARRAY[('Lunes'::character varying)::text, ('Martes'::character varying)::text, ('Miércoles'::character varying)::text, ('Jueves'::character varying)::text, ('Viernes'::character varying)::text, ('Sábado'::character varying)::text, ('Domingo'::character varying)::text]))),
    CONSTRAINT chk_clhor_horas CHECK ((hora_fin > hora_inicio)),
    CONSTRAINT chk_clhor_hp CHECK ((horas_pedagogicas > (0)::numeric))
);


--
-- Name: clase_horarios_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.clase_horarios ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.clase_horarios_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: clases_docente; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.clases_docente (
    id bigint NOT NULL,
    unidad_didactica_id bigint NOT NULL,
    docente_id bigint,
    periodo_id bigint NOT NULL,
    carrera_id bigint NOT NULL,
    ciclo character varying(10) NOT NULL,
    turno character varying(10) NOT NULL,
    seccion character varying(10) DEFAULT 'AB'::character varying NOT NULL,
    aula_id bigint,
    total_sesiones_semanales integer DEFAULT 1 NOT NULL,
    estado character varying(20) DEFAULT 'Activa'::character varying NOT NULL,
    creada_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_clasedoc_estado CHECK (((estado)::text = ANY (ARRAY[('Activa'::character varying)::text, ('Inactiva'::character varying)::text, ('Suspendida'::character varying)::text]))),
    CONSTRAINT chk_clasedoc_sesiones CHECK (((total_sesiones_semanales >= 1) AND (total_sesiones_semanales <= 7)))
);


--
-- Name: clases_docente_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.clases_docente ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.clases_docente_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: configuracion; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.configuracion (
    id bigint NOT NULL,
    limite_porcentaje_dpi numeric(5,2) DEFAULT 70.00 NOT NULL,
    minutos_tolerancia_tardanza integer DEFAULT 15 NOT NULL,
    tardanzas_por_falta integer DEFAULT 3 NOT NULL,
    dias_limite_justificacion integer DEFAULT 3 NOT NULL,
    total_semanas_regulares integer DEFAULT 17 NOT NULL,
    semana_recuperacion integer DEFAULT 18 NOT NULL,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_cfg_dias CHECK ((dias_limite_justificacion >= 0)),
    CONSTRAINT chk_cfg_dpi CHECK (((limite_porcentaje_dpi >= (0)::numeric) AND (limite_porcentaje_dpi <= (100)::numeric))),
    CONSTRAINT chk_cfg_semanas CHECK (((total_semanas_regulares >= 1) AND (semana_recuperacion > total_semanas_regulares))),
    CONSTRAINT chk_cfg_tard CHECK ((minutos_tolerancia_tardanza >= 0)),
    CONSTRAINT chk_cfg_tfalta CHECK ((tardanzas_por_falta >= 1))
);


--
-- Name: configuracion_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.configuracion ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.configuracion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: justificaciones; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.justificaciones (
    id bigint NOT NULL,
    asistencia_id bigint NOT NULL,
    estudiante_id bigint NOT NULL,
    motivo text CONSTRAINT justificaciones_motivo_not_null1 NOT NULL,
    descripcion text,
    documento_sustento_url text,
    estado character varying(20) DEFAULT 'Pendiente'::character varying CONSTRAINT justificaciones_estado_not_null1 NOT NULL,
    revisado_por_docente_id bigint,
    respuesta_observacion text,
    fecha_solicitud date DEFAULT CURRENT_DATE NOT NULL,
    fecha_resolucion date,
    CONSTRAINT chk_jus_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Aprobada'::character varying)::text, ('Rechazada'::character varying)::text]))),
    CONSTRAINT chk_jus_resolucion CHECK ((((estado)::text = 'Pendiente'::text) OR (fecha_resolucion IS NOT NULL)))
);


--
-- Name: justificaciones_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.justificaciones ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.justificaciones_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: justificaciones_practicantes; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.justificaciones_practicantes (
    codigo character varying(20) CONSTRAINT justificaciones_codigo_not_null NOT NULL,
    practicante character varying(20) CONSTRAINT justificaciones_practicante_not_null NOT NULL,
    fecha_falta date CONSTRAINT justificaciones_fecha_falta_not_null NOT NULL,
    tipo character varying(20) DEFAULT 'Inasistencia'::character varying CONSTRAINT justificaciones_tipo_not_null NOT NULL,
    motivo character varying(500) CONSTRAINT justificaciones_motivo_not_null NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying CONSTRAINT justificaciones_estado_not_null NOT NULL,
    revisado_por character varying(20),
    revisado_en timestamp with time zone,
    creado timestamp with time zone DEFAULT now() CONSTRAINT justificaciones_creado_not_null NOT NULL,
    actualizado timestamp with time zone DEFAULT now() CONSTRAINT justificaciones_actualizado_not_null NOT NULL,
    CONSTRAINT chk_jus_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Aprobada'::character varying)::text, ('Rechazada'::character varying)::text]))),
    CONSTRAINT chk_jus_tipo CHECK (((tipo)::text = ANY (ARRAY[('Tardanza'::character varying)::text, ('Inasistencia'::character varying)::text, ('Salida temprana'::character varying)::text])))
);


--
-- Name: sesiones_clase; Type: TABLE; Schema: mod02; Owner: -
--

CREATE TABLE mod02.sesiones_clase (
    id bigint NOT NULL,
    clase_docente_id bigint NOT NULL,
    unidad_didactica_id bigint NOT NULL,
    docente_id bigint,
    periodo_id bigint NOT NULL,
    aula_id bigint,
    fecha_clase date NOT NULL,
    hora_inicio time without time zone NOT NULL,
    hora_fin time without time zone NOT NULL,
    horas_pedagogicas numeric(4,2) NOT NULL,
    numero_semana integer NOT NULL,
    numero_sesion integer NOT NULL,
    es_semana_recuperacion boolean DEFAULT false NOT NULL,
    tema_desarrollado text,
    observaciones_docente text,
    estado character varying(20) DEFAULT 'Abierta'::character varying NOT NULL,
    cerrada_en timestamp with time zone,
    creada_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_ses_cerrada CHECK ((((estado)::text <> 'Cerrada'::text) OR (cerrada_en IS NOT NULL))),
    CONSTRAINT chk_ses_estado CHECK (((estado)::text = ANY (ARRAY[('Programada'::character varying)::text, ('Abierta'::character varying)::text, ('Cerrada'::character varying)::text, ('Cancelada'::character varying)::text]))),
    CONSTRAINT chk_ses_horas CHECK ((hora_fin > hora_inicio)),
    CONSTRAINT chk_ses_semana CHECK (((numero_semana >= 1) AND (numero_semana <= 20)))
);


--
-- Name: sesiones_clase_id_seq; Type: SEQUENCE; Schema: mod02; Owner: -
--

ALTER TABLE mod02.sesiones_clase ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod02.sesiones_clase_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: v_resumen_asistencia_estudiante; Type: VIEW; Schema: mod02; Owner: -
--

CREATE VIEW mod02.v_resumen_asistencia_estudiante AS
 WITH base AS (
         SELECT a.estudiante_id,
            cd.unidad_didactica_id,
            cd.periodo_id,
            ud.nombre AS unidad_didactica_nombre,
            ca.nombre AS carrera_nombre,
            cd.ciclo,
            cd.turno,
            sum(s.horas_pedagogicas) FILTER (WHERE ((a.estado)::text = 'Presente'::text)) AS h_presente,
            sum(s.horas_pedagogicas) FILTER (WHERE ((a.estado)::text = 'Tardanza'::text)) AS h_tardanza,
            sum(s.horas_pedagogicas) FILTER (WHERE ((a.estado)::text = 'Ausente'::text)) AS h_falta_injustificada,
            sum(s.horas_pedagogicas) FILTER (WHERE ((a.estado)::text = 'Falta justificada'::text)) AS h_falta_justificada,
            count(*) FILTER (WHERE ((a.estado)::text = 'Presente'::text)) AS cant_presentes,
            count(*) FILTER (WHERE ((a.estado)::text = 'Tardanza'::text)) AS cant_tardanzas,
            count(*) FILTER (WHERE ((a.estado)::text = 'Ausente'::text)) AS cant_faltas_injustificadas,
            count(*) FILTER (WHERE ((a.estado)::text = 'Falta justificada'::text)) AS cant_faltas_justificadas,
            count(*) AS total_sesiones_registradas,
            sum(s.horas_pedagogicas) AS total_horas_semestre
           FROM ((((mod02.asistencias a
             JOIN mod02.sesiones_clase s ON ((s.id = a.sesion_clase_id)))
             JOIN mod02.clases_docente cd ON ((cd.id = s.clase_docente_id)))
             JOIN core.unidades_didacticas ud ON ((ud.id = cd.unidad_didactica_id)))
             JOIN core.carreras ca ON ((ca.id = cd.carrera_id)))
          GROUP BY a.estudiante_id, cd.unidad_didactica_id, cd.periodo_id, ud.nombre, ca.nombre, cd.ciclo, cd.turno
        )
 SELECT b.estudiante_id,
    b.unidad_didactica_id,
    b.periodo_id,
    b.unidad_didactica_nombre,
    b.carrera_nombre,
    b.ciclo,
    b.turno,
    (COALESCE(b.total_horas_semestre, (0)::numeric))::bigint AS total_horas_semestre,
    COALESCE(b.cant_presentes, (0)::bigint) AS cant_presentes,
    COALESCE(b.cant_tardanzas, (0)::bigint) AS cant_tardanzas,
    COALESCE(b.cant_faltas_justificadas, (0)::bigint) AS cant_faltas_justificadas,
    COALESCE(b.cant_faltas_injustificadas, (0)::bigint) AS cant_faltas_injustificadas,
    (COALESCE(b.h_falta_justificada, (0)::numeric))::bigint AS horas_falta_justificada,
    ((COALESCE(b.h_presente, (0)::numeric) + COALESCE(b.h_tardanza, (0)::numeric)))::bigint AS horas_asistidas,
    COALESCE(b.total_sesiones_registradas, (0)::bigint) AS total_sesiones_registradas,
    round(
        CASE
            WHEN (COALESCE(b.total_horas_semestre, (0)::numeric) = (0)::numeric) THEN (0)::numeric
            ELSE ((100.0 * (COALESCE(b.h_presente, (0)::numeric) + COALESCE(b.h_tardanza, (0)::numeric))) / NULLIF(b.total_horas_semestre, (0)::numeric))
        END, 2) AS porcentaje_asistencia,
        CASE
            WHEN (COALESCE(b.total_horas_semestre, (0)::numeric) = (0)::numeric) THEN 'Sin datos'::text
            WHEN (((100.0 * (COALESCE(b.h_presente, (0)::numeric) + COALESCE(b.h_tardanza, (0)::numeric))) / b.total_horas_semestre) < cfg.limite_porcentaje_dpi) THEN 'Rojo'::text
            WHEN (((100.0 * (COALESCE(b.h_presente, (0)::numeric) + COALESCE(b.h_tardanza, (0)::numeric))) / b.total_horas_semestre) < (cfg.limite_porcentaje_dpi + (5)::numeric)) THEN 'Amarillo'::text
            ELSE 'Verde'::text
        END AS semaforo_estado,
    (GREATEST((0)::numeric, (ceil(((b.total_horas_semestre * ((100)::numeric - cfg.limite_porcentaje_dpi)) / 100.0)) - COALESCE(b.h_falta_injustificada, (0)::numeric))))::bigint AS horas_falta_disponibles
   FROM (base b
     CROSS JOIN ( SELECT configuracion.limite_porcentaje_dpi
           FROM mod02.configuracion
          ORDER BY configuracion.id
         LIMIT 1) cfg);


--
-- Name: ambientes; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.ambientes (
    id_ambiente bigint NOT NULL,
    nombre character varying(100) NOT NULL,
    id_especialidad bigint NOT NULL,
    estado boolean DEFAULT true NOT NULL
);


--
-- Name: ambientes_id_ambiente_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.ambientes ALTER COLUMN id_ambiente ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.ambientes_id_ambiente_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: asignaciones; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.asignaciones (
    id_asignacion bigint NOT NULL,
    id_bien bigint NOT NULL,
    id_ambiente bigint NOT NULL,
    responsable bigint,
    fecha_asignacion date NOT NULL,
    fecha_fin date,
    observacion text,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_asig_fechas CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_asignacion)))
);


--
-- Name: asignaciones_id_asignacion_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.asignaciones ALTER COLUMN id_asignacion ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.asignaciones_id_asignacion_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: bienes; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.bienes (
    id_bien bigint NOT NULL,
    cbi character varying(50) NOT NULL,
    descripcion character varying(150) NOT NULL,
    tipo character varying(50) NOT NULL,
    marca character varying(100),
    modelo character varying(100),
    serie character varying(100),
    procedencia character varying(50),
    estado character varying(50) NOT NULL,
    observacion text,
    fecha_registro date NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_bienes_estado CHECK (((estado)::text = ANY (ARRAY[('Operativo'::character varying)::text, ('Inoperativo'::character varying)::text, ('Mantenimiento'::character varying)::text, ('Baja'::character varying)::text]))),
    CONSTRAINT chk_bienes_proc CHECK (((procedencia IS NULL) OR ((procedencia)::text = ANY (ARRAY[('Donación'::character varying)::text, ('Adquisición'::character varying)::text])))),
    CONSTRAINT chk_bienes_tipo CHECK (((tipo)::text = ANY (ARRAY[('RAE'::character varying)::text, ('Mobiliario'::character varying)::text])))
);


--
-- Name: bienes_id_bien_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.bienes ALTER COLUMN id_bien ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.bienes_id_bien_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: especialidades; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.especialidades (
    id_especialidad bigint NOT NULL,
    nombre character varying(100) NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    carrera_id bigint,
    jefe_persona_id bigint,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: especialidades_id_especialidad_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.especialidades ALTER COLUMN id_especialidad ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.especialidades_id_especialidad_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: inventarios; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.inventarios (
    id_inventario bigint NOT NULL,
    id_bien bigint NOT NULL,
    anio smallint NOT NULL,
    fecha_verificacion date NOT NULL,
    resultado character varying(50) NOT NULL,
    observacion text,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_inv_anio CHECK (((anio >= 2000) AND (anio <= 2100))),
    CONSTRAINT chk_inv_res CHECK (((resultado)::text = ANY (ARRAY[('Físico'::character varying)::text, ('Faltante'::character varying)::text, ('Sobrante'::character varying)::text])))
);


--
-- Name: inventarios_id_inventario_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.inventarios ALTER COLUMN id_inventario ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.inventarios_id_inventario_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: jefaturas; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.jefaturas (
    id_jefatura bigint NOT NULL,
    id_especialidad bigint NOT NULL,
    jefe_persona_id bigint NOT NULL,
    fecha_inicio date DEFAULT CURRENT_DATE NOT NULL,
    fecha_fin date,
    observacion text,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_jef_fechas CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio)))
);


--
-- Name: jefaturas_id_jefatura_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.jefaturas ALTER COLUMN id_jefatura ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.jefaturas_id_jefatura_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: movimientos_bien; Type: TABLE; Schema: mod03; Owner: -
--

CREATE TABLE mod03.movimientos_bien (
    id_movimiento bigint NOT NULL,
    id_bien bigint NOT NULL,
    tipo_movimiento character varying(50) NOT NULL,
    origen character varying(150) NOT NULL,
    destino character varying(150) NOT NULL,
    fecha_movimiento date NOT NULL,
    documento character varying(100),
    observacion text,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_mov_tipo CHECK (((tipo_movimiento)::text = ANY (ARRAY[('Transferencia'::character varying)::text, ('Cambio de ubicación'::character varying)::text])))
);


--
-- Name: movimientos_bien_id_movimiento_seq; Type: SEQUENCE; Schema: mod03; Owner: -
--

ALTER TABLE mod03.movimientos_bien ALTER COLUMN id_movimiento ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod03.movimientos_bien_id_movimiento_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: v_bienes_situacion; Type: VIEW; Schema: mod03; Owner: -
--

CREATE VIEW mod03.v_bienes_situacion AS
 SELECT b.id_bien,
    b.cbi,
    b.descripcion,
    b.tipo,
    b.marca,
    b.modelo,
    b.serie,
    b.procedencia,
    b.estado,
    amb.nombre AS ambiente_actual,
    esp.nombre AS especialidad,
    u.nombre AS responsable_actual,
    asg.fecha_asignacion,
    i.anio AS ultimo_inventario_anio,
    i.fecha_verificacion AS ultima_verificacion,
    i.resultado AS ultimo_resultado,
    mv.fecha_movimiento AS ultimo_movimiento,
    mv.tipo_movimiento,
    mv.destino AS ultimo_destino,
        CASE
            WHEN (i.id_inventario IS NULL) THEN 'Sin verificar este año'::text
            WHEN ((i.resultado)::text <> 'Físico'::text) THEN ('Revisar: último inventario '::text || (i.resultado)::text)
            WHEN ((b.estado)::text = ANY (ARRAY[('Inoperativo'::character varying)::text, ('Mantenimiento'::character varying)::text])) THEN ('Atención: estado '::text || (b.estado)::text)
            ELSE 'OK'::text
        END AS alerta
   FROM ((((((mod03.bienes b
     LEFT JOIN LATERAL ( SELECT a.id_asignacion,
            a.id_bien,
            a.id_ambiente,
            a.responsable,
            a.fecha_asignacion,
            a.fecha_fin,
            a.observacion,
            a.creado,
            a.actualizado
           FROM mod03.asignaciones a
          WHERE ((a.id_bien = b.id_bien) AND (a.fecha_fin IS NULL))
          ORDER BY a.fecha_asignacion DESC
         LIMIT 1) asg ON (true))
     LEFT JOIN mod03.ambientes amb ON ((amb.id_ambiente = asg.id_ambiente)))
     LEFT JOIN mod03.especialidades esp ON ((esp.id_especialidad = amb.id_especialidad)))
     LEFT JOIN core.usuarios u ON ((u.id = asg.responsable)))
     LEFT JOIN LATERAL ( SELECT inv.id_inventario,
            inv.id_bien,
            inv.anio,
            inv.fecha_verificacion,
            inv.resultado,
            inv.observacion,
            inv.creado,
            inv.actualizado
           FROM mod03.inventarios inv
          WHERE (inv.id_bien = b.id_bien)
          ORDER BY inv.anio DESC
         LIMIT 1) i ON (true))
     LEFT JOIN LATERAL ( SELECT m.id_movimiento,
            m.id_bien,
            m.tipo_movimiento,
            m.origen,
            m.destino,
            m.fecha_movimiento,
            m.documento,
            m.observacion,
            m.creado,
            m.actualizado
           FROM mod03.movimientos_bien m
          WHERE (m.id_bien = b.id_bien)
          ORDER BY m.fecha_movimiento DESC
         LIMIT 1) mv ON (true));


--
-- Name: atenciones_psicologia; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.atenciones_psicologia (
    id_atencion_psico bigint NOT NULL,
    persona_id bigint NOT NULL,
    psicologo_id bigint NOT NULL,
    fecha_hora timestamp with time zone DEFAULT now() NOT NULL,
    motivo_consulta character varying(300) NOT NULL,
    observacion_notas text,
    estado_atencion character varying(20) DEFAULT 'En espera'::character varying NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_psico_estado CHECK (((estado_atencion)::text = ANY (ARRAY[('En espera'::character varying)::text, ('En atención'::character varying)::text, ('Completada'::character varying)::text, ('Cancelada'::character varying)::text])))
);


--
-- Name: atenciones_psicologia_id_atencion_psico_seq; Type: SEQUENCE; Schema: mod05; Owner: -
--

ALTER TABLE mod05.atenciones_psicologia ALTER COLUMN id_atencion_psico ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod05.atenciones_psicologia_id_atencion_psico_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: atenciones_topico; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.atenciones_topico (
    id_atencion_top bigint NOT NULL,
    persona_id bigint NOT NULL,
    atendido_por_id bigint NOT NULL,
    fecha_hora timestamp with time zone DEFAULT now() NOT NULL,
    motivo character varying(300) NOT NULL,
    adm_medicamentos text,
    observacion text,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_atent_motivo CHECK ((length((motivo)::text) >= 3))
);


--
-- Name: atenciones_topico_id_atencion_top_seq; Type: SEQUENCE; Schema: mod05; Owner: -
--

ALTER TABLE mod05.atenciones_topico ALTER COLUMN id_atencion_top ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod05.atenciones_topico_id_atencion_top_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: datos_salud_persona; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.datos_salud_persona (
    id_datos_salud bigint NOT NULL,
    persona_id bigint NOT NULL,
    es_alergico boolean DEFAULT false NOT NULL,
    detalle_alergia character varying(300),
    seguro_salud character varying(100),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_salud_coherencia CHECK ((((es_alergico = false) AND ((detalle_alergia IS NULL) OR ((detalle_alergia)::text = ''::text))) OR ((es_alergico = true) AND (detalle_alergia IS NOT NULL) AND ((detalle_alergia)::text <> ''::text))))
);


--
-- Name: datos_salud_persona_id_datos_salud_seq; Type: SEQUENCE; Schema: mod05; Owner: -
--

ALTER TABLE mod05.datos_salud_persona ALTER COLUMN id_datos_salud ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod05.datos_salud_persona_id_datos_salud_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: equipos; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.equipos (
    codigo character varying(20) NOT NULL,
    tipo_equipo character varying(10) NOT NULL,
    laboratorio character varying(10),
    nombre character varying(120) NOT NULL,
    marca character varying(60),
    modelo character varying(60),
    serie character varying(60),
    es_prestable boolean DEFAULT false NOT NULL,
    estado character varying(20) DEFAULT 'Operativo'::character varying NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_eq_estado CHECK (((estado)::text = ANY (ARRAY[('Operativo'::character varying)::text, ('Mantenimiento'::character varying)::text, ('Dañado'::character varying)::text, ('Baja'::character varying)::text])))
);


--
-- Name: incidencias; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.incidencias (
    codigo character varying(20) NOT NULL,
    equipo character varying(20),
    laboratorio character varying(10),
    reportado_cod character varying(20) NOT NULL,
    tipo character varying(30) NOT NULL,
    gravedad character varying(10) DEFAULT 'Media'::character varying NOT NULL,
    descripcion character varying(500) NOT NULL,
    estado character varying(20) DEFAULT 'Reportada'::character varying NOT NULL,
    asignado_cod character varying(20),
    solucion character varying(500),
    fecha_solucion date,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_inc_ancla CHECK (((equipo IS NOT NULL) OR (laboratorio IS NOT NULL))),
    CONSTRAINT chk_inc_estado CHECK (((estado)::text = ANY (ARRAY[('Reportada'::character varying)::text, ('En atención'::character varying)::text, ('Resuelta'::character varying)::text, ('Rechazada'::character varying)::text]))),
    CONSTRAINT chk_inc_gravedad CHECK (((gravedad)::text = ANY (ARRAY[('Baja'::character varying)::text, ('Media'::character varying)::text, ('Alta'::character varying)::text]))),
    CONSTRAINT chk_inc_tipo CHECK (((tipo)::text = ANY (ARRAY[('Hardware'::character varying)::text, ('Software'::character varying)::text, ('Red'::character varying)::text, ('Otro'::character varying)::text])))
);


--
-- Name: mantenimientos; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.mantenimientos (
    codigo character varying(20) NOT NULL,
    equipo character varying(20) NOT NULL,
    fecha date NOT NULL,
    tipo character varying(20) NOT NULL,
    descripcion character varying(500) NOT NULL,
    realizado_cod character varying(20),
    costo numeric(10,2),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_mt_costo CHECK (((costo IS NULL) OR (costo >= (0)::numeric))),
    CONSTRAINT chk_mt_tipo CHECK (((tipo)::text = ANY (ARRAY[('Preventivo'::character varying)::text, ('Correctivo'::character varying)::text])))
);


--
-- Name: prestamos_equipos; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.prestamos_equipos (
    codigo character varying(20) NOT NULL,
    equipo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    fecha_prestamo date NOT NULL,
    hora_prestamo time without time zone NOT NULL,
    fecha_devolucion date,
    hora_devolucion time without time zone,
    estado character varying(20) DEFAULT 'Prestado'::character varying NOT NULL,
    observaciones character varying(300),
    registrado_por character varying(20) NOT NULL,
    vigente_prestado smallint GENERATED ALWAYS AS (
CASE
    WHEN ((estado)::text = 'Prestado'::text) THEN 1
    ELSE NULL::integer
END) STORED,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_pre_estado CHECK (((estado)::text = ANY (ARRAY[('Prestado'::character varying)::text, ('Devuelto'::character varying)::text, ('Vencido'::character varying)::text])))
);


--
-- Name: reservas_equipos; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.reservas_equipos (
    codigo character varying(20) NOT NULL,
    equipo character varying(20) NOT NULL,
    solicitante_cod character varying(20) NOT NULL,
    fecha date NOT NULL,
    hora_inicio time without time zone NOT NULL,
    hora_fin time without time zone NOT NULL,
    motivo character varying(300),
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    resuelto_cod character varying(20),
    fecha_resolucion date,
    observaciones character varying(300),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_res_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Aprobada'::character varying)::text, ('Rechazada'::character varying)::text, ('Devuelta'::character varying)::text, ('Anulada'::character varying)::text]))),
    CONSTRAINT chk_res_horas CHECK ((hora_inicio < hora_fin))
);


--
-- Name: tipos_equipo; Type: TABLE; Schema: mod05; Owner: -
--

CREATE TABLE mod05.tipos_equipo (
    codigo character varying(10) NOT NULL,
    nombre character varying(60) NOT NULL
);


--
-- Name: v_atenciones_psicologia; Type: VIEW; Schema: mod05; Owner: -
--

CREATE VIEW mod05.v_atenciones_psicologia AS
 SELECT ps.id_atencion_psico,
    ps.persona_id,
    p.numero_documento AS dni,
    (((p.apellidos)::text || ' '::text) || (p.nombres)::text) AS persona,
    ps.psicologo_id,
    u.nombre AS psicologo,
    ps.fecha_hora,
    ps.motivo_consulta,
    ps.estado_atencion,
        CASE
            WHEN (ps.observacion_notas IS NULL) THEN NULL::text
            ELSE '(notas clínicas: ver registro)'::text
        END AS notas
   FROM ((mod05.atenciones_psicologia ps
     JOIN core.personas p ON ((p.id = ps.persona_id)))
     JOIN core.usuarios u ON ((u.id = ps.psicologo_id)));


--
-- Name: v_atenciones_topico_completa; Type: VIEW; Schema: mod05; Owner: -
--

CREATE VIEW mod05.v_atenciones_topico_completa AS
 SELECT t.id_atencion_top,
    t.persona_id,
    p.numero_documento AS dni,
    (((p.apellidos)::text || ' '::text) || (p.nombres)::text) AS persona,
    t.atendido_por_id,
    u.nombre AS atendido_por,
    u.rol AS atendido_rol,
    t.fecha_hora,
    t.motivo,
    t.adm_medicamentos,
    s.es_alergico,
    s.detalle_alergia,
    s.seguro_salud,
    t.observacion
   FROM (((mod05.atenciones_topico t
     JOIN core.personas p ON ((p.id = t.persona_id)))
     JOIN core.usuarios u ON ((u.id = t.atendido_por_id)))
     LEFT JOIN mod05.datos_salud_persona s ON ((s.persona_id = t.persona_id)));


--
-- Name: egresos; Type: TABLE; Schema: mod06; Owner: -
--

CREATE TABLE mod06.egresos (
    codigo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    carrera character varying(10) NOT NULL,
    semestre_fin character varying(10) NOT NULL,
    promedio numeric(4,2) NOT NULL,
    fecha_egreso date NOT NULL,
    confirmado_por character varying(20) NOT NULL,
    obs character varying(300),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_egreso_promedio CHECK (((promedio >= (0)::numeric) AND (promedio <= (20)::numeric)))
);


--
-- Name: expedientes; Type: TABLE; Schema: mod06; Owner: -
--

CREATE TABLE mod06.expedientes (
    codigo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    carrera character varying(10) NOT NULL,
    estado_general character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    fecha_apertura date NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_exp_estado CHECK (((estado_general)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('En revisión'::character varying)::text, ('Observado'::character varying)::text, ('Completo'::character varying)::text]))),
    CONSTRAINT chk_exp_fecha CHECK ((fecha_apertura <= CURRENT_DATE))
);


--
-- Name: TABLE expedientes; Type: COMMENT; Schema: mod06; Owner: -
--

COMMENT ON TABLE mod06.expedientes IS 'Expediente de egresado (módulo 2026-09-14): cabecera por (estudiante, carrera); el DNI NO se duplica — vive en personas (3NF) y lo sirve vw_expedientes';


--
-- Name: COLUMN expedientes.estado_general; Type: COMMENT; Schema: mod06; Owner: -
--

COMMENT ON COLUMN mod06.expedientes.estado_general IS 'Sincronizado por trg_expdet_estado: todos Validado→Completo, alguno Observado→Observado, resto→En revisión; Pendiente solo al crear';


--
-- Name: expedientes_detalle; Type: TABLE; Schema: mod06; Owner: -
--

CREATE TABLE mod06.expedientes_detalle (
    id_detalle bigint NOT NULL,
    expediente character varying(20) NOT NULL,
    requisito character varying(10) NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    observacion character varying(500),
    evaluado_por character varying(20),
    evaluado_en timestamp with time zone,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_expdet_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Validado'::character varying)::text, ('Observado'::character varying)::text]))),
    CONSTRAINT chk_expdet_eval CHECK (((((estado)::text = 'Pendiente'::text) AND (evaluado_por IS NULL) AND (evaluado_en IS NULL)) OR (((estado)::text <> 'Pendiente'::text) AND (evaluado_por IS NOT NULL) AND (evaluado_en IS NOT NULL))))
);


--
-- Name: TABLE expedientes_detalle; Type: COMMENT; Schema: mod06; Owner: -
--

COMMENT ON TABLE mod06.expedientes_detalle IS 'Requisito por expediente: UNIQUE(expediente,requisito); evaluado_por/evaluado_en obligatorios si estado<>Pendiente';


--
-- Name: expedientes_detalle_id_detalle_seq; Type: SEQUENCE; Schema: mod06; Owner: -
--

ALTER TABLE mod06.expedientes_detalle ALTER COLUMN id_detalle ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod06.expedientes_detalle_id_detalle_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: requisitos_catalogo; Type: TABLE; Schema: mod06; Owner: -
--

CREATE TABLE mod06.requisitos_catalogo (
    codigo character varying(10) NOT NULL,
    categoria character varying(40) NOT NULL,
    nombre_requisito character varying(100) NOT NULL,
    rol_autorizado character varying(20) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_reqcat_categoria CHECK (((categoria)::text = ANY (ARRAY[('Documentos administrativos'::character varying)::text, ('Documentos académicos'::character varying)::text, ('Pagos'::character varying)::text]))),
    CONSTRAINT chk_reqcat_rol CHECK (((rol_autorizado)::text = ANY (ARRAY[('Administrador'::character varying)::text, ('Secretaría'::character varying)::text, ('Tesorería'::character varying)::text, ('Estudiante'::character varying)::text, ('Docente'::character varying)::text, ('Soporte'::character varying)::text, ('Practicante'::character varying)::text])))
);


--
-- Name: TABLE requisitos_catalogo; Type: COMMENT; Schema: mod06; Owner: -
--

COMMENT ON TABLE mod06.requisitos_catalogo IS 'Catálogo con ROL AUTORIZADO por requisito (delegación que requisitos_tipos_tramite no expresa); baja lógica con activo';


--
-- Name: seguimiento_egresados; Type: TABLE; Schema: mod06; Owner: -
--

CREATE TABLE mod06.seguimiento_egresados (
    codigo character varying(20) NOT NULL,
    egreso character varying(20) NOT NULL,
    fecha date NOT NULL,
    situacion character varying(30) NOT NULL,
    empresa character varying(120),
    cargo character varying(120),
    fecha_ingreso date,
    rango_salarial character varying(20),
    relacion_carrera character varying(20),
    nivel_estudios character varying(30),
    estudios_desc character varying(200),
    comentario character varying(500),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_seg_cond_trabajando CHECK (((((situacion)::text = 'Trabajando'::text) AND (empresa IS NOT NULL) AND (cargo IS NOT NULL)) OR (((situacion)::text <> 'Trabajando'::text) AND (empresa IS NULL) AND (cargo IS NULL)))),
    CONSTRAINT chk_seg_nivel CHECK (((nivel_estudios IS NULL) OR ((nivel_estudios)::text = ANY (ARRAY[('Ninguno'::character varying)::text, ('Técnico'::character varying)::text, ('Universitario'::character varying)::text, ('Maestría'::character varying)::text, ('Doctorado'::character varying)::text])))),
    CONSTRAINT chk_seg_rango CHECK (((rango_salarial IS NULL) OR ((rango_salarial)::text = ANY (ARRAY[('<S/1000'::character varying)::text, ('S/1000-2500'::character varying)::text, ('S/2500-4000'::character varying)::text, ('>S/4000'::character varying)::text])))),
    CONSTRAINT chk_seg_relacion CHECK (((relacion_carrera IS NULL) OR ((relacion_carrera)::text = ANY (ARRAY[('Sí'::character varying)::text, ('Parcialmente'::character varying)::text, ('No'::character varying)::text])))),
    CONSTRAINT chk_seg_situacion CHECK (((situacion)::text = ANY (ARRAY[('Trabajando'::character varying)::text, ('Buscando'::character varying)::text, ('Estudiando'::character varying)::text, ('Sin definir'::character varying)::text])))
);


--
-- Name: vw_expedientes; Type: VIEW; Schema: mod06; Owner: -
--

CREATE VIEW mod06.vw_expedientes AS
 SELECT e.codigo,
    e.estudiante,
    p.numero_documento AS dni,
    p.apellidos,
    p.nombres,
    e.carrera,
    c.nombre AS carrera_nombre,
    e.estado_general,
    e.fecha_apertura,
    ( SELECT count(*) AS count
           FROM mod06.expedientes_detalle d
          WHERE ((d.expediente)::text = (e.codigo)::text)) AS total_requisitos,
    ( SELECT count(*) AS count
           FROM mod06.expedientes_detalle d
          WHERE (((d.expediente)::text = (e.codigo)::text) AND ((d.estado)::text = 'Validado'::text))) AS validados,
    ( SELECT count(*) AS count
           FROM mod06.expedientes_detalle d
          WHERE (((d.expediente)::text = (e.codigo)::text) AND ((d.estado)::text <> 'Validado'::text))) AS pendientes
   FROM (((mod06.expedientes e
     JOIN core.estudiantes es ON (((es.codigo_estudiante)::text = (e.estudiante)::text)))
     JOIN core.personas p ON ((p.id = es.persona_id)))
     JOIN core.carreras c ON (((c.codigo)::text = (e.carrera)::text)));


--
-- Name: encuestas; Type: TABLE; Schema: mod07; Owner: -
--

CREATE TABLE mod07.encuestas (
    codigo character varying(20) NOT NULL,
    titulo character varying(200) NOT NULL,
    semestre character varying(10) NOT NULL,
    curso character varying(10) NOT NULL,
    docente character varying(20) NOT NULL,
    preguntas json NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: encuestas_respuestas; Type: TABLE; Schema: mod07; Owner: -
--

CREATE TABLE mod07.encuestas_respuestas (
    codigo character varying(20) NOT NULL,
    encuesta character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    respuestas json NOT NULL,
    fecha date NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: vw_encuesta_participacion; Type: VIEW; Schema: mod07; Owner: -
--

CREATE VIEW mod07.vw_encuesta_participacion AS
 SELECT e.codigo,
    e.curso,
    e.semestre,
    count(er.codigo) AS respuestas,
    round((((100 * count(er.codigo)) / NULLIF(( SELECT count(*) AS count
           FROM (mod01.matricula_cursos mc
             JOIN mod01.matriculas m ON (((m.codigo)::text = (mc.matricula)::text)))
          WHERE (((mc.unidad)::text = (e.curso)::text) AND ((m.semestre)::text = (e.semestre)::text) AND ((m.estado)::text <> 'Anulada'::text))), 0)))::double precision) AS participacion
   FROM (mod07.encuestas e
     LEFT JOIN mod07.encuestas_respuestas er ON (((er.encuesta)::text = (e.codigo)::text)))
  GROUP BY e.codigo, e.curso, e.semestre;


--
-- Name: logs_acceso; Type: TABLE; Schema: mod08; Owner: -
--

CREATE TABLE mod08.logs_acceso (
    id bigint NOT NULL,
    usuario_id bigint,
    identificador character varying(50) NOT NULL,
    ip_origen character varying(45) NOT NULL,
    user_agent text,
    exitoso boolean DEFAULT true NOT NULL,
    motivo_fallo character varying(100),
    fecha_acceso timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: logs_acceso_id_seq; Type: SEQUENCE; Schema: mod08; Owner: -
--

ALTER TABLE mod08.logs_acceso ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod08.logs_acceso_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: politicas_seguridad; Type: TABLE; Schema: mod08; Owner: -
--

CREATE TABLE mod08.politicas_seguridad (
    id bigint NOT NULL,
    max_intentos_fallidos integer DEFAULT 5 NOT NULL,
    tiempo_bloqueo_minutos integer DEFAULT 15 NOT NULL,
    longitud_minima_password integer DEFAULT 8 NOT NULL,
    requiere_caracter_especial boolean DEFAULT false NOT NULL,
    dias_expiracion_password integer DEFAULT 90 NOT NULL,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: politicas_seguridad_id_seq; Type: SEQUENCE; Schema: mod08; Owner: -
--

ALTER TABLE mod08.politicas_seguridad ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod08.politicas_seguridad_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: sesiones; Type: TABLE; Schema: mod08; Owner: -
--

CREATE TABLE mod08.sesiones (
    token text NOT NULL,
    usuario_cod character varying(20) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    expira timestamp with time zone NOT NULL
);


--
-- Name: tokens_recuperacion; Type: TABLE; Schema: mod08; Owner: -
--

CREATE TABLE mod08.tokens_recuperacion (
    id bigint NOT NULL,
    usuario_id bigint NOT NULL,
    token_hash character varying(128) NOT NULL,
    expira_en timestamp with time zone NOT NULL,
    usado boolean DEFAULT false NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: tokens_recuperacion_id_seq; Type: SEQUENCE; Schema: mod08; Owner: -
--

ALTER TABLE mod08.tokens_recuperacion ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod08.tokens_recuperacion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: avisos; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.avisos (
    codigo character varying(20) NOT NULL,
    titulo character varying(150) NOT NULL,
    mensaje character varying(1000) NOT NULL,
    categoria character varying(20) DEFAULT 'Informativo'::character varying NOT NULL,
    rol_destino character varying(20),
    vigencia_hasta date,
    remitente_cod character varying(20) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_avisos_categoria CHECK (((categoria)::text = ANY (ARRAY[('Informativo'::character varying)::text, ('Urgente'::character varying)::text, ('Fechas'::character varying)::text, ('Académico'::character varying)::text, ('Pagos'::character varying)::text, ('Prácticas'::character varying)::text]))),
    CONSTRAINT chk_avisos_roldestino CHECK (((rol_destino IS NULL) OR ((rol_destino)::text = ANY (ARRAY[('Administrador'::character varying)::text, ('Secretaría'::character varying)::text, ('Tesorería'::character varying)::text, ('Estudiante'::character varying)::text, ('Docente'::character varying)::text, ('Soporte'::character varying)::text, ('Practicante'::character varying)::text, ('Egresado'::character varying)::text]))))
);


--
-- Name: TABLE avisos; Type: COMMENT; Schema: mod09; Owner: -
--

COMMENT ON TABLE mod09.avisos IS 'Buzón de Secretaría Académica: 1 aviso + fan-out a avisos_destinatarios (leída individual)';


--
-- Name: avisos_destinatarios; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.avisos_destinatarios (
    aviso character varying(20) NOT NULL,
    destinatario_cod character varying(20) NOT NULL,
    leida boolean DEFAULT false NOT NULL,
    leida_en timestamp with time zone
);


--
-- Name: TABLE avisos_destinatarios; Type: COMMENT; Schema: mod09; Owner: -
--

COMMENT ON TABLE mod09.avisos_destinatarios IS 'Fan-out del buzón: entrega individual por usuario con leída individual';


--
-- Name: conceptos_pago; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.conceptos_pago (
    codigo character varying(10) NOT NULL,
    nombre character varying(120) NOT NULL,
    monto numeric(10,2) NOT NULL,
    tipo_pago character varying(10) NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_conceptos_monto CHECK ((monto >= (0)::numeric))
);


--
-- Name: feriados; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.feriados (
    fecha date NOT NULL,
    descripcion character varying(100) NOT NULL
);


--
-- Name: pagos; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.pagos (
    codigo character varying(20) NOT NULL,
    estudiante character varying(20) NOT NULL,
    concepto character varying(10) NOT NULL,
    monto numeric(10,2) NOT NULL,
    fecha date NOT NULL,
    semestre character varying(10) NOT NULL,
    tipo_pago character varying(10) NOT NULL,
    voucher_estado character varying(20) DEFAULT 'Sin voucher'::character varying NOT NULL,
    motivo_rechazo character varying(255),
    fecha_validacion date,
    validado_cod character varying(20),
    intentos integer DEFAULT 0 NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_pagos_monto CHECK ((monto >= 0.01)),
    CONSTRAINT chk_pagos_voucher CHECK (((voucher_estado)::text = ANY (ARRAY[('Sin voucher'::character varying)::text, ('Pendiente'::character varying)::text, ('Aprobado'::character varying)::text, ('Rechazado'::character varying)::text])))
);


--
-- Name: TABLE pagos; Type: COMMENT; Schema: mod09; Owner: -
--

COMMENT ON TABLE mod09.pagos IS 'tipo_pago denormalizado: derivable de conceptos_pago.tipo_pago; duplicación estable (el tipo no cambia tras crear el pago), evita JOIN en hot path de tesorería';


--
-- Name: requisitos_tipos_tramite; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.requisitos_tipos_tramite (
    tipo_tramite character varying(10) NOT NULL,
    orden integer NOT NULL,
    requisito character varying(100) NOT NULL
);


--
-- Name: tipos_pago; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.tipos_pago (
    codigo character varying(10) NOT NULL,
    nombre character varying(30) NOT NULL
);


--
-- Name: tipos_tramite; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.tipos_tramite (
    codigo character varying(10) NOT NULL,
    tipo character varying(120) NOT NULL,
    orden integer DEFAULT 1 NOT NULL,
    codigo_tupa character varying(10),
    categoria character varying(40) DEFAULT 'Otros'::character varying NOT NULL,
    plazo_dias integer,
    calificacion character varying(30) DEFAULT 'Evaluación Previa'::character varying NOT NULL,
    autoridad character varying(40) DEFAULT 'Secretaría Académica'::character varying NOT NULL,
    aplica_a character varying(20) DEFAULT 'Estudiante'::character varying NOT NULL,
    concepto_pago character varying(10),
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT chk_tt_aplica CHECK (((aplica_a)::text = ANY (ARRAY[('Postulante'::character varying)::text, ('Estudiante'::character varying)::text, ('Egresado'::character varying)::text, ('Público'::character varying)::text]))),
    CONSTRAINT chk_tt_autoridad CHECK (((autoridad)::text = ANY (ARRAY[('Comisión Central'::character varying)::text, ('Secretaría Académica'::character varying)::text, ('Secretaría General'::character varying)::text, ('Tesorería'::character varying)::text, ('Dirección'::character varying)::text, ('Unidad Administrativa'::character varying)::text, ('Coordinador Académico'::character varying)::text, ('Secretaría Académica / Unidad Académica'::character varying)::text]))),
    CONSTRAINT chk_tt_calificacion CHECK (((calificacion)::text = ANY (ARRAY[('Aprobación Automática'::character varying)::text, ('Evaluación Previa'::character varying)::text, ('Previa Verificación'::character varying)::text, ('Previa Evaluación'::character varying)::text, ('Resolución Administrativa'::character varying)::text, ('Previa Solicitud'::character varying)::text]))),
    CONSTRAINT chk_tt_categoria CHECK (((categoria)::text = ANY (ARRAY[('Admisión'::character varying)::text, ('Matrícula'::character varying)::text, ('Traslados'::character varying)::text, ('Convalidación'::character varying)::text, ('Repitencia y Reingreso'::character varying)::text, ('Evaluación'::character varying)::text, ('Constancias'::character varying)::text, ('Certificados'::character varying)::text, ('Prácticas'::character varying)::text, ('Titulación'::character varying)::text, ('Duplicados'::character varying)::text, ('Otros'::character varying)::text])))
);


--
-- Name: tramite_requisitos; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.tramite_requisitos (
    tramite character varying(20) NOT NULL,
    requisito_cat character varying(10) NOT NULL,
    orden_cat integer NOT NULL,
    entregado boolean DEFAULT false NOT NULL,
    validado boolean DEFAULT false NOT NULL,
    observacion character varying(255),
    nombre_archivo character varying(255)
);


--
-- Name: tramites; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.tramites (
    codigo character varying(20) NOT NULL,
    tipo_tramite character varying(10) NOT NULL,
    estudiante character varying(20) NOT NULL,
    semestre character varying(10) NOT NULL,
    fecha_solicitud date NOT NULL,
    estado character varying(30) DEFAULT 'Pendiente'::character varying NOT NULL,
    datos jsonb,
    resolucion character varying(500),
    fecha_resolucion date,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    fecha_limite date,
    CONSTRAINT chk_tramites_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('En proceso'::character varying)::text, ('Aprobado'::character varying)::text, ('Rechazado'::character varying)::text, ('Listo para recojo'::character varying)::text])))
);


--
-- Name: whatsapp_despachos; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.whatsapp_despachos (
    id bigint NOT NULL,
    plantilla character varying(30) NOT NULL,
    telefono character varying(20) NOT NULL,
    tramite character varying(20),
    estado character varying(20) DEFAULT 'pendiente'::character varying NOT NULL,
    intentos smallint DEFAULT 0 NOT NULL,
    ultimo_error character varying(300),
    enviado timestamp with time zone,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_wdesp_estado CHECK (((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('enviado'::character varying)::text, ('error'::character varying)::text, ('descartado'::character varying)::text]))),
    CONSTRAINT chk_wdesp_intentos CHECK (((intentos >= 0) AND (intentos <= 20))),
    CONSTRAINT chk_wdesp_telefono CHECK (((telefono)::text ~ '^[0-9]{8,15}$'::text))
);


--
-- Name: whatsapp_despachos_id_seq; Type: SEQUENCE; Schema: mod09; Owner: -
--

ALTER TABLE mod09.whatsapp_despachos ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod09.whatsapp_despachos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: whatsapp_mensajes; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.whatsapp_mensajes (
    id bigint NOT NULL,
    direccion character varying(10) NOT NULL,
    telefono character varying(20) NOT NULL,
    registrado_id bigint,
    mensaje text NOT NULL,
    waha_id character varying(120),
    tramite character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_wmsg_direccion CHECK (((direccion)::text = ANY (ARRAY[('entrada'::character varying)::text, ('salida'::character varying)::text]))),
    CONSTRAINT chk_wmsg_telefono CHECK (((telefono)::text ~ '^[0-9]{8,15}$'::text))
);


--
-- Name: whatsapp_mensajes_id_seq; Type: SEQUENCE; Schema: mod09; Owner: -
--

ALTER TABLE mod09.whatsapp_mensajes ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod09.whatsapp_mensajes_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: whatsapp_plantillas; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.whatsapp_plantillas (
    codigo character varying(30) NOT NULL,
    evento character varying(60) NOT NULL,
    rol_destinatario character varying(20) NOT NULL,
    texto character varying(500) NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_wplantillas_evento CHECK (((evento)::text ~ '^[a-z_]+$'::text)),
    CONSTRAINT chk_wplantillas_rol CHECK (((rol_destinatario)::text = ANY (ARRAY[('Tesorería'::character varying)::text, ('Secretaría'::character varying)::text, ('Administrador'::character varying)::text, ('Soporte'::character varying)::text, ('Docente'::character varying)::text])))
);


--
-- Name: whatsapp_registrados; Type: TABLE; Schema: mod09; Owner: -
--

CREATE TABLE mod09.whatsapp_registrados (
    id bigint NOT NULL,
    telefono character varying(20) NOT NULL,
    persona_id bigint NOT NULL,
    rol character varying(20) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_wreg_rol CHECK (((rol)::text = ANY (ARRAY[('Administrador'::character varying)::text, ('Secretaría'::character varying)::text, ('Tesorería'::character varying)::text, ('Soporte'::character varying)::text, ('Docente'::character varying)::text]))),
    CONSTRAINT chk_wreg_telefono CHECK (((telefono)::text ~ '^[0-9]{8,15}$'::text))
);


--
-- Name: whatsapp_registrados_id_seq; Type: SEQUENCE; Schema: mod09; Owner: -
--

ALTER TABLE mod09.whatsapp_registrados ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME mod09.whatsapp_registrados_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: proyectos; Type: TABLE; Schema: mod10; Owner: -
--

CREATE TABLE mod10.proyectos (
    codigo character varying(20) NOT NULL,
    titulo character varying(200) NOT NULL,
    descripcion character varying(1000) NOT NULL,
    carrera character varying(10),
    semestre character varying(10),
    autor_cod character varying(20) NOT NULL,
    autores_ext character varying(500),
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL,
    aprobado_cod character varying(20),
    fecha_aprobacion date,
    vistas integer DEFAULT 0 NOT NULL,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_prj_estado CHECK (((estado)::text = ANY (ARRAY[('Pendiente'::character varying)::text, ('Publicado'::character varying)::text, ('Rechazado'::character varying)::text])))
);


--
-- Name: proyectos_categorias; Type: TABLE; Schema: mod10; Owner: -
--

CREATE TABLE mod10.proyectos_categorias (
    proyecto character varying(20) NOT NULL,
    categoria character varying(30) NOT NULL,
    CONSTRAINT chk_pc_categoria CHECK (((categoria)::text = ANY (ARRAY[('IA'::character varying)::text, ('Web'::character varying)::text, ('Móvil'::character varying)::text, ('Redes'::character varying)::text, ('Datos'::character varying)::text, ('Robótica'::character varying)::text, ('Otro'::character varying)::text])))
);


--
-- Name: archivos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.archivos (
    id bigint NOT NULL,
    entidad character varying(30) NOT NULL,
    registro character varying(20) NOT NULL,
    tipo_documento character varying(30) NOT NULL,
    mime character varying(100) NOT NULL,
    nombre_archivo_original character varying(255),
    tamano integer NOT NULL,
    datos bytea NOT NULL,
    subido_cod character varying(20),
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: archivos_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.archivos ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.archivos_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: meta; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.meta (
    clave character varying(50) NOT NULL,
    valor text NOT NULL
);


--
-- Name: notificaciones; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notificaciones (
    id bigint NOT NULL,
    destinatario character varying(60) NOT NULL,
    tipo character varying(60) NOT NULL,
    mensaje character varying(500) NOT NULL,
    leida boolean DEFAULT false NOT NULL,
    email_simulado boolean DEFAULT true NOT NULL,
    fecha timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: notificaciones_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.notificaciones ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.notificaciones_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: secuencias_codigo; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.secuencias_codigo (
    entidad character varying(30) NOT NULL,
    prefijo character varying(10) NOT NULL,
    ancho integer DEFAULT 3 NOT NULL,
    siguiente integer DEFAULT 1 NOT NULL
);


--
-- Name: roles id; Type: DEFAULT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.roles ALTER COLUMN id SET DEFAULT nextval('core.roles_id_seq'::regclass);


--
-- Name: usuario_roles id; Type: DEFAULT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuario_roles ALTER COLUMN id SET DEFAULT nextval('core.usuario_roles_id_seq'::regclass);


--
-- Data for Name: certificados_externos; Type: TABLE DATA; Schema: academico; Owner: -
--



--
-- Data for Name: cursos_externos; Type: TABLE DATA; Schema: academico; Owner: -
--

INSERT INTO academico.cursos_externos VALUES ('CE001', 'Portal de Capacitación Laboral (200+ cursos: Excel, Python, marketing, ofimática y más)', 'MTPE — Ministerio de Trabajo', 'https://capacitacionlaboral.trabajo.gob.pe/cursos/', 'Otro', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE002', 'Becas Grupo Romero — emprendimiento y empleabilidad', 'Fundación Romero', 'https://www.becasgruporomero.pe', 'Emprendimiento', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE003', 'Cursos MOOC del Estado (ENAP)', 'SERVIR — Plataforma del Estado Peruano', 'https://www.gob.pe/cursosmooc', 'Otro', '4-8 sem', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE004', 'Formación digital de Google (ex Actívate)', 'Grow with Google', 'https://grow.google/intl/es_la/', 'Tecnología', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE005', 'Ciberseguridad, redes y programación', 'Cisco Networking Academy', 'https://www.netacad.com/es', 'Tecnología', '15-30 h', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE006', 'IA, nube y datos (rutas con insignias)', 'Microsoft Learn', 'https://learn.microsoft.com/es-es/training/', 'Tecnología', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE007', 'Habilidades digitales y datos con credenciales', 'IBM SkillsBuild', 'https://skillsbuild.org/', 'Tecnología', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.cursos_externos VALUES ('CE008', 'Agregador de cursos, becas y voluntariados', 'Formate.pe', 'https://www.formate.pe/', 'Otro', 'Variada', true, true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');


--
-- Data for Name: datos_remitente; Type: TABLE DATA; Schema: academico; Owner: -
--



--
-- Data for Name: evaluaciones; Type: TABLE DATA; Schema: academico; Owner: -
--

INSERT INTO academico.evaluaciones VALUES ('EV0001', 'ADS01', '2026-I', 'Parcial 1', '2026-05-20', NULL, NULL, 25.00, '', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:31-05');
INSERT INTO academico.evaluaciones VALUES ('EV0002', 'ADS01', '2026-I', 'Parcial 2', '2026-06-20', '08:00:00', '10:00:00', 20.00, 'Tema 5-8', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0003', 'ADS01', '2026-I', 'Examen Final', '2026-07-15', '08:00:00', '11:00:00', 30.00, '', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0004', 'ADS01', '2026-I', 'Proyecto Final', '2026-07-10', NULL, NULL, 30.00, 'Entrega en grupo de 3', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0005', 'COM01', '2026-I', 'Parcial 1', '2026-05-16', '10:00:00', '12:00:00', 20.00, '', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0006', 'COM01', '2026-I', 'Parcial 2', '2026-06-21', '10:00:00', '12:00:00', 20.00, '', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0007', 'COM01', '2026-I', 'Examen Final', '2026-07-16', '10:00:00', '13:00:00', 30.00, '', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.evaluaciones VALUES ('EV0008', 'COM01', '2026-I', 'Proyecto Final', '2026-07-11', NULL, NULL, 30.00, 'Ensayo argumentativo', 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');


--
-- Data for Name: notas; Type: TABLE DATA; Schema: academico; Owner: -
--

INSERT INTO academico.notas VALUES ('N0001', 'E0001', 'MAT01', '2025-II', 16.00, 'Aprobado', 1, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.notas VALUES ('N0002', 'E0001', 'COM01', '2025-II', 15.00, 'Aprobado', 1, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.notas VALUES ('N0005', 'E0002', 'MAT01', '2025-II', 9.00, 'Desaprobado', 2, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.notas VALUES ('N0006', 'E0002', 'COM01', '2025-II', 14.00, 'Aprobado', 1, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.notas VALUES ('N0007', 'E0003', 'MAT01', '2025-II', 13.00, 'Aprobado', 1, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.notas VALUES ('N0008', 'E0001', 'ADS01', '2026-I', 15.00, 'Aprobado', 1, '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');
INSERT INTO academico.notas VALUES ('N0009', 'E0002', 'ADS01', '2026-I', 9.00, 'Desaprobado', 1, '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-ADS', 'E0006', 'ADS01', '2026-I', 17.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-CFD', 'E0006', 'CFD01', '2026-I', 14.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-COM', 'E0006', 'COM01', '2026-I', 16.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-ING', 'E0006', 'ING01', '2026-I', 15.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-MAT', 'E0006', 'MAT01', '2026-I', 15.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-DEMO-PR2', 'E0006', 'PR02', '2026-I', 14.00, 'Aprobado', 1, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO academico.notas VALUES ('NT-E2E1', 'E0012', 'CON01', '2026-I', 16.00, 'Aprobado', 1, '2026-09-12 09:07:34-05', '2026-09-12 09:07:34-05');
INSERT INTO academico.notas VALUES ('N0003', 'E0001', 'ING01', '2025-II', 11.00, 'Desaprobado', 1, '2026-09-12 09:07:27-05', '2026-09-14 17:34:14.467045-05');
INSERT INTO academico.notas VALUES ('N0004', 'E0001', 'CFD01', '2025-II', 10.00, 'Desaprobado', 1, '2026-09-12 09:07:27-05', '2026-09-14 17:34:14.467045-05');


--
-- Data for Name: silabos; Type: TABLE DATA; Schema: academico; Owner: -
--

INSERT INTO academico.silabos VALUES ('SIL001', 'MAT01', '2026-I', 'silabo_matematica_basica.pdf', 'U002', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO academico.silabos VALUES ('SIL002', 'COM01', '2026-I', 'silabo_comunicacion.pdf', 'U002', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');


--
-- Data for Name: unidades_prerequisitos; Type: TABLE DATA; Schema: academico; Owner: -
--

INSERT INTO academico.unidades_prerequisitos VALUES ('PR02', 'ADS01');
INSERT INTO academico.unidades_prerequisitos VALUES ('ADS01', 'MAT01');


--
-- Data for Name: administrativos; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.administrativos OVERRIDING SYSTEM VALUE VALUES (1, 16, 'ADM-U002', 'Staff Secretaría', 'Administración', '2026-09-23 23:54:19.293014-05', '2026-09-23 23:54:19.293014-05');
INSERT INTO core.administrativos OVERRIDING SYSTEM VALUE VALUES (2, 17, 'ADM-U003', 'Staff Tesorería', 'Administración', '2026-09-23 23:54:19.293014-05', '2026-09-23 23:54:19.293014-05');
INSERT INTO core.administrativos OVERRIDING SYSTEM VALUE VALUES (3, 18, 'ADM-U006', 'Staff Soporte', 'Administración', '2026-09-23 23:54:19.293014-05', '2026-09-23 23:54:19.293014-05');


--
-- Data for Name: auditoria_logs; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (1, '2026-09-12 09:07:27-05', 'sistema', NULL, '—', 'Instalación', 'Datos iniciales cargados (seed v2.1.0 — 3NF personas)', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (2, '2026-09-12 09:07:29-05', 'admin', NULL, 'Administrador', 'Iniciar sesión', 'Rol: Administrador', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (3, '2026-09-12 09:07:29-05', 'secretaria', NULL, 'Secretaría', 'Iniciar sesión', 'Rol: Secretaría', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (4, '2026-09-12 09:07:29-05', 'tesoreria', NULL, 'Tesorería', 'Iniciar sesión', 'Rol: Tesorería', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (5, '2026-09-12 09:07:29-05', '74296138', NULL, 'Estudiante', 'Iniciar sesión', 'Rol: Estudiante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (6, '2026-09-12 09:07:30-05', 'docente', NULL, 'Docente', 'Iniciar sesión', 'Rol: Docente', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (7, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Iniciar trámite de matrícula', 'MAT-2026I-004 — E0004', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (8, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Subir voucher', 'R0007 — E0004', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (9, '2026-09-12 09:07:30-05', 'tesoreria', 'U003', 'Tesorería', 'Aprobar voucher', 'R0007 — E0004', 3, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (10, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Aprobar foto', 'E0004', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (11, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Conformidad final de matrícula', 'MAT-2026I-004', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (12, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Cambio de turno aplicado', 'MAT-2026I-003: N → M', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (13, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Actualizar trámite', 'T0003 → Aprobado', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (14, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Solicitar trámite', 'T0006 — Carné de Medio Pasaje (E0001)', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (15, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Emitir carné de medio pasaje', 'CMP-002 — E0001 (Renovación)', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (16, '2026-09-12 09:07:30-05', 'secretaria', 'U002', 'Secretaría', 'Actualizar trámite', 'T0006 → Aprobado', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (17, '2026-09-12 09:07:30-05', 'docente', 'U005', 'Docente', 'Guardar nota', 'N0008 E0001 ADS01 15', 5, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (18, '2026-09-12 09:07:30-05', 'docente', 'U005', 'Docente', 'Guardar nota', 'N0009 E0002 ADS01 9', 5, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (50, '2026-09-12 09:17:37-05', '71893456', NULL, 'Estudiante', 'Cerrar sesión', '', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (19, '2026-09-12 09:07:30-05', '74296138', 'U004', 'Estudiante', 'Responder encuesta', 'ENC01', 4, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (20, '2026-09-12 09:07:31-05', 'docente', 'U005', 'Docente', 'Actualizar evaluación', 'EV0001 Parcial 1 2026-05-20', 5, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (21, '2026-09-12 09:07:31-05', 'soporte', NULL, 'Soporte', 'Iniciar sesión', 'Rol: Soporte', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (22, '2026-09-12 09:07:31-05', '71112233', NULL, 'Practicante', 'Iniciar sesión', 'Rol: Practicante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (23, '2026-09-12 09:07:31-05', '74296138', 'U004', 'Estudiante', 'Registrar reserva equipo', 'RES-0004 — LAP-0001 2026-12-01', 4, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (24, '2026-09-12 09:07:31-05', '71112233', 'U007', 'Practicante', 'Actualizar reserva', 'RES-0004 → Aprobada', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (25, '2026-09-12 09:07:31-05', '71112233', 'U007', 'Practicante', 'Actualizar reserva', 'RES-0004 → Devuelta', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (26, '2026-09-12 09:07:32-05', 'docente', 'U005', 'Docente', 'Reportar incidencia', 'INC-0004 — EQ-0001 (Software)', 5, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (27, '2026-09-12 09:07:32-05', '71112233', 'U007', 'Practicante', 'Tomar incidencia', 'INC-0004', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (28, '2026-09-12 09:07:32-05', '71112233', 'U007', 'Practicante', 'Resolver incidencia', 'INC-0004', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (29, '2026-09-12 09:07:32-05', '74296138', 'U004', 'Estudiante', 'Publicar proyecto', 'PRJ-0004 — Proyecto E2E', 4, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (30, '2026-09-12 09:07:32-05', 'secretaria', 'U002', 'Secretaría', 'Aprobar proyecto', 'PRJ-0004', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (31, '2026-09-12 09:07:32-05', 'soporte', 'U006', 'Soporte', 'Registrar practicante', 'P002', 6, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (32, '2026-09-12 09:07:32-05', '71234599', NULL, 'Practicante', 'Iniciar sesión', 'Rol: Practicante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (33, '2026-09-12 09:07:33-05', '71112233', NULL, 'Practicante', 'Iniciar sesión', 'Rol: Practicante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (34, '2026-09-12 09:07:33-05', 'soporte', NULL, 'Soporte', 'Iniciar sesión', 'Rol: Soporte', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (35, '2026-09-12 09:07:33-05', '71112233', 'U007', 'Practicante', 'Marcar asistencia', 'ASP-0004 salida 09:07:33 (Salida)', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (36, '2026-09-12 09:07:33-05', '71112233', 'U007', 'Practicante', 'Registrar justificación', 'JUS-0004 — P001 2026-09-02', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (37, '2026-09-12 09:07:33-05', 'soporte', 'U006', 'Soporte', 'Revisar justificación', 'JUS-0004 → Aprobada', 6, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (38, '2026-09-12 09:07:33-05', 'soporte', 'U006', 'Soporte', 'Validar emergencia', 'AEM-0003 → Validada', 6, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (39, '2026-09-12 09:07:33-05', '71112233', 'U007', 'Practicante', 'Registrar préstamo', 'PRE-0005 — LAP-0002 a E0001', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (40, '2026-09-12 09:07:33-05', 'soporte', 'U006', 'Soporte', 'Devolver préstamo', 'PRE-0005 — LAP-0002', 6, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (41, '2026-09-12 09:07:33-05', '71112233', 'U007', 'Practicante', 'Registrar préstamo', 'PRE-0006 — PRO-0001 a E0001', 7, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (42, '2026-09-12 09:07:33-05', 'soporte', 'U006', 'Soporte', 'Devolver préstamo', 'PRE-0006 — PRO-0001', 6, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (43, '2026-09-12 09:07:34-05', 'secretaria', 'U002', 'Secretaría', 'Confirmar egreso', 'EGR-0003 — E0012 CON prom 16.00 (estado → egresado, sin cambio de rol)', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (44, '2026-09-12 09:07:34-05', '71893456', NULL, 'Estudiante', 'Iniciar sesión', 'Rol: Estudiante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (45, '2026-09-12 09:07:34-05', '71893456', 'U008', 'Estudiante', 'Reportar seguimiento', 'SEG-0005 — EGR-0001 Trabajando', 8, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (46, '2026-09-12 09:07:34-05', 'secretaria', 'U002', 'Secretaría', 'Enviar aviso', 'AVI-0005 — Docente (1 entregas)', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (47, '2026-09-12 09:07:34-05', 'docente', 'U005', 'Docente', 'Leer aviso', 'AVI-0005', 5, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (48, '2026-09-12 09:07:34-05', 'secretaria', 'U002', 'Secretaría', 'Retirar aviso', 'AVI-0005', 2, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (49, '2026-09-12 09:17:37-05', '71893456', NULL, 'Estudiante', 'Iniciar sesión', 'Rol: Estudiante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (51, '2026-09-12 09:26:05-05', '71893456', NULL, 'Estudiante', 'Iniciar sesión', 'Rol: Estudiante', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (52, '2026-09-12 09:28:03-05', '71893456', NULL, 'Estudiante', 'Cerrar sesión', '', NULL, NULL, NULL, NULL, NULL);
INSERT INTO core.auditoria_logs OVERRIDING SYSTEM VALUE VALUES (53, '2026-09-12 09:28:08-05', 'secretaria', NULL, 'Secretaría', 'Iniciar sesión', 'Rol: Secretaría', NULL, NULL, NULL, NULL, NULL);


--
-- Data for Name: aulas; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (25, 'A-102', 'A-102', 'Aula', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (26, 'A-103', 'A-103', 'Aula', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (27, 'A-201', 'A-201', 'Aula', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (28, 'A-104', 'A-104', 'Aula', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (29, 'B-101', 'B-101', 'Aula', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (30, 'Cancha', 'Cancha', 'Instalación deportiva', true, '2026-09-21 21:30:55.305218-05', '2026-09-21 21:30:55.305218-05', NULL, NULL, 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (37, 'LB1', 'Laboratorio de Cómputo 1', 'Laboratorio_Computo', true, '2026-09-23 15:08:15.628755-05', '2026-09-23 15:08:15.628755-05', 'Pabellón A - 1er piso', 'U006', 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (38, 'LB2', 'Laboratorio de Cómputo 2', 'Laboratorio_Computo', true, '2026-09-23 15:08:15.628755-05', '2026-09-23 15:08:15.628755-05', 'Pabellón A - 2do piso', 'U006', 35);
INSERT INTO core.aulas OVERRIDING SYSTEM VALUE VALUES (39, 'LB5', 'Laboratorio de Cómputo 5', 'Laboratorio_Computo', true, '2026-09-23 15:08:15.628755-05', '2026-09-23 15:08:15.628755-05', 'Pabellón B - 1er piso', 'U006', 35);


--
-- Data for Name: carreras; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.carreras OVERRIDING SYSTEM VALUE VALUES ('DSI', 'Desarrollo de Sistemas de Información', 'Programa de estudios vigente según PEI 2026-2031 (ex Computación e Informática)', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true, 'CEI', 1);
INSERT INTO core.carreras OVERRIDING SYSTEM VALUE VALUES ('GA', 'Gestión Administrativa', 'Programa de estudios vigente según PEI 2026-2031 (ex Administración de Empresas)', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true, 'ADM', 2);
INSERT INTO core.carreras OVERRIDING SYSTEM VALUE VALUES ('ADM', 'Administración de Empresas', 'Carrera de gestión y negocios', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', false, NULL, 3);
INSERT INTO core.carreras OVERRIDING SYSTEM VALUE VALUES ('CEI', 'Computación e Informática', 'Carrera tecnológica de sistemas y software', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', false, NULL, 4);
INSERT INTO core.carreras OVERRIDING SYSTEM VALUE VALUES ('CON', 'Contabilidad', 'Carrera de contabilidad y finanzas', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', true, NULL, 5);


--
-- Data for Name: ciclos; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.ciclos VALUES ('I', 'Ciclo I', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO core.ciclos VALUES ('II', 'Ciclo II', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO core.ciclos VALUES ('III', 'Ciclo III', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO core.ciclos VALUES ('IV', 'Ciclo IV', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO core.ciclos VALUES ('V', 'Ciclo V', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO core.ciclos VALUES ('VI', 'Ciclo VI', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');


--
-- Data for Name: docentes; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.docentes OVERRIDING SYSTEM VALUE VALUES ('D001', 13, 'U005', 'Desarrollo de Software', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 1, 'Desarrollo de Software', 'Licenciado / Ingeniero', 'Contratado', NULL);
INSERT INTO core.docentes OVERRIDING SYSTEM VALUE VALUES ('D002', 14, NULL, 'Matemática', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 2, 'Matemática', 'Licenciado / Ingeniero', 'Contratado', NULL);


--
-- Data for Name: estudiantes; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0002', 2, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 2, 2, 'Egresado');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0012', 12, 'Soltero(a)', 'Estudiante', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 12, 2, 'Egresado');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0005', 5, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 5, 2, 'Egresado');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0007', 7, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 7, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0008', 8, 'Soltero(a)', 'Estudiante', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 8, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0009', 9, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 9, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0010', 10, 'Soltero(a)', 'Estudiante', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 10, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0011', 11, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 11, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0001', 1, 'Soltero(a)', 'Estudiante', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 1, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0003', 3, 'Soltero(a)', 'Trabaja', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 3, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0004', 4, 'Soltero(a)', 'Estudiante', 'Aprobada', NULL, 0, '2026-09-12', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 4, 2, 'Regular');
INSERT INTO core.estudiantes OVERRIDING SYSTEM VALUE VALUES ('E0006', 6, 'Soltero(a)', 'Estudiante', 'Sin foto', NULL, 0, NULL, '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 6, 2, 'Regular');


--
-- Data for Name: periodos_academicos; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.periodos_academicos OVERRIDING SYSTEM VALUE VALUES ('2025-II', '2025 - II', '2025-09-15', '2026-03-06', false, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', 1, false, DEFAULT);
INSERT INTO core.periodos_academicos OVERRIDING SYSTEM VALUE VALUES ('2026-I', '2026 - I', '2026-04-06', '2026-08-28', true, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', 2, false, DEFAULT);
INSERT INTO core.periodos_academicos OVERRIDING SYSTEM VALUE VALUES ('2026-II', '2026 - II', '2026-09-14', '2027-02-05', false, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', 3, false, DEFAULT);


--
-- Data for Name: personas; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (1, 'DNI', '74296138', 'Espinoza', 'Carlos Ismael', 'M', '1998-03-15', 'Av. Los Próceres 1250', 'San Juan de Lurigancho', '97429613', 'carlosismael.espinoza@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (2, 'DNI', '71893456', 'Flores Soto', 'María', 'F', '1999-07-22', 'Jr. Lima 455', 'Cercado de Lima', '97189345', 'maria.flores@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (3, 'DNI', '70456123', 'Rojas Vega', 'Carlos', 'M', '2000-11-02', 'Av. Brasil 2100', 'Magdalena del Mar', '97045612', 'carlos.rojas@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (4, 'DNI', '73451209', 'Huamán Ccahuana', 'Rosa', 'F', '1997-01-30', 'Calle Las Begonias 320', 'Jesús María', '97345120', 'rosa.huaman@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (5, 'DNI', '74567890', 'Torres Apaza', 'Luis', 'M', '2001-05-18', 'Av. Aviación 3500', 'San Borja', '97456789', 'luis.torres@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (6, 'DNI', '75678901', 'Mendoza Ríos', 'Ana', 'F', '2000-09-09', 'Jr. Huancavelica 210', 'Cercado de Lima', '97567890', 'ana.mendoza@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (7, 'DNI', '76789012', 'Cruz Ramos', 'Diego', 'M', '1999-12-25', 'Av. Túpac Amaru 890', 'Comas', '97678901', 'diego.cruz@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (8, 'DNI', '77890123', 'Paredes Linares', 'Gabriela', 'F', '2002-02-14', 'Av. Universitaria 1500', 'San Miguel', '97789012', 'gabriela.paredes@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (9, 'DNI', '78901234', 'Salazar Choque', 'Pedro', 'M', '1998-08-08', 'Av. Del Aire 445', 'San Luis', '97890123', 'pedro.salazar@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (10, 'DNI', '79012345', 'Ramírez Nina', 'Sofía', 'F', '2001-06-21', 'Jr. Lampa 780', 'Cercado de Lima', '97901234', 'sofia.ramirez@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (11, 'DNI', '70123456', 'Castillo Tello', 'Marco', 'M', '2000-04-03', 'Av. Sucre 560', 'Los Olivos', '97012345', 'marco.castillo@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (12, 'DNI', '71234590', 'Espinoza Cueto', 'Valeria', 'F', '2002-10-17', 'Av. Bolívar 1215', 'Pueblo Libre', '97123459', 'valeria.espinoza@gmail.com', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (13, 'Email', 'rquispe@istpargentina.edu.pe', 'Quispe Mamani', 'Roberto', NULL, NULL, NULL, NULL, '987654321', 'rquispe@istpargentina.edu.pe', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (14, 'Email', 'evargas@istpargentina.edu.pe', 'Vargas Ccama', 'Elena', NULL, NULL, NULL, NULL, '987654322', 'evargas@istpargentina.edu.pe', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (15, 'Usuario', 'admin', 'Ramírez Soto', 'Carlos', NULL, NULL, NULL, NULL, NULL, NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (16, 'Usuario', 'secretaria', 'Fernández Rojas', 'Lucía', NULL, NULL, NULL, NULL, NULL, NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (17, 'Usuario', 'tesoreria', 'Quispe Alanoca', 'Marta', NULL, NULL, NULL, NULL, NULL, NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (18, 'DNI', '74561111', 'Ríos Torres', 'Javier', 'M', NULL, NULL, NULL, '94561111', 'jrios@istpargentina.edu.pe', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (19, 'DNI', '71112233', 'García Torres', 'Ana María', 'F', '2004-05-12', 'Av. Argentina 123', 'Cercado de Lima', '91112233', 'agarcia@istpargentina.edu.pe', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', DEFAULT);
INSERT INTO core.personas OVERRIDING SYSTEM VALUE VALUES (20, 'DNI', '71234599', 'E2E Prac', 'Test', NULL, NULL, NULL, NULL, NULL, 'e2e@t.pe', '2026-09-12 09:07:32-05', '2026-09-12 09:07:32-05', DEFAULT);


--
-- Data for Name: practicantes; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.practicantes VALUES ('P001', 19, 'Soporte Técnico', '08:00:00', '15:00:00', 'Activo', 'U006', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO core.practicantes VALUES ('P002', 20, 'Soporte Técnico', '08:00:00', '13:00:00', 'Activo', 'U006', '2026-09-12 09:07:32-05', '2026-09-12 09:07:32-05');


--
-- Data for Name: roles; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.roles VALUES (1, 'Administrador', 'Acceso total al sistema');
INSERT INTO core.roles VALUES (2, 'Secretaría', 'Gestión de trámites y matrícula');
INSERT INTO core.roles VALUES (3, 'Tesorería', 'Gestión de pagos TUPA');
INSERT INTO core.roles VALUES (4, 'Estudiante', 'Rol del alumno');
INSERT INTO core.roles VALUES (5, 'Docente', 'Rol del docente');
INSERT INTO core.roles VALUES (6, 'Soporte', 'Soporte técnico TI');
INSERT INTO core.roles VALUES (7, 'Practicante', 'Practicante de soporte');
INSERT INTO core.roles VALUES (8, 'Enfermería', 'Atención en tópico');
INSERT INTO core.roles VALUES (9, 'Psicología', 'Atención psicológica');
INSERT INTO core.roles VALUES (14, 'OTIS', 'Área técnica: mantenimiento, reparación y estado de equipos');
INSERT INTO core.roles VALUES (15, 'Director', 'Dirección General Institucional');
INSERT INTO core.roles VALUES (16, 'Coordinador', 'Coordinación Académica de Área / Carrera');


--
-- Data for Name: turnos; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.turnos VALUES ('M', 'Diurno', '08:10 - 14:10', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05');
INSERT INTO core.turnos VALUES ('N', 'Nocturno', '16:30 - 22:30', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05');


--
-- Data for Name: unidades_didacticas; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('CFD01', 'Cultura Física y Deportes', 'CEI', 'I', 2, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Transversal', 1, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('COM01', 'Comunicación', 'CEI', 'I', 3, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Transversal', 2, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('ING01', 'Inglés I', 'CEI', 'I', 2, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Transversal', 3, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('MAT01', 'Matemática Básica', 'CEI', 'I', 3, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Transversal', 4, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('ADS01', 'Algorítmica y Estructura de Datos', 'CEI', 'II', 4, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 5, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('CON01', 'Contabilidad General', 'CON', 'I', 4, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 6, 5, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('PR02', 'Programación II', 'CEI', 'II', 4, 'Activo', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 7, 4, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI01', 'Fundamentos de Programación', 'DSI', 'I', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 8, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI02', 'Bases de Datos Relacionales', 'DSI', 'II', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 9, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI03', 'Desarrollo Web Full Stack', 'DSI', 'III', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 10, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI04', 'Desarrollo de Aplicaciones Móviles', 'DSI', 'IV', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 11, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI05', 'Ciberseguridad y Redes', 'DSI', 'V', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 12, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('DSI06', 'Proyecto de Investigación Aplicada', 'DSI', 'VI', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 13, 1, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA01', 'Gestión Empresarial', 'GA', 'I', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 14, 2, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA02', 'Logística Integral', 'GA', 'II', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 15, 2, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA03', 'Gestión de Recursos Humanos', 'GA', 'III', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 16, 2, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA04', 'Analítica de Datos para la Gestión', 'GA', 'IV', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 17, 2, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA05', 'Transformación Digital Organizacional', 'GA', 'V', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 18, 2, 4);
INSERT INTO core.unidades_didacticas OVERRIDING SYSTEM VALUE VALUES ('GA06', 'Proyecto de Emprendimiento', 'GA', 'VI', 4, 'Activo', '2026-09-14 17:52:51.588208-05', '2026-09-23 23:54:19.293014-05', 'Formativa', 19, 2, 4);


--
-- Data for Name: usuario_roles; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.usuario_roles VALUES (1, 1, 1, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (2, 2, 2, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (3, 3, 3, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (4, 5, 5, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (5, 6, 6, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (6, 7, 7, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (7, 8, 4, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (8, 9, 7, '2026-09-23 15:08:15.628755-05', true);
INSERT INTO core.usuario_roles VALUES (9, 4, 4, '2026-09-23 15:08:15.628755-05', true);


--
-- Data for Name: usuarios; Type: TABLE DATA; Schema: core; Owner: -
--

INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U004', 1, '74296138', '$2y$12$ymET3IOXZ6so4JHx4HBYS.PPSg6zoSGCkBliev3IEDxc9nnEQmRpu', 'Estudiante', 'Carlos Ismael Espinoza', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 4, 'carlosismael.espinoza@gmail.com', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U008', 2, '71893456', '$2y$12$VZLcla2e/NXKtVW0gapTM.xSB9C8Q4blULR7DXHAiXxs/cwkYBcja', 'Estudiante', 'María Flores Soto', '2026-09-12 09:07:28-05', '2026-09-23 23:54:19.293014-05', 8, 'maria.flores@gmail.com', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U005', 13, 'docente', '$2y$12$Dbww0dgEUBB0xPQBYv99ZOTaR048z82jUVDfKT1ayZ4/jLShvCqcq', 'Docente', 'Roberto Quispe Mamani', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 5, 'rquispe@istpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U001', 15, 'admin', '$2y$12$PjsqPfxJvw9B8tlzO6Sxs.03vfHslRhHW36z02FWT5kXKNfXrWAk.', 'Administrador', 'Carlos Ramírez Soto', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 1, 'u001@iestpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U002', 16, 'secretaria', '$2y$12$7C5v5qUWFjaijLZGWIlIUuqMwZyXPpoF3S5M4yaqsFQ3Y5txb5Bxu', 'Secretaría', 'Lucía Fernández Rojas', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 2, 'u002@iestpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U003', 17, 'tesoreria', '$2y$12$HUI2cMjNmcwJc3sqYPvnI.q15n8nONtBM8o1gUDmxTXR5/Wvf7K/2', 'Tesorería', 'Marta Quispe Alanoca', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 3, 'u003@iestpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U006', 18, 'soporte', '$2y$12$8TD9ybMv2vNc1tDxm622yuIjaMNhP7Hlp.iqKYPaW26t0NkYCtB/W', 'Soporte', 'Javier Ríos Torres', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 6, 'jrios@istpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U007', 19, '71112233', '$2y$12$mJx3esWB9CdSESm4qRGaE.Tex7q8uN2M0JLnXMRnZbYqvHQ5yOqWa', 'Practicante', 'Ana María García Torres', '2026-09-12 09:07:26-05', '2026-09-23 23:54:19.293014-05', 7, 'agarcia@istpargentina.edu.pe', true, NULL);
INSERT INTO core.usuarios OVERRIDING SYSTEM VALUE VALUES ('U009', 20, '71234599', '$2y$12$zAiqO7XNUEZLUsbBOGVlF.8DnhVf0sfI6Ad7wA6d51CUvnHIH4z5y', 'Practicante', 'Test E2E Prac', '2026-09-12 09:07:32-05', '2026-09-23 23:54:19.293014-05', 9, 'e2e@t.pe', true, NULL);


--
-- Data for Name: carnes; Type: TABLE DATA; Schema: mod01; Owner: -
--

INSERT INTO mod01.carnes VALUES ('CMP-002', 'T0006', 'E0001', '2026-I', 'Renovación', '2026-09-12', '2026-08-28', 'Emitido', '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');
INSERT INTO mod01.carnes VALUES ('CMP-2026I-001', 'T0001', 'E0001', '2026-I', 'Nueva', '2026-03-22', '2026-08-28', 'Emitido', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');


--
-- Data for Name: matricula_cursos; Type: TABLE DATA; Schema: mod01; Owner: -
--



--
-- Data for Name: matriculas; Type: TABLE DATA; Schema: mod01; Owner: -
--

INSERT INTO mod01.matriculas VALUES ('MAT-2026I-001', '2026-I', 'E0001', 'CEI', 'I', 'M', 'TM1', 'Ingresante', 'Matriculado', 'Matriculado', true, true, '2026-03-11', 'U002', '2026-03-11', '', NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.matriculas VALUES ('MAT-2026I-002', '2026-I', 'E0002', 'CON', 'I', 'N', 'TM1', 'Ingresante', 'Matriculado', 'Matriculado', true, true, '2026-03-12', 'U002', '2026-03-12', '', NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.matriculas VALUES ('MAT-2026I-003', '2026-I', 'E0003', 'CEI', 'I', 'M', 'TM1', 'Ingresante', 'Matriculado', 'Matriculado', true, true, '2026-03-13', 'U002', '2026-03-13', '', 'N', '2026-09-12 09:07:26-05', '2026-09-12 09:07:30-05');
INSERT INTO mod01.matriculas VALUES ('MAT-2026I-004', '2026-I', 'E0004', 'CEI', 'I', 'M', 'TM1', 'Ingresante', 'Matriculado', 'Matriculado', true, true, '2026-09-12', 'U002', '2026-09-12', '', NULL, '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');
INSERT INTO mod01.matriculas VALUES ('MAT-DEMO-EGR', '2026-I', 'E0006', 'CEI', 'III', 'N', 'TM1', 'Promovido', 'Matriculado', 'Matriculado', true, true, NULL, NULL, '2026-09-12', NULL, NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod01.matriculas VALUES ('MAT-E2E', '2026-I', 'E0012', 'CON', 'I', 'M', 'TM1', 'Ingresante', 'Matriculado', 'Matriculado', true, true, NULL, NULL, '2026-09-12', NULL, NULL, '2026-09-12 09:07:34-05', '2026-09-12 09:07:34-05');


--
-- Data for Name: tipos_matricula; Type: TABLE DATA; Schema: mod01; Owner: -
--

INSERT INTO mod01.tipos_matricula VALUES ('TM1', 'Ordinaria', 0.00, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.tipos_matricula VALUES ('TM2', 'Extemporánea', 25.00, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.tipos_matricula VALUES ('TM3', 'Extraordinaria', 0.00, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.tipos_matricula VALUES ('TM4', 'Traslado Interno', 0.00, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.tipos_matricula VALUES ('TM5', 'Traslado Externo', 0.00, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.tipos_matricula VALUES ('TM6', 'Reserva', 0.00, '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05');


--
-- Data for Name: vacantes; Type: TABLE DATA; Schema: mod01; Owner: -
--

INSERT INTO mod01.vacantes VALUES ('2026-I-ADM-M', '2026-I', 'ADM', 'M', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-ADM-N', '2026-I', 'ADM', 'N', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-CEI-M', '2026-I', 'CEI', 'M', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-CEI-N', '2026-I', 'CEI', 'N', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-CON-M', '2026-I', 'CON', 'M', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-CON-N', '2026-I', 'CON', 'N', 30, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-DSI-M', '2026-I', 'DSI', 'M', 24, '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-DSI-N', '2026-I', 'DSI', 'N', 24, '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-GA-M', '2026-I', 'GA', 'M', 24, '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05');
INSERT INTO mod01.vacantes VALUES ('2026-I-GA-N', '2026-I', 'GA', 'N', 24, '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05');


--
-- Data for Name: asistencia_emergencia; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.asistencia_emergencia VALUES ('AEM-0001', 'P001', '2026-09-03', '08:10:00', 'El jefe de soporte no llegó a tiempo; marqué mi entrada manualmente.', 'Validada', 'U006', '2026-09-03 15:00:00-05', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.asistencia_emergencia VALUES ('AEM-0002', 'P001', '2026-09-07', '08:12:00', 'El sistema de marcación facial no funcionaba.', 'Validada', 'U006', '2026-09-07 15:00:00-05', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.asistencia_emergencia VALUES ('AEM-0003', 'P001', '2026-09-12', '08:20:00', 'Jefe en reunión; registro mi entrada en espera de validación.', 'Validada', 'U006', '2026-09-12 09:07:33-05', '2026-09-12 09:07:28-05', '2026-09-12 09:07:33-05');


--
-- Data for Name: asistencias; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (1, 9, 1, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (2, 10, 2, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (3, 11, 1, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (4, 12, 2, 'Ausente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (5, 13, 1, 'Tardanza', 15, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (6, 14, 2, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (7, 15, 1, 'Ausente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (8, 16, 1, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:27-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.asistencias OVERRIDING SYSTEM VALUE VALUES (9, 17, 1, 'Presente', 0, NULL, NULL, '2026-09-12 09:07:31-05', '2026-09-21 21:30:55.305218-05');


--
-- Data for Name: asistencias_practicantes; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.asistencias_practicantes VALUES ('ASP-0001', 'P001', '2026-09-08', '08:02:00', '15:05:00', 'Completa', NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.asistencias_practicantes VALUES ('ASP-0002', 'P001', '2026-09-09', '08:00:00', '15:00:00', 'Completa', NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.asistencias_practicantes VALUES ('ASP-0003', 'P001', '2026-09-10', '08:25:00', '15:10:00', 'Tardanza', 'Llegó tarde por transporte', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.asistencias_practicantes VALUES ('ASP-0004', 'P001', '2026-09-12', '08:05:00', '09:07:33', 'Salida', NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:33-05');


--
-- Data for Name: auto_asistencia_ventanas; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.auto_asistencia_ventanas VALUES ('V0001', 'ADS01', 'M', '2026-09-12', '00:00:00', '23:59:59', true, 'U005', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');


--
-- Data for Name: clase_horarios; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (29, 25, 'Sábado', 1, '08:00:00', '10:00:00', 2.00, 30);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (30, 26, 'Miércoles', 1, '08:00:00', '10:30:00', 2.50, 26);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (31, 27, 'Viernes', 1, '14:00:00', '16:00:00', 2.00, 28);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (32, 28, 'Martes', 1, '10:45:00', '13:15:00', 2.50, 25);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (33, 29, 'Lunes', 1, '08:00:00', '10:30:00', 2.50, 27);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (34, 29, 'Jueves', 1, '08:00:00', '10:30:00', 2.50, 27);
INSERT INTO mod02.clase_horarios OVERRIDING SYSTEM VALUE VALUES (35, 30, 'Lunes', 1, '18:00:00', '21:00:00', 3.00, 29);


--
-- Data for Name: clases_docente; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (25, 1, NULL, 2, 4, 'C1', 'M', 'AB', 30, 1, 'Activa', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (26, 2, NULL, 2, 4, 'C1', 'M', 'AB', 26, 1, 'Activa', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (27, 3, NULL, 2, 4, 'C1', 'M', 'AB', 28, 1, 'Activa', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (28, 4, 2, 2, 4, 'C1', 'M', 'AB', 25, 1, 'Activa', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (29, 5, 1, 2, 4, 'C2', 'M', 'AB', 27, 2, 'Activa', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.clases_docente OVERRIDING SYSTEM VALUE VALUES (30, 6, 2, 2, 5, 'C1', 'N', 'AB', 29, 1, 'Activa', '2026-09-21 21:30:55.305218-05');


--
-- Data for Name: configuracion; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.configuracion OVERRIDING SYSTEM VALUE VALUES (1, 70.00, 15, 3, 3, 17, 18, '2026-09-21 21:37:42.995806-05');


--
-- Data for Name: justificaciones; Type: TABLE DATA; Schema: mod02; Owner: -
--



--
-- Data for Name: justificaciones_practicantes; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.justificaciones_practicantes VALUES ('JUS-0001', 'P001', '2026-09-05', 'Tardanza', 'Llegué 20 minutos tarde por tráfico en la Av. Argentina.', 'Aprobada', 'U006', '2026-09-06 10:00:00-05', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.justificaciones_practicantes VALUES ('JUS-0002', 'P001', '2026-08-28', 'Inasistencia', 'Inasistencia por cita médica; adjunté certificado.', 'Aprobada', 'U006', '2026-08-29 09:30:00-05', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.justificaciones_practicantes VALUES ('JUS-0003', 'P001', '2026-09-11', 'Salida temprana', 'Salida anticipada por emergencia familiar.', 'Pendiente', NULL, NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod02.justificaciones_practicantes VALUES ('JUS-0004', 'P001', '2026-09-02', 'Tardanza', 'Tráfico en la Av. Argentina, llegué 15 min tarde', 'Aprobada', 'U006', '2026-09-12 09:07:33-05', '2026-09-12 09:07:33-05', '2026-09-12 09:07:33-05');


--
-- Data for Name: sesiones_clase; Type: TABLE DATA; Schema: mod02; Owner: -
--

INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (9, 29, 5, 1, 2, 27, '2026-04-13', '08:00:00', '10:30:00', 2.50, 2, 1, false, NULL, NULL, 'Cerrada', '2026-04-13 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (10, 29, 5, 1, 2, 27, '2026-04-16', '08:00:00', '10:30:00', 2.50, 2, 1, false, NULL, NULL, 'Cerrada', '2026-04-16 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (11, 29, 5, 1, 2, NULL, '2026-04-19', '08:00:00', '10:30:00', 2.50, 2, 1, true, NULL, NULL, 'Cerrada', '2026-04-19 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (12, 29, 5, 1, 2, NULL, '2026-04-22', '08:00:00', '10:30:00', 2.50, 3, 1, true, NULL, NULL, 'Cerrada', '2026-04-22 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (13, 29, 5, 1, 2, NULL, '2026-04-25', '08:00:00', '10:30:00', 2.50, 3, 1, true, NULL, NULL, 'Cerrada', '2026-04-25 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (14, 29, 5, 1, 2, NULL, '2026-04-28', '08:00:00', '10:30:00', 2.50, 4, 1, true, NULL, NULL, 'Cerrada', '2026-04-28 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (15, 29, 5, 1, 2, NULL, '2026-05-01', '08:00:00', '10:30:00', 2.50, 4, 1, true, NULL, NULL, 'Cerrada', '2026-05-01 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (16, 29, 5, 1, 2, 27, '2026-05-04', '08:00:00', '10:30:00', 2.50, 5, 1, false, NULL, NULL, 'Cerrada', '2026-05-04 23:59:59-05', '2026-09-21 21:30:55.305218-05');
INSERT INTO mod02.sesiones_clase OVERRIDING SYSTEM VALUE VALUES (17, 29, 5, 1, 2, 27, '2026-05-07', '08:00:00', '10:30:00', 2.50, 5, 1, false, NULL, NULL, 'Cerrada', '2026-05-07 23:59:59-05', '2026-09-21 21:30:55.305218-05');


--
-- Data for Name: ambientes; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (1, 'Laboratorio de Cómputo 1', 1, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (2, 'Laboratorio de Cómputo 2', 1, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (3, 'Laboratorio de Cómputo 5', 1, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (4, 'A-102', 2, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (5, 'A-103', 2, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (6, 'A-201', 3, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (7, 'A-104', 3, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (8, 'B-101', 3, true);
INSERT INTO mod03.ambientes OVERRIDING SYSTEM VALUE VALUES (9, 'Cancha', 3, true);


--
-- Data for Name: asignaciones; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (1, 1, 1, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (2, 2, 1, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (3, 3, 1, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (4, 4, 2, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (5, 5, 2, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (6, 6, 2, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (7, 7, 3, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (8, 8, 3, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.asignaciones OVERRIDING SYSTEM VALUE VALUES (9, 12, 1, 6, '2026-09-12', NULL, 'Asignación inicial derivada del inventario existente (migración 2026-09-22)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');


--
-- Data for Name: bienes; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (1, 'EQ-0001', 'PC Dell OptiPlex 3080', 'Mobiliario', 'Dell', 'OptiPlex 3080', 'DLX3080A01', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (2, 'EQ-0002', 'PC Dell OptiPlex 3080', 'Mobiliario', 'Dell', 'OptiPlex 3080', 'DLX3080A02', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (3, 'EQ-0003', 'PC HP EliteDesk 800', 'Mobiliario', 'HP', 'EliteDesk 800 G6', 'HP800C01', NULL, 'Mantenimiento', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (4, 'EQ-0004', 'PC Lenovo ThinkCentre', 'Mobiliario', 'Lenovo', 'M720q', 'LNVM720Q04', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (5, 'EQ-0005', 'PC Lenovo ThinkCentre', 'Mobiliario', 'Lenovo', 'M720q', 'LNVM720Q05', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (6, 'EQ-0006', 'PC HP EliteDesk 800', 'Mobiliario', 'HP', 'EliteDesk 800 G6', 'HP800C06', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (7, 'EQ-0007', 'PC Dell OptiPlex 3090', 'Mobiliario', 'Dell', 'OptiPlex 3090', 'DLX3090B01', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (8, 'EQ-0008', 'PC Dell OptiPlex 3090', 'Mobiliario', 'Dell', 'OptiPlex 3090', 'DLX3090B02', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (9, 'LAP-0001', 'Laptop Dell Latitude 5420', 'RAE', 'Dell', 'Latitude 5420', 'DLL5420L01', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (10, 'LAP-0002', 'Laptop HP ProBook 450 G9', 'RAE', 'HP', 'ProBook 450 G9', 'HPPB450L02', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (11, 'LAP-0003', 'Laptop Lenovo ThinkPad T14', 'RAE', 'Lenovo', 'ThinkPad T14', 'LNTPT14L03', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.bienes OVERRIDING SYSTEM VALUE VALUES (12, 'PRO-0001', 'Proyector Epson PowerLite', 'RAE', 'Epson', 'PowerLite E20', 'EPSN001', NULL, 'Operativo', NULL, '2026-09-12', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');


--
-- Data for Name: especialidades; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.especialidades OVERRIDING SYSTEM VALUE VALUES (1, 'Computación e Informática', true, 4, 13, '2026-09-23 15:48:47.683164-05', '2026-09-23 15:48:47.683164-05');
INSERT INTO mod03.especialidades OVERRIDING SYSTEM VALUE VALUES (2, 'Contabilidad', true, 5, 14, '2026-09-23 15:48:47.683164-05', '2026-09-23 15:48:47.683164-05');
INSERT INTO mod03.especialidades OVERRIDING SYSTEM VALUE VALUES (3, 'Administración', true, 3, 18, '2026-09-23 15:48:47.683164-05', '2026-09-23 15:48:47.683164-05');


--
-- Data for Name: inventarios; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (1, 1, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (2, 2, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (3, 3, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (4, 4, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (5, 5, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (6, 6, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (7, 7, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (8, 8, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (9, 9, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (10, 10, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (11, 11, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');
INSERT INTO mod03.inventarios OVERRIDING SYSTEM VALUE VALUES (12, 12, 2026, '2026-09-22', 'Físico', 'Inventario base 2026 derivado del módulo equipos (migración)', '2026-09-22 10:16:55.119236-05', '2026-09-22 10:16:55.119236-05');


--
-- Data for Name: jefaturas; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.jefaturas OVERRIDING SYSTEM VALUE VALUES (1, 1, 13, '2026-09-23', NULL, 'Jefatura inicial (siembra)', '2026-09-23 15:48:47.683164-05');
INSERT INTO mod03.jefaturas OVERRIDING SYSTEM VALUE VALUES (2, 2, 14, '2026-09-23', NULL, 'Jefatura inicial (siembra)', '2026-09-23 15:48:47.683164-05');
INSERT INTO mod03.jefaturas OVERRIDING SYSTEM VALUE VALUES (3, 3, 18, '2026-09-23', NULL, 'Jefatura inicial (siembra)', '2026-09-23 15:48:47.683164-05');


--
-- Data for Name: movimientos_bien; Type: TABLE DATA; Schema: mod03; Owner: -
--

INSERT INTO mod03.movimientos_bien OVERRIDING SYSTEM VALUE VALUES (2, 1, 'Cambio de ubicación', 'Almacén central', 'Sede Los Olivos', '2026-09-22', NULL, NULL, '2026-09-22 10:21:11.241306-05', '2026-09-22 10:21:11.241306-05');
INSERT INTO mod03.movimientos_bien OVERRIDING SYSTEM VALUE VALUES (4, 1, 'Cambio de ubicación', 'Almacén central', 'Sede Los Olivos', '2026-09-22', NULL, NULL, '2026-09-22 10:24:31.38164-05', '2026-09-22 10:24:31.38164-05');


--
-- Data for Name: atenciones_psicologia; Type: TABLE DATA; Schema: mod05; Owner: -
--



--
-- Data for Name: atenciones_topico; Type: TABLE DATA; Schema: mod05; Owner: -
--



--
-- Data for Name: datos_salud_persona; Type: TABLE DATA; Schema: mod05; Owner: -
--



--
-- Data for Name: equipos; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.equipos VALUES ('EQ-0001', 'PCE', 'LB1', 'PC Dell OptiPlex 3080', 'Dell', 'OptiPlex 3080', 'DLX3080A01', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0002', 'PCE', 'LB1', 'PC Dell OptiPlex 3080', 'Dell', 'OptiPlex 3080', 'DLX3080A02', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0003', 'PCE', 'LB1', 'PC HP EliteDesk 800', 'HP', 'EliteDesk 800 G6', 'HP800C01', false, 'Mantenimiento', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0004', 'PCE', 'LB2', 'PC Lenovo ThinkCentre', 'Lenovo', 'M720q', 'LNVM720Q04', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0005', 'PCE', 'LB2', 'PC Lenovo ThinkCentre', 'Lenovo', 'M720q', 'LNVM720Q05', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0006', 'PCE', 'LB2', 'PC HP EliteDesk 800', 'HP', 'EliteDesk 800 G6', 'HP800C06', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0007', 'PCE', 'LB5', 'PC Dell OptiPlex 3090', 'Dell', 'OptiPlex 3090', 'DLX3090B01', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('EQ-0008', 'PCE', 'LB5', 'PC Dell OptiPlex 3090', 'Dell', 'OptiPlex 3090', 'DLX3090B02', false, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('LAP-0001', 'LAP', NULL, 'Laptop Dell Latitude 5420', 'Dell', 'Latitude 5420', 'DLL5420L01', true, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('LAP-0002', 'LAP', NULL, 'Laptop HP ProBook 450 G9', 'HP', 'ProBook 450 G9', 'HPPB450L02', true, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('LAP-0003', 'LAP', NULL, 'Laptop Lenovo ThinkPad T14', 'Lenovo', 'ThinkPad T14', 'LNTPT14L03', true, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.equipos VALUES ('PRO-0001', 'PRO', 'LB1', 'Proyector Epson PowerLite', 'Epson', 'PowerLite E20', 'EPSN001', true, 'Operativo', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');


--
-- Data for Name: incidencias; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.incidencias VALUES ('INC-0001', 'EQ-0003', 'LB1', 'U004', 'Hardware', 'Alta', 'La PC 3 del Lab 1 no enciende.', 'Resuelta', 'U007', 'Se reemplazó la fuente de poder.', '2026-09-02', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.incidencias VALUES ('INC-0002', 'EQ-0007', 'LB5', 'U005', 'Red', 'Media', 'No hay conexión a internet en la PC 1 del Lab 5.', 'En atención', 'U007', NULL, NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.incidencias VALUES ('INC-0003', NULL, 'LB2', 'U004', 'Software', 'Baja', 'El Visual Studio Code no abre en la PC 4 del Lab 2.', 'Reportada', NULL, NULL, NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.incidencias VALUES ('INC-0004', 'EQ-0001', NULL, 'U005', 'Software', 'Media', 'E2E: falla de prueba', 'Resuelta', 'U007', 'E2E: solución de prueba', '2026-09-12', '2026-09-12 09:07:32-05', '2026-09-12 09:07:32-05');


--
-- Data for Name: mantenimientos; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.mantenimientos VALUES ('MT-0001', 'EQ-0003', '2026-09-02', 'Correctivo', 'No encendía: se reemplazó fuente de poder.', 'U006', 180.00, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.mantenimientos VALUES ('MT-0002', 'LAP-0003', '2026-08-28', 'Preventivo', 'Limpieza interna y cambio de pasta térmica.', 'U007', NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');


--
-- Data for Name: prestamos_equipos; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.prestamos_equipos VALUES ('PRE-0001', 'LAP-0002', 'E0001', '2026-09-09', '10:00:00', '2026-09-09', '13:30:00', 'Devuelto', 'Devuelto en buen estado', 'U007', DEFAULT, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.prestamos_equipos VALUES ('PRE-0002', 'LAP-0001', 'E0002', '2026-09-10', '09:00:00', NULL, NULL, 'Prestado', 'Práctica de laboratorio', 'U006', DEFAULT, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.prestamos_equipos VALUES ('PRE-0003', 'LAP-0003', 'E0003', '2026-09-12', '08:30:00', NULL, NULL, 'Prestado', 'Trabajo de investigación', 'U007', DEFAULT, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.prestamos_equipos VALUES ('PRE-0005', 'LAP-0002', 'E0001', '2026-09-12', '09:07:33', '2026-09-12', '09:07:33', 'Devuelto', 'e2e', 'U007', DEFAULT, '2026-09-12 09:07:33-05', '2026-09-12 09:07:33-05');
INSERT INTO mod05.prestamos_equipos VALUES ('PRE-0006', 'PRO-0001', 'E0001', '2026-09-12', '09:07:33', '2026-09-12', '09:07:33', 'Devuelto', 'no prestar proyector', 'U007', DEFAULT, '2026-09-12 09:07:33-05', '2026-09-12 09:07:33-05');


--
-- Data for Name: reservas_equipos; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.reservas_equipos VALUES ('RES-0001', 'LAP-0001', 'U004', '2026-09-05', '10:00:00', '12:00:00', 'Práctica de programación', 'Devuelta', 'U007', '2026-09-05', 'Devuelta en buen estado', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.reservas_equipos VALUES ('RES-0002', 'LAP-0002', 'U005', '2026-09-12', '14:00:00', '16:00:00', 'Exposición de proyecto', 'Aprobada', 'U006', '2026-09-10', NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.reservas_equipos VALUES ('RES-0003', 'LAP-0001', 'U004', '2026-09-15', '09:00:00', '11:00:00', 'Trabajo de fin de ciclo', 'Pendiente', NULL, NULL, NULL, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod05.reservas_equipos VALUES ('RES-0004', 'LAP-0001', 'U004', '2026-12-01', '10:00:00', '12:00:00', 'E2E', 'Devuelta', 'U007', '2026-09-12', NULL, '2026-09-12 09:07:31-05', '2026-09-12 09:07:31-05');


--
-- Data for Name: tipos_equipo; Type: TABLE DATA; Schema: mod05; Owner: -
--

INSERT INTO mod05.tipos_equipo VALUES ('IMP', 'Impresora');
INSERT INTO mod05.tipos_equipo VALUES ('LAP', 'Laptop');
INSERT INTO mod05.tipos_equipo VALUES ('PCE', 'PC de escritorio');
INSERT INTO mod05.tipos_equipo VALUES ('PRO', 'Proyector');
INSERT INTO mod05.tipos_equipo VALUES ('TPE', 'Tipo de equipo genérico');


--
-- Data for Name: egresos; Type: TABLE DATA; Schema: mod06; Owner: -
--

INSERT INTO mod06.egresos VALUES ('EGR-0001', 'E0002', 'CON', '2026-I', 14.00, '2026-08-13', 'U002', 'Egresó al aprobar la única unidad de Contabilidad', '2026-09-12 09:07:28-05');
INSERT INTO mod06.egresos VALUES ('EGR-0002', 'E0005', 'CEI', '2025-II', 15.20, '2025-12-20', 'U002', 'Egresado histórico demo (dashboard de inserción)', '2026-09-12 09:07:28-05');
INSERT INTO mod06.egresos VALUES ('EGR-0003', 'E0012', 'CON', '2026-I', 16.00, '2026-09-12', 'U002', 'E2E: culminó CON', '2026-09-12 09:07:34-05');


--
-- Data for Name: expedientes; Type: TABLE DATA; Schema: mod06; Owner: -
--

INSERT INTO mod06.expedientes VALUES ('EXP-0003', 'E0012', 'CON', 'Pendiente', '2026-09-10', '2026-09-14 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes VALUES ('EXP-0004', 'E0001', 'CEI', 'Pendiente', '2026-09-12', '2026-09-14 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes VALUES ('EXP-0001', 'E0002', 'CON', 'Observado', '2026-08-25', '2026-09-14 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes VALUES ('EXP-0002', 'E0005', 'CEI', 'En revisión', '2026-09-02', '2026-09-14 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');


--
-- Data for Name: expedientes_detalle; Type: TABLE DATA; Schema: mod06; Owner: -
--

INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (1, 'EXP-0001', 'RQ01', 'Validado', NULL, 'U002', '2026-08-27 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (2, 'EXP-0001', 'RQ02', 'Validado', NULL, 'U002', '2026-08-27 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (3, 'EXP-0001', 'RQ03', 'Validado', NULL, 'U002', '2026-08-28 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (4, 'EXP-0001', 'RQ04', 'Validado', NULL, 'U002', '2026-08-30 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (5, 'EXP-0001', 'RQ05', 'Validado', NULL, 'U003', '2026-08-31 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (6, 'EXP-0001', 'RQ06', 'Observado', 'Adeudo pendiente de laboratorio: falta enviar el voucher del último mes por correo', 'U003', '2026-09-01 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (7, 'EXP-0002', 'RQ01', 'Validado', NULL, 'U002', '2026-09-04 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (8, 'EXP-0002', 'RQ02', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (9, 'EXP-0002', 'RQ03', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (10, 'EXP-0002', 'RQ04', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (11, 'EXP-0002', 'RQ05', 'Validado', NULL, 'U003', '2026-09-05 13:22:23.020467-05', '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (12, 'EXP-0002', 'RQ06', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (13, 'EXP-0003', 'RQ01', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (14, 'EXP-0003', 'RQ02', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (15, 'EXP-0003', 'RQ03', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (16, 'EXP-0003', 'RQ04', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (17, 'EXP-0003', 'RQ05', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (18, 'EXP-0003', 'RQ06', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (19, 'EXP-0004', 'RQ01', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (20, 'EXP-0004', 'RQ02', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (21, 'EXP-0004', 'RQ03', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (22, 'EXP-0004', 'RQ04', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (23, 'EXP-0004', 'RQ05', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.expedientes_detalle OVERRIDING SYSTEM VALUE VALUES (24, 'EXP-0004', 'RQ06', 'Pendiente', NULL, NULL, NULL, '2026-09-14 13:22:23.020467-05');


--
-- Data for Name: requisitos_catalogo; Type: TABLE DATA; Schema: mod06; Owner: -
--

INSERT INTO mod06.requisitos_catalogo VALUES ('RQ01', 'Documentos administrativos', 'Copia de DNI', 'Secretaría', true, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.requisitos_catalogo VALUES ('RQ02', 'Documentos administrativos', 'Foto tamaño carnet', 'Secretaría', true, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.requisitos_catalogo VALUES ('RQ03', 'Documentos administrativos', 'Solicitud dirigida a la Dirección', 'Secretaría', true, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.requisitos_catalogo VALUES ('RQ04', 'Documentos académicos', 'Récord de notas completo', 'Secretaría', true, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.requisitos_catalogo VALUES ('RQ05', 'Pagos', 'Voucher del derecho de certificado', 'Tesorería', true, '2026-09-14 13:22:23.020467-05');
INSERT INTO mod06.requisitos_catalogo VALUES ('RQ06', 'Pagos', 'Constancia de no adeudo de laboratorio', 'Tesorería', true, '2026-09-14 13:22:23.020467-05');


--
-- Data for Name: seguimiento_egresados; Type: TABLE DATA; Schema: mod06; Owner: -
--

INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0001', 'EGR-0001', '2026-08-18', 'Trabajando', 'Estudio Contable Flores', 'Asistente de contabilidad', '2026-08-21', 'S/1000-2500', 'Sí', 'Ninguno', NULL, 'Mi primer trabajo tras el egreso', '2026-09-12 09:07:28-05');
INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0002', 'EGR-0001', '2026-09-12', 'Trabajando', 'Estudio Contable Flores', 'Asistente senior de contabilidad', '2026-08-21', 'S/2500-4000', 'Sí', 'Técnico', NULL, 'Ascendí tras 3 meses', '2026-09-12 09:07:28-05');
INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0003', 'EGR-0002', '2026-01-15', 'Buscando', NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'Sin ofertas al inicio', '2026-09-12 09:07:28-05');
INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0004', 'EGR-0002', '2026-04-20', 'Trabajando', 'TechSoft SAC', 'Soporte técnico', '2026-04-25', 'S/2500-4000', 'Sí', 'Ninguno', NULL, 'Colocado en abril', '2026-09-12 09:07:28-05');
INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0004b', 'EGR-0002', '2026-09-12', 'Estudiando', NULL, NULL, NULL, NULL, NULL, 'Universitario', 'Ingeniería de Sistemas en UNMSM', 'Dejé el trabajo para continuar estudios', '2026-09-12 09:07:28-05');
INSERT INTO mod06.seguimiento_egresados VALUES ('SEG-0005', 'EGR-0001', '2026-09-08', 'Trabajando', 'E2E SAC', 'Analista', '2026-09-10', 'S/1000-2500', 'Sí', NULL, NULL, 'e2e reporte', '2026-09-12 09:07:34-05');


--
-- Data for Name: encuestas; Type: TABLE DATA; Schema: mod07; Owner: -
--

INSERT INTO mod07.encuestas VALUES ('ENC01', 'Evaluación docente — Algorítmica y Estructura de Datos', '2026-I', 'ADS01', 'D001', '["Domina el tema que enseña","Explica con claridad","Cumple el horario de clases","Evalúa conforme a lo enseñado","Fomenta la participación"]', true, '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');


--
-- Data for Name: encuestas_respuestas; Type: TABLE DATA; Schema: mod07; Owner: -
--

INSERT INTO mod07.encuestas_respuestas VALUES ('ER001', 'ENC01', 'E0001', '[5,4,5,4,3]', '2026-09-12', '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');


--
-- Data for Name: logs_acceso; Type: TABLE DATA; Schema: mod08; Owner: -
--

INSERT INTO mod08.logs_acceso OVERRIDING SYSTEM VALUE VALUES (1, NULL, 'intruso@test.pe', '192.168.1.66', NULL, false, 'password incorrecto', '2026-09-23 23:55:54.07829-05');


--
-- Data for Name: politicas_seguridad; Type: TABLE DATA; Schema: mod08; Owner: -
--

INSERT INTO mod08.politicas_seguridad OVERRIDING SYSTEM VALUE VALUES (1, 5, 15, 8, false, 90, '2026-09-23 23:54:44.151331-05');


--
-- Data for Name: sesiones; Type: TABLE DATA; Schema: mod08; Owner: -
--

INSERT INTO mod08.sesiones VALUES ('0e822374fc39a163b8908cd6f3faf07ac7328fa5ae4be512c8c6917050723c22', 'U009', '2026-09-12 09:07:32-05', '2026-09-12 17:07:32-05');
INSERT INTO mod08.sesiones VALUES ('12f474f94f330406ff2ab0d7e7c0ce04bc534c7fa215d2ec11d9c587d6297b3d', 'U008', '2026-09-12 09:07:34-05', '2026-09-12 17:07:34-05');
INSERT INTO mod08.sesiones VALUES ('39a479861abfce7e87e8cedb02ba3af2211c200e9b5fe38c3bf73f5f5ed3bd32', 'U006', '2026-09-12 09:07:33-05', '2026-09-12 17:07:33-05');
INSERT INTO mod08.sesiones VALUES ('4ec2847698217dfc9c80e5721c673aa69870aacc80a7fe9b1d65017131dd7fad', 'U007', '2026-09-12 09:07:33-05', '2026-09-12 17:07:33-05');
INSERT INTO mod08.sesiones VALUES ('510a9af81f4817e797f0a4d72100f36ffd7bc5d7044b5e650ebad3e34f73d02b', 'U004', '2026-09-12 09:07:29-05', '2026-09-12 17:07:29-05');
INSERT INTO mod08.sesiones VALUES ('9bb8e6558f6568850255020277cbe78b6819f1d51dd299e066b789567497b44e', 'U005', '2026-09-12 09:07:30-05', '2026-09-12 17:07:30-05');
INSERT INTO mod08.sesiones VALUES ('a1212cbe76bebece8f31d3eebd327b7f8b051e4cd25888ce5980e3babcaaf50d', 'U002', '2026-09-12 09:28:08-05', '2026-09-12 17:28:08-05');
INSERT INTO mod08.sesiones VALUES ('ac0577d4811db358265b4f4114c9fb6351abbc35c5c556702aab81030b0e7e1f', 'U002', '2026-09-12 09:07:29-05', '2026-09-12 17:07:29-05');
INSERT INTO mod08.sesiones VALUES ('bb32ad1cc936c488d2144773ac593a65a3ad928b3c0a779abc6447ad27a94b2c', 'U001', '2026-09-12 09:07:28-05', '2026-09-12 17:07:28-05');
INSERT INTO mod08.sesiones VALUES ('c814ba952e5557bc871fdc2c565c1ed6b8a86c6c24d22f0eca32043aec169672', 'U006', '2026-09-12 09:07:31-05', '2026-09-12 17:07:31-05');
INSERT INTO mod08.sesiones VALUES ('cf7aa209723cc9c0268ac269655c8aa3d415b4af3562631fa6ae97d526d00d0a', 'U007', '2026-09-12 09:07:31-05', '2026-09-12 17:07:31-05');
INSERT INTO mod08.sesiones VALUES ('ebfd5c41751610e8ecbd93ce5c74019c71e8a074815b0340fe9e296bf2e1cb72', 'U003', '2026-09-12 09:07:29-05', '2026-09-12 17:07:29-05');


--
-- Data for Name: tokens_recuperacion; Type: TABLE DATA; Schema: mod08; Owner: -
--



--
-- Data for Name: avisos; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.avisos VALUES ('AVI-0004', 'Carrera de egresados 2026', 'Egresados: la feria laboral anual es el 20 de octubre en el auditorio. Actualicen su situación laboral en Mi Egreso.', 'Académico', 'Egresado', NULL, 'U002', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');


--
-- Data for Name: avisos_destinatarios; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.avisos_destinatarios VALUES ('AVI-0004', 'U008', false, NULL);


--
-- Data for Name: conceptos_pago; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.conceptos_pago VALUES ('CP01', 'Derecho de matrícula ingresante', 200.00, 'TPM', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CP02', 'Mensualidad laboratorio', 50.00, 'MEN', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', false);
INSERT INTO mod09.conceptos_pago VALUES ('CP03', 'Carné de medio pasaje', 30.00, 'TRA', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CP04', 'Duplicado de carné', 15.00, 'TRA', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CP05', 'Cargo por matrícula extemporánea', 20.00, 'TPM', '2026-09-12 09:07:26-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT01', 'Carpeta de postulante (prospecto)', 20.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT02', 'Examen de admisión ordinario', 130.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT03', 'Examen de admisión exonerados/traslado', 130.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT04', 'Traslado interno (de carrera)', 200.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT05', 'Traslado interno (cambio de turno)', 120.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT06', 'Traslado externo', 250.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT07', 'Matrícula ingresante', 200.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT08', 'Matrícula traslado externo e interno', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT09', 'Ratificación de matrícula', 200.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT10', 'Fraccionamiento de matrícula', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT11', 'Ratificación media beca 50% (rendimiento)', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT12', 'Ratificación media beca 50% (trabajador/familiar)', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT13', 'Reserva de matrícula', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT14', 'Derecho de convalidación de estudios', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT15', 'Repitencia de unidad didáctica (estudiante)', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT16', 'Repitencia de unidad didáctica (egresado)', 70.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT17', 'Repitencia de módulo', 200.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT18', 'Reingreso', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT19', 'Evaluación extraordinaria', 25.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT20', 'Reporte record de notas (hasta 1998)', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT21', 'Reporte record de notas (desde 1999)', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT22', 'Constancia de ingreso', 20.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT23', 'Constancia de estudios (hasta 1998)', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT24', 'Constancia de estudios (desde 1999)', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT25', 'Constancia de primera matrícula', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT26', 'Constancia de egresado', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT27', 'Constancia de título en trámite', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT28', 'Constancia de tercio superior o conducta', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT29', 'Carta de presentación', 15.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT30', 'Certificado de estudios (6 semestres) 2ª o más veces', 180.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT31', 'Formato de certificado de estudios', 15.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT32', 'Certificado de estudios (1 semestre)', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT33', 'Carpeta de prácticas preprofesionales', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT34', 'Constancia de prácticas preprofesionales por módulo', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT35', 'Certificado por módulo', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT36', 'Certificado por 3 módulos', 120.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT37', 'Carpeta de titulación (egresados del instituto)', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT38', 'Carpeta de titulación (egresados de otros institutos)', 70.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT39', 'Examen de suficiencia de inglés', 100.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT40', 'Titulación egresados del instituto (derecho de examen)', 150.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT41', 'Titulación egresados de otros institutos', 250.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT42', 'Expedición de título profesional', 250.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT43', 'Expedición de título (egresados de otros institutos)', 300.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT44', 'Duplicado de título profesional técnico', 250.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT45', 'Diploma de egresado', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT46', 'Sílabos (egresado del instituto)', 50.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT47', 'Sílabos (egresado de otro instituto)', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT48', 'Duplicado de recibo caja', 15.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT49', 'Duplicado de boleta de notas', 15.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT50', 'Rectificación de nombre y apellido', 30.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT51', 'Fedateo de documentos', 0.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT52', 'Copia simple de documento por hoja', 0.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);
INSERT INTO mod09.conceptos_pago VALUES ('CT53', 'Venta de bases para licitación', 60.00, 'TRA', '2026-09-14 17:52:51.588208-05', '2026-09-14 17:52:51.713797-05', true);


--
-- Data for Name: feriados; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.feriados VALUES ('2026-01-01', 'Año Nuevo');
INSERT INTO mod09.feriados VALUES ('2026-05-01', 'Día del Trabajo');
INSERT INTO mod09.feriados VALUES ('2026-06-29', 'San Pedro y San Pablo');
INSERT INTO mod09.feriados VALUES ('2026-07-28', 'Fiestas Patrias (28 jul)');
INSERT INTO mod09.feriados VALUES ('2026-07-29', 'Fiestas Patrias (29 jul)');
INSERT INTO mod09.feriados VALUES ('2026-08-30', 'Santa Rosa de Lima');
INSERT INTO mod09.feriados VALUES ('2026-10-08', 'Combate de Angamos');
INSERT INTO mod09.feriados VALUES ('2026-11-01', 'Todos los Santos');
INSERT INTO mod09.feriados VALUES ('2026-12-08', 'Inmaculada Concepción');
INSERT INTO mod09.feriados VALUES ('2026-12-25', 'Navidad');


--
-- Data for Name: pagos; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.pagos VALUES ('R0001', 'E0001', 'CP01', 80.00, '2026-03-11', '2026-I', 'TPM', 'Aprobado', NULL, '2026-03-11', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0002', 'E0002', 'CP01', 80.00, '2026-03-12', '2026-I', 'TPM', 'Aprobado', NULL, '2026-03-12', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0003', 'E0003', 'CP01', 80.00, '2026-03-13', '2026-I', 'TPM', 'Aprobado', NULL, '2026-03-13', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0004', 'E0002', 'CP02', 50.00, '2026-04-10', '2026-I', 'MEN', 'Aprobado', NULL, '2026-04-10', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0005', 'E0003', 'CP03', 15.00, '2026-04-12', '2026-I', 'TRA', 'Aprobado', NULL, '2026-04-12', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0006', 'E0004', 'CP02', 50.00, '2026-04-14', '2026-I', 'MEN', 'Aprobado', NULL, '2026-04-14', 'U003', 0, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05');
INSERT INTO mod09.pagos VALUES ('R0007', 'E0004', 'CP01', 80.00, '2026-09-12', '2026-I', 'TPM', 'Aprobado', NULL, '2026-09-12', 'U003', 1, '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');


--
-- Data for Name: requisitos_tipos_tramite; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT01', 1, 'Copia de DNI');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT01', 2, 'Foto tamaño carnet');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT01', 3, 'Ficha de matrícula vigente');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT02', 1, 'Solicitud escrita');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT02', 2, 'Ficha de matrícula vigente');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT03', 1, 'Copia de DNI');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT04', 1, 'Copia de DNI');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TT04', 2, 'Pago de derecho (recibo)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA05', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA05', 2, 'Copia de boleta de notas');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA05', 3, 'Documento sustentatorio para cambio de turno');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA05', 4, 'Recibo de pago (previa aceptación)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA14', 1, 'Declaración jurada');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA14', 2, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA15', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA15', 2, 'Certificados de estudios original');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA15', 3, 'Recibos originales');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA15', 4, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA16', 1, 'Previa verificación de horarios (sábana)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA16', 2, 'Boleta de notas');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA19', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA19', 2, 'Copia de boleta de notas');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA19', 3, 'Recibo de pago (previa aceptación)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA23', 1, 'Verificación de ingreso en el listado oficial de admisión');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA23', 2, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA27', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA27', 2, '02 fotos tamaño carné');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA27', 3, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA27', 4, 'No debe tener ninguna UD desaprobada');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA29', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA29', 2, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA29', 3, '01 foto tamaño carné');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA29', 4, 'Debe estar dentro de los 10 primeros del aula');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA30', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA30', 2, 'Recibo de pago');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA31', 1, 'Solicitud dirigida al Director General (vestimenta formal)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA31', 2, '01 foto tamaño carné (vestimenta formal)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA31', 3, 'Recibo de pago por el formato');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA33', 1, 'Solicitud dirigida al Director General');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA33', 2, '01 foto tamaño carné (vestimenta formal)');
INSERT INTO mod09.requisitos_tipos_tramite VALUES ('TA33', 3, 'Recibo de pago');


--
-- Data for Name: tipos_pago; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.tipos_pago VALUES ('TPM', 'Matrícula');
INSERT INTO mod09.tipos_pago VALUES ('MEN', 'Mensual');
INSERT INTO mod09.tipos_pago VALUES ('OTR', 'Otro');
INSERT INTO mod09.tipos_pago VALUES ('TRA', 'Trámite');


--
-- Data for Name: tipos_tramite; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.tipos_tramite VALUES ('TA01', 'Carpeta de postulante (prospecto) — inscripción al examen', 10, '1.1', 'Admisión', 1, 'Aprobación Automática', 'Comisión Central', 'Postulante', 'CT01', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA05', 'Traslado interno (cambio de turno)', 14, '3.2', 'Traslados', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', 'CT05', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA02', 'Examen de admisión — modalidad ordinario', 11, '2.1', 'Admisión', 1, 'Aprobación Automática', 'Comisión Central', 'Postulante', 'CT02', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA03', 'Examen de admisión — modalidad exonerados / traslado', 12, '2.2', 'Admisión', 1, 'Aprobación Automática', 'Comisión Central', 'Postulante', 'CT03', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA04', 'Traslado interno (de una carrera a otra)', 13, '3.1', 'Traslados', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', 'CT04', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA06', 'Traslado externo', 15, '3.3', 'Traslados', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', 'CT06', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA07', 'Matrícula ingresante', 16, '4.1', 'Matrícula', 1, 'Aprobación Automática', 'Secretaría Académica', 'Estudiante', 'CT07', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA08', 'Matrícula traslado externo e interno', 17, '4.2', 'Matrícula', 1, 'Aprobación Automática', 'Secretaría Académica', 'Estudiante', 'CT08', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA09', 'Ratificación de matrícula', 18, '4.3', 'Matrícula', 1, 'Aprobación Automática', 'Secretaría Académica', 'Estudiante', 'CT09', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA10', 'Fraccionamiento de matrícula (ingresantes)', 19, '4.4', 'Matrícula', 1, 'Previa Solicitud', 'Tesorería', 'Estudiante', 'CT10', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA11', 'Fraccionamiento de matrícula (alumnos regulares)', 20, '4.5', 'Matrícula', 1, 'Previa Solicitud', 'Tesorería', 'Estudiante', 'CT10', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA12', 'Ratificación media beca 50% por rendimiento académico', 21, '4.6', 'Matrícula', NULL, 'Resolución Administrativa', 'Dirección', 'Estudiante', 'CT11', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA13', 'Ratificación media beca 50% por trabajador o familiar', 22, '4.7', 'Matrícula', NULL, 'Resolución Administrativa', 'Dirección', 'Estudiante', 'CT12', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA14', 'Reserva de matrícula', 23, '4.8', 'Matrícula', 5, 'Previa Evaluación', 'Secretaría Académica', 'Estudiante', 'CT13', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA15', 'Convalidación de estudios', 24, '7.1', 'Convalidación', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', 'CT14', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA16', 'Repitencia de unidad didáctica (estudiante)', 25, '8.1', 'Repitencia y Reingreso', 1, 'Previa Evaluación', 'Secretaría Académica', 'Estudiante', 'CT15', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA17', 'Repitencia de unidad didáctica (egresado)', 26, '8.2', 'Repitencia y Reingreso', 1, 'Previa Evaluación', 'Secretaría Académica', 'Egresado', 'CT16', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA18', 'Repitencia de módulo', 27, '8.3', 'Repitencia y Reingreso', 1, 'Previa Evaluación', 'Secretaría Académica', 'Estudiante', 'CT17', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA19', 'Reingreso', 28, '8.4', 'Repitencia y Reingreso', NULL, 'Previa Evaluación', 'Secretaría Académica', 'Estudiante', 'CT18', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA20', 'Evaluación extraordinaria', 29, '9.1', 'Evaluación', 15, 'Previa Evaluación', 'Secretaría Académica / Unidad Académica', 'Estudiante', 'CT19', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA21', 'Reporte record de notas (hasta 1998)', 30, '10.1', 'Constancias', 10, 'Previa Evaluación', 'Secretaría Académica', 'Egresado', 'CT20', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA22', 'Reporte record de notas (desde 1999)', 31, '10.2', 'Constancias', 10, 'Previa Evaluación', 'Secretaría Académica', 'Egresado', 'CT21', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA23', 'Constancia de ingreso', 32, '11.1', 'Constancias', 15, 'Previa Verificación', 'Unidad Administrativa', 'Egresado', 'CT22', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA24', 'Constancia de estudios (hasta 1998)', 33, '11.2', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT23', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA25', 'Constancia de estudios (desde 1999)', 34, '11.3', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT24', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA26', 'Constancia de primera matrícula', 35, '11.4', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Estudiante', 'CT25', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA27', 'Constancia de egresado', 36, '11.5', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT26', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA28', 'Constancia de título en trámite', 37, '11.7', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT27', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA29', 'Constancia de tercio superior o conducta', 38, '11.8', 'Constancias', 15, 'Previa Verificación', 'Secretaría Académica', 'Estudiante', 'CT28', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA30', 'Carta de presentación', 39, '11.9', 'Constancias', 10, 'Previa Verificación', 'Secretaría Académica', 'Estudiante', 'CT29', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA31', 'Certificado de estudios (6 semestres) — primera vez', 40, '12.1', 'Certificados', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', NULL, true);
INSERT INTO mod09.tipos_tramite VALUES ('TA32', 'Formato de certificado de estudios', 41, '12.2', 'Certificados', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT31', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA33', 'Certificado de estudios + formato (2ª o más veces)', 42, '12.3', 'Certificados', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT30', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA34', 'Certificado de estudios (por 1 semestre)', 43, '12.4', 'Certificados', 15, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT32', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA35', 'Carpeta de prácticas preprofesionales', 44, '13.1', 'Prácticas', 1, 'Aprobación Automática', 'Tesorería', 'Estudiante', 'CT33', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA36', 'Constancia de prácticas preprofesionales por módulo', 45, '13.2', 'Prácticas', 10, 'Previa Verificación', 'Coordinador Académico', 'Estudiante', 'CT34', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA37', 'Certificado por módulo', 46, '13.3', 'Certificados', 30, 'Previa Verificación', 'Secretaría Académica / Unidad Académica', 'Estudiante', 'CT35', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA38', 'Certificado por 3 módulos', 47, '13.4', 'Certificados', 30, 'Previa Evaluación', 'Secretaría Académica / Unidad Académica', 'Egresado', 'CT36', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA39', 'Carpeta de titulación (egresados del instituto)', 48, '14.1', 'Titulación', 1, 'Aprobación Automática', 'Tesorería', 'Egresado', 'CT37', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA40', 'Carpeta de titulación (egresados de otros institutos)', 49, '14.2', 'Titulación', 1, 'Aprobación Automática', 'Tesorería', 'Egresado', 'CT38', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA41', 'Examen de suficiencia de inglés', 50, '15.1', 'Titulación', NULL, 'Previa Verificación', 'Secretaría Académica / Unidad Académica', 'Egresado', 'CT39', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA42', 'Titulación de egresados del instituto', 51, '16.1', 'Titulación', NULL, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT40', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA43', 'Titulación de egresados de otros institutos', 52, '16.2', 'Titulación', NULL, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT41', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA44', 'Pago por expedición de título', 53, '17.1', 'Titulación', NULL, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT42', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA45', 'Expedición de título para egresados de otros institutos', 54, '17.2', 'Titulación', NULL, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT43', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA46', 'Duplicado de título técnico profesional', 55, '18.1', 'Duplicados', NULL, 'Previa Verificación', 'Secretaría Académica', 'Egresado', 'CT44', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA47', 'Diploma de egresado', 56, '19.1', 'Duplicados', 15, 'Previa Evaluación', 'Secretaría Académica', 'Egresado', 'CT45', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA48', 'Sílabos (egresado del instituto)', 57, '19.2', 'Duplicados', 7, 'Aprobación Automática', 'Tesorería', 'Egresado', 'CT46', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA49', 'Sílabos (egresado de otro instituto)', 58, '19.3', 'Duplicados', 7, 'Aprobación Automática', 'Tesorería', 'Público', 'CT47', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA50', 'Duplicado de recibo caja', 59, '20.1', 'Duplicados', 2, 'Aprobación Automática', 'Tesorería', 'Estudiante', 'CT48', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA51', 'Duplicado de boleta de notas', 60, '20.2', 'Duplicados', 2, 'Aprobación Automática', 'Secretaría Académica', 'Estudiante', 'CT49', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA52', 'Fedateo de documentos', 61, '21.1', 'Otros', 5, 'Aprobación Automática', 'Secretaría Académica', 'Público', 'CT51', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA53', 'Rectificación de nombre y apellido', 62, '21.2', 'Otros', 5, 'Aprobación Automática', 'Secretaría General', 'Estudiante', 'CT50', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA54', 'Copia simple de documento (por hoja)', 63, '22.1', 'Otros', 1, 'Previa Verificación', 'Dirección', 'Público', 'CT52', true);
INSERT INTO mod09.tipos_tramite VALUES ('TA55', 'Venta de bases para licitación', 64, '23.1', 'Otros', 1, 'Previa Verificación', 'Dirección', 'Público', 'CT53', true);
INSERT INTO mod09.tipos_tramite VALUES ('TT01', 'Carné de Medio Pasaje', 1, NULL, 'Otros', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', NULL, true);
INSERT INTO mod09.tipos_tramite VALUES ('TT02', 'Cambio de Turno', 2, '3.2', 'Traslados', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', 'CT05', true);
INSERT INTO mod09.tipos_tramite VALUES ('TT03', 'Constancia de Matrícula', 3, NULL, 'Constancias', NULL, 'Previa Verificación', 'Secretaría Académica', 'Estudiante', NULL, true);
INSERT INTO mod09.tipos_tramite VALUES ('TT04', 'Duplicado de Carné', 4, NULL, 'Duplicados', NULL, 'Evaluación Previa', 'Secretaría Académica', 'Estudiante', NULL, true);


--
-- Data for Name: tramite_requisitos; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.tramite_requisitos VALUES ('T0001', 'TT01', 1, true, true, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0001', 'TT01', 2, true, true, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0001', 'TT01', 3, true, true, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0002', 'TT03', 1, true, true, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0003', 'TT02', 1, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0003', 'TT02', 2, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0004', 'TT04', 1, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0004', 'TT04', 2, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0005', 'TT01', 1, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0005', 'TT01', 2, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0005', 'TT01', 3, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0006', 'TT01', 1, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0006', 'TT01', 2, false, false, NULL, NULL);
INSERT INTO mod09.tramite_requisitos VALUES ('T0006', 'TT01', 3, false, false, NULL, NULL);


--
-- Data for Name: tramites; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.tramites VALUES ('T0001', 'TT01', 'E0001', '2026-I', '2026-03-20', 'Listo para recojo', '{"tipoEmision": "Nueva"}', 'Carné emitido. Recojar en Secretaría con DNI.', '2026-03-22', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', NULL);
INSERT INTO mod09.tramites VALUES ('T0002', 'TT03', 'E0002', '2026-I', '2026-03-25', 'Aprobado', '{"detalle": "Para trámite de transporte"}', 'Constancia generada.', '2026-03-26', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', NULL);
INSERT INTO mod09.tramites VALUES ('T0003', 'TT02', 'E0003', '2026-I', '2026-04-02', 'Aprobado', '{"ciclo": "C1", "carrera": "CEI", "turnoActual": "N", "turnoDeseado": "M"}', NULL, '2026-09-12', '2026-09-12 09:07:26-05', '2026-09-12 09:07:30-05', NULL);
INSERT INTO mod09.tramites VALUES ('T0004', 'TT04', 'E0004', '2026-I', '2026-04-05', 'En proceso', '{"detalle": "Carné extraviado"}', NULL, NULL, '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', NULL);
INSERT INTO mod09.tramites VALUES ('T0005', 'TT01', 'E0005', '2026-I', '2026-04-08', 'Rechazado', '{"tipoEmision": "Nueva"}', 'Sin matrícula vigente al momento de la solicitud.', '2026-04-09', '2026-09-12 09:07:26-05', '2026-09-12 09:07:26-05', NULL);
INSERT INTO mod09.tramites VALUES ('T0006', 'TT01', 'E0001', '2026-I', '2026-09-12', 'Aprobado', '{"tipoEmision": "Renovación"}', NULL, '2026-09-12', '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05', NULL);


--
-- Data for Name: whatsapp_despachos; Type: TABLE DATA; Schema: mod09; Owner: -
--



--
-- Data for Name: whatsapp_mensajes; Type: TABLE DATA; Schema: mod09; Owner: -
--



--
-- Data for Name: whatsapp_plantillas; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-TRAM-NUEVO', 'tramite_nuevo', 'Tesorería', '🆕 Trámite {codigo} ({tipo}) de {alumno}. Revisa: {enlace}', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');
INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-PAGO-VALIDADO', 'pago_validado', 'Tesorería', '✅ Pago {voucher} de {alumno} validado. Trámite listo para continuar.', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');
INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-TRAM-LISTO', 'tramite_listo', 'Tesorería', '📦 Trámite {codigo} ({tipo}) de {alumno} quedó Listo para recojo.', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');
INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-MATR-OK', 'matricula_aprobada', 'Tesorería', '🎓 Matrícula {matricula} de {alumno} conformada por Secretaría.', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');
INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-AYUDA', 'ayuda', 'Tesorería', 'Comandos: pendientes · validar T-XXXX · resumen. Reacciones: ✅=ok ❌=observación', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');
INSERT INTO mod09.whatsapp_plantillas VALUES ('WP-UNKNOWN', 'desconocido', 'Tesorería', 'No entendí el mensaje. Escribe "ayuda" para ver comandos.', true, '2026-09-12 23:12:41.124376-05', '2026-09-12 23:12:41.124376-05');


--
-- Data for Name: whatsapp_registrados; Type: TABLE DATA; Schema: mod09; Owner: -
--

INSERT INTO mod09.whatsapp_registrados OVERRIDING SYSTEM VALUE VALUES (3, '51987654321', 1, 'Tesorería', true, '2026-09-12 23:13:46.74353-05');


--
-- Data for Name: proyectos; Type: TABLE DATA; Schema: mod10; Owner: -
--

INSERT INTO mod10.proyectos VALUES ('PRJ-0001', 'Sistema de inventario con PHP y MySQL', 'Sistema web de control de inventario para pequeños comercios con login por roles, generado en el curso de Backend.', 'CEI', '2026-I', 'U004', 'María Flores (E0002)', 'Publicado', 'U002', '2026-08-15', 12, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod10.proyectos VALUES ('PRJ-0002', 'App de asistencia con QR', 'Aplicación móvil de registro de asistencia mediante códigos QR para eventos académicos.', 'CEI', '2026-I', 'U004', NULL, 'Publicado', 'U002', '2026-08-20', 8, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod10.proyectos VALUES ('PRJ-0003', 'Análisis de datos de matrícula', 'Dashboard de visualización de datos de matrícula por carrera usando Python y Plotly.', 'CEI', '2026-I', 'U005', 'Luis Torres (E0005)', 'Pendiente', NULL, NULL, 0, '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO mod10.proyectos VALUES ('PRJ-0004', 'Proyecto E2E', 'Prueba integral', 'CEI', '2026-I', 'U004', NULL, 'Publicado', 'U002', '2026-09-12', 1, '2026-09-12 09:07:32-05', '2026-09-12 09:07:32-05');


--
-- Data for Name: proyectos_categorias; Type: TABLE DATA; Schema: mod10; Owner: -
--

INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0001', 'Datos');
INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0001', 'Web');
INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0002', 'Móvil');
INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0003', 'Datos');
INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0003', 'IA');
INSERT INTO mod10.proyectos_categorias VALUES ('PRJ-0004', 'Web');


--
-- Data for Name: archivos; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.archivos OVERRIDING SYSTEM VALUE VALUES (1, 'silabos', 'SIL001', 'silabo', 'application/pdf', NULL, 478, '\x255044462d312e3420312030206f626a3c3c2f547970652f436174616c6f672f50616765732032203020523e3e656e646f626a20322030206f626a3c3c2f547970652f50616765732f4b6964735b33203020525d2f436f756e7420313e3e656e646f626a20332030206f626a3c3c2f547970652f506167652f506172656e742032203020522f4d65646961426f785b30203020363132203739325d2f436f6e74656e74732034203020522f5265736f75726365733c3c2f466f6e743c3c2f46312035203020523e3e3e3e3e3e656e646f626a20342030206f626a3c3c2f4c656e6774682039303e3e73747265616d204254202f463120313420546620373220373230205464202853494c41424f202d204d6174656d617469636120426173696361202d20494553545020417267656e74696e61202d20323032362d492920546a20455420656e6473747265616d20656e646f626a20352030206f626a3c3c2f547970652f466f6e742f537562747970652f54797065312f42617365466f6e742f48656c7665746963613e3e656e646f626a20747261696c65723c3c2f526f6f742031203020523e3e', 'U002', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO public.archivos OVERRIDING SYSTEM VALUE VALUES (2, 'silabos', 'SIL002', 'silabo', 'application/pdf', NULL, 476, '\x255044462d312e3420312030206f626a3c3c2f547970652f436174616c6f672f50616765732032203020523e3e656e646f626a20322030206f626a3c3c2f547970652f50616765732f4b6964735b33203020525d2f436f756e7420313e3e656e646f626a20332030206f626a3c3c2f547970652f506167652f506172656e742032203020522f4d65646961426f785b30203020363132203739325d2f436f6e74656e74732034203020522f5265736f75726365733c3c2f466f6e743c3c2f46312035203020523e3e3e3e3e3e656e646f626a20342030206f626a3c3c2f4c656e6774682039303e3e73747265616d204254202f463120313420546620373220373230205464202853494c41424f202d20436f6d756e69636163696f6e202d20494553545020417267656e74696e61202d20323032362d492920546a20455420656e6473747265616d20656e646f626a20352030206f623c2f547970652f466f6e742f537562747970652f54797065312f42617365466f6e742f48656c7665746963613e3e656e646f626a20747261696c65723c3c2f526f6f742031203020523e3e', 'U002', '2026-09-12 09:07:27-05', '2026-09-12 09:07:27-05');
INSERT INTO public.archivos OVERRIDING SYSTEM VALUE VALUES (3, 'proyectos', 'PRJ-0001', 'proyecto', 'application/pdf', NULL, 478, '\x255044462d312e3420312030206f626a3c3c2f547970652f436174616c6f672f50616765732032203020523e3e656e646f626a20322030206f626a3c3c2f547970652f50616765732f4b6964735b33203020525d2f436f756e7420313e3e656e646f626a20332030206f626a3c3c2f547970652f506167652f506172656e742032203020522f4d65646961426f785b30203020363132203739325d2f436f6e74656e74732034203020522f5265736f75726365733c3c2f466f6e743c3c2f46312035203020523e3e3e3e3e3e656e646f626a20342030206f626a3c3c2f4c656e6774682039303e3e73747265616d204254202f463120313420546620373220373230205464202850524f594543544f2044452054454d504f202d2053495354454d4120415247454e54494e412920205420455420656e6473747265616d20656e646f626a20352030206f626a3c3c2f547970652f466f6e742f537562747970652f54797065312f42617365466f6e742f48656c7665746963613e3e656e646f626a20747261696c65723c3c2f526f6f742031203020523e3e', 'U004', '2026-09-12 09:07:28-05', '2026-09-12 09:07:28-05');
INSERT INTO public.archivos OVERRIDING SYSTEM VALUE VALUES (4, 'pagos', 'R0007', 'voucher', 'image/png', NULL, 70, '\x89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d4944415478da636460f85f0f0002870180eb47ba920000000049454e44ae426082', 'U002', '2026-09-12 09:07:30-05', '2026-09-12 09:07:30-05');
INSERT INTO public.archivos OVERRIDING SYSTEM VALUE VALUES (5, 'proyectos', 'PRJ-0004', 'proyecto', 'application/pdf', 'e2e.pdf', 74, '\x255044462d312e3420312030206f626a3c3c2f547970652f436174616c6f672f50616765732032203020523e3e656e646f626a20747261696c65723c3c2f526f6f742031203020523e3e', 'U004', '2026-09-12 09:07:32-05', '2026-09-12 09:07:32-05');


--
-- Data for Name: meta; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.meta VALUES ('seed_version', '2.1.0');
INSERT INTO public.meta VALUES ('denormalizaciones_aceptadas', 'carnes.estudiante+semestre<-tramites | horarios.carrera+ciclo<-unidades_didacticas | asistencias.semestre<-dimension_corte | usuarios.nombre<-personas (lectura auth) | bitacora.usuario forense
- sesiones_clase.ud/docente/periodo/aula <- clases_docente (redundancia del diseño del equipo; coherencia no forzada, fuente: especificación 2026-09-21)
- justificaciones.estudiante_id <- asistencias (diseño del equipo; consistencia exigida por trg_jus_coherencia)
- clases_docente.carrera/ciclo <- unidades_didacticas (diseño del equipo; coherencia exigida por trg_clasedoc_coherencia)
- asignaciones.responsable → usuarios.id (decisión 2026-09-22, equipo inventario: FK elegida por integridad)
- movimientos_bien.origen/destino texto libre SIN FK (decisión del usuario: áreas/personas externas al sistema)
- atenciones_topico: es_alergico/detalle_alergia/seguro_salud del diseño del equipo viven en datos_salud_persona (1:1, mejora 3NF aprobada 2026-09-22); v_atenciones_topico_completa recompone la vista original');
INSERT INTO public.meta VALUES ('schema_version', '3.2.0');


--
-- Data for Name: notificaciones; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (1, 'E0001', 'Bienvenida', 'Bienvenido(a) al Portal de Matrícula Integrada. Su matrícula 2026-I está confirmada.', false, true, '2026-09-12 09:07:27-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (2, 'E0001', 'Carné listo', 'Su Carné de Medio Pasaje está listo para recojo en Secretaría.', false, true, '2026-09-12 09:07:27-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (3, 'E0004', 'Voucher recibido', 'Su voucher de matrícula fue recibido y está pendiente de validación por Tesorería (R0007).', false, true, '2026-09-12 09:07:30-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (4, 'E0004', 'Voucher aprobado', 'Su voucher de matrícula (R0007) fue aprobado por Tesorería.', false, true, '2026-09-12 09:07:30-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (5, 'E0004', 'Foto aprobada', 'Su fotografía fue aprobada por Secretaría Académica.', false, true, '2026-09-12 09:07:30-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (6, 'E0004', 'Matrícula finalizada', 'Su matrícula MAT-2026I-004 fue confirmada por Secretaría. Ya puede descargar su Ficha de Matrícula y solicitar su Carné de Medio Pasaje.', false, true, '2026-09-12 09:07:30-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (7, 'E0001', 'Asistencia registrada', 'Tu asistencia a Algorítmica y Estructura de Datos fue registrada (auto-asistencia).', false, true, '2026-09-12 09:07:31-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (8, '74296138', 'Reserva registrada', 'Su reserva RES-0004 para el equipo LAP-0001 (2026-12-01 10:00-12:00) está pendiente de aprobación.', false, true, '2026-09-12 09:07:31-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (9, '74296138', 'Reserva Aprobada', 'Su reserva RES-0004 fue APROBADA. Recoja el equipo en el horario acordado.', false, true, '2026-09-12 09:07:31-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (10, '74296138', 'Reserva Devuelta', 'Devolución de RES-0004 registrada. Gracias.', false, true, '2026-09-12 09:07:31-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (11, 'soporte', 'Incidencia reportada', 'Nueva incidencia INC-0004 (Media): E2E: falla de prueba', false, true, '2026-09-12 09:07:32-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (12, 'docente', 'Incidencia resuelta', 'Su incidencia INC-0004 fue resuelta: E2E: solución de prueba', false, true, '2026-09-12 09:07:32-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (13, 'secretaria', 'Proyecto pendiente de aprobación', 'El proyecto ''PRJ-0004 — Proyecto E2E'' espera revisión.', false, true, '2026-09-12 09:07:32-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (14, '74296138', 'Proyecto Publicado', '¡Su proyecto PRJ-0004 fue PUBLICADO en el repositorio institucional!', false, true, '2026-09-12 09:07:32-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (15, '71112233', 'Justificación enviada', 'Su justificación JUS-0004 está pendiente de revisión.', false, true, '2026-09-12 09:07:33-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (16, '71112233', 'Justificación Aprobada', 'Su justificación JUS-0004 fue aprobada.', false, true, '2026-09-12 09:07:33-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (17, '71112233', 'Emergencia Validada', 'Su registro de emergencia AEM-0003 fue validada.', false, true, '2026-09-12 09:07:33-05');
INSERT INTO public.notificaciones OVERRIDING SYSTEM VALUE VALUES (18, 'secretaria', 'Nuevo reporte de egresado', 'María Flores Soto reportó: Trabajando (E0002 — CON).', false, true, '2026-09-12 09:07:34-05');


--
-- Data for Name: secuencias_codigo; Type: TABLE DATA; Schema: public; Owner: -
--

INSERT INTO public.secuencias_codigo VALUES ('asistenciaEmergencia', 'AEM-', 4, 4);
INSERT INTO public.secuencias_codigo VALUES ('asistencias', 'A', 4, 10);
INSERT INTO public.secuencias_codigo VALUES ('asistenciasPracticantes', 'ASP-', 4, 5);
INSERT INTO public.secuencias_codigo VALUES ('autoAsistenciaVentanas', 'V', 4, 2);
INSERT INTO public.secuencias_codigo VALUES ('avisos', 'AVI-', 4, 6);
INSERT INTO public.secuencias_codigo VALUES ('carnes', 'CMP-', 3, 3);
INSERT INTO public.secuencias_codigo VALUES ('certificadosExternos', 'CX', 3, 1);
INSERT INTO public.secuencias_codigo VALUES ('cursosExternos', 'CE', 3, 9);
INSERT INTO public.secuencias_codigo VALUES ('docentes', 'D', 3, 3);
INSERT INTO public.secuencias_codigo VALUES ('egresos', 'EGR-', 4, 4);
INSERT INTO public.secuencias_codigo VALUES ('encuestas', 'ENC', 3, 2);
INSERT INTO public.secuencias_codigo VALUES ('encuestasRespuestas', 'ER', 3, 2);
INSERT INTO public.secuencias_codigo VALUES ('equipos', 'EQ-', 4, 13);
INSERT INTO public.secuencias_codigo VALUES ('estudiantes', 'E', 4, 13);
INSERT INTO public.secuencias_codigo VALUES ('evaluaciones', 'EV', 4, 9);
INSERT INTO public.secuencias_codigo VALUES ('horarios', 'H', 4, 8);
INSERT INTO public.secuencias_codigo VALUES ('incidencias', 'INC-', 4, 5);
INSERT INTO public.secuencias_codigo VALUES ('justificaciones', 'JUS-', 4, 6);
INSERT INTO public.secuencias_codigo VALUES ('laboratorios', 'LB', 1, 4);
INSERT INTO public.secuencias_codigo VALUES ('mantenimientos', 'MT-', 4, 3);
INSERT INTO public.secuencias_codigo VALUES ('matriculas', 'MAT-', 3, 5);
INSERT INTO public.secuencias_codigo VALUES ('notas', 'N', 4, 10);
INSERT INTO public.secuencias_codigo VALUES ('pagos', 'R', 4, 8);
INSERT INTO public.secuencias_codigo VALUES ('personas', 'P', 1, 18);
INSERT INTO public.secuencias_codigo VALUES ('practicantes', 'P', 3, 3);
INSERT INTO public.secuencias_codigo VALUES ('prestamosEquipos', 'PRE-', 4, 7);
INSERT INTO public.secuencias_codigo VALUES ('proyectos', 'PRJ-', 4, 5);
INSERT INTO public.secuencias_codigo VALUES ('reservasEquipos', 'RES-', 4, 5);
INSERT INTO public.secuencias_codigo VALUES ('seguimientoEgresados', 'SEG-', 4, 6);
INSERT INTO public.secuencias_codigo VALUES ('silabos', 'SIL', 3, 3);
INSERT INTO public.secuencias_codigo VALUES ('tramites', 'T', 4, 7);
INSERT INTO public.secuencias_codigo VALUES ('expedientes', 'EXP-', 4, 5);


--
-- Name: administrativos_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.administrativos_id_seq', 3, true);


--
-- Name: aulas_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.aulas_id_seq', 39, true);


--
-- Name: bitacora_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.bitacora_id_seq', 53, true);


--
-- Name: carreras_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.carreras_id_seq', 5, true);


--
-- Name: docentes_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.docentes_id_seq', 2, true);


--
-- Name: estudiantes_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.estudiantes_id_seq', 12, true);


--
-- Name: personas_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.personas_id_seq', 22, true);


--
-- Name: roles_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.roles_id_seq', 16, true);


--
-- Name: semestres_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.semestres_id_seq', 3, true);


--
-- Name: unidades_didacticas_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.unidades_didacticas_id_seq', 19, true);


--
-- Name: usuario_roles_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.usuario_roles_id_seq', 9, true);


--
-- Name: usuarios_id_seq; Type: SEQUENCE SET; Schema: core; Owner: -
--

SELECT pg_catalog.setval('core.usuarios_id_seq', 14, true);


--
-- Name: asistencias_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.asistencias_id_seq', 17, true);


--
-- Name: clase_horarios_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.clase_horarios_id_seq', 37, true);


--
-- Name: clases_docente_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.clases_docente_id_seq', 31, true);


--
-- Name: configuracion_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.configuracion_id_seq', 1, true);


--
-- Name: justificaciones_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.justificaciones_id_seq', 4, true);


--
-- Name: sesiones_clase_id_seq; Type: SEQUENCE SET; Schema: mod02; Owner: -
--

SELECT pg_catalog.setval('mod02.sesiones_clase_id_seq', 19, true);


--
-- Name: ambientes_id_ambiente_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.ambientes_id_ambiente_seq', 9, true);


--
-- Name: asignaciones_id_asignacion_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.asignaciones_id_asignacion_seq', 17, true);


--
-- Name: bienes_id_bien_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.bienes_id_bien_seq', 21, true);


--
-- Name: especialidades_id_especialidad_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.especialidades_id_especialidad_seq', 7, true);


--
-- Name: inventarios_id_inventario_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.inventarios_id_inventario_seq', 16, true);


--
-- Name: jefaturas_id_jefatura_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.jefaturas_id_jefatura_seq', 4, true);


--
-- Name: movimientos_bien_id_movimiento_seq; Type: SEQUENCE SET; Schema: mod03; Owner: -
--

SELECT pg_catalog.setval('mod03.movimientos_bien_id_movimiento_seq', 4, true);


--
-- Name: atenciones_psicologia_id_atencion_psico_seq; Type: SEQUENCE SET; Schema: mod05; Owner: -
--

SELECT pg_catalog.setval('mod05.atenciones_psicologia_id_atencion_psico_seq', 6, true);


--
-- Name: atenciones_topico_id_atencion_top_seq; Type: SEQUENCE SET; Schema: mod05; Owner: -
--

SELECT pg_catalog.setval('mod05.atenciones_topico_id_atencion_top_seq', 8, true);


--
-- Name: datos_salud_persona_id_datos_salud_seq; Type: SEQUENCE SET; Schema: mod05; Owner: -
--

SELECT pg_catalog.setval('mod05.datos_salud_persona_id_datos_salud_seq', 6, true);


--
-- Name: expedientes_detalle_id_detalle_seq; Type: SEQUENCE SET; Schema: mod06; Owner: -
--

SELECT pg_catalog.setval('mod06.expedientes_detalle_id_detalle_seq', 24, true);


--
-- Name: logs_acceso_id_seq; Type: SEQUENCE SET; Schema: mod08; Owner: -
--

SELECT pg_catalog.setval('mod08.logs_acceso_id_seq', 1, true);


--
-- Name: politicas_seguridad_id_seq; Type: SEQUENCE SET; Schema: mod08; Owner: -
--

SELECT pg_catalog.setval('mod08.politicas_seguridad_id_seq', 1, true);


--
-- Name: tokens_recuperacion_id_seq; Type: SEQUENCE SET; Schema: mod08; Owner: -
--

SELECT pg_catalog.setval('mod08.tokens_recuperacion_id_seq', 1, false);


--
-- Name: whatsapp_despachos_id_seq; Type: SEQUENCE SET; Schema: mod09; Owner: -
--

SELECT pg_catalog.setval('mod09.whatsapp_despachos_id_seq', 1, false);


--
-- Name: whatsapp_mensajes_id_seq; Type: SEQUENCE SET; Schema: mod09; Owner: -
--

SELECT pg_catalog.setval('mod09.whatsapp_mensajes_id_seq', 1, false);


--
-- Name: whatsapp_registrados_id_seq; Type: SEQUENCE SET; Schema: mod09; Owner: -
--

SELECT pg_catalog.setval('mod09.whatsapp_registrados_id_seq', 3, true);


--
-- Name: archivos_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.archivos_id_seq', 5, true);


--
-- Name: notificaciones_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.notificaciones_id_seq', 18, true);


--
-- Name: certificados_externos certificados_externos_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.certificados_externos
    ADD CONSTRAINT certificados_externos_pkey PRIMARY KEY (codigo);


--
-- Name: cursos_externos cursos_externos_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.cursos_externos
    ADD CONSTRAINT cursos_externos_pkey PRIMARY KEY (codigo);


--
-- Name: datos_remitente datos_remitente_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.datos_remitente
    ADD CONSTRAINT datos_remitente_pkey PRIMARY KEY (entidad, registro);


--
-- Name: evaluaciones evaluaciones_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.evaluaciones
    ADD CONSTRAINT evaluaciones_pkey PRIMARY KEY (codigo);


--
-- Name: notas notas_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.notas
    ADD CONSTRAINT notas_pkey PRIMARY KEY (codigo);


--
-- Name: silabos silabos_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.silabos
    ADD CONSTRAINT silabos_pkey PRIMARY KEY (codigo);


--
-- Name: unidades_prerequisitos unidades_prerequisitos_pkey; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.unidades_prerequisitos
    ADD CONSTRAINT unidades_prerequisitos_pkey PRIMARY KEY (unidad, prerequisito);


--
-- Name: certificados_externos uq_certificados_est_curso; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.certificados_externos
    ADD CONSTRAINT uq_certificados_est_curso UNIQUE (estudiante, curso);


--
-- Name: evaluaciones uq_evaluaciones_ust; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.evaluaciones
    ADD CONSTRAINT uq_evaluaciones_ust UNIQUE (unidad, semestre, tipo);


--
-- Name: notas uq_notas_estudiante_unidad_sem; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.notas
    ADD CONSTRAINT uq_notas_estudiante_unidad_sem UNIQUE (estudiante, unidad, semestre);


--
-- Name: silabos uq_silabos_curso_sem; Type: CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.silabos
    ADD CONSTRAINT uq_silabos_curso_sem UNIQUE (curso, semestre);


--
-- Name: administrativos administrativos_codigo_staff_key; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.administrativos
    ADD CONSTRAINT administrativos_codigo_staff_key UNIQUE (codigo_staff);


--
-- Name: administrativos administrativos_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.administrativos
    ADD CONSTRAINT administrativos_pkey PRIMARY KEY (id);


--
-- Name: aulas aulas_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.aulas
    ADD CONSTRAINT aulas_pkey PRIMARY KEY (id);


--
-- Name: auditoria_logs bitacora_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.auditoria_logs
    ADD CONSTRAINT bitacora_pkey PRIMARY KEY (id);


--
-- Name: carreras carreras_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.carreras
    ADD CONSTRAINT carreras_pkey PRIMARY KEY (codigo);


--
-- Name: ciclos ciclos_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.ciclos
    ADD CONSTRAINT ciclos_pkey PRIMARY KEY (codigo);


--
-- Name: docentes docentes_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT docentes_pkey PRIMARY KEY (codigo);


--
-- Name: estudiantes estudiantes_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.estudiantes
    ADD CONSTRAINT estudiantes_pkey PRIMARY KEY (codigo_estudiante);


--
-- Name: personas personas_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.personas
    ADD CONSTRAINT personas_pkey PRIMARY KEY (id);


--
-- Name: practicantes practicantes_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.practicantes
    ADD CONSTRAINT practicantes_pkey PRIMARY KEY (codigo);


--
-- Name: roles roles_nombre_key; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.roles
    ADD CONSTRAINT roles_nombre_key UNIQUE (nombre);


--
-- Name: roles roles_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.roles
    ADD CONSTRAINT roles_pkey PRIMARY KEY (id);


--
-- Name: periodos_academicos semestres_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.periodos_academicos
    ADD CONSTRAINT semestres_pkey PRIMARY KEY (codigo);


--
-- Name: turnos turnos_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.turnos
    ADD CONSTRAINT turnos_pkey PRIMARY KEY (codigo);


--
-- Name: usuario_roles uk_usuario_rol; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuario_roles
    ADD CONSTRAINT uk_usuario_rol UNIQUE (usuario_id, rol_id);


--
-- Name: unidades_didacticas unidades_didacticas_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.unidades_didacticas
    ADD CONSTRAINT unidades_didacticas_pkey PRIMARY KEY (codigo);


--
-- Name: aulas uq_aulas_codigo; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.aulas
    ADD CONSTRAINT uq_aulas_codigo UNIQUE (codigo);


--
-- Name: carreras uq_carreras_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.carreras
    ADD CONSTRAINT uq_carreras_id UNIQUE (id);


--
-- Name: docentes uq_docentes_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT uq_docentes_id UNIQUE (id);


--
-- Name: estudiantes uq_estudiantes_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.estudiantes
    ADD CONSTRAINT uq_estudiantes_id UNIQUE (id);


--
-- Name: personas uq_personas_dni; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.personas
    ADD CONSTRAINT uq_personas_dni UNIQUE (dni);


--
-- Name: personas uq_personas_documento; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.personas
    ADD CONSTRAINT uq_personas_documento UNIQUE (tipo_documento, numero_documento);


--
-- Name: periodos_academicos uq_semestres_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.periodos_academicos
    ADD CONSTRAINT uq_semestres_id UNIQUE (id);


--
-- Name: unidades_didacticas uq_unidades_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.unidades_didacticas
    ADD CONSTRAINT uq_unidades_id UNIQUE (id);


--
-- Name: usuarios uq_usuarios_codigo; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT uq_usuarios_codigo UNIQUE (codigo_institucional);


--
-- Name: usuarios uq_usuarios_email; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT uq_usuarios_email UNIQUE (email);


--
-- Name: usuarios uq_usuarios_id; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT uq_usuarios_id UNIQUE (id);


--
-- Name: usuarios uq_usuarios_usuario; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT uq_usuarios_usuario UNIQUE (username);


--
-- Name: usuario_roles usuario_roles_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuario_roles
    ADD CONSTRAINT usuario_roles_pkey PRIMARY KEY (id);


--
-- Name: usuarios usuarios_pkey; Type: CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT usuarios_pkey PRIMARY KEY (codigo_institucional);


--
-- Name: carnes carnes_pkey; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.carnes
    ADD CONSTRAINT carnes_pkey PRIMARY KEY (codigo);


--
-- Name: matricula_cursos matricula_cursos_pkey; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matricula_cursos
    ADD CONSTRAINT matricula_cursos_pkey PRIMARY KEY (matricula, unidad);


--
-- Name: matriculas matriculas_pkey; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT matriculas_pkey PRIMARY KEY (codigo);


--
-- Name: tipos_matricula tipos_matricula_pkey; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.tipos_matricula
    ADD CONSTRAINT tipos_matricula_pkey PRIMARY KEY (codigo);


--
-- Name: carnes uq_carnes_tramite; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.carnes
    ADD CONSTRAINT uq_carnes_tramite UNIQUE (tramite);


--
-- Name: vacantes uq_vacantes_sct; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.vacantes
    ADD CONSTRAINT uq_vacantes_sct UNIQUE (semestre, carrera, turno);


--
-- Name: vacantes vacantes_pkey; Type: CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.vacantes
    ADD CONSTRAINT vacantes_pkey PRIMARY KEY (codigo);


--
-- Name: asistencia_emergencia asistencia_emergencia_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencia_emergencia
    ADD CONSTRAINT asistencia_emergencia_pkey PRIMARY KEY (codigo);


--
-- Name: asistencias asistencias_pkey1; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias
    ADD CONSTRAINT asistencias_pkey1 PRIMARY KEY (id);


--
-- Name: asistencias_practicantes asistencias_practicantes_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias_practicantes
    ADD CONSTRAINT asistencias_practicantes_pkey PRIMARY KEY (codigo);


--
-- Name: auto_asistencia_ventanas auto_asistencia_ventanas_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.auto_asistencia_ventanas
    ADD CONSTRAINT auto_asistencia_ventanas_pkey PRIMARY KEY (codigo);


--
-- Name: clase_horarios clase_horarios_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clase_horarios
    ADD CONSTRAINT clase_horarios_pkey PRIMARY KEY (id);


--
-- Name: clases_docente clases_docente_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT clases_docente_pkey PRIMARY KEY (id);


--
-- Name: configuracion configuracion_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.configuracion
    ADD CONSTRAINT configuracion_pkey PRIMARY KEY (id);


--
-- Name: justificaciones_practicantes justificaciones_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones_practicantes
    ADD CONSTRAINT justificaciones_pkey PRIMARY KEY (codigo);


--
-- Name: justificaciones justificaciones_pkey1; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones
    ADD CONSTRAINT justificaciones_pkey1 PRIMARY KEY (id);


--
-- Name: sesiones_clase sesiones_clase_pkey; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT sesiones_clase_pkey PRIMARY KEY (id);


--
-- Name: asistencia_emergencia uq_aem_practicante_fecha; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencia_emergencia
    ADD CONSTRAINT uq_aem_practicante_fecha UNIQUE (practicante, fecha);


--
-- Name: asistencias uq_asis_sesion_est; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias
    ADD CONSTRAINT uq_asis_sesion_est UNIQUE (sesion_clase_id, estudiante_id);


--
-- Name: asistencias_practicantes uq_asp_practicante_dia; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias_practicantes
    ADD CONSTRAINT uq_asp_practicante_dia UNIQUE (practicante, fecha);


--
-- Name: clase_horarios uq_clhor_sesion; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clase_horarios
    ADD CONSTRAINT uq_clhor_sesion UNIQUE (clase_docente_id, dia_semana, numero_sesion_dia);


--
-- Name: justificaciones_practicantes uq_jus_practicante_fecha; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones_practicantes
    ADD CONSTRAINT uq_jus_practicante_fecha UNIQUE (practicante, fecha_falta);


--
-- Name: sesiones_clase uq_ses_clase_fecha; Type: CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT uq_ses_clase_fecha UNIQUE (clase_docente_id, fecha_clase, numero_sesion);


--
-- Name: ambientes ambientes_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.ambientes
    ADD CONSTRAINT ambientes_pkey PRIMARY KEY (id_ambiente);


--
-- Name: asignaciones asignaciones_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.asignaciones
    ADD CONSTRAINT asignaciones_pkey PRIMARY KEY (id_asignacion);


--
-- Name: bienes bienes_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.bienes
    ADD CONSTRAINT bienes_pkey PRIMARY KEY (id_bien);


--
-- Name: especialidades especialidades_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.especialidades
    ADD CONSTRAINT especialidades_pkey PRIMARY KEY (id_especialidad);


--
-- Name: inventarios inventarios_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.inventarios
    ADD CONSTRAINT inventarios_pkey PRIMARY KEY (id_inventario);


--
-- Name: jefaturas jefaturas_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.jefaturas
    ADD CONSTRAINT jefaturas_pkey PRIMARY KEY (id_jefatura);


--
-- Name: movimientos_bien movimientos_bien_pkey; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.movimientos_bien
    ADD CONSTRAINT movimientos_bien_pkey PRIMARY KEY (id_movimiento);


--
-- Name: ambientes uq_ambientes_nombre; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.ambientes
    ADD CONSTRAINT uq_ambientes_nombre UNIQUE (nombre);


--
-- Name: bienes uq_bienes_cbi; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.bienes
    ADD CONSTRAINT uq_bienes_cbi UNIQUE (cbi);


--
-- Name: bienes uq_bienes_serie; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.bienes
    ADD CONSTRAINT uq_bienes_serie UNIQUE (serie);


--
-- Name: especialidades uq_esp_carrera; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.especialidades
    ADD CONSTRAINT uq_esp_carrera UNIQUE (carrera_id);


--
-- Name: especialidades uq_especialidades_nombre; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.especialidades
    ADD CONSTRAINT uq_especialidades_nombre UNIQUE (nombre);


--
-- Name: inventarios uq_inv_bien_anio; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.inventarios
    ADD CONSTRAINT uq_inv_bien_anio UNIQUE (id_bien, anio);


--
-- Name: jefaturas uq_jef_vigente; Type: CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.jefaturas
    ADD CONSTRAINT uq_jef_vigente UNIQUE (id_especialidad, fecha_inicio);


--
-- Name: atenciones_psicologia atenciones_psicologia_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_psicologia
    ADD CONSTRAINT atenciones_psicologia_pkey PRIMARY KEY (id_atencion_psico);


--
-- Name: atenciones_topico atenciones_topico_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_topico
    ADD CONSTRAINT atenciones_topico_pkey PRIMARY KEY (id_atencion_top);


--
-- Name: datos_salud_persona datos_salud_persona_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.datos_salud_persona
    ADD CONSTRAINT datos_salud_persona_pkey PRIMARY KEY (id_datos_salud);


--
-- Name: equipos equipos_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.equipos
    ADD CONSTRAINT equipos_pkey PRIMARY KEY (codigo);


--
-- Name: incidencias incidencias_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.incidencias
    ADD CONSTRAINT incidencias_pkey PRIMARY KEY (codigo);


--
-- Name: mantenimientos mantenimientos_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.mantenimientos
    ADD CONSTRAINT mantenimientos_pkey PRIMARY KEY (codigo);


--
-- Name: prestamos_equipos prestamos_equipos_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.prestamos_equipos
    ADD CONSTRAINT prestamos_equipos_pkey PRIMARY KEY (codigo);


--
-- Name: reservas_equipos reservas_equipos_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.reservas_equipos
    ADD CONSTRAINT reservas_equipos_pkey PRIMARY KEY (codigo);


--
-- Name: tipos_equipo tipos_equipo_pkey; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.tipos_equipo
    ADD CONSTRAINT tipos_equipo_pkey PRIMARY KEY (codigo);


--
-- Name: prestamos_equipos uq_pre_equipo_vigente; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.prestamos_equipos
    ADD CONSTRAINT uq_pre_equipo_vigente UNIQUE (equipo, vigente_prestado);


--
-- Name: reservas_equipos uq_res_equipo_fecha_hora; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.reservas_equipos
    ADD CONSTRAINT uq_res_equipo_fecha_hora UNIQUE (equipo, fecha, hora_inicio);


--
-- Name: datos_salud_persona uq_salud_persona; Type: CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.datos_salud_persona
    ADD CONSTRAINT uq_salud_persona UNIQUE (persona_id);


--
-- Name: egresos egresos_pkey; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.egresos
    ADD CONSTRAINT egresos_pkey PRIMARY KEY (codigo);


--
-- Name: expedientes_detalle expedientes_detalle_pkey; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes_detalle
    ADD CONSTRAINT expedientes_detalle_pkey PRIMARY KEY (id_detalle);


--
-- Name: expedientes expedientes_pkey; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes
    ADD CONSTRAINT expedientes_pkey PRIMARY KEY (codigo);


--
-- Name: requisitos_catalogo requisitos_catalogo_pkey; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.requisitos_catalogo
    ADD CONSTRAINT requisitos_catalogo_pkey PRIMARY KEY (codigo);


--
-- Name: seguimiento_egresados seguimiento_egresados_pkey; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.seguimiento_egresados
    ADD CONSTRAINT seguimiento_egresados_pkey PRIMARY KEY (codigo);


--
-- Name: egresos uq_egreso_estudiante_carrera; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.egresos
    ADD CONSTRAINT uq_egreso_estudiante_carrera UNIQUE (estudiante, carrera);


--
-- Name: expedientes_detalle uq_expdet; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes_detalle
    ADD CONSTRAINT uq_expdet UNIQUE (expediente, requisito);


--
-- Name: requisitos_catalogo uq_reqcat_nombre; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.requisitos_catalogo
    ADD CONSTRAINT uq_reqcat_nombre UNIQUE (nombre_requisito);


--
-- Name: seguimiento_egresados uq_seg_egreso_fecha; Type: CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.seguimiento_egresados
    ADD CONSTRAINT uq_seg_egreso_fecha UNIQUE (egreso, fecha);


--
-- Name: encuestas encuestas_pkey; Type: CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas
    ADD CONSTRAINT encuestas_pkey PRIMARY KEY (codigo);


--
-- Name: encuestas_respuestas encuestas_respuestas_pkey; Type: CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas_respuestas
    ADD CONSTRAINT encuestas_respuestas_pkey PRIMARY KEY (codigo);


--
-- Name: encuestas_respuestas uq_respuestas_encuesta_est; Type: CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas_respuestas
    ADD CONSTRAINT uq_respuestas_encuesta_est UNIQUE (encuesta, estudiante);


--
-- Name: logs_acceso logs_acceso_pkey; Type: CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.logs_acceso
    ADD CONSTRAINT logs_acceso_pkey PRIMARY KEY (id);


--
-- Name: politicas_seguridad politicas_seguridad_pkey; Type: CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.politicas_seguridad
    ADD CONSTRAINT politicas_seguridad_pkey PRIMARY KEY (id);


--
-- Name: sesiones sesiones_pkey; Type: CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.sesiones
    ADD CONSTRAINT sesiones_pkey PRIMARY KEY (token);


--
-- Name: tokens_recuperacion tokens_recuperacion_pkey; Type: CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.tokens_recuperacion
    ADD CONSTRAINT tokens_recuperacion_pkey PRIMARY KEY (id);


--
-- Name: avisos_destinatarios avisos_destinatarios_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.avisos_destinatarios
    ADD CONSTRAINT avisos_destinatarios_pkey PRIMARY KEY (aviso, destinatario_cod);


--
-- Name: avisos avisos_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.avisos
    ADD CONSTRAINT avisos_pkey PRIMARY KEY (codigo);


--
-- Name: conceptos_pago conceptos_pago_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.conceptos_pago
    ADD CONSTRAINT conceptos_pago_pkey PRIMARY KEY (codigo);


--
-- Name: feriados feriados_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.feriados
    ADD CONSTRAINT feriados_pkey PRIMARY KEY (fecha);


--
-- Name: pagos pagos_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT pagos_pkey PRIMARY KEY (codigo);


--
-- Name: requisitos_tipos_tramite requisitos_tipos_tramite_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.requisitos_tipos_tramite
    ADD CONSTRAINT requisitos_tipos_tramite_pkey PRIMARY KEY (tipo_tramite, orden);


--
-- Name: tipos_pago tipos_pago_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tipos_pago
    ADD CONSTRAINT tipos_pago_pkey PRIMARY KEY (codigo);


--
-- Name: tipos_tramite tipos_tramite_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tipos_tramite
    ADD CONSTRAINT tipos_tramite_pkey PRIMARY KEY (codigo);


--
-- Name: tramite_requisitos tramite_requisitos_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramite_requisitos
    ADD CONSTRAINT tramite_requisitos_pkey PRIMARY KEY (tramite, orden_cat);


--
-- Name: tramites tramites_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramites
    ADD CONSTRAINT tramites_pkey PRIMARY KEY (codigo);


--
-- Name: tipos_pago uq_tipos_pago_nombre; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tipos_pago
    ADD CONSTRAINT uq_tipos_pago_nombre UNIQUE (nombre);


--
-- Name: tipos_tramite uq_tipos_tramite_tipo; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tipos_tramite
    ADD CONSTRAINT uq_tipos_tramite_tipo UNIQUE (tipo);


--
-- Name: whatsapp_mensajes uq_wmsg_wahaid; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_mensajes
    ADD CONSTRAINT uq_wmsg_wahaid UNIQUE (waha_id);


--
-- Name: whatsapp_plantillas uq_wplantillas_evento_rol; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_plantillas
    ADD CONSTRAINT uq_wplantillas_evento_rol UNIQUE (evento, rol_destinatario);


--
-- Name: whatsapp_registrados uq_wreg_telefono; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_registrados
    ADD CONSTRAINT uq_wreg_telefono UNIQUE (telefono);


--
-- Name: whatsapp_despachos whatsapp_despachos_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_despachos
    ADD CONSTRAINT whatsapp_despachos_pkey PRIMARY KEY (id);


--
-- Name: whatsapp_mensajes whatsapp_mensajes_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_mensajes
    ADD CONSTRAINT whatsapp_mensajes_pkey PRIMARY KEY (id);


--
-- Name: whatsapp_plantillas whatsapp_plantillas_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_plantillas
    ADD CONSTRAINT whatsapp_plantillas_pkey PRIMARY KEY (codigo);


--
-- Name: whatsapp_registrados whatsapp_registrados_pkey; Type: CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_registrados
    ADD CONSTRAINT whatsapp_registrados_pkey PRIMARY KEY (id);


--
-- Name: proyectos_categorias proyectos_categorias_pkey; Type: CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos_categorias
    ADD CONSTRAINT proyectos_categorias_pkey PRIMARY KEY (proyecto, categoria);


--
-- Name: proyectos proyectos_pkey; Type: CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos
    ADD CONSTRAINT proyectos_pkey PRIMARY KEY (codigo);


--
-- Name: archivos archivos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.archivos
    ADD CONSTRAINT archivos_pkey PRIMARY KEY (id);


--
-- Name: meta meta_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.meta
    ADD CONSTRAINT meta_pkey PRIMARY KEY (clave);


--
-- Name: notificaciones notificaciones_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notificaciones
    ADD CONSTRAINT notificaciones_pkey PRIMARY KEY (id);


--
-- Name: secuencias_codigo secuencias_codigo_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.secuencias_codigo
    ADD CONSTRAINT secuencias_codigo_pkey PRIMARY KEY (entidad);


--
-- Name: idx_evaluaciones_creado_por_cod; Type: INDEX; Schema: academico; Owner: -
--

CREATE INDEX idx_evaluaciones_creado_por_cod ON academico.evaluaciones USING btree (creado_por_cod);


--
-- Name: idx_silabos_subido_cod; Type: INDEX; Schema: academico; Owner: -
--

CREATE INDEX idx_silabos_subido_cod ON academico.silabos USING btree (subido_cod);


--
-- Name: idx_admin_persona; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_admin_persona ON core.administrativos USING btree (persona_id);


--
-- Name: idx_audit_fecha; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_audit_fecha ON core.auditoria_logs USING btree (fecha DESC);


--
-- Name: idx_audit_usuario; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_audit_usuario ON core.auditoria_logs USING btree (usuario_id);


--
-- Name: idx_bitacora_fecha; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_bitacora_fecha ON core.auditoria_logs USING btree (fecha);


--
-- Name: idx_bitacora_ucod; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_bitacora_ucod ON core.auditoria_logs USING btree (usuario_cod);


--
-- Name: idx_bitacora_usuario; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_bitacora_usuario ON core.auditoria_logs USING btree (usuario);


--
-- Name: idx_carreras_admite; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_carreras_admite ON core.carreras USING btree (admite_ingreso);


--
-- Name: idx_doc_carrera; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_doc_carrera ON core.docentes USING btree (carrera_principal_id);


--
-- Name: idx_docentes_persona; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_docentes_persona ON core.docentes USING btree (persona_id);


--
-- Name: idx_docentes_usuario_cod; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_docentes_usuario_cod ON core.docentes USING btree (usuario_cod);


--
-- Name: idx_est_periodo_ingreso; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_est_periodo_ingreso ON core.estudiantes USING btree (periodo_ingreso_id);


--
-- Name: idx_estudiantes_persona; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_estudiantes_persona ON core.estudiantes USING btree (persona_id);


--
-- Name: idx_personas_apellidos; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_personas_apellidos ON core.personas USING btree (apellidos);


--
-- Name: idx_personas_nombres; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_personas_nombres ON core.personas USING btree (nombres);


--
-- Name: idx_practicantes_persona; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_practicantes_persona ON core.practicantes USING btree (persona_id);


--
-- Name: idx_practicantes_supervisor_cod; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_practicantes_supervisor_cod ON core.practicantes USING btree (supervisor_cod);


--
-- Name: idx_ud_carrera; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_ud_carrera ON core.unidades_didacticas USING btree (carrera);


--
-- Name: idx_ud_carrera_fk; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_ud_carrera_fk ON core.unidades_didacticas USING btree (carrera_id);


--
-- Name: idx_ud_ciclo; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_ud_ciclo ON core.unidades_didacticas USING btree (ciclo);


--
-- Name: idx_usuarios_persona; Type: INDEX; Schema: core; Owner: -
--

CREATE INDEX idx_usuarios_persona ON core.usuarios USING btree (persona_id);


--
-- Name: idx_carnes_estudiante; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_carnes_estudiante ON mod01.carnes USING btree (estudiante);


--
-- Name: idx_carnes_semestre; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_carnes_semestre ON mod01.carnes USING btree (semestre);


--
-- Name: idx_matriculas_carrera; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_matriculas_carrera ON mod01.matriculas USING btree (carrera);


--
-- Name: idx_matriculas_ciclo; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_matriculas_ciclo ON mod01.matriculas USING btree (ciclo);


--
-- Name: idx_matriculas_conformidad_cod; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_matriculas_conformidad_cod ON mod01.matriculas USING btree (conformidad_cod);


--
-- Name: idx_matriculas_tipo; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_matriculas_tipo ON mod01.matriculas USING btree (tipo);


--
-- Name: idx_matriculas_turno; Type: INDEX; Schema: mod01; Owner: -
--

CREATE INDEX idx_matriculas_turno ON mod01.matriculas USING btree (turno);


--
-- Name: uq_matricula_vigente; Type: INDEX; Schema: mod01; Owner: -
--

CREATE UNIQUE INDEX uq_matricula_vigente ON mod01.matriculas USING btree (estudiante, semestre) WHERE ((estado)::text <> 'Anulada'::text);


--
-- Name: idx_aem_estado; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_aem_estado ON mod02.asistencia_emergencia USING btree (estado);


--
-- Name: idx_aem_validado_por; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_aem_validado_por ON mod02.asistencia_emergencia USING btree (validado_por);


--
-- Name: idx_asis_est; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_asis_est ON mod02.asistencias USING btree (estudiante_id);


--
-- Name: idx_asis_regpor; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_asis_regpor ON mod02.asistencias USING btree (registrado_por_usuario_id);


--
-- Name: idx_asis_sesion; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_asis_sesion ON mod02.asistencias USING btree (sesion_clase_id);


--
-- Name: idx_clasedoc_aula; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clasedoc_aula ON mod02.clases_docente USING btree (aula_id);


--
-- Name: idx_clasedoc_carrera; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clasedoc_carrera ON mod02.clases_docente USING btree (carrera_id);


--
-- Name: idx_clasedoc_docente; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clasedoc_docente ON mod02.clases_docente USING btree (docente_id);


--
-- Name: idx_clasedoc_periodo; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clasedoc_periodo ON mod02.clases_docente USING btree (periodo_id);


--
-- Name: idx_clasedoc_ud; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clasedoc_ud ON mod02.clases_docente USING btree (unidad_didactica_id);


--
-- Name: idx_clhor_aula; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clhor_aula ON mod02.clase_horarios USING btree (aula_id);


--
-- Name: idx_clhor_clase; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_clhor_clase ON mod02.clase_horarios USING btree (clase_docente_id);


--
-- Name: idx_jus_asistencia; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_jus_asistencia ON mod02.justificaciones USING btree (asistencia_id);


--
-- Name: idx_jus_docente; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_jus_docente ON mod02.justificaciones USING btree (revisado_por_docente_id);


--
-- Name: idx_jus_est; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_jus_est ON mod02.justificaciones USING btree (estudiante_id);


--
-- Name: idx_jus_estado; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_jus_estado ON mod02.justificaciones_practicantes USING btree (estado);


--
-- Name: idx_justificaciones_revisado_por; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_justificaciones_revisado_por ON mod02.justificaciones_practicantes USING btree (revisado_por);


--
-- Name: idx_ses_aula; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_aula ON mod02.sesiones_clase USING btree (aula_id);


--
-- Name: idx_ses_clase; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_clase ON mod02.sesiones_clase USING btree (clase_docente_id);


--
-- Name: idx_ses_docente; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_docente ON mod02.sesiones_clase USING btree (docente_id);


--
-- Name: idx_ses_fecha; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_fecha ON mod02.sesiones_clase USING btree (fecha_clase);


--
-- Name: idx_ses_periodo; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_periodo ON mod02.sesiones_clase USING btree (periodo_id);


--
-- Name: idx_ses_ud; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ses_ud ON mod02.sesiones_clase USING btree (unidad_didactica_id);


--
-- Name: idx_ventanas_activas; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ventanas_activas ON mod02.auto_asistencia_ventanas USING btree (activa, fecha, unidad);


--
-- Name: idx_ventanas_creado_por_cod; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ventanas_creado_por_cod ON mod02.auto_asistencia_ventanas USING btree (creado_por_cod);


--
-- Name: idx_ventanas_turno; Type: INDEX; Schema: mod02; Owner: -
--

CREATE INDEX idx_ventanas_turno ON mod02.auto_asistencia_ventanas USING btree (turno);


--
-- Name: idx_amb_especialidad; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_amb_especialidad ON mod03.ambientes USING btree (id_especialidad);


--
-- Name: idx_asig_ambiente; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_asig_ambiente ON mod03.asignaciones USING btree (id_ambiente);


--
-- Name: idx_asig_bien; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_asig_bien ON mod03.asignaciones USING btree (id_bien);


--
-- Name: idx_asig_responsable; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_asig_responsable ON mod03.asignaciones USING btree (responsable);


--
-- Name: idx_bienes_estado; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_bienes_estado ON mod03.bienes USING btree (estado);


--
-- Name: idx_bienes_tipo; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_bienes_tipo ON mod03.bienes USING btree (tipo);


--
-- Name: idx_esp_jefe_fk; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_esp_jefe_fk ON mod03.especialidades USING btree (jefe_persona_id);


--
-- Name: idx_inv_anio; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_inv_anio ON mod03.inventarios USING btree (anio);


--
-- Name: idx_inv_bien; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_inv_bien ON mod03.inventarios USING btree (id_bien);


--
-- Name: idx_jef_jefe; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_jef_jefe ON mod03.jefaturas USING btree (jefe_persona_id);


--
-- Name: idx_mov_bien; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_mov_bien ON mod03.movimientos_bien USING btree (id_bien);


--
-- Name: idx_mov_fecha; Type: INDEX; Schema: mod03; Owner: -
--

CREATE INDEX idx_mov_fecha ON mod03.movimientos_bien USING btree (fecha_movimiento);


--
-- Name: uq_asig_vigente; Type: INDEX; Schema: mod03; Owner: -
--

CREATE UNIQUE INDEX uq_asig_vigente ON mod03.asignaciones USING btree (id_bien) WHERE (fecha_fin IS NULL);


--
-- Name: uq_jef_vigente_idx; Type: INDEX; Schema: mod03; Owner: -
--

CREATE UNIQUE INDEX uq_jef_vigente_idx ON mod03.jefaturas USING btree (id_especialidad) WHERE (fecha_fin IS NULL);


--
-- Name: idx_atent_atendido; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_atent_atendido ON mod05.atenciones_topico USING btree (atendido_por_id);


--
-- Name: idx_atent_fecha; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_atent_fecha ON mod05.atenciones_topico USING btree (fecha_hora);


--
-- Name: idx_atent_persona; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_atent_persona ON mod05.atenciones_topico USING btree (persona_id);


--
-- Name: idx_equipos_lab; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_equipos_lab ON mod05.equipos USING btree (laboratorio);


--
-- Name: idx_equipos_prestable; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_equipos_prestable ON mod05.equipos USING btree (es_prestable, estado);


--
-- Name: idx_equipos_tipo; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_equipos_tipo ON mod05.equipos USING btree (tipo_equipo);


--
-- Name: idx_inc_asignado; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_inc_asignado ON mod05.incidencias USING btree (asignado_cod);


--
-- Name: idx_inc_equipo; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_inc_equipo ON mod05.incidencias USING btree (equipo);


--
-- Name: idx_inc_estado; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_inc_estado ON mod05.incidencias USING btree (estado);


--
-- Name: idx_incidencias_laboratorio; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_incidencias_laboratorio ON mod05.incidencias USING btree (laboratorio);


--
-- Name: idx_incidencias_reportado_cod; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_incidencias_reportado_cod ON mod05.incidencias USING btree (reportado_cod);


--
-- Name: idx_mantenimientos_realizado_cod; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_mantenimientos_realizado_cod ON mod05.mantenimientos USING btree (realizado_cod);


--
-- Name: idx_mt_equipo; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_mt_equipo ON mod05.mantenimientos USING btree (equipo);


--
-- Name: idx_mt_fecha; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_mt_fecha ON mod05.mantenimientos USING btree (fecha);


--
-- Name: idx_pre_estado; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_pre_estado ON mod05.prestamos_equipos USING btree (estado);


--
-- Name: idx_pre_estudiante; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_pre_estudiante ON mod05.prestamos_equipos USING btree (estudiante);


--
-- Name: idx_prestamos_registrado_por; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_prestamos_registrado_por ON mod05.prestamos_equipos USING btree (registrado_por);


--
-- Name: idx_psico_estado; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_psico_estado ON mod05.atenciones_psicologia USING btree (estado_atencion);


--
-- Name: idx_psico_fecha; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_psico_fecha ON mod05.atenciones_psicologia USING btree (fecha_hora);


--
-- Name: idx_psico_persona; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_psico_persona ON mod05.atenciones_psicologia USING btree (persona_id);


--
-- Name: idx_psico_psicologo; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_psico_psicologo ON mod05.atenciones_psicologia USING btree (psicologo_id);


--
-- Name: idx_res_estado; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_res_estado ON mod05.reservas_equipos USING btree (estado);


--
-- Name: idx_res_solicitante; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_res_solicitante ON mod05.reservas_equipos USING btree (solicitante_cod);


--
-- Name: idx_reservas_resuelto_cod; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_reservas_resuelto_cod ON mod05.reservas_equipos USING btree (resuelto_cod);


--
-- Name: idx_salud_persona; Type: INDEX; Schema: mod05; Owner: -
--

CREATE INDEX idx_salud_persona ON mod05.datos_salud_persona USING btree (persona_id);


--
-- Name: idx_egresos_confirmado_por; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_egresos_confirmado_por ON mod06.egresos USING btree (confirmado_por);


--
-- Name: idx_egresos_fecha; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_egresos_fecha ON mod06.egresos USING btree (fecha_egreso);


--
-- Name: idx_expdet_evaluado_por; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expdet_evaluado_por ON mod06.expedientes_detalle USING btree (evaluado_por);


--
-- Name: idx_expdet_expediente; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expdet_expediente ON mod06.expedientes_detalle USING btree (expediente);


--
-- Name: idx_expdet_requisito; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expdet_requisito ON mod06.expedientes_detalle USING btree (requisito);


--
-- Name: idx_expedientes_carrera; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expedientes_carrera ON mod06.expedientes USING btree (carrera);


--
-- Name: idx_expedientes_estado; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expedientes_estado ON mod06.expedientes USING btree (estado_general);


--
-- Name: idx_expedientes_estudiante; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_expedientes_estudiante ON mod06.expedientes USING btree (estudiante);


--
-- Name: idx_reqcat_categoria; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_reqcat_categoria ON mod06.requisitos_catalogo USING btree (categoria);


--
-- Name: idx_reqcat_rol; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_reqcat_rol ON mod06.requisitos_catalogo USING btree (rol_autorizado);


--
-- Name: idx_seg_situacion; Type: INDEX; Schema: mod06; Owner: -
--

CREATE INDEX idx_seg_situacion ON mod06.seguimiento_egresados USING btree (situacion);


--
-- Name: uq_exp_vigente; Type: INDEX; Schema: mod06; Owner: -
--

CREATE UNIQUE INDEX uq_exp_vigente ON mod06.expedientes USING btree (estudiante, carrera) WHERE ((estado_general)::text <> 'Completo'::text);


--
-- Name: idx_encuestas_activas; Type: INDEX; Schema: mod07; Owner: -
--

CREATE INDEX idx_encuestas_activas ON mod07.encuestas USING btree (activa, semestre);


--
-- Name: idx_encuestas_curso; Type: INDEX; Schema: mod07; Owner: -
--

CREATE INDEX idx_encuestas_curso ON mod07.encuestas USING btree (curso);


--
-- Name: idx_encuestas_docente; Type: INDEX; Schema: mod07; Owner: -
--

CREATE INDEX idx_encuestas_docente ON mod07.encuestas USING btree (docente);


--
-- Name: idx_logs_acceso_fecha; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_logs_acceso_fecha ON mod08.logs_acceso USING btree (fecha_acceso DESC);


--
-- Name: idx_logs_acceso_identificador; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_logs_acceso_identificador ON mod08.logs_acceso USING btree (identificador);


--
-- Name: idx_logsa_usuario; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_logsa_usuario ON mod08.logs_acceso USING btree (usuario_id);


--
-- Name: idx_sesiones_expira; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_sesiones_expira ON mod08.sesiones USING btree (expira);


--
-- Name: idx_sesiones_usuario; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_sesiones_usuario ON mod08.sesiones USING btree (usuario_cod);


--
-- Name: idx_tokens_rec_usuario; Type: INDEX; Schema: mod08; Owner: -
--

CREATE INDEX idx_tokens_rec_usuario ON mod08.tokens_recuperacion USING btree (usuario_id);


--
-- Name: idx_avisos_remitente; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_avisos_remitente ON mod09.avisos USING btree (remitente_cod);


--
-- Name: idx_buzon; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_buzon ON mod09.avisos_destinatarios USING btree (destinatario_cod, leida);


--
-- Name: idx_conceptos_pago_tipo_pago; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_conceptos_pago_tipo_pago ON mod09.conceptos_pago USING btree (tipo_pago);


--
-- Name: idx_pagos_concepto; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_pagos_concepto ON mod09.pagos USING btree (concepto);


--
-- Name: idx_pagos_estudiante_sem; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_pagos_estudiante_sem ON mod09.pagos USING btree (estudiante, semestre, tipo_pago);


--
-- Name: idx_pagos_validado_cod; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_pagos_validado_cod ON mod09.pagos USING btree (validado_cod);


--
-- Name: idx_pagos_voucher_pend; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_pagos_voucher_pend ON mod09.pagos USING btree (voucher_estado);


--
-- Name: idx_tipos_tramite_concepto_pago; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tipos_tramite_concepto_pago ON mod09.tipos_tramite USING btree (concepto_pago);


--
-- Name: idx_tr_req_catalogo; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tr_req_catalogo ON mod09.tramite_requisitos USING btree (requisito_cat);


--
-- Name: idx_tramites_datos_gin; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_datos_gin ON mod09.tramites USING gin (datos jsonb_path_ops);


--
-- Name: idx_tramites_estado; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_estado ON mod09.tramites USING btree (estado);


--
-- Name: idx_tramites_estudiante; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_estudiante ON mod09.tramites USING btree (estudiante);


--
-- Name: idx_tramites_fecha_limite; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_fecha_limite ON mod09.tramites USING btree (fecha_limite);


--
-- Name: idx_tramites_semestre; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_semestre ON mod09.tramites USING btree (semestre);


--
-- Name: idx_tramites_tipo_tramite; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tramites_tipo_tramite ON mod09.tramites USING btree (tipo_tramite);


--
-- Name: idx_tt_categoria; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_tt_categoria ON mod09.tipos_tramite USING btree (categoria);


--
-- Name: idx_wdesp_estado; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wdesp_estado ON mod09.whatsapp_despachos USING btree (estado, creado) WHERE ((estado)::text = ANY (ARRAY[('pendiente'::character varying)::text, ('error'::character varying)::text]));


--
-- Name: idx_wdesp_plantilla; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wdesp_plantilla ON mod09.whatsapp_despachos USING btree (plantilla);


--
-- Name: idx_wdesp_tramite; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wdesp_tramite ON mod09.whatsapp_despachos USING btree (tramite);


--
-- Name: idx_wmsg_creado; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wmsg_creado ON mod09.whatsapp_mensajes USING btree (creado);


--
-- Name: idx_wmsg_registrado; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wmsg_registrado ON mod09.whatsapp_mensajes USING btree (registrado_id);


--
-- Name: idx_wmsg_telefono; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wmsg_telefono ON mod09.whatsapp_mensajes USING btree (telefono, creado DESC);


--
-- Name: idx_wmsg_tramite; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wmsg_tramite ON mod09.whatsapp_mensajes USING btree (tramite);


--
-- Name: idx_wreg_activo; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wreg_activo ON mod09.whatsapp_registrados USING btree (activo) WHERE activo;


--
-- Name: idx_wreg_persona; Type: INDEX; Schema: mod09; Owner: -
--

CREATE INDEX idx_wreg_persona ON mod09.whatsapp_registrados USING btree (persona_id);


--
-- Name: idx_prj_autor; Type: INDEX; Schema: mod10; Owner: -
--

CREATE INDEX idx_prj_autor ON mod10.proyectos USING btree (autor_cod);


--
-- Name: idx_prj_carrera; Type: INDEX; Schema: mod10; Owner: -
--

CREATE INDEX idx_prj_carrera ON mod10.proyectos USING btree (carrera);


--
-- Name: idx_prj_estado; Type: INDEX; Schema: mod10; Owner: -
--

CREATE INDEX idx_prj_estado ON mod10.proyectos USING btree (estado);


--
-- Name: idx_proyectos_aprobado_cod; Type: INDEX; Schema: mod10; Owner: -
--

CREATE INDEX idx_proyectos_aprobado_cod ON mod10.proyectos USING btree (aprobado_cod);


--
-- Name: idx_proyectos_semestre; Type: INDEX; Schema: mod10; Owner: -
--

CREATE INDEX idx_proyectos_semestre ON mod10.proyectos USING btree (semestre);


--
-- Name: idx_archivos_dueno; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_archivos_dueno ON public.archivos USING btree (entidad, registro, tipo_documento);


--
-- Name: idx_archivos_subido_cod; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_archivos_subido_cod ON public.archivos USING btree (subido_cod);


--
-- Name: idx_notif_destinatario; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notif_destinatario ON public.notificaciones USING btree (destinatario, leida);


--
-- Name: certificados_externos trg_certificados_externos_actualizado; Type: TRIGGER; Schema: academico; Owner: -
--

CREATE TRIGGER trg_certificados_externos_actualizado BEFORE UPDATE ON academico.certificados_externos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: cursos_externos trg_cursos_externos_actualizado; Type: TRIGGER; Schema: academico; Owner: -
--

CREATE TRIGGER trg_cursos_externos_actualizado BEFORE UPDATE ON academico.cursos_externos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: evaluaciones trg_evaluaciones_actualizado; Type: TRIGGER; Schema: academico; Owner: -
--

CREATE TRIGGER trg_evaluaciones_actualizado BEFORE UPDATE ON academico.evaluaciones FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: notas trg_notas_actualizado; Type: TRIGGER; Schema: academico; Owner: -
--

CREATE TRIGGER trg_notas_actualizado BEFORE UPDATE ON academico.notas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: silabos trg_silabos_actualizado; Type: TRIGGER; Schema: academico; Owner: -
--

CREATE TRIGGER trg_silabos_actualizado BEFORE UPDATE ON academico.silabos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: aulas trg_aulas_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_aulas_actualizado BEFORE UPDATE ON core.aulas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: carreras trg_carreras_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_carreras_actualizado BEFORE UPDATE ON core.carreras FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: ciclos trg_ciclos_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_ciclos_actualizado BEFORE UPDATE ON core.ciclos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: docentes trg_docentes_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_docentes_actualizado BEFORE UPDATE ON core.docentes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: estudiantes trg_estudiantes_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_estudiantes_actualizado BEFORE UPDATE ON core.estudiantes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: personas trg_personas_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_personas_actualizado BEFORE UPDATE ON core.personas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: practicantes trg_practicantes_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_practicantes_actualizado BEFORE UPDATE ON core.practicantes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: periodos_academicos trg_semestres_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_semestres_actualizado BEFORE UPDATE ON core.periodos_academicos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: turnos trg_turnos_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_turnos_actualizado BEFORE UPDATE ON core.turnos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: unidades_didacticas trg_unidades_didacticas_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_unidades_didacticas_actualizado BEFORE UPDATE ON core.unidades_didacticas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: usuarios trg_usuarios_actualizado; Type: TRIGGER; Schema: core; Owner: -
--

CREATE TRIGGER trg_usuarios_actualizado BEFORE UPDATE ON core.usuarios FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: carnes trg_carnes_actualizado; Type: TRIGGER; Schema: mod01; Owner: -
--

CREATE TRIGGER trg_carnes_actualizado BEFORE UPDATE ON mod01.carnes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: matricula_cursos trg_creditos_matricula; Type: TRIGGER; Schema: mod01; Owner: -
--

CREATE TRIGGER trg_creditos_matricula AFTER INSERT ON mod01.matricula_cursos FOR EACH ROW EXECUTE FUNCTION public.validar_creditos_matricula();


--
-- Name: matriculas trg_matriculas_actualizado; Type: TRIGGER; Schema: mod01; Owner: -
--

CREATE TRIGGER trg_matriculas_actualizado BEFORE UPDATE ON mod01.matriculas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: tipos_matricula trg_tipos_matricula_actualizado; Type: TRIGGER; Schema: mod01; Owner: -
--

CREATE TRIGGER trg_tipos_matricula_actualizado BEFORE UPDATE ON mod01.tipos_matricula FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: vacantes trg_vacantes_actualizado; Type: TRIGGER; Schema: mod01; Owner: -
--

CREATE TRIGGER trg_vacantes_actualizado BEFORE UPDATE ON mod01.vacantes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: asistencias trg_asis_modificado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_asis_modificado BEFORE UPDATE ON mod02.asistencias FOR EACH ROW EXECUTE FUNCTION core.set_modificado_en();


--
-- Name: asistencia_emergencia trg_asistencia_emergencia_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_asistencia_emergencia_actualizado BEFORE UPDATE ON mod02.asistencia_emergencia FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: asistencias_practicantes trg_asistencias_practicantes_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_asistencias_practicantes_actualizado BEFORE UPDATE ON mod02.asistencias_practicantes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: auto_asistencia_ventanas trg_auto_asistencia_ventanas_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_auto_asistencia_ventanas_actualizado BEFORE UPDATE ON mod02.auto_asistencia_ventanas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: configuracion trg_cfg_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_cfg_actualizado BEFORE UPDATE ON mod02.configuracion FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: clases_docente trg_clasedoc_coherencia; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_clasedoc_coherencia BEFORE INSERT OR UPDATE ON mod02.clases_docente FOR EACH ROW EXECUTE FUNCTION public.chk_clasedoc_coherencia();


--
-- Name: clases_docente trg_clasedoc_creada; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_clasedoc_creada BEFORE UPDATE ON mod02.clases_docente FOR EACH ROW WHEN ((old.creada_en IS DISTINCT FROM new.creada_en)) EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: justificaciones trg_jus_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_jus_actualizado BEFORE UPDATE ON mod02.justificaciones FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: justificaciones trg_jus_coherencia; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_jus_coherencia BEFORE INSERT OR UPDATE ON mod02.justificaciones FOR EACH ROW EXECUTE FUNCTION public.chk_jus_coherencia();


--
-- Name: justificaciones_practicantes trg_justificaciones_actualizado; Type: TRIGGER; Schema: mod02; Owner: -
--

CREATE TRIGGER trg_justificaciones_actualizado BEFORE UPDATE ON mod02.justificaciones_practicantes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: asignaciones trg_asig_actualizado; Type: TRIGGER; Schema: mod03; Owner: -
--

CREATE TRIGGER trg_asig_actualizado BEFORE UPDATE ON mod03.asignaciones FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: bienes trg_bienes_actualizado; Type: TRIGGER; Schema: mod03; Owner: -
--

CREATE TRIGGER trg_bienes_actualizado BEFORE UPDATE ON mod03.bienes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: inventarios trg_inv_actualizado; Type: TRIGGER; Schema: mod03; Owner: -
--

CREATE TRIGGER trg_inv_actualizado BEFORE UPDATE ON mod03.inventarios FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: movimientos_bien trg_mov_actualizado; Type: TRIGGER; Schema: mod03; Owner: -
--

CREATE TRIGGER trg_mov_actualizado BEFORE UPDATE ON mod03.movimientos_bien FOR EACH ROW EXECUTE FUNCTION core.set_actualizado_en();


--
-- Name: atenciones_topico trg_atent_rol; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_atent_rol BEFORE INSERT OR UPDATE ON mod05.atenciones_topico FOR EACH ROW EXECUTE FUNCTION public.chk_rol_atencion_topico();


--
-- Name: equipos trg_equipos_actualizado; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_equipos_actualizado BEFORE UPDATE ON mod05.equipos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: incidencias trg_incidencias_actualizado; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_incidencias_actualizado BEFORE UPDATE ON mod05.incidencias FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: mantenimientos trg_mantenimientos_actualizado; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_mantenimientos_actualizado BEFORE UPDATE ON mod05.mantenimientos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: prestamos_equipos trg_prestamos_equipos_actualizado; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_prestamos_equipos_actualizado BEFORE UPDATE ON mod05.prestamos_equipos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: atenciones_psicologia trg_psico_rol; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_psico_rol BEFORE INSERT OR UPDATE ON mod05.atenciones_psicologia FOR EACH ROW EXECUTE FUNCTION public.chk_rol_atencion_psico();


--
-- Name: reservas_equipos trg_reservas_equipos_actualizado; Type: TRIGGER; Schema: mod05; Owner: -
--

CREATE TRIGGER trg_reservas_equipos_actualizado BEFORE UPDATE ON mod05.reservas_equipos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: expedientes_detalle trg_expdet_estado; Type: TRIGGER; Schema: mod06; Owner: -
--

CREATE TRIGGER trg_expdet_estado AFTER INSERT OR DELETE OR UPDATE OF estado, expediente ON mod06.expedientes_detalle FOR EACH ROW EXECUTE FUNCTION public.expdet_sincroniza_estado();


--
-- Name: expedientes trg_expedientes_actualizado; Type: TRIGGER; Schema: mod06; Owner: -
--

CREATE TRIGGER trg_expedientes_actualizado BEFORE UPDATE ON mod06.expedientes FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: requisitos_catalogo trg_reqcat_rol_valido; Type: TRIGGER; Schema: mod06; Owner: -
--

CREATE TRIGGER trg_reqcat_rol_valido BEFORE INSERT OR UPDATE OF rol_autorizado ON mod06.requisitos_catalogo FOR EACH ROW EXECUTE FUNCTION public.reqcat_rol_valido();


--
-- Name: encuestas trg_encuestas_actualizado; Type: TRIGGER; Schema: mod07; Owner: -
--

CREATE TRIGGER trg_encuestas_actualizado BEFORE UPDATE ON mod07.encuestas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: encuestas_respuestas trg_encuestas_respuestas_actualizado; Type: TRIGGER; Schema: mod07; Owner: -
--

CREATE TRIGGER trg_encuestas_respuestas_actualizado BEFORE UPDATE ON mod07.encuestas_respuestas FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: avisos trg_avisos_actualizado; Type: TRIGGER; Schema: mod09; Owner: -
--

CREATE TRIGGER trg_avisos_actualizado BEFORE UPDATE ON mod09.avisos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: conceptos_pago trg_conceptos_pago_actualizado; Type: TRIGGER; Schema: mod09; Owner: -
--

CREATE TRIGGER trg_conceptos_pago_actualizado BEFORE UPDATE ON mod09.conceptos_pago FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: pagos trg_pagos_actualizado; Type: TRIGGER; Schema: mod09; Owner: -
--

CREATE TRIGGER trg_pagos_actualizado BEFORE UPDATE ON mod09.pagos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: tramites trg_tramites_actualizado; Type: TRIGGER; Schema: mod09; Owner: -
--

CREATE TRIGGER trg_tramites_actualizado BEFORE UPDATE ON mod09.tramites FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: proyectos trg_proyectos_actualizado; Type: TRIGGER; Schema: mod10; Owner: -
--

CREATE TRIGGER trg_proyectos_actualizado BEFORE UPDATE ON mod10.proyectos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: archivos trg_archivos_actualizado; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_archivos_actualizado BEFORE UPDATE ON public.archivos FOR EACH ROW EXECUTE FUNCTION core.set_actualizado();


--
-- Name: certificados_externos fk_cert_curso; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.certificados_externos
    ADD CONSTRAINT fk_cert_curso FOREIGN KEY (curso) REFERENCES academico.cursos_externos(codigo);


--
-- Name: certificados_externos fk_cert_estudiante; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.certificados_externos
    ADD CONSTRAINT fk_cert_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: evaluaciones fk_eval_creador; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.evaluaciones
    ADD CONSTRAINT fk_eval_creador FOREIGN KEY (creado_por_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: evaluaciones fk_evaluaciones_semestre; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.evaluaciones
    ADD CONSTRAINT fk_evaluaciones_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: evaluaciones fk_evaluaciones_unidad; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.evaluaciones
    ADD CONSTRAINT fk_evaluaciones_unidad FOREIGN KEY (unidad) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: notas fk_notas_estudiante; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.notas
    ADD CONSTRAINT fk_notas_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: notas fk_notas_semestre; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.notas
    ADD CONSTRAINT fk_notas_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: notas fk_notas_unidad; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.notas
    ADD CONSTRAINT fk_notas_unidad FOREIGN KEY (unidad) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: silabos fk_silabos_curso; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.silabos
    ADD CONSTRAINT fk_silabos_curso FOREIGN KEY (curso) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: silabos fk_silabos_semestre; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.silabos
    ADD CONSTRAINT fk_silabos_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: silabos fk_silabos_subidor; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.silabos
    ADD CONSTRAINT fk_silabos_subidor FOREIGN KEY (subido_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: unidades_prerequisitos fk_up_prereq; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.unidades_prerequisitos
    ADD CONSTRAINT fk_up_prereq FOREIGN KEY (prerequisito) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: unidades_prerequisitos fk_up_unidad; Type: FK CONSTRAINT; Schema: academico; Owner: -
--

ALTER TABLE ONLY academico.unidades_prerequisitos
    ADD CONSTRAINT fk_up_unidad FOREIGN KEY (unidad) REFERENCES core.unidades_didacticas(codigo) ON DELETE CASCADE;


--
-- Name: administrativos administrativos_persona_id_fkey; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.administrativos
    ADD CONSTRAINT administrativos_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES core.personas(id) ON DELETE CASCADE;


--
-- Name: auditoria_logs fk_audit_usuario; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.auditoria_logs
    ADD CONSTRAINT fk_audit_usuario FOREIGN KEY (usuario_id) REFERENCES core.usuarios(id) ON DELETE SET NULL;


--
-- Name: docentes fk_doc_carrera; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT fk_doc_carrera FOREIGN KEY (carrera_principal_id) REFERENCES core.carreras(id) ON DELETE SET NULL;


--
-- Name: docentes fk_doc_usuario; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT fk_doc_usuario FOREIGN KEY (usuario_cod) REFERENCES core.usuarios(codigo_institucional) ON UPDATE CASCADE;


--
-- Name: docentes fk_docentes_persona; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT fk_docentes_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: docentes fk_docentes_usuario; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.docentes
    ADD CONSTRAINT fk_docentes_usuario FOREIGN KEY (usuario_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: estudiantes fk_est_periodo_ingreso; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.estudiantes
    ADD CONSTRAINT fk_est_periodo_ingreso FOREIGN KEY (periodo_ingreso_id) REFERENCES core.periodos_academicos(id) ON DELETE RESTRICT;


--
-- Name: estudiantes fk_estudiantes_persona; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.estudiantes
    ADD CONSTRAINT fk_estudiantes_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: practicantes fk_prac_supervisor; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.practicantes
    ADD CONSTRAINT fk_prac_supervisor FOREIGN KEY (supervisor_cod) REFERENCES core.usuarios(codigo_institucional) ON UPDATE CASCADE;


--
-- Name: practicantes fk_practicantes_persona; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.practicantes
    ADD CONSTRAINT fk_practicantes_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: practicantes fk_practicantes_supervisor; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.practicantes
    ADD CONSTRAINT fk_practicantes_supervisor FOREIGN KEY (supervisor_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: unidades_didacticas fk_ud_carrera; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.unidades_didacticas
    ADD CONSTRAINT fk_ud_carrera FOREIGN KEY (carrera_id) REFERENCES core.carreras(id) ON DELETE RESTRICT;


--
-- Name: unidades_didacticas fk_ud_ciclo; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.unidades_didacticas
    ADD CONSTRAINT fk_ud_ciclo FOREIGN KEY (ciclo) REFERENCES core.ciclos(codigo);


--
-- Name: usuarios fk_usuarios_persona; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuarios
    ADD CONSTRAINT fk_usuarios_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: usuario_roles usuario_roles_rol_id_fkey; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuario_roles
    ADD CONSTRAINT usuario_roles_rol_id_fkey FOREIGN KEY (rol_id) REFERENCES core.roles(id) ON DELETE CASCADE;


--
-- Name: usuario_roles usuario_roles_usuario_id_fkey; Type: FK CONSTRAINT; Schema: core; Owner: -
--

ALTER TABLE ONLY core.usuario_roles
    ADD CONSTRAINT usuario_roles_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES core.usuarios(id) ON DELETE CASCADE;


--
-- Name: carnes fk_carnes_estudiante; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.carnes
    ADD CONSTRAINT fk_carnes_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: carnes fk_carnes_semestre; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.carnes
    ADD CONSTRAINT fk_carnes_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: carnes fk_carnes_tramite; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.carnes
    ADD CONSTRAINT fk_carnes_tramite FOREIGN KEY (tramite) REFERENCES mod09.tramites(codigo);


--
-- Name: matriculas fk_mat_carrera; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_carrera FOREIGN KEY (carrera) REFERENCES core.carreras(codigo);


--
-- Name: matriculas fk_mat_ciclo; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_ciclo FOREIGN KEY (ciclo) REFERENCES core.ciclos(codigo);


--
-- Name: matriculas fk_mat_conformidad; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_conformidad FOREIGN KEY (conformidad_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: matriculas fk_mat_estudiante; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: matriculas fk_mat_semestre; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: matriculas fk_mat_tipo; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_tipo FOREIGN KEY (tipo) REFERENCES mod01.tipos_matricula(codigo);


--
-- Name: matriculas fk_mat_turno; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matriculas
    ADD CONSTRAINT fk_mat_turno FOREIGN KEY (turno) REFERENCES core.turnos(codigo);


--
-- Name: matricula_cursos fk_mc_matricula; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matricula_cursos
    ADD CONSTRAINT fk_mc_matricula FOREIGN KEY (matricula) REFERENCES mod01.matriculas(codigo) ON DELETE CASCADE;


--
-- Name: matricula_cursos fk_mc_unidad; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.matricula_cursos
    ADD CONSTRAINT fk_mc_unidad FOREIGN KEY (unidad) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: vacantes fk_vacantes_carrera; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.vacantes
    ADD CONSTRAINT fk_vacantes_carrera FOREIGN KEY (carrera) REFERENCES core.carreras(codigo);


--
-- Name: vacantes fk_vacantes_semestre; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.vacantes
    ADD CONSTRAINT fk_vacantes_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: vacantes fk_vacantes_turno; Type: FK CONSTRAINT; Schema: mod01; Owner: -
--

ALTER TABLE ONLY mod01.vacantes
    ADD CONSTRAINT fk_vacantes_turno FOREIGN KEY (turno) REFERENCES core.turnos(codigo);


--
-- Name: asistencia_emergencia fk_aem_practicante; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencia_emergencia
    ADD CONSTRAINT fk_aem_practicante FOREIGN KEY (practicante) REFERENCES core.practicantes(codigo);


--
-- Name: asistencia_emergencia fk_aem_validador; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencia_emergencia
    ADD CONSTRAINT fk_aem_validador FOREIGN KEY (validado_por) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: asistencias fk_asis_est; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias
    ADD CONSTRAINT fk_asis_est FOREIGN KEY (estudiante_id) REFERENCES core.estudiantes(id) ON DELETE CASCADE;


--
-- Name: asistencias fk_asis_regpor; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias
    ADD CONSTRAINT fk_asis_regpor FOREIGN KEY (registrado_por_usuario_id) REFERENCES core.usuarios(id);


--
-- Name: asistencias fk_asis_sesion; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias
    ADD CONSTRAINT fk_asis_sesion FOREIGN KEY (sesion_clase_id) REFERENCES mod02.sesiones_clase(id) ON DELETE CASCADE;


--
-- Name: asistencias_practicantes fk_asp_practicante; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.asistencias_practicantes
    ADD CONSTRAINT fk_asp_practicante FOREIGN KEY (practicante) REFERENCES core.practicantes(codigo);


--
-- Name: clases_docente fk_clasedoc_aula; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT fk_clasedoc_aula FOREIGN KEY (aula_id) REFERENCES core.aulas(id);


--
-- Name: clases_docente fk_clasedoc_carrera; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT fk_clasedoc_carrera FOREIGN KEY (carrera_id) REFERENCES core.carreras(id);


--
-- Name: clases_docente fk_clasedoc_docente; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT fk_clasedoc_docente FOREIGN KEY (docente_id) REFERENCES core.docentes(id);


--
-- Name: clases_docente fk_clasedoc_periodo; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT fk_clasedoc_periodo FOREIGN KEY (periodo_id) REFERENCES core.periodos_academicos(id);


--
-- Name: clases_docente fk_clasedoc_ud; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clases_docente
    ADD CONSTRAINT fk_clasedoc_ud FOREIGN KEY (unidad_didactica_id) REFERENCES core.unidades_didacticas(id);


--
-- Name: clase_horarios fk_clhor_aula; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clase_horarios
    ADD CONSTRAINT fk_clhor_aula FOREIGN KEY (aula_id) REFERENCES core.aulas(id);


--
-- Name: clase_horarios fk_clhor_clase; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.clase_horarios
    ADD CONSTRAINT fk_clhor_clase FOREIGN KEY (clase_docente_id) REFERENCES mod02.clases_docente(id) ON DELETE CASCADE;


--
-- Name: justificaciones fk_jus_asistencia; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones
    ADD CONSTRAINT fk_jus_asistencia FOREIGN KEY (asistencia_id) REFERENCES mod02.asistencias(id) ON DELETE CASCADE;


--
-- Name: justificaciones fk_jus_docente; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones
    ADD CONSTRAINT fk_jus_docente FOREIGN KEY (revisado_por_docente_id) REFERENCES core.docentes(id);


--
-- Name: justificaciones fk_jus_estudiante; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones
    ADD CONSTRAINT fk_jus_estudiante FOREIGN KEY (estudiante_id) REFERENCES core.estudiantes(id) ON DELETE CASCADE;


--
-- Name: justificaciones_practicantes fk_jus_practicante; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones_practicantes
    ADD CONSTRAINT fk_jus_practicante FOREIGN KEY (practicante) REFERENCES core.practicantes(codigo);


--
-- Name: justificaciones_practicantes fk_jus_revisor; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.justificaciones_practicantes
    ADD CONSTRAINT fk_jus_revisor FOREIGN KEY (revisado_por) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: sesiones_clase fk_ses_aula; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT fk_ses_aula FOREIGN KEY (aula_id) REFERENCES core.aulas(id);


--
-- Name: sesiones_clase fk_ses_clase; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT fk_ses_clase FOREIGN KEY (clase_docente_id) REFERENCES mod02.clases_docente(id) ON DELETE CASCADE;


--
-- Name: sesiones_clase fk_ses_docente; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT fk_ses_docente FOREIGN KEY (docente_id) REFERENCES core.docentes(id);


--
-- Name: sesiones_clase fk_ses_periodo; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT fk_ses_periodo FOREIGN KEY (periodo_id) REFERENCES core.periodos_academicos(id);


--
-- Name: sesiones_clase fk_ses_ud; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.sesiones_clase
    ADD CONSTRAINT fk_ses_ud FOREIGN KEY (unidad_didactica_id) REFERENCES core.unidades_didacticas(id);


--
-- Name: auto_asistencia_ventanas fk_ventanas_creador; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.auto_asistencia_ventanas
    ADD CONSTRAINT fk_ventanas_creador FOREIGN KEY (creado_por_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: auto_asistencia_ventanas fk_ventanas_turno; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.auto_asistencia_ventanas
    ADD CONSTRAINT fk_ventanas_turno FOREIGN KEY (turno) REFERENCES core.turnos(codigo);


--
-- Name: auto_asistencia_ventanas fk_ventanas_unidad; Type: FK CONSTRAINT; Schema: mod02; Owner: -
--

ALTER TABLE ONLY mod02.auto_asistencia_ventanas
    ADD CONSTRAINT fk_ventanas_unidad FOREIGN KEY (unidad) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: ambientes fk_amb_especialidad; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.ambientes
    ADD CONSTRAINT fk_amb_especialidad FOREIGN KEY (id_especialidad) REFERENCES mod03.especialidades(id_especialidad);


--
-- Name: asignaciones fk_asig_ambiente; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.asignaciones
    ADD CONSTRAINT fk_asig_ambiente FOREIGN KEY (id_ambiente) REFERENCES mod03.ambientes(id_ambiente);


--
-- Name: asignaciones fk_asig_bien; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.asignaciones
    ADD CONSTRAINT fk_asig_bien FOREIGN KEY (id_bien) REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE;


--
-- Name: asignaciones fk_asig_responsable; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.asignaciones
    ADD CONSTRAINT fk_asig_responsable FOREIGN KEY (responsable) REFERENCES core.usuarios(id);


--
-- Name: especialidades fk_esp_carrera; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.especialidades
    ADD CONSTRAINT fk_esp_carrera FOREIGN KEY (carrera_id) REFERENCES core.carreras(id) ON DELETE RESTRICT;


--
-- Name: especialidades fk_esp_jefe; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.especialidades
    ADD CONSTRAINT fk_esp_jefe FOREIGN KEY (jefe_persona_id) REFERENCES core.personas(id) ON DELETE RESTRICT;


--
-- Name: inventarios fk_inv_bien; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.inventarios
    ADD CONSTRAINT fk_inv_bien FOREIGN KEY (id_bien) REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE;


--
-- Name: jefaturas fk_jef_esp; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.jefaturas
    ADD CONSTRAINT fk_jef_esp FOREIGN KEY (id_especialidad) REFERENCES mod03.especialidades(id_especialidad) ON DELETE CASCADE;


--
-- Name: jefaturas fk_jef_jefe; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.jefaturas
    ADD CONSTRAINT fk_jef_jefe FOREIGN KEY (jefe_persona_id) REFERENCES core.personas(id) ON DELETE RESTRICT;


--
-- Name: movimientos_bien fk_mov_bien; Type: FK CONSTRAINT; Schema: mod03; Owner: -
--

ALTER TABLE ONLY mod03.movimientos_bien
    ADD CONSTRAINT fk_mov_bien FOREIGN KEY (id_bien) REFERENCES mod03.bienes(id_bien) ON DELETE CASCADE;


--
-- Name: atenciones_topico fk_atent_atendido; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_topico
    ADD CONSTRAINT fk_atent_atendido FOREIGN KEY (atendido_por_id) REFERENCES core.usuarios(id);


--
-- Name: atenciones_topico fk_atent_persona; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_topico
    ADD CONSTRAINT fk_atent_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: equipos fk_eq_aula; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.equipos
    ADD CONSTRAINT fk_eq_aula FOREIGN KEY (laboratorio) REFERENCES core.aulas(codigo) ON UPDATE CASCADE;


--
-- Name: equipos fk_eq_tipo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.equipos
    ADD CONSTRAINT fk_eq_tipo FOREIGN KEY (tipo_equipo) REFERENCES mod05.tipos_equipo(codigo);


--
-- Name: incidencias fk_inc_asigna; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.incidencias
    ADD CONSTRAINT fk_inc_asigna FOREIGN KEY (asignado_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: incidencias fk_inc_aula; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.incidencias
    ADD CONSTRAINT fk_inc_aula FOREIGN KEY (laboratorio) REFERENCES core.aulas(codigo) ON UPDATE CASCADE;


--
-- Name: incidencias fk_inc_equipo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.incidencias
    ADD CONSTRAINT fk_inc_equipo FOREIGN KEY (equipo) REFERENCES mod05.equipos(codigo);


--
-- Name: incidencias fk_inc_reporta; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.incidencias
    ADD CONSTRAINT fk_inc_reporta FOREIGN KEY (reportado_cod) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: mantenimientos fk_mt_equipo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.mantenimientos
    ADD CONSTRAINT fk_mt_equipo FOREIGN KEY (equipo) REFERENCES mod05.equipos(codigo);


--
-- Name: mantenimientos fk_mt_realizado; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.mantenimientos
    ADD CONSTRAINT fk_mt_realizado FOREIGN KEY (realizado_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: prestamos_equipos fk_pre_equipo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.prestamos_equipos
    ADD CONSTRAINT fk_pre_equipo FOREIGN KEY (equipo) REFERENCES mod05.equipos(codigo);


--
-- Name: prestamos_equipos fk_pre_estudiante; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.prestamos_equipos
    ADD CONSTRAINT fk_pre_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: prestamos_equipos fk_pre_registrador; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.prestamos_equipos
    ADD CONSTRAINT fk_pre_registrador FOREIGN KEY (registrado_por) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: atenciones_psicologia fk_psico_persona; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_psicologia
    ADD CONSTRAINT fk_psico_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id);


--
-- Name: atenciones_psicologia fk_psico_psicologo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.atenciones_psicologia
    ADD CONSTRAINT fk_psico_psicologo FOREIGN KEY (psicologo_id) REFERENCES core.usuarios(id);


--
-- Name: reservas_equipos fk_res_equipo; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.reservas_equipos
    ADD CONSTRAINT fk_res_equipo FOREIGN KEY (equipo) REFERENCES mod05.equipos(codigo);


--
-- Name: reservas_equipos fk_res_resuelve; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.reservas_equipos
    ADD CONSTRAINT fk_res_resuelve FOREIGN KEY (resuelto_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: reservas_equipos fk_res_solicitante; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.reservas_equipos
    ADD CONSTRAINT fk_res_solicitante FOREIGN KEY (solicitante_cod) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: datos_salud_persona fk_salud_persona; Type: FK CONSTRAINT; Schema: mod05; Owner: -
--

ALTER TABLE ONLY mod05.datos_salud_persona
    ADD CONSTRAINT fk_salud_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id) ON DELETE CASCADE;


--
-- Name: egresos fk_egreso_carrera; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.egresos
    ADD CONSTRAINT fk_egreso_carrera FOREIGN KEY (carrera) REFERENCES core.carreras(codigo);


--
-- Name: egresos fk_egreso_estudiante; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.egresos
    ADD CONSTRAINT fk_egreso_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: egresos fk_egreso_secretaria; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.egresos
    ADD CONSTRAINT fk_egreso_secretaria FOREIGN KEY (confirmado_por) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: expedientes fk_exp_carrera; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes
    ADD CONSTRAINT fk_exp_carrera FOREIGN KEY (carrera) REFERENCES core.carreras(codigo);


--
-- Name: expedientes fk_exp_estudiante; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes
    ADD CONSTRAINT fk_exp_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: expedientes_detalle fk_expdet_evaluador; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes_detalle
    ADD CONSTRAINT fk_expdet_evaluador FOREIGN KEY (evaluado_por) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: expedientes_detalle fk_expdet_expediente; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes_detalle
    ADD CONSTRAINT fk_expdet_expediente FOREIGN KEY (expediente) REFERENCES mod06.expedientes(codigo) ON DELETE CASCADE;


--
-- Name: expedientes_detalle fk_expdet_requisito; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.expedientes_detalle
    ADD CONSTRAINT fk_expdet_requisito FOREIGN KEY (requisito) REFERENCES mod06.requisitos_catalogo(codigo);


--
-- Name: seguimiento_egresados fk_seg_egreso; Type: FK CONSTRAINT; Schema: mod06; Owner: -
--

ALTER TABLE ONLY mod06.seguimiento_egresados
    ADD CONSTRAINT fk_seg_egreso FOREIGN KEY (egreso) REFERENCES mod06.egresos(codigo) ON DELETE CASCADE;


--
-- Name: encuestas fk_encuestas_curso; Type: FK CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas
    ADD CONSTRAINT fk_encuestas_curso FOREIGN KEY (curso) REFERENCES core.unidades_didacticas(codigo);


--
-- Name: encuestas fk_encuestas_docente; Type: FK CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas
    ADD CONSTRAINT fk_encuestas_docente FOREIGN KEY (docente) REFERENCES core.docentes(codigo);


--
-- Name: encuestas fk_encuestas_semestre; Type: FK CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas
    ADD CONSTRAINT fk_encuestas_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: encuestas_respuestas fk_respuestas_encuesta; Type: FK CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas_respuestas
    ADD CONSTRAINT fk_respuestas_encuesta FOREIGN KEY (encuesta) REFERENCES mod07.encuestas(codigo) ON DELETE CASCADE;


--
-- Name: encuestas_respuestas fk_respuestas_estudiante; Type: FK CONSTRAINT; Schema: mod07; Owner: -
--

ALTER TABLE ONLY mod07.encuestas_respuestas
    ADD CONSTRAINT fk_respuestas_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: sesiones fk_sesiones_usuario; Type: FK CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.sesiones
    ADD CONSTRAINT fk_sesiones_usuario FOREIGN KEY (usuario_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE CASCADE;


--
-- Name: logs_acceso logs_acceso_usuario_id_fkey; Type: FK CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.logs_acceso
    ADD CONSTRAINT logs_acceso_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES core.usuarios(id) ON DELETE SET NULL;


--
-- Name: tokens_recuperacion tokens_recuperacion_usuario_id_fkey; Type: FK CONSTRAINT; Schema: mod08; Owner: -
--

ALTER TABLE ONLY mod08.tokens_recuperacion
    ADD CONSTRAINT tokens_recuperacion_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES core.usuarios(id) ON DELETE CASCADE;


--
-- Name: avisos_destinatarios fk_ad_aviso; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.avisos_destinatarios
    ADD CONSTRAINT fk_ad_aviso FOREIGN KEY (aviso) REFERENCES mod09.avisos(codigo) ON DELETE CASCADE;


--
-- Name: avisos_destinatarios fk_ad_destinatario; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.avisos_destinatarios
    ADD CONSTRAINT fk_ad_destinatario FOREIGN KEY (destinatario_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE CASCADE;


--
-- Name: avisos fk_avisos_remitente; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.avisos
    ADD CONSTRAINT fk_avisos_remitente FOREIGN KEY (remitente_cod) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: conceptos_pago fk_conceptos_tipopago; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.conceptos_pago
    ADD CONSTRAINT fk_conceptos_tipopago FOREIGN KEY (tipo_pago) REFERENCES mod09.tipos_pago(codigo);


--
-- Name: pagos fk_pagos_concepto; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT fk_pagos_concepto FOREIGN KEY (concepto) REFERENCES mod09.conceptos_pago(codigo);


--
-- Name: pagos fk_pagos_estudiante; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT fk_pagos_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: pagos fk_pagos_semestre; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT fk_pagos_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: pagos fk_pagos_tipopago; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT fk_pagos_tipopago FOREIGN KEY (tipo_pago) REFERENCES mod09.tipos_pago(codigo);


--
-- Name: pagos fk_pagos_validador; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.pagos
    ADD CONSTRAINT fk_pagos_validador FOREIGN KEY (validado_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: requisitos_tipos_tramite fk_rtt_tipotramite; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.requisitos_tipos_tramite
    ADD CONSTRAINT fk_rtt_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES mod09.tipos_tramite(codigo) ON DELETE CASCADE;


--
-- Name: tramite_requisitos fk_tr_req_catalogo; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramite_requisitos
    ADD CONSTRAINT fk_tr_req_catalogo FOREIGN KEY (requisito_cat, orden_cat) REFERENCES mod09.requisitos_tipos_tramite(tipo_tramite, orden);


--
-- Name: tramites fk_tramites_estudiante; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramites
    ADD CONSTRAINT fk_tramites_estudiante FOREIGN KEY (estudiante) REFERENCES core.estudiantes(codigo_estudiante);


--
-- Name: tramite_requisitos fk_tramites_req; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramite_requisitos
    ADD CONSTRAINT fk_tramites_req FOREIGN KEY (tramite) REFERENCES mod09.tramites(codigo) ON DELETE CASCADE;


--
-- Name: tramites fk_tramites_semestre; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramites
    ADD CONSTRAINT fk_tramites_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: tramites fk_tramites_tipotramite; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tramites
    ADD CONSTRAINT fk_tramites_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES mod09.tipos_tramite(codigo);


--
-- Name: tipos_tramite fk_tt_concepto_pago; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.tipos_tramite
    ADD CONSTRAINT fk_tt_concepto_pago FOREIGN KEY (concepto_pago) REFERENCES mod09.conceptos_pago(codigo);


--
-- Name: whatsapp_despachos fk_wdesp_plantilla; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_despachos
    ADD CONSTRAINT fk_wdesp_plantilla FOREIGN KEY (plantilla) REFERENCES mod09.whatsapp_plantillas(codigo);


--
-- Name: whatsapp_despachos fk_wdesp_tramite; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_despachos
    ADD CONSTRAINT fk_wdesp_tramite FOREIGN KEY (tramite) REFERENCES mod09.tramites(codigo) ON DELETE SET NULL;


--
-- Name: whatsapp_mensajes fk_wmsg_registrado; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_mensajes
    ADD CONSTRAINT fk_wmsg_registrado FOREIGN KEY (registrado_id) REFERENCES mod09.whatsapp_registrados(id) ON DELETE SET NULL;


--
-- Name: whatsapp_mensajes fk_wmsg_tramite; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_mensajes
    ADD CONSTRAINT fk_wmsg_tramite FOREIGN KEY (tramite) REFERENCES mod09.tramites(codigo) ON DELETE SET NULL;


--
-- Name: whatsapp_registrados fk_wreg_persona; Type: FK CONSTRAINT; Schema: mod09; Owner: -
--

ALTER TABLE ONLY mod09.whatsapp_registrados
    ADD CONSTRAINT fk_wreg_persona FOREIGN KEY (persona_id) REFERENCES core.personas(id) ON DELETE CASCADE;


--
-- Name: proyectos_categorias fk_pc_proyecto; Type: FK CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos_categorias
    ADD CONSTRAINT fk_pc_proyecto FOREIGN KEY (proyecto) REFERENCES mod10.proyectos(codigo) ON DELETE CASCADE;


--
-- Name: proyectos fk_prj_aprueba; Type: FK CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos
    ADD CONSTRAINT fk_prj_aprueba FOREIGN KEY (aprobado_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- Name: proyectos fk_prj_autor; Type: FK CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos
    ADD CONSTRAINT fk_prj_autor FOREIGN KEY (autor_cod) REFERENCES core.usuarios(codigo_institucional);


--
-- Name: proyectos fk_prj_carrera; Type: FK CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos
    ADD CONSTRAINT fk_prj_carrera FOREIGN KEY (carrera) REFERENCES core.carreras(codigo);


--
-- Name: proyectos fk_prj_semestre; Type: FK CONSTRAINT; Schema: mod10; Owner: -
--

ALTER TABLE ONLY mod10.proyectos
    ADD CONSTRAINT fk_prj_semestre FOREIGN KEY (semestre) REFERENCES core.periodos_academicos(codigo);


--
-- Name: archivos fk_arch_subido; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.archivos
    ADD CONSTRAINT fk_arch_subido FOREIGN KEY (subido_cod) REFERENCES core.usuarios(codigo_institucional) ON UPDATE CASCADE;


--
-- Name: archivos fk_arch_subidor; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.archivos
    ADD CONSTRAINT fk_arch_subidor FOREIGN KEY (subido_cod) REFERENCES core.usuarios(codigo_institucional) ON DELETE SET NULL;


--
-- PostgreSQL database dump complete
--


