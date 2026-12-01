-- MatchCards: coleções (MatchCollect) e ajustes de decks para o MVP.
-- Rodar depois de 001_schema.sql. user_id é o id do usuário no provedor de login (vem do token).

-- Perfil do usuário: absorve user_preferences.
CREATE TABLE user_profiles (
  user_id uuid PRIMARY KEY,
  display_name text CHECK (display_name IS NULL OR length(btrim(display_name)) BETWEEN 1 AND 60),
  preferred_language text NOT NULL DEFAULT 'pt',
  preferred_currency text NOT NULL DEFAULT 'BRL' CHECK (preferred_currency ~ '^[A-Z]{3}$'),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Coleções: uma pasta/álbum, lista ou lista de desejos por linha.
CREATE TABLE collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
  kind text NOT NULL DEFAULT 'binder' CHECK (kind IN ('binder', 'list', 'wishlist')),
  game text NOT NULL DEFAULT 'mtg',
  -- Filtro que define uma coleção-modelo (edição, tribo, artista...), em JSON.
  template jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, user_id)
);
CREATE INDEX collections_owner_idx ON collections (user_id, updated_at DESC);

-- Pastas físicas dentro de uma coleção (9 bolsos por página por padrão).
CREATE TABLE collection_binders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  collection_id uuid NOT NULL REFERENCES collections (id) ON DELETE CASCADE,
  name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
  pockets_per_page smallint NOT NULL DEFAULT 9 CHECK (pockets_per_page BETWEEN 1 AND 24),
  sort_order int NOT NULL DEFAULT 0,
  UNIQUE (collection_id, id)
);

-- Um exemplar físico por linha, com idioma, acabamento, condição e posição.
CREATE TABLE collection_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  collection_id uuid NOT NULL REFERENCES collections (id) ON DELETE CASCADE,
  binder_id uuid,
  printing_id uuid NOT NULL REFERENCES mtg_printings (id) ON DELETE RESTRICT,
  lang text NOT NULL DEFAULT 'en',
  finish text NOT NULL DEFAULT 'nonfoil' CHECK (finish IN ('nonfoil', 'foil', 'etched')),
  condition text NOT NULL DEFAULT 'NM' CHECK (condition IN ('M', 'NM', 'SP', 'MP', 'HP', 'D')),
  owned boolean NOT NULL DEFAULT true,
  page int CHECK (page IS NULL OR page >= 1),
  pocket smallint CHECK (pocket IS NULL OR pocket >= 1),
  acquired_price numeric(12,2) CHECK (acquired_price IS NULL OR acquired_price >= 0),
  acquired_currency text CHECK (acquired_currency IS NULL OR acquired_currency ~ '^[A-Z]{3}$'),
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT collection_items_binder_fk FOREIGN KEY (binder_id)
    REFERENCES collection_binders (id) ON DELETE SET NULL,
  CONSTRAINT collection_items_position_needs_binder CHECK (page IS NULL OR binder_id IS NOT NULL)
);
CREATE UNIQUE INDEX collection_items_pocket_unique ON collection_items (binder_id, page, pocket)
  WHERE binder_id IS NOT NULL AND page IS NOT NULL AND pocket IS NOT NULL;
CREATE INDEX collection_items_collection_printing_idx ON collection_items (collection_id, printing_id);
CREATE INDEX collection_items_printing_idx ON collection_items (printing_id);

-- Importações TXT/CSV/XLSX: guarda o resumo e as linhas que não casaram.
CREATE TABLE collection_imports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  collection_id uuid NOT NULL REFERENCES collections (id) ON DELETE CASCADE,
  source_format text NOT NULL CHECK (source_format IN ('txt', 'csv', 'xlsx', 'ligamagic')),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'done', 'failed')),
  lines_total int NOT NULL DEFAULT 0,
  lines_imported int NOT NULL DEFAULT 0,
  unmatched jsonb NOT NULL DEFAULT '[]',
  created_at timestamptz NOT NULL DEFAULT now(),
  finished_at timestamptz
);

-- Decks: formato aberto (referência a matchdeck_format_profiles), visibilidade e board de comandante.
ALTER TABLE decks DROP CONSTRAINT decks_format_check;
ALTER TABLE decks ADD COLUMN visibility text NOT NULL DEFAULT 'private'
  CHECK (visibility IN ('private', 'unlisted', 'public'));
ALTER TABLE deck_cards DROP CONSTRAINT deck_cards_board_check;
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_board_check
  CHECK (board IN ('commander', 'main', 'sideboard', 'maybeboard'));

-- Preços: último preço por impressão/acabamento/fonte e snapshot semanal (histórico diário bruto fica em arquivos).
CREATE TABLE price_latest (
  printing_id uuid NOT NULL REFERENCES mtg_printings (id) ON DELETE CASCADE,
  finish text NOT NULL,
  source text NOT NULL,
  currency text NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  price_date date NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (printing_id, finish, source)
);
CREATE TABLE price_weekly (
  printing_id uuid NOT NULL REFERENCES mtg_printings (id) ON DELETE CASCADE,
  finish text NOT NULL,
  source text NOT NULL,
  week_start date NOT NULL,
  currency text NOT NULL CHECK (currency ~ '^[A-Z]{3}$'),
  amount numeric(14,2) NOT NULL CHECK (amount > 0),
  PRIMARY KEY (printing_id, finish, source, week_start)
);
