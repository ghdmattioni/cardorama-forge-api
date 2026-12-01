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
| `scripts/migrate_to_azure.py` | Aplica os arquivos SQL pendentes (`--migrate`, registrados em `schema_migrations`) e copia os dados do Supabase e do Turso; idempotente, com `--dry-run` |
| `.github/workflows/azure-sql-migrate.yml` | Roda o script no GitHub Actions: `--migrate` a cada merge que muda `migrations/azure-sql/`, e as outras tarefas à mão |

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

## Automação no GitHub

O workflow `azure-sql-migrate` faz tudo sem máquina própria:

- **Merge na main** que mexe em `migrations/azure-sql/` aplica os arquivos SQL novos.
- **Actions > azure-sql-migrate > Run workflow** roda à mão: `migrate`, `dry-run` (só conta linhas) ou `copy-data` (copia Supabase e Turso).
- O job entra no Azure por OIDC, sem senha do Azure guardada no GitHub. Ele libera o IP do runner no
  firewall do servidor só durante a execução e remove a regra no fim, mesmo se falhar.

### O que criar no Azure (uma vez)

Tudo no diretório (tenant) onde está a assinatura do Azure, não no tenant do Entra External ID.

1. **Registro de aplicativo:** Microsoft Entra ID > Registros de aplicativo > Novo registro, nome
   `matchcards-github`. Anote o *ID do aplicativo (cliente)* e o *ID do diretório (locatário)*.
2. **Credencial federada:** no app, Certificados e segredos > Credenciais federadas > Adicionar >
   cenário *GitHub Actions implantando recursos do Azure*. Organização `ghdmattioni`, repositório
   `cardorama-forge-api`, tipo de entidade *Environment*, nome `azure-sql`.
3. **Permissão no servidor SQL:** no servidor `match` > Controle de acesso (IAM) > Adicionar atribuição
   de função > *SQL Server Contributor* > membro `matchcards-github`. Isso só permite mexer em
   configurações do servidor, como o firewall.
4. **Usuário do banco para a migração:** no Editor de consultas do banco, rode
   `CREATE USER migrator WITH PASSWORD = '<senha forte>'; ALTER ROLE db_owner ADD MEMBER migrator;`.
5. **Cota grátis:** no banco, em *Free offer*, escolha pausar até o mês seguinte quando a cota acabar.

### O que cadastrar no GitHub

Em Settings > Secrets and variables > Actions do repositório:

| Tipo | Nome | Valor |
| --- | --- | --- |
| Secret | `AZURE_CLIENT_ID` | ID do aplicativo do passo 1 |
| Secret | `AZURE_TENANT_ID` | ID do diretório do passo 1 |
| Secret | `AZURE_SUBSCRIPTION_ID` | ID da assinatura (Assinaturas no portal) |
| Secret | `AZURE_SQL_CONNECTION_STRING` | `Driver={ODBC Driver 18 for SQL Server};Server=tcp:match.database.windows.net,1433;Database=<nome do banco>;Uid=migrator;Pwd=<senha>;Encrypt=yes;TrustServerCertificate=no;Connection Timeout=120;` |
| Secret | `SUPABASE_DB_URL` | String de conexão Postgres do Supabase (Project Settings > Database) |
| Secret | `TURSO_DATABASE_URL` | `libsql://<banco>.turso.io` |
| Secret | `TURSO_AUTH_TOKEN` | Token de leitura do Turso |
| Variable | `AZURE_RESOURCE_GROUP` | Grupo de recursos do servidor `match` |
| Variable | `AZURE_SQL_SERVER` | `match` |

O `Connection Timeout=120` dá tempo para o banco acordar da pausa automática.

### Ordem recomendada

1. Cadastrar o que está acima.
2. Fazer o merge deste PR: o workflow cria as tabelas.
3. Rodar `dry-run` à mão e conferir as contagens.
4. Rodar `copy-data` à mão.
5. Apontar API e serviços do Railway para o Azure SQL; desligar os jobs do Supabase e o Turso.

## Rodar fora do GitHub

Com o [ODBC Driver 18 for SQL Server](https://learn.microsoft.com/sql/connect/odbc/linux-mac/installing-the-microsoft-odbc-driver-for-sql-server)
instalado, o IP liberado no firewall e as mesmas variáveis de ambiente:

```sh
pip install -r scripts/requirements-migration.txt
python scripts/migrate_to_azure.py --migrate
python scripts/migrate_to_azure.py --dry-run
python scripts/migrate_to_azure.py
```

## Testes feitos

Não houve um SQL Server disponível nesta sessão. O T-SQL foi gerado por script, conferido com o
parser `sqlglot` (dialeto T-SQL) e revisado contra as regras do SQL Server (tamanho de chave, palavras
reservadas, caminhos de cascata). A validação final acontece no primeiro `--migrate` contra o banco vazio; cada arquivo roda numa
transação, então uma falha não deixa nada pela metade. O controle de `schema_migrations` (pular o que
já rodou, desfazer o arquivo que falha) foi testado com uma conexão simulada, e o workflow passou no
`actionlint`.
As conversões de valores do script foram testadas localmente; a conexão com Azure SQL e Turso, não.
