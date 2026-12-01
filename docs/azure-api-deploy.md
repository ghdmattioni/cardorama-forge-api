# Deploy da API no Azure Container Apps

A API (FastAPI + simulador Forge) roda no **Azure Container Apps**, plano Consumption.
O workflow `.github/workflows/azure-api-deploy.yml` testa, gera a imagem Docker, publica
no GitHub Container Registry (ghcr.io) e cria ou atualiza o Container App.

## Por que Container Apps

| Opção | Grátis | Aguenta Forge (Java)? |
|---|---|---|
| **Container Apps (Consumption)** | 180.000 vCPU-s, 360.000 GiB-s e 2 milhões de requisições por mês, por assinatura | Sim: até 2 vCPU e 4 GiB por réplica, imagem até 8 GB |
| App Service F1 | 60 min de CPU por dia, 1 GB de RAM, sem SLA, não é para produção | Não: pouca memória para Java + Python |

Com 1 vCPU e 2 GiB por réplica, a cota grátis cobre cerca de **50 horas de réplica ligada
por mês**. Por isso o app escala até zero quando não há requisições. Consequências:

- A primeira requisição depois de um tempo parado demora alguns segundos (partida a frio).
- Os jobs de simulação ficam em memória; se a réplica desligar, jobs antigos somem.
  Por isso `max-replicas` é 1. Guardar jobs no banco resolve no futuro.
- Se o uso passar da cota, a cobrança é por segundo. Configure um alerta de orçamento
  (Cost Management > Budgets) de US$ 1 na assinatura.

O ambiente é criado sem Log Analytics (`--logs-destination none`) para não gerar custo.
Os logs ao vivo ficam em Container App > Monitoring > Log stream.

## Configuração (uma vez)

1. **Permissão do app `matchcards-github`**: no grupo de recursos do servidor `match`,
   Access control (IAM) > Add role assignment > **Contributor** > membro `matchcards-github`.
   Esse papel substitui o SQL Server Contributor (também cobre a regra de firewall).
2. **Token para o Azure baixar a imagem**: em GitHub > Settings > Developer settings >
   Personal access tokens > Tokens (classic) > Generate new token, marque só
   `read:packages`, sem expiração ou com expiração longa. Salve como secret
   **`GHCR_PULL_TOKEN`** no environment `azure-sql` do repositório.
3. Variáveis opcionais no mesmo environment (os padrões já servem):
   `AZURE_LOCATION` (`brazilsouth`), `AZURE_CONTAINERAPP_ENV` (`matchcards-env`),
   `AZURE_CONTAINERAPP_NAME` (`matchcards-api`).
4. **Firewall do Azure SQL**: em `match` > Networking, marque
   "Allow Azure services and resources to access this server". Atenção: isso libera
   qualquer recurso do Azure, inclusive de outros clientes; a senha do banco continua
   sendo a proteção. A alternativa mais fechada (rede virtual + private endpoint) tem custo.
5. Actions > azure-api-deploy > Run workflow. No fim, o resumo mostra a URL da API.
6. Segredos da API: em Container App > Settings > Secrets, crie
   `azure-sql-connection-string` (com o usuário `matchcards_api`), e em
   Containers > Environment variables adicione `AZURE_SQL_CONNECTION_STRING` apontando
   para esse secret, mais `ENTRA_TENANT_ID`, `ENTRA_TENANT_SUBDOMAIN`, `ENTRA_API_CLIENT_ID`
   e `CARDORAMA_API_KEY`. Os próximos deploys mantêm esses valores.

Depois disso, todo merge na `main` que mexe no código da API publica sozinho.
