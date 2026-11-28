# Cardorama Forge Simulation API

Integração **experimental** de simulações Magic: The Gathering via motor Forge oficial, isolado em processo Java. Não representa um fork nem uma atualização do módulo Java de jwgerlach00/card-forge.

## Status

Servidor HTTP, validação, autenticação por `X-API-Key` e execução de subprocesso implementados. **Partidas reais foram executadas no Railway; simulador detalhado segue em homologação**. `/readyz` apenas verifica a presença do JAR; use o teste real de partida antes de considerar o motor funcional. Jobs em memória se perdem no restart; não usar em produção multiusuário.

## Deploy (Railway)

- Serviço existente: `cardorama-forge / staging / forge-simulation-api`
- Fonte: este repositório, branch `main`.
- Dockerfile: instala Java 17, Python 3.12 e obtém a release oficial Forge 2.0.16 no build.
- Configure **CARDORAMA_API_KEY** como segredo privado; nunca coloque a chave no GitHub.
- Variáveis: `FORGE_HEAP_MB=512`, `FORGE_GAME_CLOCK=300` (5 minutos por partida), `FORGE_TIMEOUT=3600` (limite total do lote).
- Limite atual Railway: 1 GB de RAM. Pode ser insuficiente para Commander.
- Não exponha domínio público para simulações antes de quotas, armazenamento persistente e autenticação por usuário.

### Endpoints

- `GET /healthz`: aplicação ativa.
- `GET /readyz`: verifica se o arquivo JAR foi localizado.
- `POST /v1/simulations`: enfileira até 100 jogos, requer `X-API-Key`.
- `GET /v1/simulations/{id}`: obtém resultado, requer `X-API-Key`.

Exemplo JSON: `{"format":"commander","games":1,"decks":[{"name":"Deck A","decklist":"[Commander]\\n1 ...\\n[Main]\\n..."},{"name":"Deck B","decklist":"..."}]}` (cada deck deve totalizar 100 cartas).

## Pontos críticos

1. Verificar build e layout da release oficial; o Docker falha se não identificar o JAR executável.
2. Rodar partida real e analisar logs de cartas/decks antes da homologação.
3. Implementar fila persistente e controle de usuários no Cardorama.
4. Avaliar licença GPL-3.0 do Forge e condições de uso.

## Banco de dados (cardorama_db)

Camada de acesso às tabelas **já existentes** no Supabase (projeto MatchDeck, Postgres 17, schema `public`). Este repositório não cria nem migra tabelas: o schema e o import do Scryfall (`catalog_sync_runs`) são mantidos no Supabase. Independente do código Forge: nada em `cardorama_db/` importa `api.py`, `parsing.py` ou `details.py`, e a imagem Docker atual não o inclui.

- Dependências: `pip install -r requirements-db.txt`
- Conexão: `DATABASE_URL` (string de conexão Postgres do Supabase; `postgres://` e `postgresql://` são aceitos).
- Models parciais (só as colunas usadas) em `cardorama_db/models.py`: `mtg_cards`, `mtg_sets`, `mtg_printings`, `mtg_card_localizations`, `decks`, `deck_categories`, `deck_cards`.
- Helpers em `cardorama_db/queries.py`: `resolve_card` (busca por nome), `get_user_deck`, `active_decks`, `deck_lines` e `to_decklist_text` (formato aceito por `convert`). O comandante vem de `decks.commander_oracle_id`; `deck_cards.board` aceita só main/sideboard/maybeboard.
- RLS: uma conexão Postgres direta ignora as políticas `auth.uid()` do Supabase. Todo acesso a decks precisa filtrar por `user_id` no código (use `get_user_deck`).
- Coleções ficam no Turso e ainda não estão mapeadas.
- Testes: `TEST_DATABASE_URL=postgresql://.../cardorama_test pytest test_cardorama_db.py`. Use um Postgres local descartável, porque o teste apaga e recria as tabelas.
