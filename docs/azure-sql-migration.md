# Migração do banco para o Azure SQL Database

Decisão de 2026-12-01: o MatchCards passa a ter um banco único no **Azure SQL Database**, na
oferta grátis para sempre (32 GB por banco, 100 mil vCore-segundos de serverless por mês). O login
vai para o **Microsoft Entra External ID**, com Google. Supabase e Turso saem depois da cópia.

## Limite de processamento

A oferta grátis dá cerca de 28 horas de 1 vCore por mês. Ao acabar, o banco faz uma de duas coisas,
conforme a configuração escolhida no portal:

- **Pausar até o mês seguinte** (recomendado no início): nunca cobra, mas o site fica sem banco até o dia 1.
- **Continuar com cobrança**: segue funcionando e cobra o excedente por segundo.

Para gastar pouco: deixar a pausa automática ligada (o banco dorme quando ninguém usa), fazer cache do
catálogo na API e rodar os importadores em lote, poucas vezes por dia. A primeira consulta depois de
uma pausa automática demora (o banco precisa acordar).

## O que há aqui

| Arquivo | Para que serve |
| --- | --- |
| `migrations/azure-sql/001_schema.sql` | As 69 tabelas do schema `public` do Supabase em T-SQL, com FKs e índices |
| `migrations/azure-sql/002_collections_and_decks.sql` | Tabelas novas: `user_profiles`, `collections`, `collection_binders`, `collection_items`, `collection_imports`, `price_latest`, `price_weekly`; decks com `visibility`, formato aberto e board `commander` |
| `scripts/migrate_to_azure.py` | Cria o schema (`--apply-schema`) e copia os dados do Supabase e do Turso; idempotente, com `--dry-run` |

## Conversões de Postgres para SQL Server

| Postgres | Azure SQL |
| --- | --- |
| `uuid` / `gen_random_uuid()` | `UNIQUEIDENTIFIER` / `NEWID()` |
| `text` | `NVARCHAR(MAX)`; `NVARCHAR(150)` ou `NVARCHAR(200)` quando a coluna entra em chave ou índice |
| `jsonb`, `text[]`, `integer[]` | `NVARCHAR(MAX)` com `CHECK (ISJSON(...) = 1)` |
| `timestamptz` / `now()` | `DATETIMEOFFSET` / `SYSDATETIMEOFFSET()` |
| `boolean` | `BIT` |
| identity | `IDENTITY(1,1)` |
| coluna gerada | coluna computada `PERSISTED` |
| `= ANY (ARRAY[...])`, `~ '^[A-Z]{3}$'`, `~* '^https?://'` | `IN (...)`, `LIKE '[A-Z][A-Z][A-Z]'` binário, `LIKE 'http%://%'` |
| `ON DELETE RESTRICT` | `ON DELETE NO ACTION` |

Outros ajustes:

- RLS e políticas não existem no destino: a API valida o token do Entra e filtra por `user_id`.
- FKs para `auth.users` removidas; `user_id` guarda o id do usuário do Entra.
- Onde o SQL Server recusaria dois caminhos de cascata até a mesma tabela, a FK fica `NO ACTION`
  e a API apaga os filhos antes (lista no fim de `001_schema.sql`).
- Chaves primárias com mais de 900 bytes ficam `NONCLUSTERED`.
- A coluna `identity` de `spellbook_variants` vai entre colchetes (palavra reservada).
- Índices não recriados: um duplicado, dois cobertos por outros, um nunca usado e a busca textual
  das regras (pode virar índice full-text depois).
- Colunas sempre vazias removidas de `mtg_printings`: `prices`, `image_uris`, `card_faces`.
- `mtg_card_localizations.lang` passa de `Portuguese (Brazil)` para `pt` na cópia.
- Dados dos experimentos de torneio não são copiados.

As 25 funções, 3 gatilhos e os jobs `pg_cron` do Supabase não vêm nesta migração. A lógica de
preços, tags e Spellbook vai para os workers do Railway, que gravam direto no Azure SQL.

## Passo a passo

1. Usar o Azure SQL `match.database.windows.net` (oferta grátis), com a opção de pausar ao fim da cota.
2. Liberar no firewall do servidor os IPs de quem roda a migração, da API e do Railway.
3. Instalar o [ODBC Driver 18 for SQL Server](https://learn.microsoft.com/sql/connect/odbc/linux-mac/installing-the-microsoft-odbc-driver-for-sql-server) e as dependências:
   `pip install -r scripts/requirements-migration.txt`.
4. Definir `AZURE_SQL_CONNECTION_STRING`, `SUPABASE_DB_URL`, `TURSO_DATABASE_URL` e `TURSO_AUTH_TOKEN`.
5. Rodar:
   ```sh
   python scripts/migrate_to_azure.py --apply-schema
   python scripts/migrate_to_azure.py --dry-run
   python scripts/migrate_to_azure.py
   ```
6. Apontar API e serviços do Railway para o Azure SQL; desligar os jobs do Supabase e o Turso.

## Testes feitos

Não houve um SQL Server disponível nesta sessão. O T-SQL foi gerado por script, conferido com o
parser `sqlglot` (dialeto T-SQL) e revisado contra as regras do SQL Server (tamanho de chave, palavras
reservadas, caminhos de cascata). A validação final acontece no `--apply-schema` contra o banco vazio.
As conversões de valores do script foram testadas localmente; a conexão com Azure SQL e Turso, não.
