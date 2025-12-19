--
-- PostgreSQL database dump
--

-- Dumped from database version 16.1
-- Dumped by pg_dump version 16.1

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: pg_trgm; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;


--
-- Name: EXTENSION pg_trgm; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pg_trgm IS 'text similarity measurement and index searching based on trigrams';


--
-- Name: acesso_hospedes_por_cpf(character varying); Type: FUNCTION; Schema: public; Owner: admin_hotel
--

CREATE FUNCTION public.acesso_hospedes_por_cpf(p_cpf_cliente character varying) RETURNS TABLE(cpf_hospede character, nome character varying, id_reserva integer, status character varying, data_entrada date, data_saida date, numero_quarto integer)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
-- A consulta a seguir é executada com as permissões de 'admin_hotel'.
-- Como 'admin_hotel' herdou as permissões de 'cliente_auxiliar',
-- ele tem permissão para executar o SELECT nas tabelas abaixo.
-- O filtro WHERE garante que apenas os dados do CPF especificado sejam retornados.
RETURN QUERY
SELECT
h.cpf_hospede,
h.nome,
r.id_reserva,
r.status,
rq.data_entrada,
rq.data_saida,
rq.numero_quarto
FROM
Hospede h
JOIN
Reserva r ON h.cpf_hospede = r.cpf_hospede
JOIN
Reserva_Quarto rq ON r.id_reserva = rq.id_reserva
WHERE
h.cpf_hospede = p_cpf_cliente;
END;
$$;


ALTER FUNCTION public.acesso_hospedes_por_cpf(p_cpf_cliente character varying) OWNER TO admin_hotel;

--
-- Name: busca_hospedes_com_filtro(text, numeric); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.busca_hospedes_com_filtro(p_nome text, p_valor_limite numeric) RETURNS TABLE(cpf_hospede character, nome text, total_reservas integer, soma_valor numeric)
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
    SELECT
        h.cpf_hospede,
        h.nome,
        COUNT(r.id_reserva)   AS total_reservas,
        SUM(r.valor_total)    AS soma_valor
    FROM hospede        AS h
    JOIN reserva        AS r  ON r.cpf_hospede = h.cpf_hospede
    JOIN reserva_quarto AS rq ON rq.id_reserva = r.id_reserva
    WHERE h.nome ILIKE '%' || p_nome || '%'
       OR r.valor_total > p_valor_limite
    GROUP BY h.cpf_hospede
    ORDER BY soma_valor DESC;
$$;


ALTER FUNCTION public.busca_hospedes_com_filtro(p_nome text, p_valor_limite numeric) OWNER TO postgres;

--
-- Name: busca_hospedes_com_filtro2(text, numeric); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.busca_hospedes_com_filtro2(p_nome text, p_valor_limite numeric) RETURNS TABLE(cpf_hospede character, nome text)
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
	SELECT
	h.cpf_hospede,
	h.nome
	--COUNT(r.id_reserva) AS total_reservas,
	--SUM(r.valor_total) AS soma_valor	
	FROM hospede AS h
	JOIN reserva AS r ON r.cpf_hospede = h.cpf_hospede
	JOIN reserva_quarto AS rq ON rq.id_reserva = r.id_reserva
	WHERE h.nome ILIKE '%' || p_nome || '%'
	OR r.valor_total > p_valor_limite
	--GROUP BY h.cpf_hospede
	--ORDER BY soma_valor DESC;
$$;


ALTER FUNCTION public.busca_hospedes_com_filtro2(p_nome text, p_valor_limite numeric) OWNER TO postgres;

--
-- Name: busca_hospedes_por_valor(numeric, numeric); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.busca_hospedes_por_valor(valor_min numeric, valor_max numeric) RETURNS TABLE(cpf character, nome character varying, data_nascimento date, valor_total numeric, status character varying, numero_quarto integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT h.CPF_Hospede, h.Nome, h.Data_Nascimento,
           r.Valor_Total, r.Status, rq.Numero_Quarto
    FROM Hospede h
    JOIN Reserva r ON h.CPF_Hospede = r.CPF_Hospede
    JOIN Reserva_Quarto rq ON rq.ID_Reserva = r.ID_Reserva
    WHERE r.Valor_Total BETWEEN valor_min AND valor_max
      AND r.Status = 'Ativa';
END;
$$;


ALTER FUNCTION public.busca_hospedes_por_valor(valor_min numeric, valor_max numeric) OWNER TO postgres;

--
-- Name: busca_quartos_mais_reservados(integer, character varying, numeric); Type: FUNCTION; Schema: public; Owner: admin_hotel
--

CREATE FUNCTION public.busca_quartos_mais_reservados(p_min_reservas integer, p_tipo_quarto character varying, p_valor_min_diaria numeric) RETURNS TABLE(numero_quarto integer, tipo character varying, valor_diaria numeric, disponibilidade boolean, capacidade integer, qtd_reservas bigint)
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
SELECT
q.numero_quarto,
q.tipo,
q.valor_diaria,
q.disponibilidade,
c.capacidade,
r.qtd_reservas
FROM quarto q
JOIN capacidade c ON q.numero_camas = c.numero_camas
JOIN (
SELECT
rq.numero_quarto,
COUNT(*) AS qtd_reservas
FROM reserva_quarto rq
GROUP BY rq.numero_quarto
HAVING COUNT(*) >= p_min_reservas) r ON q.numero_quarto = r.numero_quarto
WHERE q.tipo = p_tipo_quarto
AND q.valor_diaria >= p_valor_min_diaria
ORDER BY r.qtd_reservas DESC;
$$;


ALTER FUNCTION public.busca_quartos_mais_reservados(p_min_reservas integer, p_tipo_quarto character varying, p_valor_min_diaria numeric) OWNER TO admin_hotel;

--
-- Name: busca_reservas_por_nome_tipo(character varying, character varying); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.busca_reservas_por_nome_tipo(trecho_nome character varying, tipo_quarto character varying) RETURNS TABLE(nome character varying, telefone character varying, numero_quarto integer, tipo character varying, valor_diaria numeric, data_entrada date, data_saida date)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT h.Nome, th.Telefone, q.Numero_Quarto, q.Tipo, q.Valor_Diaria,
           rq.Data_Entrada, rq.Data_Saida
    FROM Hospede h
    JOIN Telefone_Hospede th ON h.CPF_Hospede = th.CPF_Hospede
    JOIN Reserva r ON r.CPF_Hospede = h.CPF_Hospede
    JOIN Reserva_Quarto rq ON rq.ID_Reserva = r.ID_Reserva
    JOIN Quarto q ON q.Numero_Quarto = rq.Numero_Quarto
    WHERE h.Nome ILIKE '%' || trecho_nome || '%'
      AND q.Tipo = tipo_quarto;
END;
$$;


ALTER FUNCTION public.busca_reservas_por_nome_tipo(trecho_nome character varying, tipo_quarto character varying) OWNER TO postgres;

--
-- Name: calcular_valor_reserva(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.calcular_valor_reserva() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    dias_estadia INT;
    v_valor_diaria DECIMAL(10, 2);  -- Evita conflito de nomes
    v_valor_total DECIMAL(10, 2);  -- Evita conflito de nomes
BEGIN
    dias_estadia := NEW.Data_Saida - NEW.Data_Entrada;

    SELECT Valor_Diaria INTO v_valor_diaria
    FROM Quarto
    WHERE Numero_Quarto = NEW.Numero_Quarto;

  
    IF v_valor_diaria IS NULL THEN
        RAISE EXCEPTION 'Erro: O quarto % não foi encontrado.', NEW.Numero_Quarto;
    END IF;

    v_valor_total := v_valor_diaria * dias_estadia;

    UPDATE Reserva
    SET Valor_Total = v_valor_total
    WHERE ID_Reserva = NEW.ID_Reserva;


    RETURN NEW;
END;
$$;


ALTER FUNCTION public.calcular_valor_reserva() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: capacidade; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.capacidade (
    numero_camas integer NOT NULL,
    capacidade integer NOT NULL,
    CONSTRAINT capacidade_numero_camas_check CHECK ((numero_camas > 1))
);


ALTER TABLE public.capacidade OWNER TO admin_hotel;

--
-- Name: hospede; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.hospede (
    cpf_hospede character(11) NOT NULL,
    nome character varying(100) NOT NULL,
    data_nascimento date NOT NULL,
    CONSTRAINT hospede_data_nascimento_check CHECK ((data_nascimento <= (CURRENT_DATE - '18 years'::interval)))
);


ALTER TABLE public.hospede OWNER TO admin_hotel;

--
-- Name: quarto; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.quarto (
    numero_quarto integer NOT NULL,
    valor_diaria numeric(10,2) NOT NULL,
    disponibilidade boolean DEFAULT true NOT NULL,
    numero_camas integer NOT NULL,
    tipo character varying(20) DEFAULT 'Simples'::character varying NOT NULL,
    CONSTRAINT quarto_numero_camas_check CHECK ((numero_camas >= 1)),
    CONSTRAINT quarto_tipo_check CHECK (((tipo)::text = ANY (ARRAY[('Simples'::character varying)::text, ('Suite'::character varying)::text, ('Cobertura'::character varying)::text]))),
    CONSTRAINT quarto_valor_diaria_check CHECK ((valor_diaria > (0)::numeric))
);


ALTER TABLE public.quarto OWNER TO admin_hotel;

--
-- Name: quarto_numero_quarto_seq; Type: SEQUENCE; Schema: public; Owner: admin_hotel
--

CREATE SEQUENCE public.quarto_numero_quarto_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.quarto_numero_quarto_seq OWNER TO admin_hotel;

--
-- Name: quarto_numero_quarto_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin_hotel
--

ALTER SEQUENCE public.quarto_numero_quarto_seq OWNED BY public.quarto.numero_quarto;


--
-- Name: reserva; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.reserva (
    id_reserva integer NOT NULL,
    cpf_hospede character(11) NOT NULL,
    valor_total numeric(10,2) NOT NULL,
    status character varying(10) NOT NULL,
    CONSTRAINT reserva_status_check CHECK (((status)::text = ANY (ARRAY[('Ativa'::character varying)::text, ('Cancelada'::character varying)::text]))),
    CONSTRAINT reserva_valor_total_check CHECK ((valor_total >= (0)::numeric))
);


ALTER TABLE public.reserva OWNER TO admin_hotel;

--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE; Schema: public; Owner: admin_hotel
--

CREATE SEQUENCE public.reserva_id_reserva_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.reserva_id_reserva_seq OWNER TO admin_hotel;

--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin_hotel
--

ALTER SEQUENCE public.reserva_id_reserva_seq OWNED BY public.reserva.id_reserva;


--
-- Name: reserva_quarto; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.reserva_quarto (
    id_reserva integer NOT NULL,
    numero_quarto integer NOT NULL,
    data_entrada date NOT NULL,
    data_saida date NOT NULL,
    CONSTRAINT reserva_quarto_check CHECK ((data_saida > data_entrada))
);


ALTER TABLE public.reserva_quarto OWNER TO admin_hotel;

--
-- Name: telefone_hospede; Type: TABLE; Schema: public; Owner: admin_hotel
--

CREATE TABLE public.telefone_hospede (
    cpf_hospede character(11) NOT NULL,
    telefone character varying(15) NOT NULL
);


ALTER TABLE public.telefone_hospede OWNER TO admin_hotel;

--
-- Name: quarto numero_quarto; Type: DEFAULT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.quarto ALTER COLUMN numero_quarto SET DEFAULT nextval('public.quarto_numero_quarto_seq'::regclass);


--
-- Name: reserva id_reserva; Type: DEFAULT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.reserva ALTER COLUMN id_reserva SET DEFAULT nextval('public.reserva_id_reserva_seq'::regclass);


--
-- Name: capacidade capacidade_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.capacidade
    ADD CONSTRAINT capacidade_pkey PRIMARY KEY (numero_camas);


--
-- Name: hospede hospede_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.hospede
    ADD CONSTRAINT hospede_pkey PRIMARY KEY (cpf_hospede);


--
-- Name: quarto quarto_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.quarto
    ADD CONSTRAINT quarto_pkey PRIMARY KEY (numero_quarto);


--
-- Name: reserva reserva_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.reserva
    ADD CONSTRAINT reserva_pkey PRIMARY KEY (id_reserva);


--
-- Name: reserva_quarto reserva_quarto_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.reserva_quarto
    ADD CONSTRAINT reserva_quarto_pkey PRIMARY KEY (id_reserva, numero_quarto, data_entrada);


--
-- Name: telefone_hospede telefone_hospede_pkey; Type: CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.telefone_hospede
    ADD CONSTRAINT telefone_hospede_pkey PRIMARY KEY (cpf_hospede, telefone);


--
-- Name: idx_hospede_cpf_nome; Type: INDEX; Schema: public; Owner: admin_hotel
--

CREATE INDEX idx_hospede_cpf_nome ON public.hospede USING btree (cpf_hospede, nome);


--
-- Name: idx_hospede_nome_trgm; Type: INDEX; Schema: public; Owner: admin_hotel
--

CREATE INDEX idx_hospede_nome_trgm ON public.hospede USING gin (nome public.gin_trgm_ops);


--
-- Name: idx_reserva_cpf_id_valor; Type: INDEX; Schema: public; Owner: admin_hotel
--

CREATE INDEX idx_reserva_cpf_id_valor ON public.reserva USING btree (cpf_hospede, id_reserva, valor_total);


--
-- Name: idx_reserva_valor_cpf; Type: INDEX; Schema: public; Owner: admin_hotel
--

CREATE INDEX idx_reserva_valor_cpf ON public.reserva USING btree (valor_total, cpf_hospede);


--
-- Name: idx_reserva_valor_total; Type: INDEX; Schema: public; Owner: admin_hotel
--

CREATE INDEX idx_reserva_valor_total ON public.reserva USING btree (valor_total);


--
-- Name: reserva_quarto trigger_calcular_valor_reserva; Type: TRIGGER; Schema: public; Owner: admin_hotel
--

CREATE TRIGGER trigger_calcular_valor_reserva BEFORE INSERT OR UPDATE ON public.reserva_quarto FOR EACH ROW EXECUTE FUNCTION public.calcular_valor_reserva();


--
-- Name: quarto quarto_numero_camas_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.quarto
    ADD CONSTRAINT quarto_numero_camas_fkey FOREIGN KEY (numero_camas) REFERENCES public.capacidade(numero_camas) ON DELETE SET NULL;


--
-- Name: reserva reserva_cpf_hospede_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.reserva
    ADD CONSTRAINT reserva_cpf_hospede_fkey FOREIGN KEY (cpf_hospede) REFERENCES public.hospede(cpf_hospede) ON DELETE SET NULL;


--
-- Name: telefone_hospede telefone_hospede_cpf_hospede_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin_hotel
--

ALTER TABLE ONLY public.telefone_hospede
    ADD CONSTRAINT telefone_hospede_cpf_hospede_fkey FOREIGN KEY (cpf_hospede) REFERENCES public.hospede(cpf_hospede) ON DELETE CASCADE;


--
-- Name: FUNCTION acesso_hospedes_por_cpf(p_cpf_cliente character varying); Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT ALL ON FUNCTION public.acesso_hospedes_por_cpf(p_cpf_cliente character varying) TO cliente;


--
-- Name: TABLE capacidade; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.capacidade TO gerente;
GRANT SELECT ON TABLE public.capacidade TO recepcionista;
GRANT SELECT ON TABLE public.capacidade TO anonimo;
GRANT SELECT ON TABLE public.capacidade TO cliente;


--
-- Name: TABLE hospede; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.hospede TO gerente;
GRANT SELECT,INSERT,UPDATE ON TABLE public.hospede TO recepcionista;
GRANT SELECT ON TABLE public.hospede TO cliente_auxiliar;


--
-- Name: TABLE quarto; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.quarto TO gerente;
GRANT SELECT ON TABLE public.quarto TO recepcionista;
GRANT SELECT ON TABLE public.quarto TO anonimo;
GRANT SELECT ON TABLE public.quarto TO cliente;


--
-- Name: COLUMN quarto.disponibilidade; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT UPDATE(disponibilidade) ON TABLE public.quarto TO recepcionista;


--
-- Name: SEQUENCE quarto_numero_quarto_seq; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,USAGE ON SEQUENCE public.quarto_numero_quarto_seq TO gerente;


--
-- Name: TABLE reserva; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.reserva TO gerente;
GRANT SELECT,INSERT,UPDATE ON TABLE public.reserva TO recepcionista;
GRANT SELECT ON TABLE public.reserva TO cliente_auxiliar;


--
-- Name: SEQUENCE reserva_id_reserva_seq; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,USAGE ON SEQUENCE public.reserva_id_reserva_seq TO gerente;


--
-- Name: TABLE reserva_quarto; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.reserva_quarto TO gerente;
GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.reserva_quarto TO recepcionista;
GRANT SELECT ON TABLE public.reserva_quarto TO cliente_auxiliar;


--
-- Name: TABLE telefone_hospede; Type: ACL; Schema: public; Owner: admin_hotel
--

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE public.telefone_hospede TO gerente;
GRANT SELECT,INSERT,UPDATE ON TABLE public.telefone_hospede TO recepcionista;
GRANT SELECT ON TABLE public.telefone_hospede TO cliente_auxiliar;


--
-- PostgreSQL database dump complete
--

