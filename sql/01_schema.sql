-- ============================================================================
-- HotelSBD - Schema do Banco de Dados
-- Sistema de Gerenciamento de Reservas de Hotel
-- ============================================================================
-- Autores: 
--   - Joao Vitor Seiji Sato Calvaro
--   - Felipe Rodrigues Bastos
--   - Mauricio Cawanga
-- ============================================================================
-- Disciplina: Sistema de Banco de Dados (SBD) 2025.1
-- Grupo: G10
-- ============================================================================

-- Extensao para busca por similaridade de texto
CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;

-- ============================================================================
-- TABELAS
-- ============================================================================

-- Tabela de Capacidade (relaciona numero de camas com capacidade)
CREATE TABLE public.capacidade (
    numero_camas INTEGER NOT NULL PRIMARY KEY,
    capacidade INTEGER NOT NULL,
    CONSTRAINT capacidade_numero_camas_check CHECK (numero_camas > 1)
);

-- Tabela de Hospedes
CREATE TABLE public.hospede (
    cpf_hospede CHAR(11) NOT NULL PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    data_nascimento DATE NOT NULL,
    CONSTRAINT hospede_data_nascimento_check CHECK (data_nascimento <= (CURRENT_DATE - INTERVAL '18 years'))
);

-- Tabela de Telefones dos Hospedes (multivalorado)
CREATE TABLE public.telefone_hospede (
    cpf_hospede CHAR(11) NOT NULL,
    telefone VARCHAR(15) NOT NULL,
    PRIMARY KEY (cpf_hospede, telefone),
    FOREIGN KEY (cpf_hospede) REFERENCES public.hospede(cpf_hospede) ON DELETE CASCADE
);

-- Sequencia para auto-incremento do numero do quarto
CREATE SEQUENCE public.quarto_numero_quarto_seq
    AS INTEGER
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

-- Tabela de Quartos
CREATE TABLE public.quarto (
    numero_quarto INTEGER NOT NULL DEFAULT nextval('public.quarto_numero_quarto_seq') PRIMARY KEY,
    valor_diaria NUMERIC(10,2) NOT NULL,
    disponibilidade BOOLEAN DEFAULT TRUE NOT NULL,
    numero_camas INTEGER NOT NULL,
    tipo VARCHAR(20) DEFAULT 'Simples' NOT NULL,
    CONSTRAINT quarto_numero_camas_check CHECK (numero_camas >= 1),
    CONSTRAINT quarto_tipo_check CHECK (tipo IN ('Simples', 'Suite', 'Cobertura')),
    CONSTRAINT quarto_valor_diaria_check CHECK (valor_diaria > 0),
    FOREIGN KEY (numero_camas) REFERENCES public.capacidade(numero_camas) ON DELETE SET NULL
);

ALTER SEQUENCE public.quarto_numero_quarto_seq OWNED BY public.quarto.numero_quarto;

-- Sequencia para auto-incremento do ID da reserva
CREATE SEQUENCE public.reserva_id_reserva_seq
    AS INTEGER
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

-- Tabela de Reservas
CREATE TABLE public.reserva (
    id_reserva INTEGER NOT NULL DEFAULT nextval('public.reserva_id_reserva_seq') PRIMARY KEY,
    cpf_hospede CHAR(11) NOT NULL,
    valor_total NUMERIC(10,2) NOT NULL,
    status VARCHAR(10) NOT NULL,
    CONSTRAINT reserva_status_check CHECK (status IN ('Ativa', 'Cancelada')),
    CONSTRAINT reserva_valor_total_check CHECK (valor_total >= 0),
    FOREIGN KEY (cpf_hospede) REFERENCES public.hospede(cpf_hospede) ON DELETE SET NULL
);

ALTER SEQUENCE public.reserva_id_reserva_seq OWNED BY public.reserva.id_reserva;

-- Tabela de Relacionamento Reserva-Quarto
CREATE TABLE public.reserva_quarto (
    id_reserva INTEGER NOT NULL,
    numero_quarto INTEGER NOT NULL,
    data_entrada DATE NOT NULL,
    data_saida DATE NOT NULL,
    PRIMARY KEY (id_reserva, numero_quarto, data_entrada),
    CONSTRAINT reserva_quarto_check CHECK (data_saida > data_entrada)
);

-- ============================================================================
-- INDICES
-- ============================================================================

-- Indice composto para busca de hospedes por CPF e nome
CREATE INDEX idx_hospede_cpf_nome ON public.hospede USING btree (cpf_hospede, nome);

-- Indice trigram para busca por similaridade no nome do hospede
CREATE INDEX idx_hospede_nome_trgm ON public.hospede USING gin (nome public.gin_trgm_ops);

-- Indice para otimizar consultas de reservas por valor
CREATE INDEX idx_reserva_valor_total ON public.reserva USING btree (valor_total);

-- Indice composto para consultas frequentes
CREATE INDEX idx_reserva_cpf_id_valor ON public.reserva USING btree (cpf_hospede, id_reserva, valor_total);

-- Indice para busca por valor e CPF
CREATE INDEX idx_reserva_valor_cpf ON public.reserva USING btree (valor_total, cpf_hospede);

-- ============================================================================
-- TRIGGERS
-- ============================================================================

-- Funcao para calcular automaticamente o valor da reserva
CREATE OR REPLACE FUNCTION public.calcular_valor_reserva()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    dias_estadia INT;
    v_valor_diaria DECIMAL(10, 2);
    v_valor_total DECIMAL(10, 2);
BEGIN
    dias_estadia := NEW.Data_Saida - NEW.Data_Entrada;

    SELECT Valor_Diaria INTO v_valor_diaria
    FROM Quarto
    WHERE Numero_Quarto = NEW.Numero_Quarto;

    IF v_valor_diaria IS NULL THEN
        RAISE EXCEPTION 'Erro: O quarto % nao foi encontrado.', NEW.Numero_Quarto;
    END IF;

    v_valor_total := v_valor_diaria * dias_estadia;

    UPDATE Reserva
    SET Valor_Total = v_valor_total
    WHERE ID_Reserva = NEW.ID_Reserva;

    RETURN NEW;
END;
$$;

-- Trigger para calculo automatico do valor
CREATE TRIGGER trigger_calcular_valor_reserva
    BEFORE INSERT OR UPDATE ON public.reserva_quarto
    FOR EACH ROW
    EXECUTE FUNCTION public.calcular_valor_reserva();
