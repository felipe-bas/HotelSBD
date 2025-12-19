-- ============================================================================
-- HotelSBD - Scripts de Teste de Seguranca
-- ============================================================================
-- Testes para validar o controle de acesso baseado em roles (RBAC)
-- Cada teste documenta o comportamento esperado
-- ============================================================================

-- ============================================================================
-- TESTES DA ROLE: ANONIMO
-- ============================================================================

SET ROLE anonimo;

-- TESTE 1: Visualizar quartos disponiveis (DEVE FUNCIONAR)
SELECT Numero_Quarto, Tipo, Valor_Diaria FROM Quarto;
-- RESULTADO ESPERADO: Sucesso - A lista de quartos e exibida

-- TESTE 2: Tentar acessar dados de hospedes (DEVE FALHAR)
SELECT * FROM Hospede;
-- RESULTADO ESPERADO: ERRO - permissao negada para a tabela hospede

RESET ROLE;

-- ============================================================================
-- TESTES DA ROLE: RECEPCIONISTA
-- ============================================================================

SET ROLE recepcionista;

-- TESTE 3: Consultar um hospede (DEVE FUNCIONAR)
SELECT * FROM Hospede WHERE CPF_Hospede = '00000000001';
-- RESULTADO ESPERADO: Sucesso - Dados do hospede exibidos

-- TESTE 4: Alterar disponibilidade de um quarto (DEVE FUNCIONAR)
UPDATE Quarto SET Disponibilidade = false WHERE Numero_Quarto = 2;
-- RESULTADO ESPERADO: Sucesso - Disponibilidade atualizada

-- TESTE 5: Tentar alterar preco de um quarto (DEVE FALHAR)
UPDATE Quarto SET Valor_Diaria = 200.00 WHERE Numero_Quarto = 2;
-- RESULTADO ESPERADO: ERRO - permissao negada (UPDATE restrito a Disponibilidade)

-- TESTE 6: Tentar deletar um hospede (DEVE FALHAR)
DELETE FROM Hospede WHERE CPF_Hospede = '00000001213';
-- RESULTADO ESPERADO: ERRO - permissao negada para a tabela hospede

RESET ROLE;

-- ============================================================================
-- TESTES DA ROLE: GERENTE
-- ============================================================================

SET ROLE gerente;

-- TESTE 7: Alterar preco de um quarto (DEVE FUNCIONAR)
UPDATE Quarto SET Valor_Diaria = 200.00 WHERE Numero_Quarto = 2;
-- RESULTADO ESPERADO: Sucesso - Preco atualizado

-- TESTE 8: Inserir novo hospede (DEVE FUNCIONAR)
INSERT INTO Hospede (CPF_Hospede, Nome, Data_Nascimento) 
VALUES ('99999999921', 'Ricardo Silva', '1990-05-10');
-- RESULTADO ESPERADO: Sucesso - Hospede inserido

-- TESTE 9: Deletar quarto (DEVE FUNCIONAR - se nao houver restricao de FK)
DELETE FROM Quarto WHERE Numero_Quarto = 999;
-- RESULTADO ESPERADO: Sucesso (se quarto existir e sem dependencias)

RESET ROLE;

-- ============================================================================
-- TESTES DA ROLE: CLIENTE
-- ============================================================================

SET ROLE cliente;

-- TESTE 10: Acessar tabela de hospedes diretamente (DEVE FALHAR)
SELECT * FROM Hospede WHERE CPF_Hospede = '00000000001';
-- RESULTADO ESPERADO: ERRO - permissao negada para a tabela hospede
-- OBSERVACAO: Esta e uma das protecoes mais criticas do sistema

-- TESTE 11: Acessar dados atraves da funcao segura (DEVE FUNCIONAR)
SELECT * FROM acesso_hospedes_por_cpf('00000000001');
-- RESULTADO ESPERADO: Sucesso - Retorna dados das reservas do hospede

-- TESTE 12: Prova de filtragem - Acessar dados de outro cliente
SELECT * FROM acesso_hospedes_por_cpf('00000000002');
-- RESULTADO ESPERADO: Sucesso - Funcao retorna dados do CPF especificado
-- OBSERVACAO: A seguranca depende da aplicacao passar o CPF correto do usuario logado

RESET ROLE;

-- ============================================================================
-- CONSULTA DE AUDITORIA: Verificar privilegios atribuidos
-- ============================================================================

SELECT grantee, table_schema, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
ORDER BY grantee, table_name, privilege_type;

-- ============================================================================
-- TESTES DAS NOVAS FUNCIONALIDADES
-- ============================================================================

-- TESTE 13: Dashboard do Hotel (como gerente)
SET ROLE gerente;
SELECT * FROM vw_dashboard_hotel;
-- RESULTADO ESPERADO: Sucesso - Exibe estatisticas agregadas do hotel
RESET ROLE;

-- TESTE 14: Taxa de Ocupacao por Tipo (como recepcionista)
SET ROLE recepcionista;
SELECT * FROM vw_ocupacao_por_tipo;
-- RESULTADO ESPERADO: Sucesso - Exibe taxa de ocupacao por tipo de quarto
RESET ROLE;

-- TESTE 15: Historico de Reservas (como gerente)
SET ROLE gerente;
SELECT * FROM vw_historico_reservas LIMIT 10;
-- RESULTADO ESPERADO: Sucesso - Exibe historico de reservas
RESET ROLE;

-- TESTE 16: Cliente tenta acessar dashboard (DEVE FALHAR)
SET ROLE cliente;
SELECT * FROM vw_dashboard_hotel;
-- RESULTADO ESPERADO: ERRO - permissao negada
RESET ROLE;

-- TESTE 17: Funcao de cancelamento de reserva (como cliente)
SET ROLE cliente;
SELECT * FROM cancelar_reserva_cliente('00000000001', 1);
-- RESULTADO ESPERADO: Sucesso ou mensagem de erro controlada
RESET ROLE;
