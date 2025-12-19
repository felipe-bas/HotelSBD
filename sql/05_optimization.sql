-- ============================================================================
-- HotelSBD - Scripts de Otimizacao de Desempenho
-- ============================================================================
-- Scripts para criacao de indices e views materializadas para otimizar
-- consultas de alto custo computacional
-- ============================================================================

-- ============================================================================
-- INDICE COMPOSTO PARA CONSULTA 1 (Joao Vitor Seiji Sato Calvaro)
-- ============================================================================
-- Otimiza consultas que filtram por Status e Valor_Total simultaneamente
-- Permite Bitmap Index Scan em vez de Seq Scan para consultas seletivas

CREATE INDEX IF NOT EXISTS idx_reserva_status_valortotal 
    ON reserva (status, valor_total);

-- Resultados obtidos:
-- Menor Intervalo: 202.4 ms -> 100.4 ms (melhora de 50.2%)
-- Intervalo Medio: 237 ms -> 96 ms (melhora de 59.5%)

-- ============================================================================
-- INDICES PARA CONSULTA 2 (Felipe Rodrigues Bastos)
-- ============================================================================
-- Extensao pg_trgm para busca por trigramas (ILIKE '%texto%')

CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Indice GIN com trigramas para busca por similaridade no nome
CREATE INDEX IF NOT EXISTS idx_hospede_nome_trgm 
    ON hospede USING gin (nome gin_trgm_ops);

-- Indice B-tree para filtro por valor_total
CREATE INDEX IF NOT EXISTS idx_reserva_valor_total 
    ON reserva (valor_total);

-- ============================================================================
-- VIEW MATERIALIZADA PARA CONSULTAS DE GRANDE ESCOPO
-- ============================================================================
-- Para cenarios onde indices nao sao efetivos devido ao grande volume
-- de dados retornados (otimizador prefere Seq Scan)

CREATE MATERIALIZED VIEW IF NOT EXISTS mv_reservas_ativas_faixa_valor AS
SELECT
    h.CPF_Hospede,
    h.Nome,
    h.Data_Nascimento,
    r.Valor_Total,
    r.Status,
    rq.Numero_Quarto
FROM
    Hospede h
JOIN
    Reserva r ON h.CPF_Hospede = r.CPF_Hospede
JOIN
    Reserva_Quarto rq ON rq.ID_Reserva = r.ID_Reserva
WHERE
    r.Valor_Total BETWEEN 1000.00 AND 6000.00
    AND r.Status = 'Ativa';

-- Indice na view materializada para buscas mais rapidas
CREATE INDEX IF NOT EXISTS idx_mv_reservas_valor 
    ON mv_reservas_ativas_faixa_valor (valor_total);

-- ============================================================================
-- ATUALIZACAO DA VIEW MATERIALIZADA
-- ============================================================================
-- Executar periodicamente para sincronizar dados
-- ATENCAO: Operacao custosa, executar em horarios de baixo uso

-- REFRESH MATERIALIZED VIEW mv_reservas_ativas_faixa_valor;

-- ============================================================================
-- ANALISE DE ESTATISTICAS
-- ============================================================================
-- Atualizar estatisticas apos criacao de indices para otimizador
-- tomar melhores decisoes

ANALYZE hospede;
ANALYZE reserva;
ANALYZE reserva_quarto;
ANALYZE quarto;

-- ============================================================================
-- VIEW MATERIALIZADA PARA CONTAGEM DE RESERVAS POR QUARTO (Mauricio Kessongo)
-- ============================================================================
-- Pre-processa a contagem de reservas por quarto, eliminando o gargalo
-- do Parallel Seq Scan na tabela reserva_quarto

CREATE MATERIALIZED VIEW IF NOT EXISTS mv_reservas_agrupadas AS
SELECT numero_quarto, COUNT(*) AS qtd_reservas
FROM reserva_quarto
GROUP BY numero_quarto;

-- Indice para otimizar buscas na view
CREATE INDEX IF NOT EXISTS idx_mv_reservas_qtd 
    ON mv_reservas_agrupadas (qtd_reservas);

-- Resultados obtidos:
-- Pior Caso:   513.67 ms -> 118.17 ms (melhora de 77%)
-- Caso Medio:  484.67 ms -> 141.83 ms (melhora de 71%)
-- Melhor Caso: 421.33 ms -> 142.50 ms (melhora de 66%)

-- Para atualizar a view apos modificacoes em reserva_quarto:
-- REFRESH MATERIALIZED VIEW mv_reservas_agrupadas;

-- ============================================================================
-- INDICES ADICIONAIS PARA RESERVA_QUARTO
-- ============================================================================
-- Indices para otimizar JOINs frequentes na tabela reserva_quarto

CREATE INDEX IF NOT EXISTS idx_reserva_quarto_numero 
    ON reserva_quarto (numero_quarto);

CREATE INDEX IF NOT EXISTS idx_reserva_quarto_datas 
    ON reserva_quarto (data_entrada, data_saida);

-- ============================================================================
-- VIEW PARA DASHBOARD GERENCIAL
-- ============================================================================
-- Agregacao de estatisticas para visualizacao rapida do estado do hotel

CREATE OR REPLACE VIEW vw_dashboard_hotel AS
SELECT 
    (SELECT COUNT(*) FROM hospede) AS total_hospedes,
    (SELECT COUNT(*) FROM reserva WHERE status = 'Ativa') AS reservas_ativas,
    (SELECT COUNT(*) FROM reserva WHERE status = 'Cancelada') AS reservas_canceladas,
    (SELECT COUNT(*) FROM quarto WHERE disponibilidade = true) AS quartos_disponiveis,
    (SELECT COUNT(*) FROM quarto WHERE disponibilidade = false) AS quartos_ocupados,
    (SELECT COALESCE(SUM(valor_total), 0) FROM reserva WHERE status = 'Ativa') AS faturamento_reservas_ativas;

-- Permissao de leitura para gerente
GRANT SELECT ON vw_dashboard_hotel TO gerente;

-- ============================================================================
-- VIEW DE TAXA DE OCUPACAO POR TIPO DE QUARTO
-- ============================================================================
-- Calcula a taxa de ocupacao agrupada por tipo de quarto

CREATE OR REPLACE VIEW vw_ocupacao_por_tipo AS
SELECT 
    q.tipo,
    COUNT(*) AS total_quartos,
    COUNT(*) FILTER (WHERE q.disponibilidade = false) AS quartos_ocupados,
    COUNT(*) FILTER (WHERE q.disponibilidade = true) AS quartos_disponiveis,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE q.disponibilidade = false) / NULLIF(COUNT(*), 0), 
        2
    ) AS taxa_ocupacao_percent
FROM quarto q
GROUP BY q.tipo
ORDER BY taxa_ocupacao_percent DESC;

-- Permissao de leitura para gerente e recepcionista
GRANT SELECT ON vw_ocupacao_por_tipo TO gerente, recepcionista;

-- ============================================================================
-- VIEW DE HISTORICO DE RESERVAS POR HOSPEDE
-- ============================================================================
-- Facilita consultas de historico para o atendimento

CREATE OR REPLACE VIEW vw_historico_reservas AS
SELECT 
    h.cpf_hospede,
    h.nome,
    r.id_reserva,
    r.status,
    r.valor_total,
    rq.numero_quarto,
    q.tipo AS tipo_quarto,
    rq.data_entrada,
    rq.data_saida,
    (rq.data_saida - rq.data_entrada) AS dias_estadia
FROM hospede h
JOIN reserva r ON h.cpf_hospede = r.cpf_hospede
JOIN reserva_quarto rq ON r.id_reserva = rq.id_reserva
JOIN quarto q ON rq.numero_quarto = q.numero_quarto
ORDER BY h.nome, rq.data_entrada DESC;

-- Permissao de leitura para gerente e recepcionista
GRANT SELECT ON vw_historico_reservas TO gerente, recepcionista;
