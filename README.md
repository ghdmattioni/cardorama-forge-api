# Cardorama

Catálogo, coleção e pastas virtuais de cards: site e app ligados à mesma API e ao mesmo banco.

| Parte | Pasta | Tecnologia |
|---|---|---|
| Site | `apps/web` | Next.js 16 + Tailwind CSS 4 |
| App (iOS/Android) | `apps/mobile` | Expo SDK 58 + Expo Router |
| API | `apps/api` | Hono + Better Auth (login com Google) |
| Banco | `packages/db` | Turso (SQLite) + Drizzle ORM |
| Código comum | `packages/shared` | Tipos, validação (Zod), cliente da API, regras da pasta |

```
Site (Next.js) ──┐
                 ├── /api ──► API (Hono) ──► Turso
App (Expo) ──────┘
```

O site repassa `/api/*` para a API. O app também usa o endereço do site. Assim existe um único domínio público, o cookie de login é da própria casa e o retorno do Google sempre cai no mesmo lugar.

## O que já funciona

- **Login com Google** no site e no app. No app, a sessão fica guardada no armazenamento seguro do aparelho.
- **Catálogo de Magic** importado do Scryfall (bulk data), com busca por nome em português ou inglês.
- **Coleção**: cada exemplar é um registro, e duplicatas são permitidas. Um clique alterna entre **Tenho** (colorida) e **Não tenho** (preto e branco). O menu permite editar data, preço e descrição, duplicar e remover (com confirmação).
- **Pastas virtuais** de 4, 9, 12 ou 16 bolsos por página:
  - No site, arraste a carta entre os bolsos. Se o bolso estiver ocupado, as duas trocam de lugar.
  - No app, segure a carta e toque no bolso de destino.
  - A animação de folhear dura 1 segundo. O marcador lateral fica à esquerda nas páginas ímpares e à direita nas pares.
- **Cartão textual** quando falta a imagem: custo de mana em texto, cor da carta na moldura interna e borda externa sempre preta.
- **Idioma dos nomes**: o padrão é o idioma do aparelho e pode ser trocado. Em português, o nome em inglês aparece menor, logo abaixo.

## Como rodar

Pré-requisitos: Node 22 e pnpm 10 (`corepack enable`).

```bash
pnpm install
cp .env.example .env        # preencha as variáveis
pnpm db:migrate             # cria as tabelas
pnpm db:import              # importa o catálogo do Scryfall (~110 mil cartas)
pnpm db:import -- --with-pt # opcional: nomes em português (arquivo grande do Scryfall)
pnpm dev                    # API em :8787, site em :3000, Expo em seguida
```

Sem `TURSO_DATABASE_URL`, tudo funciona com um arquivo local em `data/local.db`.

### Turso

```bash
turso db create cardorama
turso db show cardorama --url    # -> TURSO_DATABASE_URL
turso db tokens create cardorama # -> TURSO_AUTH_TOKEN
```

### Google

No Google Cloud Console, crie uma credencial **OAuth 2.0 (Aplicativo da Web)** e cadastre os URIs de redirecionamento:

- `http://localhost:3000/api/auth/callback/google` (desenvolvimento)
- `https://cardorama.com.br/api/auth/callback/google` (produção)

### App no celular

Crie `apps/mobile/.env` com `EXPO_PUBLIC_API_URL=http://IP-DO-SEU-COMPUTADOR:3000` e rode `pnpm --filter @cardorama/mobile start`.

## Publicar (Railway)

Crie dois serviços apontando para este repositório e branch:

| Serviço | Comando de build | Comando de start | Variáveis |
|---|---|---|---|
| `api` | `pnpm install --frozen-lockfile` | `pnpm --filter @cardorama/api start` | `TURSO_*`, `BETTER_AUTH_*`, `GOOGLE_*` |
| `web` | `pnpm install --frozen-lockfile && pnpm --filter @cardorama/web build` | `pnpm --filter @cardorama/web start` | `API_URL` = endereço interno da API |

O domínio público (`cardorama.com.br`) fica só no serviço `web`. A API pode ficar sem domínio público.

## Comandos úteis

| Comando | O que faz |
|---|---|
| `pnpm typecheck` | Confere os tipos de todos os pacotes |
| `pnpm db:generate` | Gera uma migração depois de mudar `packages/db/src/schema.ts` |
| `pnpm db:migrate` | Aplica as migrações no banco |
| `pnpm db:import` | Atualiza cartas e último preço a partir do Scryfall |

## Próximos passos sugeridos

- Outros jogos (Pokémon, Lorcana, Sorcery). A tabela `cards` já tem a coluna `game`.
- Histórico de preços e preços da LigaMagic.
- Importação e exportação (TXT, CSV, XLSX).
- Ordenação da pasta (edição, número, cor, raridade) e "Limites do colecionador".
