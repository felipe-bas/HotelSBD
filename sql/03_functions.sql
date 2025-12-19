-- ============================================================================
-- HotelSBD - Funcoes de Consulta Parametrizadas
-- ============================================================================
-- Funcoes seguras para consultas complexas, implementando protecao
-- contra SQL Injection atraves de parametrizacao
-- ============================================================================

-- ============================================================================
-- FUNCAO 1: Busca de Hospedes por Intervalo de Valor
-- Autor: Joao Vitor Seiji Sato Calvaro
-- ============================================================================
-- Retorna hospedes que possuem reservas ativas dentro de um intervalo de valor

CREATE OR REPLACE FUNCTION busca_hospedes_por_valor(
    p_valor_min NUMERIC(10,2),
    p_valor_max NUMERIC(10,2)
)
RETURNS TABLE (
    cpf_hospede   CHAR(11),
    nome          TEXT,
    data_nascimento DATE,
    valor_total   NUMERIC(10,2),
    status        VARCHAR(20),
    numero_quarto INT
)
LANGUAGE SQL
STABLE
SECURITY DEFINER
AS $$
    SELECT h.CPF_Hospede,
           h.Nome,
           h.Data_Nascimento,
           r.Valor_Total,
           r.Status,
           rq.Numero_Quarto
    FROM   Hospede        AS h
    JOIN   Reserva        AS r  ON r.CPF_Hospede = h.CPF_Hospede
    JOIN   Reserva_Quarto AS rq ON rq.ID_Reserva  = r.ID_Reserva
    WHERE  r.Valor_Total BETWEEN p_valor_min AND p_valor_max
      AND  r.Status = 'Ativa';
$$;

-- ============================================================================
-- FUNCAO 2: Busca de Hospedes com Filtro Composto
-- Autor: Felipe Rodrigues Bastos
-- ============================================================================
-- Retorna hospedes cujo nome contenha o padrao especificado ou cujas 
-- reservas ultrapassem um valor minimo

CREATE OR REPLACE FUNCTION busca_hospedes_com_filtro(
    p_nome         TEXT,
    p_valor_limite NUMERIC(10,2)
)
RETURNS TABLE (
    cpf_hospede    CHAR(11),
    nome           TEXT,
    total_reservas INTEGER,
    soma_valor     NUMERIC(10,2)
)
LANGUAGE SQL
STABLE
SECURITY DEFINER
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

-- ============================================================================
-- FUNCAO 3: Ranking dos Quartos Mais Reservados
-- Autor: Mauricio Kessongo
-- ============================================================================
-- Retorna os quartos mais reservados com filtros por quantidade minima
-- de reservas, tipo de quarto e valor minimo da diaria

CREATE OR REPLACE FUNCTION busca_quartos_mais_reservados(
    p_min_reservas      INTEGER,
    p_tipo_quarto       VARCHAR(20),
    p_valor_min_diaria  NUMERIC(10,2)
)
RETURNS TABLE (
    numero_quarto     INTEGER,
    tipo              VARCHAR(20),
    valor_diaria      NUMERIC(10,2),
    disponibilidade   BOOLEAN,
    capacidade        INTEGER,
    qtd_reservas      BIGINT
)
LANGUAGE SQL
STABLE
SECURITY DEFINER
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
        HAVING COUNT(*) >= p_min_reservas
    ) r ON q.numero_quarto = r.numero_quarto
    WHERE q.tipo = p_tipo_quarto
      AND q.valor_diaria >= p_valor_min_diaria
    ORDER BY r.qtd_reservas DESC;
$$;

-- ============================================================================
-- FUNCAO 4: Busca de Reservas por Nome e Tipo de Quarto
-- ============================================================================
-- Retorna informacoes detalhadas de reservas filtrando por trecho do nome
-- do hospede e tipo de quarto

CREATE OR REPLACE FUNCTION busca_reservas_por_nome_tipo(
    trecho_nome  VARCHAR,
    tipo_quarto  VARCHAR
)
RETURNS TABLE (
    nome          VARCHAR,
    telefone      VARCHAR,
    numero_quarto INTEGER,
    tipo          VARCHAR,
    valor_diaria  NUMERIC,
    data_entrada  DATE,
    data_saida    DATE
)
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

-- ============================================================================
-- FUNCAO 5: Cancelamento Seguro de Reserva pelo Cliente
-- ============================================================================
-- Permite que o cliente cancele apenas suas proprias reservas
-- Utiliza SECURITY DEFINER para controle de acesso seguro

CREATE OR REPLACE FUNCTION cancelar_reserva_cliente(
    p_cpf_cliente VARCHAR(11),
    p_id_reserva INTEGER
)
RETURNS TABLE (
    sucesso BOOLEAN,
    mensagem TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_reserva_existe BOOLEAN;
    v_cpf_reserva CHAR(11);
    v_status_atual VARCHAR(10);
BEGIN
    -- Verificar se a reserva existe
    SELECT cpf_hospede, status INTO v_cpf_reserva, v_status_atual
    FROM Reserva
    WHERE id_reserva = p_id_reserva;
    
    IF NOT FOUND THEN
        RETURN QUERY SELECT FALSE, 'Reserva nao encontrada'::TEXT;
        RETURN;
    END IF;
    
    -- Verificar se a reserva pertence ao cliente
    IF v_cpf_reserva != p_cpf_cliente THEN
        RETURN QUERY SELECT FALSE, 'Voce nao tem permissao para cancelar esta reserva'::TEXT;
        RETURN;
    END IF;
    
    -- Verificar se ja esta cancelada
    IF v_status_atual = 'Cancelada' THEN
        RETURN QUERY SELECT FALSE, 'Esta reserva ja foi cancelada'::TEXT;
        RETURN;
    END IF;
    
    -- Cancelar a reserva
    UPDATE Reserva 
    SET status = 'Cancelada'
    WHERE id_reserva = p_id_reserva;
    
    RETURN QUERY SELECT TRUE, 'Reserva cancelada com sucesso'::TEXT;
END;
$$;

-- Conceder permissao de execucao ao cliente
GRANT EXECUTE ON FUNCTION cancelar_reserva_cliente(VARCHAR, INTEGER) TO cliente;
