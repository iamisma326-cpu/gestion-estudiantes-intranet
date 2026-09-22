--
-- PostgreSQL database dump
--

\restrict bIS4wkviqF7D5Rf8XhbMOIsmDIKIeApzJSPu81bxTLMGRtIcXEkygeUQtNnrglp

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

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: matriculas; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.matriculas (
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
    estado_vigente character varying(20) GENERATED ALWAYS AS (
CASE
    WHEN ((estado)::text = 'Anulada'::text) THEN NULL::character varying
    ELSE estado
END) STORED,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_mat_condicion CHECK (((condicion)::text = ANY ((ARRAY['Ingresante'::character varying, 'Promovido'::character varying, 'Promovido con curso a cargo'::character varying, 'Repitente'::character varying, 'Reingresante'::character varying, 'Traslado'::character varying])::text[]))),
    CONSTRAINT chk_mat_estado CHECK (((estado)::text = ANY ((ARRAY['En trámite'::character varying, 'Matriculado'::character varying, 'Reservada'::character varying, 'Anulada'::character varying])::text[])))
);


ALTER TABLE public.matriculas OWNER TO postgres;

--
-- Name: tramites; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.tramites (
    codigo character varying(20) NOT NULL,
    tipo_tramite character varying(10) NOT NULL,
    estudiante character varying(20) NOT NULL,
    semestre character varying(10) NOT NULL,
    fecha_solicitud date NOT NULL,
    estado character varying(30) DEFAULT 'Pendiente'::character varying NOT NULL,
    datos json,
    resolucion character varying(500),
    fecha_resolucion date,
    creado timestamp with time zone DEFAULT now() NOT NULL,
    actualizado timestamp with time zone DEFAULT now() NOT NULL,
    fecha_limite date,
    CONSTRAINT chk_tramites_estado CHECK (((estado)::text = ANY ((ARRAY['Pendiente'::character varying, 'En proceso'::character varying, 'Aprobado'::character varying, 'Rechazado'::character varying, 'Listo para recojo'::character varying])::text[])))
);


ALTER TABLE public.tramites OWNER TO postgres;

--
-- Data for Name: matriculas; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.matriculas (codigo, semestre, estudiante, carrera, ciclo, turno, tipo, condicion, estado, etapa, voucher_ok, foto_ok, fecha_conformidad, conformidad_cod, fecha, observaciones_cursos, turno_origen, creado, actualizado) FROM stdin;
MAT-2026I-001	2026-I	E0001	CEI	C1	M	TM1	Ingresante	Matriculado	Matriculado	t	t	2026-03-11	U002	2026-03-11		\N	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05
MAT-2026I-002	2026-I	E0002	CON	C1	N	TM1	Ingresante	Matriculado	Matriculado	t	t	2026-03-12	U002	2026-03-12		\N	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05
MAT-2026I-003	2026-I	E0003	CEI	C1	M	TM1	Ingresante	Matriculado	Matriculado	t	t	2026-03-13	U002	2026-03-13		N	2026-09-12 09:07:26-05	2026-09-12 09:07:30-05
MAT-2026I-004	2026-I	E0004	CEI	C1	M	TM1	Ingresante	Matriculado	Matriculado	t	t	2026-09-12	U002	2026-09-12		\N	2026-09-12 09:07:30-05	2026-09-12 09:07:30-05
MAT-DEMO-EGR	2026-I	E0006	CEI	C3	N	TM1	Promovido	Matriculado	Matriculado	t	t	\N	\N	2026-09-12	\N	\N	2026-09-12 09:07:28-05	2026-09-12 09:07:28-05
MAT-E2E	2026-I	E0012	CON	C1	M	TM1	Ingresante	Matriculado	Matriculado	t	t	\N	\N	2026-09-12	\N	\N	2026-09-12 09:07:34-05	2026-09-12 09:07:34-05
\.


--
-- Data for Name: tramites; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.tramites (codigo, tipo_tramite, estudiante, semestre, fecha_solicitud, estado, datos, resolucion, fecha_resolucion, creado, actualizado, fecha_limite) FROM stdin;
T0001	TT01	E0001	2026-I	2026-03-20	Listo para recojo	{"tipoEmision":"Nueva"}	Carné emitido. Recojar en Secretaría con DNI.	2026-03-22	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05	\N
T0002	TT03	E0002	2026-I	2026-03-25	Aprobado	{"detalle":"Para trámite de transporte"}	Constancia generada.	2026-03-26	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05	\N
T0003	TT02	E0003	2026-I	2026-04-02	Aprobado	{"turnoActual":"N","turnoDeseado":"M","carrera":"CEI","ciclo":"C1"}	\N	2026-09-12	2026-09-12 09:07:26-05	2026-09-12 09:07:30-05	\N
T0004	TT04	E0004	2026-I	2026-04-05	En proceso	{"detalle":"Carné extraviado"}	\N	\N	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05	\N
T0005	TT01	E0005	2026-I	2026-04-08	Rechazado	{"tipoEmision":"Nueva"}	Sin matrícula vigente al momento de la solicitud.	2026-04-09	2026-09-12 09:07:26-05	2026-09-12 09:07:26-05	\N
T0006	TT01	E0001	2026-I	2026-09-12	Aprobado	{"tipoEmision":"Renovación"}	\N	2026-09-12	2026-09-12 09:07:30-05	2026-09-12 09:07:30-05	\N
\.


--
-- Name: matriculas matriculas_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT matriculas_pkey PRIMARY KEY (codigo);


--
-- Name: tramites tramites_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tramites
    ADD CONSTRAINT tramites_pkey PRIMARY KEY (codigo);


--
-- Name: matriculas uq_mat_vigente; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT uq_mat_vigente UNIQUE (estudiante, semestre, estado_vigente);


--
-- Name: idx_matriculas_carrera; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_matriculas_carrera ON public.matriculas USING btree (carrera);


--
-- Name: idx_matriculas_ciclo; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_matriculas_ciclo ON public.matriculas USING btree (ciclo);


--
-- Name: idx_matriculas_conformidad_cod; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_matriculas_conformidad_cod ON public.matriculas USING btree (conformidad_cod);


--
-- Name: idx_matriculas_tipo; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_matriculas_tipo ON public.matriculas USING btree (tipo);


--
-- Name: idx_matriculas_turno; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_matriculas_turno ON public.matriculas USING btree (turno);


--
-- Name: idx_tramites_estado; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tramites_estado ON public.tramites USING btree (estado);


--
-- Name: idx_tramites_estudiante; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tramites_estudiante ON public.tramites USING btree (estudiante);


--
-- Name: idx_tramites_fecha_limite; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tramites_fecha_limite ON public.tramites USING btree (fecha_limite);


--
-- Name: idx_tramites_semestre; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tramites_semestre ON public.tramites USING btree (semestre);


--
-- Name: idx_tramites_tipo_tramite; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_tramites_tipo_tramite ON public.tramites USING btree (tipo_tramite);


--
-- Name: matriculas trg_matriculas_actualizado; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_matriculas_actualizado BEFORE UPDATE ON public.matriculas FOR EACH ROW EXECUTE FUNCTION public.set_actualizado();


--
-- Name: tramites trg_tramites_actualizado; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_tramites_actualizado BEFORE UPDATE ON public.tramites FOR EACH ROW EXECUTE FUNCTION public.set_actualizado();


--
-- Name: matriculas fk_mat_carrera; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_carrera FOREIGN KEY (carrera) REFERENCES public.carreras(codigo);


--
-- Name: matriculas fk_mat_ciclo; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_ciclo FOREIGN KEY (ciclo) REFERENCES public.ciclos(codigo);


--
-- Name: matriculas fk_mat_conformidad; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_conformidad FOREIGN KEY (conformidad_cod) REFERENCES public.usuarios(codigo) ON DELETE SET NULL;


--
-- Name: matriculas fk_mat_estudiante; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_estudiante FOREIGN KEY (estudiante) REFERENCES public.estudiantes(codigo);


--
-- Name: matriculas fk_mat_semestre; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_semestre FOREIGN KEY (semestre) REFERENCES public.semestres(codigo);


--
-- Name: matriculas fk_mat_tipo; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_tipo FOREIGN KEY (tipo) REFERENCES public.tipos_matricula(codigo);


--
-- Name: matriculas fk_mat_turno; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.matriculas
    ADD CONSTRAINT fk_mat_turno FOREIGN KEY (turno) REFERENCES public.turnos(codigo);


--
-- Name: tramites fk_tramites_estudiante; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tramites
    ADD CONSTRAINT fk_tramites_estudiante FOREIGN KEY (estudiante) REFERENCES public.estudiantes(codigo);


--
-- Name: tramites fk_tramites_semestre; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tramites
    ADD CONSTRAINT fk_tramites_semestre FOREIGN KEY (semestre) REFERENCES public.semestres(codigo);


--
-- Name: tramites fk_tramites_tipotramite; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.tramites
    ADD CONSTRAINT fk_tramites_tipotramite FOREIGN KEY (tipo_tramite) REFERENCES public.tipos_tramite(codigo);


--
-- PostgreSQL database dump complete
--

\unrestrict bIS4wkviqF7D5Rf8XhbMOIsmDIKIeApzJSPu81bxTLMGRtIcXEkygeUQtNnrglp

