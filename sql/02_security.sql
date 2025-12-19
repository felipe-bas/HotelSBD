-- ============================================================================
-- HotelSBD - Configuracao de Seguranca e Controle de Acesso
-- ============================================================================
-- Este script implementa o modelo de seguranca baseado em roles (RBAC)
-- seguindo o principio do menor privilegio
-- ============================================================================

-- ============================================================================
-- CRIACAO DO ADMINISTRADOR DO BANCO
-- ============================================================================

-- Criar role de administrador
CREATE ROLE admin_hotel LOGIN PASSWORD 'hazard10';

-- Transferir propriedade do banco de dados
ALTER DATABASE "HotelSBD" OWNER TO admin_hotel;

-- Transferir propriedade das tabelas
ALTER TABLE Hospede OWNER TO admin_hotel;
ALTER TABLE Telefone_Hospede OWNER TO admin_hotel;
ALTER TABLE Reserva OWNER TO admin_hotel;
ALTER TABLE Capacidade OWNER TO admin_hotel;
ALTER TABLE Quarto OWNER TO admin_hotel;
ALTER TABLE Reserva_Quarto OWNER TO admin_hotel;

-- ============================================================================
-- CRIACAO DAS ROLES DE USUARIO
-- ============================================================================

-- Habilitar criacao de roles pelo admin
ALTER ROLE admin_hotel CREATEROLE;

-- Definir contexto como admin
SET ROLE admin_hotel;

-- Criar roles de usuario
CREATE ROLE gerente;
CREATE ROLE recepcionista;
CREATE ROLE cliente;
CREATE ROLE anonimo;
CREATE ROLE cliente_auxiliar; -- Role tecnica para acesso indireto

-- Conceder permissoes da role auxiliar ao admin
GRANT cliente_auxiliar TO admin_hotel;

-- ============================================================================
-- PRIVILEGIOS DO GERENTE
-- ============================================================================
-- Acesso completo para gerenciamento estrategico do hotel

GRANT SELECT, INSERT, UPDATE, DELETE 
    ON Hospede, Telefone_Hospede, Reserva, Reserva_Quarto, Quarto, Capacidade 
    TO gerente;

-- Permissao para sequences (necessario para INSERT com SERIAL)
GRANT USAGE, SELECT 
    ON SEQUENCE reserva_id_reserva_seq, quarto_numero_quarto_seq 
    TO gerente;

-- ============================================================================
-- PRIVILEGIOS DO RECEPCIONISTA
-- ============================================================================
-- Acesso operacional para tarefas diarias de atendimento

GRANT SELECT, INSERT, UPDATE ON Hospede, Telefone_Hospede, Reserva TO recepcionista;
GRANT SELECT, INSERT, UPDATE, DELETE ON Reserva_Quarto TO recepcionista;
GRANT SELECT ON Capacidade TO recepcionista;

-- UPDATE restrito apenas a coluna Disponibilidade
GRANT SELECT ON Quarto TO recepcionista;
GRANT UPDATE(Disponibilidade) ON Quarto TO recepcionista;

-- ============================================================================
-- PRIVILEGIOS DO ANONIMO
-- ============================================================================
-- Acesso minimo de apenas leitura a dados publicos

GRANT SELECT ON Quarto, Capacidade TO anonimo;

-- ============================================================================
-- PRIVILEGIOS DO CLIENTE (Acesso Indireto Seguro)
-- ============================================================================
-- Acesso a dados privados mediado por funcao de seguranca

-- Acesso a dados publicos
GRANT SELECT ON Quarto, Capacidade TO cliente;

-- Permissao de leitura APENAS a role auxiliar (cliente nunca tem SELECT direto)
GRANT SELECT ON TABLE hospede, telefone_hospede, reserva, reserva_quarto TO cliente_auxiliar;

-- ============================================================================
-- FUNCAO DE ACESSO SEGURO PARA CLIENTES
-- ============================================================================
-- Esta funcao funciona como barreira de seguranca, executando com privilegios
-- do criador (admin_hotel) via SECURITY DEFINER

CREATE OR REPLACE FUNCTION acesso_hospedes_por_cpf(p_cpf_cliente VARCHAR(11))
RETURNS TABLE (
    cpf_hospede CHAR(11),
    nome VARCHAR(100),
    id_reserva INT,
    status VARCHAR(10),
    data_entrada DATE,
    data_saida DATE,
    numero_quarto INT
) AS $$
BEGIN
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
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Conceder permissao de execucao ao cliente
GRANT EXECUTE ON FUNCTION acesso_hospedes_por_cpf(VARCHAR) TO cliente;

RESET ROLE;
