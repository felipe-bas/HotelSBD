# HotelSBD - Sistema de Gerenciamento de Reservas de Hotel

Sistema de banco de dados relacional desenvolvido em PostgreSQL para gerenciamento completo de um hotel, incluindo controle de hospedes, quartos, reservas, sistema de seguranca baseado em roles (RBAC) e otimizacoes de desempenho com analise de planos de execucao.

## Informacoes do Projeto

| Campo | Valor |
|-------|-------|
| Disciplina | Sistema de Banco de Dados (SBD) |
| Periodo | 2025.1 |
| SGBD | PostgreSQL 16.1 |

### Autores

- Felipe Rodrigues Bastos
- Joao Vitor Seiji Sato Calvaro
- Mauricio Cawanga Kessongo

---

## Estrutura do Projeto

```
HotelSBD/
├── README.md
├── .gitignore
├── sql/
   ├── 01_schema.sql          # Estrutura do banco (tabelas, indices, triggers)
   ├── 02_security.sql        # Configuracao de roles e permissoes RBAC
   ├── 03_functions.sql       # Funcoes de consulta parametrizadas
   ├── 04_tests.sql           # Scripts de teste de seguranca
   ├── 05_optimization.sql    # Indices de otimizacao e view materializada
   ├── schema.sql             # Dump do schema (pg_dump --schema-only)
   ├── data.sql               # Dump dos dados (pg_dump --data-only)
   └── full_dump.sql          # Dump completo do banco
```


---

## Modelo de Dados

### Diagrama Entidade-Relacionamento

```
┌─────────────────┐        ┌───────────────────┐
│    Hospede      │───────<│ Telefone_Hospede  │
├─────────────────┤        └───────────────────┘
│ CPF_Hospede(PK) │
│ Nome            │
│ Data_Nascimento │
└────────┬────────┘
         │ 1
         │
         │ N
┌────────┴────────┐        ┌─────────────────┐
│     Reserva     │        │   Capacidade    │
├─────────────────┤        ├─────────────────┤
│ ID_Reserva (PK) │        │ Numero_Camas(PK)│
│ CPF_Hospede(FK) │        │ Capacidade      │
│ Valor_Total     │        └────────┬────────┘
│ Status          │                 │ 1
└────────┬────────┘                 │
         │ N                        │ N
         │      ┌───────────────────┴────────┐
         │      │          Quarto            │
         │      ├────────────────────────────┤
         │      │ Numero_Quarto (PK)         │
         │      │ Valor_Diaria               │
         │      │ Disponibilidade            │
         │      │ Numero_Camas (FK)          │
         │      │ Tipo                       │
         │      └─────────────┬──────────────┘
         │                    │ N
         │  N                 │
    ┌────┴────────────────────┴───┐
    │      Reserva_Quarto         │
    ├─────────────────────────────┤
    │ ID_Reserva (PK,FK)          │
    │ Numero_Quarto (PK,FK)       │
    │ Data_Entrada (PK)           │
    │ Data_Saida                  │
    └─────────────────────────────┘
```

### Descricao das Tabelas

| Tabela | Descricao | Restricoes |
|--------|-----------|------------|
| `hospede` | Dados pessoais dos hospedes | CPF como PK; idade minima 18 anos |
| `telefone_hospede` | Telefones dos hospedes (multivalorado) | FK com CASCADE em delete |
| `quarto` | Informacoes dos quartos | Tipos: Simples, Suite, Cobertura; valor > 0 |
| `capacidade` | Relaciona numero de camas com capacidade | numero_camas > 1 |
| `reserva` | Registro de reservas | Status: Ativa ou Cancelada; valor >= 0 |
| `reserva_quarto` | Relacionamento N:N entre reservas e quartos | data_saida > data_entrada |

---

## Arquitetura de Seguranca

O sistema implementa controle de acesso baseado em roles (RBAC) seguindo o principio do menor privilegio.

### Hierarquia de Roles

```
                    ┌─────────────────┐
                    │   admin_hotel   │
                    │  (Proprietario) │
                    └────────┬────────┘
                             │
        ┌────────────────────┼────────────────────┐
        │                    │                    │
        ▼                    ▼                    ▼
┌───────────────┐    ┌───────────────┐    ┌───────────────┐
│    gerente    │    │ recepcionista │    │    cliente    │
│  (CRUD Total) │    │  (Operacao)   │    │(Acesso Indireto)
└───────────────┘    └───────────────┘    └───────┬───────┘
                                                  │
                                          ┌───────▼───────┐
                                          │    anonimo    │
                                          │(Somente Leitura)
                                          └───────────────┘
```

### Matriz de Permissoes

| Role | Hospede | Telefone | Quarto | Reserva | Reserva_Quarto | Capacidade |
|------|---------|----------|--------|---------|----------------|------------|
| gerente | SIUD | SIUD | SIUD | SIUD | SIUD | SIUD |
| recepcionista | SIU | SIU | S + U(disp) | SIU | SIUD | S |
| cliente | via funcao | - | S | via funcao | via funcao | S |
| anonimo | - | - | S | - | - | S |

**Legenda:** S=SELECT, I=INSERT, U=UPDATE, D=DELETE, SIUD=Todos

### Mapeamento de Funcionalidades da Aplicacao vs. Perfis

| Funcionalidade | Perfil | Permissoes | Justificativa |
|----------------|--------|------------|---------------|
| Primeiro Acesso: Visualizar quartos e precos | anonimo | SELECT em Quarto e Capacidade | Acesso de leitura a dados publicos |
| Tela "Minhas Reservas" (Cliente Logado) | cliente | EXECUTE em acesso_hospedes_por_cpf() | Funcao garante acesso apenas aos dados do cliente logado |
| Tela de Check-in (CRUD) | recepcionista | SELECT em Reserva/Hospede, UPDATE em Quarto(Disponibilidade) | Registrar check-in e marcar quarto como ocupado |
| Tela de Cadastro de Hospede | recepcionista | INSERT em Hospede e Telefone_Hospede | Tarefa operacional padrao do recepcionista |
| Tela de Relatorios Financeiros | gerente | SELECT irrestrito em Reserva e relacionadas | Relatorios estrategicos de gestao financeira |
| Tela de Gestao de Tarifas | gerente | UPDATE em Quarto | Permissao estrategica exclusiva do perfil gerencial |

### Funcao de Acesso Seguro para Clientes

O cliente nunca tem acesso direto as tabelas sensiveis. O acesso e mediado pela funcao `acesso_hospedes_por_cpf()`:

```sql
SELECT * FROM acesso_hospedes_por_cpf('00000000001');
```

Caracteristicas:
- Utiliza `SECURITY DEFINER` para execucao com privilegios controlados
- Filtragem por CPF garante isolamento de dados entre clientes
- Role auxiliar `cliente_auxiliar` possui SELECT nas tabelas, herdada pelo `admin_hotel`

---

## Funcoes de Consulta

### Consulta 1: Hospedes por Intervalo de Valor

**Enunciado:** Recuperar hospedes com reserva de valor total dentro de um intervalo, apenas reservas ativas.

```sql
SELECT * FROM busca_hospedes_por_valor(100.00, 500.00);
```

### Consulta 2: Hospedes com Filtro Composto

**Enunciado:** Recuperar cada hospede com a quantidade e o valor total de suas reservas, incluindo apenas quem satisfaz o nome pesquisado ou um valor acima do requerido.

```sql
SELECT * FROM busca_hospedes_com_filtro('Silva', 1500.00);
```

### Consulta 3: Quartos Mais Reservados

**Enunciado:** Recuperar os quartos mais reservados, exibindo a quantidade de reservas por quarto, ordenando do mais reservado para o menos reservado, filtrando por quantidade minima de reservas, tipo de quarto e valor minimo da diaria.

```sql
SELECT * FROM busca_quartos_mais_reservados(5, 'Suite', 150.00);
```

### Funcao de Cancelamento Seguro

Permite que clientes cancelem apenas suas proprias reservas:

```sql
SELECT * FROM cancelar_reserva_cliente('00000000001', 1);
-- Retorna: sucesso (BOOLEAN), mensagem (TEXT)
```

---

## VIEWs Gerenciais

### Dashboard do Hotel

Agregacao de estatisticas para visualizacao rapida:

```sql
SELECT * FROM vw_dashboard_hotel;
```

| Coluna | Descricao |
|--------|-----------|
| total_hospedes | Total de hospedes cadastrados |
| reservas_ativas | Numero de reservas com status Ativa |
| reservas_canceladas | Numero de reservas canceladas |
| quartos_disponiveis | Quartos com disponibilidade = true |
| quartos_ocupados | Quartos ocupados |
| faturamento_reservas_ativas | Soma do valor_total das reservas ativas |

### Taxa de Ocupacao por Tipo

Calcula ocupacao agrupada por tipo de quarto:

```sql
SELECT * FROM vw_ocupacao_por_tipo;
```

**Exemplo de saida:**
| tipo | total_quartos | quartos_ocupados | taxa_ocupacao_percent |
|------|---------------|------------------|----------------------|
| Suite | 3313 | 1686 | 50.89 |
| Simples | 3268 | 1641 | 50.21 |
| Cobertura | 3419 | 1700 | 49.72 |

### Historico de Reservas

Facilita consultas de historico para atendimento:

```sql
SELECT * FROM vw_historico_reservas WHERE cpf_hospede = '00000000001';
```


## Otimizacao de Desempenho

### Indices Criados

| Indice | Tabela | Tipo | Colunas | Finalidade |
|--------|--------|------|---------|------------|
| `idx_hospede_cpf_nome` | hospede | B-tree | cpf, nome | Busca por identificacao |
| `idx_hospede_nome_trgm` | hospede | GIN (trigram) | nome | Busca por similaridade (ILIKE '%texto%') |
| `idx_reserva_valor_total` | reserva | B-tree | valor_total | Filtros por faixa de valor |
| `idx_reserva_cpf_id_valor` | reserva | B-tree | cpf, id, valor | Consultas compostas |
| `idx_reserva_valor_cpf` | reserva | B-tree | valor, cpf | Ordenacao por valor |

### Extensao pg_trgm

Utilizada para buscas por similaridade de texto:

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE INDEX idx_hospede_nome_trgm ON hospede USING gin (nome gin_trgm_ops);
```

Permite consultas eficientes com padrao `ILIKE '%texto%'` atraves de trigramas.

### Resultados de Otimizacao

Criacao de indice composto para `status` e `valor_total`:

```sql
CREATE INDEX idx_reserva_status_valortotal ON reserva (status, valor_total);
```

| Escopo | Antes | Depois | Melhora |
|--------|-------|--------|---------|
| Menor Intervalo | 202.4 ms | 100.4 ms | 50.2% |
| Intervalo Medio | 237 ms | 96 ms | 59.5% |
| Maior Intervalo | 335 ms | 335 ms | 0% (Seq Scan escolhido pelo otimizador) |

**Explicacao:** Para consultas que retornam poucos registros, o PostgreSQL utiliza Bitmap Index Scan sobre a arvore B-tree. Para consultas que retornam muitos registros (5-15% ou mais), o otimizador prefere Seq Scan por ser mais eficiente.

### Resultados de Otimizacao

| Seletividade | Filtro | Antes | Depois |
|--------------|--------|-------|--------|
| Baixa | `ILIKE '%a%' OR valor > 100` | 171 ms | Sem melhora significativa |
| Media | `ILIKE '%b%' OR valor > 1500` | 128 ms | Sem melhora significativa |
| Alta | `ILIKE '%silva%' OR valor > 4000` | 44 ms | Sem melhora significativa |

**Explicacao:** O operador OR com ILIKE usando wildcard no inicio (`'%texto%'`) forca Seq Scan mesmo com indice trigram, pois o otimizador estima custo menor para varredura sequencial.

### View Materializada

Para consultas de grande escopo onde indices nao sao efetivos:

```sql
CREATE MATERIALIZED VIEW mv_reservas_ativas_faixa_valor AS
SELECT h.CPF_Hospede, h.Nome, h.Data_Nascimento,
       r.Valor_Total, r.Status, rq.Numero_Quarto
FROM Hospede h
JOIN Reserva r ON h.CPF_Hospede = r.CPF_Hospede
JOIN Reserva_Quarto rq ON rq.ID_Reserva = r.ID_Reserva
WHERE r.Valor_Total BETWEEN 1000.00 AND 6000.00
  AND r.Status = 'Ativa';
```

**Resultado:** Melhora de ~58% no tempo de consulta (de ~350ms para ~213ms).

**Desvantagem:** Nao se atualiza automaticamente; requer `REFRESH MATERIALIZED VIEW` periodico.

### Resultados de Otimizacao

**Problema identificado:** O maior gargalo era o Parallel Seq Scan na tabela `reserva_quarto` (1 milhao de registros), necessario para calcular a contagem de reservas por quarto.

**Solucao com View Materializada:**

```sql
CREATE MATERIALIZED VIEW mv_reservas_agrupadas AS
SELECT numero_quarto, COUNT(*) AS qtd_reservas
FROM reserva_quarto
GROUP BY numero_quarto;
```

| Cenario | Antes | Com Indices | Com View Materializada | Melhora Total |
|---------|-------|-------------|------------------------|---------------|
| Pior Caso | 513.67 ms | 400.67 ms | 118.17 ms | 77% |
| Caso Medio | 484.67 ms | 445 ms | 141.83 ms | 71% |
| Melhor Caso | 421.33 ms | 424.76 ms | 142.50 ms | 66% |

**Conclusao:** Os indices (`idx_quarto_tipo_valor`, `idx_reserva_numero_quarto`) trouxeram melhora limitada pois o gargalo principal era o GROUP BY. A view materializada eliminou completamente esse gargalo ao pre-processar a contagem.

---

## Trigger de Calculo Automatico

O trigger `trigger_calcular_valor_reserva` calcula automaticamente o valor total da reserva:

```sql
valor_total = valor_diaria * (data_saida - data_entrada)
```

- **Evento:** BEFORE INSERT ou UPDATE em `reserva_quarto`
- **Funcao:** `calcular_valor_reserva()`

---

## Instalacao e Configuracao

### Pre-requisitos

- PostgreSQL 16 ou superior
- Extensao `pg_trgm` (instalada automaticamente)

### Restaurar Banco Completo

```bash
createdb -U postgres HotelSBD
psql -U postgres -d HotelSBD -f sql/full_dump.sql
```

### Instalacao Passo a Passo

```bash
# 1. Criar banco
createdb -U postgres HotelSBD

# 2. Executar schema
psql -U postgres -d HotelSBD -f sql/01_schema.sql

# 3. Configurar seguranca
psql -U postgres -d HotelSBD -f sql/02_security.sql

# 4. Criar funcoes
psql -U postgres -d HotelSBD -f sql/03_functions.sql

# 5. Carregar dados
psql -U postgres -d HotelSBD -f sql/data.sql

# 6. Executar testes
psql -U postgres -d HotelSBD -f sql/04_tests.sql
```

---

## Conexao via Aplicacao

```python
import psycopg2

conn = psycopg2.connect(
    dbname="HotelSBD",
    user="admin_hotel",
    password="hazard10",  # Em producao, usar variavel de ambiente
    host="localhost"
)

cursor = conn.cursor()
cursor.execute("SELECT * FROM busca_hospedes_por_valor(100, 500)")
resultados = cursor.fetchall()
```

---

## Testes de Seguranca

Os testes validam o funcionamento correto do RBAC:

| Role | Acao | Resultado Esperado |
|------|------|-------------------|
| anonimo | SELECT Quarto | Sucesso |
| anonimo | SELECT Hospede | Erro: permissao negada |
| recepcionista | UPDATE Disponibilidade | Sucesso |
| recepcionista | UPDATE Valor_Diaria | Erro: permissao negada |
| recepcionista | DELETE Hospede | Erro: permissao negada |
| gerente | UPDATE Valor_Diaria | Sucesso |
| gerente | INSERT Hospede | Sucesso |
| cliente | SELECT Hospede | Erro: permissao negada |
| cliente | acesso_hospedes_por_cpf() | Sucesso |

---

## Especificacoes do Ambiente de Testes

| Componente | Especificacao |
|------------|---------------|
| Processador | Intel Core i5-10210U @ 1.60GHz |
| RAM | 8 GB |
| Armazenamento | 238 GB SSD NVMe |
| Sistema | Windows 64-bit |
| PostgreSQL | 16.1 |

---

## Referencias

- PostgreSQL Documentation: https://www.postgresql.org/docs/16/
- pg_trgm Extension: https://www.postgresql.org/docs/current/pgtrgm.html
- Role-Based Access Control: https://en.wikipedia.org/wiki/Role-based_access_control

---

## Licenca

Este projeto foi desenvolvido para fins academicos na disciplina de Sistema de Banco de Dados (SBD) 2025.1.
