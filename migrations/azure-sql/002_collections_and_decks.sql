-- MatchCards: coleções (MatchCollect), perfis, preços compactos e ajustes de decks (T-SQL).
-- Rodar depois de 001_schema.sql. user_id é o id do usuário no Entra External ID (vem do token).

-- Perfil do usuário: substitui user_preferences.
CREATE TABLE user_profiles (
  user_id UNIQUEIDENTIFIER NOT NULL CONSTRAINT user_profiles_pkey PRIMARY KEY,
  display_name NVARCHAR(60) NULL CONSTRAINT user_profiles_display_name_check
    CHECK (display_name IS NULL OR LEN(LTRIM(RTRIM(display_name))) >= 1),
  email NVARCHAR(320) NULL,
  preferred_language NVARCHAR(10) NOT NULL CONSTRAINT DF_user_profiles_lang DEFAULT N'pt',
  preferred_currency NCHAR(3) NOT NULL CONSTRAINT DF_user_profiles_currency DEFAULT N'BRL'
    CONSTRAINT user_profiles_currency_check CHECK (preferred_currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]'),
  created_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_user_profiles_created DEFAULT SYSDATETIMEOFFSET(),
  updated_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_user_profiles_updated DEFAULT SYSDATETIMEOFFSET()
);
GO

-- Coleções: um álbum, lista ou lista de desejos por linha.
CREATE TABLE collections (
  id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_collections_id DEFAULT NEWID() CONSTRAINT collections_pkey PRIMARY KEY,
  user_id UNIQUEIDENTIFIER NOT NULL,
  name NVARCHAR(120) NOT NULL CONSTRAINT collections_name_check CHECK (LEN(LTRIM(RTRIM(name))) >= 1),
  kind NVARCHAR(20) NOT NULL CONSTRAINT DF_collections_kind DEFAULT N'binder'
    CONSTRAINT collections_kind_check CHECK (kind IN ('binder', 'list', 'wishlist')),
  game NVARCHAR(20) NOT NULL CONSTRAINT DF_collections_game DEFAULT N'mtg',
  -- Filtro de uma coleção-modelo (edição, tribo, artista...), em JSON.
  template NVARCHAR(MAX) NULL CONSTRAINT collections_template_json CHECK (template IS NULL OR ISJSON(template) = 1),
  created_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_collections_created DEFAULT SYSDATETIMEOFFSET(),
  updated_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_collections_updated DEFAULT SYSDATETIMEOFFSET()
);
CREATE NONCLUSTERED INDEX collections_owner_idx ON collections (user_id, updated_at DESC);
GO

-- Pastas físicas dentro de uma coleção (9 bolsos por página por padrão).
CREATE TABLE collection_binders (
  id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_collection_binders_id DEFAULT NEWID() CONSTRAINT collection_binders_pkey PRIMARY KEY,
  collection_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT collection_binders_collection_fk REFERENCES collections (id) ON DELETE CASCADE,
  name NVARCHAR(120) NOT NULL CONSTRAINT collection_binders_name_check CHECK (LEN(LTRIM(RTRIM(name))) >= 1),
  pockets_per_page SMALLINT NOT NULL CONSTRAINT DF_collection_binders_pockets DEFAULT 9
    CONSTRAINT collection_binders_pockets_check CHECK (pockets_per_page BETWEEN 1 AND 24),
  sort_order INT NOT NULL CONSTRAINT DF_collection_binders_sort DEFAULT 0
);
CREATE NONCLUSTERED INDEX collection_binders_collection_idx ON collection_binders (collection_id, sort_order);
GO

-- Um exemplar físico por linha, com idioma, acabamento, condição e posição na pasta.
CREATE TABLE collection_items (
  id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_collection_items_id DEFAULT NEWID() CONSTRAINT collection_items_pkey PRIMARY KEY,
  collection_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT collection_items_collection_fk REFERENCES collections (id) ON DELETE CASCADE,
  -- Sem cascata: SQL Server não aceita dois caminhos (coleção -> pasta -> item e coleção -> item).
  -- Para apagar uma pasta, a API primeiro tira os itens dela (binder_id = NULL).
  binder_id UNIQUEIDENTIFIER NULL
    CONSTRAINT collection_items_binder_fk REFERENCES collection_binders (id),
  printing_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT collection_items_printing_fk REFERENCES mtg_printings (id),
  lang NVARCHAR(10) NOT NULL CONSTRAINT DF_collection_items_lang DEFAULT N'en',
  finish NVARCHAR(10) NOT NULL CONSTRAINT DF_collection_items_finish DEFAULT N'nonfoil'
    CONSTRAINT collection_items_finish_check CHECK (finish IN ('nonfoil', 'foil', 'etched')),
  condition NVARCHAR(3) NOT NULL CONSTRAINT DF_collection_items_condition DEFAULT N'NM'
    CONSTRAINT collection_items_condition_check CHECK (condition IN ('M', 'NM', 'SP', 'MP', 'HP', 'D')),
  owned BIT NOT NULL CONSTRAINT DF_collection_items_owned DEFAULT 1,
  page INT NULL CONSTRAINT collection_items_page_check CHECK (page IS NULL OR page >= 1),
  pocket SMALLINT NULL CONSTRAINT collection_items_pocket_check CHECK (pocket IS NULL OR pocket >= 1),
  acquired_price DECIMAL(12,2) NULL CONSTRAINT collection_items_price_check CHECK (acquired_price IS NULL OR acquired_price >= 0),
  acquired_currency NCHAR(3) NULL
    CONSTRAINT collection_items_currency_check CHECK (acquired_currency IS NULL OR acquired_currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]'),
  notes NVARCHAR(MAX) NULL,
  created_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_collection_items_created DEFAULT SYSDATETIMEOFFSET(),
  updated_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_collection_items_updated DEFAULT SYSDATETIMEOFFSET(),
  CONSTRAINT collection_items_position_needs_binder CHECK (page IS NULL OR binder_id IS NOT NULL)
);
CREATE UNIQUE NONCLUSTERED INDEX collection_items_pocket_unique ON collection_items (binder_id, page, pocket)
  WHERE binder_id IS NOT NULL AND page IS NOT NULL AND pocket IS NOT NULL;
CREATE NONCLUSTERED INDEX collection_items_collection_printing_idx ON collection_items (collection_id, printing_id);
CREATE NONCLUSTERED INDEX collection_items_printing_idx ON collection_items (printing_id);
GO

-- Importações TXT/CSV/XLSX: resumo e linhas que não casaram.
CREATE TABLE collection_imports (
  id UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_collection_imports_id DEFAULT NEWID() CONSTRAINT collection_imports_pkey PRIMARY KEY,
  collection_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT collection_imports_collection_fk REFERENCES collections (id) ON DELETE CASCADE,
  source_format NVARCHAR(20) NOT NULL
    CONSTRAINT collection_imports_format_check CHECK (source_format IN ('txt', 'csv', 'xlsx', 'ligamagic')),
  status NVARCHAR(20) NOT NULL CONSTRAINT DF_collection_imports_status DEFAULT N'pending'
    CONSTRAINT collection_imports_status_check CHECK (status IN ('pending', 'running', 'done', 'failed')),
  lines_total INT NOT NULL CONSTRAINT DF_collection_imports_total DEFAULT 0,
  lines_imported INT NOT NULL CONSTRAINT DF_collection_imports_imported DEFAULT 0,
  unmatched NVARCHAR(MAX) NOT NULL CONSTRAINT DF_collection_imports_unmatched DEFAULT N'[]'
    CONSTRAINT collection_imports_unmatched_json CHECK (ISJSON(unmatched) = 1),
  created_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_collection_imports_created DEFAULT SYSDATETIMEOFFSET(),
  finished_at DATETIMEOFFSET NULL
);
GO

-- Decks: formato aberto, visibilidade e board de comandante (parceiros e backgrounds).
ALTER TABLE decks DROP CONSTRAINT decks_format_check;
ALTER TABLE decks ADD visibility NVARCHAR(10) NOT NULL CONSTRAINT DF_decks_visibility DEFAULT N'private'
  CONSTRAINT decks_visibility_check CHECK (visibility IN ('private', 'unlisted', 'public'));
ALTER TABLE deck_cards DROP CONSTRAINT deck_cards_board_check;
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_board_check
  CHECK (board IN ('commander', 'main', 'sideboard', 'maybeboard'));
GO

-- Preços: último preço por impressão/acabamento/fonte e snapshot semanal.
-- O histórico diário bruto fica em arquivos (Azure Blob Storage), não no banco.
CREATE TABLE price_latest (
  printing_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT price_latest_printing_fk REFERENCES mtg_printings (id) ON DELETE CASCADE,
  finish NVARCHAR(10) NOT NULL,
  source NVARCHAR(40) NOT NULL,
  currency NCHAR(3) NOT NULL CONSTRAINT price_latest_currency_check CHECK (currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]'),
  amount DECIMAL(14,2) NOT NULL CONSTRAINT price_latest_amount_check CHECK (amount > 0),
  price_date DATE NOT NULL,
  updated_at DATETIMEOFFSET NOT NULL CONSTRAINT DF_price_latest_updated DEFAULT SYSDATETIMEOFFSET(),
  CONSTRAINT price_latest_pkey PRIMARY KEY (printing_id, finish, source)
);
CREATE TABLE price_weekly (
  printing_id UNIQUEIDENTIFIER NOT NULL
    CONSTRAINT price_weekly_printing_fk REFERENCES mtg_printings (id) ON DELETE CASCADE,
  finish NVARCHAR(10) NOT NULL,
  source NVARCHAR(40) NOT NULL,
  week_start DATE NOT NULL,
  currency NCHAR(3) NOT NULL CONSTRAINT price_weekly_currency_check CHECK (currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]'),
  amount DECIMAL(14,2) NOT NULL CONSTRAINT price_weekly_amount_check CHECK (amount > 0),
  CONSTRAINT price_weekly_pkey PRIMARY KEY (printing_id, finish, source, week_start)
);
GO
