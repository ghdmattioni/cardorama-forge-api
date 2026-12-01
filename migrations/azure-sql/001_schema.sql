-- MatchCards: schema do catálogo, análise, decks e simulações para Azure SQL Database (T-SQL).
-- Gerado a partir do schema public do Supabase (projeto MatchDeck) em 2026-12-01.
-- RLS e FKs para auth.users ficam fora: a API valida o token do Entra External ID e filtra por user_id.
-- Arrays e jsonb viram NVARCHAR(MAX) com JSON validado por ISJSON.

CREATE TABLE archetype_card_stats (
  archetype_code NVARCHAR(150) NOT NULL,
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  sample_size INT NOT NULL,
  inclusion_rate DECIMAL(5,4) NULL,
  avg_copies DECIMAL(5,2) NULL,
  period_start DATE NULL,
  period_end DATE NULL,
  source NVARCHAR(150) NOT NULL,
  CONSTRAINT archetype_card_stats_pkey PRIMARY KEY (archetype_code, oracle_id, source),
  CONSTRAINT archetype_card_stats_inclusion_rate_check CHECK (((inclusion_rate >= 0) AND (inclusion_rate <= 1))),
  CONSTRAINT archetype_card_stats_sample_size_check CHECK ((sample_size >= 0))
);
GO

CREATE TABLE card_combo_links (
  id BIGINT IDENTITY(1,1) NOT NULL,
  source NVARCHAR(150) NOT NULL,
  external_id NVARCHAR(150) NULL,
  description NVARCHAR(MAX) NULL,
  result_tags NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_result_tags DEFAULT N'[]' NOT NULL CONSTRAINT CK_card_combo_links_result_tags_json CHECK (ISJSON(result_tags) = 1),
  verified BIT CONSTRAINT DF_card_combo_links_verified DEFAULT 0 NOT NULL,
  prerequisites_pt NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_prerequisites_pt DEFAULT N'[]' NOT NULL CONSTRAINT CK_card_combo_links_prerequisites_pt_json CHECK (ISJSON(prerequisites_pt) = 1),
  steps_pt NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_steps_pt DEFAULT N'[]' NOT NULL CONSTRAINT CK_card_combo_links_steps_pt_json CHECK (ISJSON(steps_pt) = 1),
  source_url NVARCHAR(MAX) NULL,
  attribution NVARCHAR(MAX) NULL,
  usage_rights NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_usage_rights DEFAULT N'pending' NOT NULL,
  explanation_language NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_explanation_language DEFAULT N'pt-BR' NOT NULL,
  reviewed_at DATETIMEOFFSET NULL,
  editorial_status NVARCHAR(MAX) CONSTRAINT DF_card_combo_links_editorial_status DEFAULT N'unreviewed' NOT NULL,
  verification_notes NVARCHAR(MAX) NULL,
  CONSTRAINT card_combo_links_source_external_id_key UNIQUE (source, external_id),
  CONSTRAINT card_combo_links_pkey PRIMARY KEY (id)
);
GO

CREATE TABLE card_combo_members (
  combo_id BIGINT NOT NULL,
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  CONSTRAINT card_combo_members_pkey PRIMARY KEY (combo_id, oracle_id)
);
GO

CREATE TABLE card_strategy_affinity (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  strategy_code NVARCHAR(150) NOT NULL,
  source NVARCHAR(150) CONSTRAINT DF_card_strategy_affinity_source DEFAULT N'rule_signal_v1' NOT NULL,
  synergy_score SMALLINT NOT NULL,
  confidence DECIMAL(4,3) NOT NULL,
  role NVARCHAR(MAX) CONSTRAINT DF_card_strategy_affinity_role DEFAULT N'support' NOT NULL,
  explanation_pt NVARCHAR(MAX) NULL,
  evaluator_version NVARCHAR(MAX) CONSTRAINT DF_card_strategy_affinity_evaluator_version DEFAULT N'rule_signal_v1' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_card_strategy_affinity_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT card_strategy_affinity_pkey PRIMARY KEY (oracle_id, strategy_code, source),
  CONSTRAINT card_strategy_affinity_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT card_strategy_affinity_synergy_score_check CHECK (((synergy_score >= 0) AND (synergy_score <= 100)))
);
GO

CREATE TABLE card_strategy_tags (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  tag_code NVARCHAR(150) NOT NULL,
  confidence DECIMAL(4,3) NOT NULL,
  source NVARCHAR(150) NOT NULL,
  evidence NVARCHAR(MAX) CONSTRAINT DF_card_strategy_tags_evidence DEFAULT N'{}' NOT NULL CONSTRAINT CK_card_strategy_tags_evidence_json CHECK (ISJSON(evidence) = 1),
  updated_at DATETIMEOFFSET CONSTRAINT DF_card_strategy_tags_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT card_strategy_tags_pkey PRIMARY KEY (oracle_id, tag_code, source),
  CONSTRAINT card_strategy_tags_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT card_strategy_tags_source_check CHECK ((source IN ('heuristic', 'curated', 'licensed_dataset')))
);
GO

CREATE TABLE cardorama_saved_searches (
  user_id UNIQUEIDENTIFIER NOT NULL,
  query NVARCHAR(500) NOT NULL,
  last_used_at DATETIMEOFFSET CONSTRAINT DF_cardorama_saved_searches_last_used_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT cardorama_saved_searches_pkey PRIMARY KEY NONCLUSTERED (user_id, query),
  CONSTRAINT cardorama_saved_searches_query_check CHECK (((LEN(LTRIM(RTRIM(query))) >= 1) AND (LEN(LTRIM(RTRIM(query))) <= 500)))
);
GO

CREATE TABLE catalog_sync_runs (
  id BIGINT IDENTITY(1,1) NOT NULL,
  source NVARCHAR(MAX) CONSTRAINT DF_catalog_sync_runs_source DEFAULT N'scryfall' NOT NULL,
  status NVARCHAR(MAX) NOT NULL,
  started_at DATETIMEOFFSET CONSTRAINT DF_catalog_sync_runs_started_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  finished_at DATETIMEOFFSET NULL,
  details NVARCHAR(MAX) CONSTRAINT DF_catalog_sync_runs_details DEFAULT N'{}' NOT NULL CONSTRAINT CK_catalog_sync_runs_details_json CHECK (ISJSON(details) = 1),
  bulk_type NVARCHAR(MAX) NULL,
  source_updated_at DATETIMEOFFSET NULL,
  records_processed BIGINT CONSTRAINT DF_catalog_sync_runs_records_processed DEFAULT 0 NOT NULL,
  records_failed BIGINT CONSTRAINT DF_catalog_sync_runs_records_failed DEFAULT 0 NOT NULL,
  CONSTRAINT catalog_sync_runs_pkey PRIMARY KEY (id),
  CONSTRAINT catalog_sync_runs_source_check CHECK ((source = 'scryfall')),
  CONSTRAINT catalog_sync_runs_status_check CHECK ((status IN ('started', 'completed', 'failed')))
);
GO

CREATE TABLE commander_synergies (
  commander_oracle_id UNIQUEIDENTIFIER NOT NULL,
  card_oracle_id UNIQUEIDENTIFIER NOT NULL,
  score DECIMAL(6,4) NULL,
  sample_size INT NULL,
  source NVARCHAR(150) NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_commander_synergies_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT commander_synergies_pkey PRIMARY KEY (commander_oracle_id, card_oracle_id, source)
);
GO

CREATE TABLE deck_archetypes (
  code NVARCHAR(150) NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  format NVARCHAR(MAX) NOT NULL,
  description NVARCHAR(MAX) NULL,
  tags NVARCHAR(MAX) CONSTRAINT DF_deck_archetypes_tags DEFAULT N'[]' NOT NULL CONSTRAINT CK_deck_archetypes_tags_json CHECK (ISJSON(tags) = 1),
  active BIT CONSTRAINT DF_deck_archetypes_active DEFAULT 1 NOT NULL,
  CONSTRAINT deck_archetypes_pkey PRIMARY KEY (code),
  CONSTRAINT deck_archetypes_format_check CHECK ((format IN ('commander', 'standard')))
);
GO

CREATE TABLE deck_cards (
  id UNIQUEIDENTIFIER CONSTRAINT DF_deck_cards_id DEFAULT NEWID() NOT NULL,
  deck_id UNIQUEIDENTIFIER NOT NULL,
  oracle_id UNIQUEIDENTIFIER NULL,
  printing_id UNIQUEIDENTIFIER NULL,
  card_name NVARCHAR(MAX) NOT NULL,
  quantity INT CONSTRAINT DF_deck_cards_quantity DEFAULT 1 NOT NULL,
  finish NVARCHAR(MAX) NULL,
  board NVARCHAR(150) CONSTRAINT DF_deck_cards_board DEFAULT N'main' NOT NULL,
  category_id UNIQUEIDENTIFIER NULL,
  sort_order INT CONSTRAINT DF_deck_cards_sort_order DEFAULT 0 NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_deck_cards_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_deck_cards_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT deck_cards_pkey PRIMARY KEY (id),
  CONSTRAINT card_reference_present CHECK (((oracle_id IS NOT NULL) OR (printing_id IS NOT NULL))),
  CONSTRAINT deck_cards_board_check CHECK ((board IN ('main', 'sideboard', 'maybeboard'))),
  CONSTRAINT deck_cards_card_name_check CHECK ((LEN(LTRIM(RTRIM(card_name))) > 0)),
  CONSTRAINT deck_cards_finish_check CHECK ((finish IN ('nonfoil', 'foil', 'etched'))),
  CONSTRAINT deck_cards_quantity_check CHECK (((quantity >= 1) AND (quantity <= 100)))
);
GO

CREATE TABLE deck_categories (
  id UNIQUEIDENTIFIER CONSTRAINT DF_deck_categories_id DEFAULT NEWID() NOT NULL,
  deck_id UNIQUEIDENTIFIER NOT NULL,
  name NVARCHAR(200) NOT NULL,
  sort_order INT CONSTRAINT DF_deck_categories_sort_order DEFAULT 0 NOT NULL,
  CONSTRAINT deck_categories_deck_id_id_key UNIQUE (deck_id, id),
  CONSTRAINT deck_categories_deck_id_name_key UNIQUE (deck_id, name),
  CONSTRAINT deck_categories_pkey PRIMARY KEY (id),
  CONSTRAINT deck_categories_name_check CHECK (((LEN(LTRIM(RTRIM(name))) >= 1) AND (LEN(LTRIM(RTRIM(name))) <= 80)))
);
GO

CREATE TABLE deck_change_history (
  id BIGINT IDENTITY(1,1) NOT NULL,
  deck_id UNIQUEIDENTIFIER NOT NULL,
  user_id UNIQUEIDENTIFIER NOT NULL,
  action NVARCHAR(MAX) NOT NULL,
  details NVARCHAR(MAX) CONSTRAINT DF_deck_change_history_details DEFAULT N'{}' NOT NULL CONSTRAINT CK_deck_change_history_details_json CHECK (ISJSON(details) = 1),
  created_at DATETIMEOFFSET CONSTRAINT DF_deck_change_history_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT deck_change_history_pkey PRIMARY KEY (id),
  CONSTRAINT deck_change_history_action_check CHECK (((LEN(action) >= 1) AND (LEN(action) <= 64)))
);
GO

CREATE TABLE deck_edit_locks (
  deck_id UNIQUEIDENTIFIER NOT NULL,
  session_id UNIQUEIDENTIFIER NOT NULL,
  user_id UNIQUEIDENTIFIER NOT NULL,
  expires_at DATETIMEOFFSET NOT NULL,
  acquired_at DATETIMEOFFSET CONSTRAINT DF_deck_edit_locks_acquired_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT deck_edit_locks_pkey PRIMARY KEY (deck_id)
);
GO

CREATE TABLE deck_reference_lists (
  id UNIQUEIDENTIFIER CONSTRAINT DF_deck_reference_lists_id DEFAULT NEWID() NOT NULL,
  source NVARCHAR(150) NOT NULL,
  external_id NVARCHAR(150) NULL,
  source_url NVARCHAR(MAX) NULL,
  format NVARCHAR(MAX) NOT NULL,
  archetype_code NVARCHAR(150) NULL,
  deck_name NVARCHAR(MAX) NOT NULL,
  event_date DATE NULL,
  collected_at DATETIMEOFFSET CONSTRAINT DF_deck_reference_lists_collected_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  data_license NVARCHAR(MAX) NULL,
  verified BIT CONSTRAINT DF_deck_reference_lists_verified DEFAULT 0 NOT NULL,
  CONSTRAINT deck_reference_lists_source_external_id_key UNIQUE (source, external_id),
  CONSTRAINT deck_reference_lists_pkey PRIMARY KEY (id),
  CONSTRAINT deck_reference_lists_format_check CHECK ((format IN ('commander', 'standard')))
);
GO

CREATE TABLE decks (
  id UNIQUEIDENTIFIER CONSTRAINT DF_decks_id DEFAULT NEWID() NOT NULL,
  user_id UNIQUEIDENTIFIER NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  format NVARCHAR(MAX) CONSTRAINT DF_decks_format DEFAULT N'commander' NOT NULL,
  description NVARCHAR(MAX) NULL,
  commander_oracle_id UNIQUEIDENTIFIER NULL,
  archived_at DATETIMEOFFSET NULL,
  deleted_at DATETIMEOFFSET NULL,
  revision BIGINT CONSTRAINT DF_decks_revision DEFAULT 0 NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_decks_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_decks_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT decks_id_user_id_key UNIQUE (id, user_id),
  CONSTRAINT decks_pkey PRIMARY KEY (id),
  CONSTRAINT decks_format_check CHECK ((format = 'commander')),
  CONSTRAINT decks_name_check CHECK (((LEN(LTRIM(RTRIM(name))) >= 1) AND (LEN(LTRIM(RTRIM(name))) <= 120))),
  CONSTRAINT decks_revision_check CHECK ((revision >= 0))
);
GO

CREATE TABLE matchdeck_card_format_legality (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  format NVARCHAR(150) NOT NULL,
  legality NVARCHAR(MAX) NOT NULL,
  source NVARCHAR(MAX) NOT NULL,
  source_version NVARCHAR(MAX) NULL,
  checked_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_format_legality_checked_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_card_format_legality_pkey PRIMARY KEY (oracle_id, format),
  CONSTRAINT matchdeck_card_format_legality_legality_check CHECK ((legality IN ('legal', 'banned', 'not_legal', 'restricted', 'unknown')))
);
GO

CREATE TABLE matchdeck_card_pair_synergies (
  card_a UNIQUEIDENTIFIER NOT NULL,
  card_b UNIQUEIDENTIFIER NOT NULL,
  mechanism_code NVARCHAR(150) NOT NULL,
  synergy_score SMALLINT NOT NULL,
  confidence DECIMAL(4,3) CONSTRAINT DF_matchdeck_card_pair_synergies_confidence DEFAULT 0.85 NOT NULL,
  explanation_pt NVARCHAR(MAX) NOT NULL,
  prerequisites_pt NVARCHAR(MAX) NULL,
  review_status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_card_pair_synergies_review_status DEFAULT N'oracle_reviewed' NOT NULL,
  source NVARCHAR(MAX) CONSTRAINT DF_matchdeck_card_pair_synergies_source DEFAULT N'matchdeck_original_analysis' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_pair_synergies_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_card_pair_synergies_pkey PRIMARY KEY (card_a, card_b, mechanism_code),
  CONSTRAINT matchdeck_card_pair_synergies_check CHECK ((card_a <> card_b)),
  CONSTRAINT matchdeck_card_pair_synergies_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT matchdeck_card_pair_synergies_review_status_check CHECK ((review_status IN ('heuristic', 'oracle_reviewed', 'rules_validated'))),
  CONSTRAINT matchdeck_card_pair_synergies_synergy_score_check CHECK (((synergy_score >= 0) AND (synergy_score <= 100)))
);
GO

CREATE TABLE matchdeck_card_preferred_price_usd (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  printing_id UNIQUEIDENTIFIER NOT NULL,
  source_site NVARCHAR(MAX) NOT NULL,
  source_url NVARCHAR(MAX) NULL,
  finish NVARCHAR(MAX) NOT NULL,
  card_condition NVARCHAR(MAX) NOT NULL,
  price_type NVARCHAR(MAX) NOT NULL,
  original_currency NVARCHAR(MAX) NOT NULL,
  original_amount DECIMAL(14,2) NOT NULL,
  fx_rate_date DATE NULL,
  usd_amount DECIMAL(18,6) NOT NULL,
  price_date DATE NOT NULL,
  collected_at DATETIMEOFFSET NOT NULL,
  calculated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_preferred_price_usd_calculated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  selection_policy NVARCHAR(MAX) CONSTRAINT DF_matchdeck_card_preferred_price_usd_selection_policy DEFAULT N'minimum_current_market_price_non_digital' NOT NULL,
  CONSTRAINT matchdeck_card_preferred_price_usd_pkey PRIMARY KEY (oracle_id),
  CONSTRAINT matchdeck_card_preferred_price_usd_usd_amount_check CHECK ((usd_amount > 0)),
  CONSTRAINT matching_usd_rate CHECK (((original_currency <> 'USD') OR (fx_rate_date IS NULL)))
);
GO

CREATE TABLE matchdeck_card_price_history (
  id BIGINT IDENTITY(1,1) NOT NULL,
  printing_id UNIQUEIDENTIFIER NOT NULL,
  source_site NVARCHAR(150) NOT NULL,
  source_url NVARCHAR(MAX) NULL,
  capture_method NVARCHAR(MAX) CONSTRAINT DF_matchdeck_card_price_history_capture_method DEFAULT N'api' NOT NULL,
  currency NVARCHAR(150) NOT NULL,
  finish NVARCHAR(150) NOT NULL,
  card_condition NVARCHAR(150) CONSTRAINT DF_matchdeck_card_price_history_card_condition DEFAULT N'unspecified' NOT NULL,
  price_type NVARCHAR(150) NOT NULL,
  price_amount DECIMAL(14,2) NOT NULL,
  price_date DATE NOT NULL,
  collected_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_price_history_collected_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  source_reference NVARCHAR(MAX) NULL,
  notes NVARCHAR(MAX) NULL,
  recorded_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_price_history_recorded_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_card_price_history_printing_id_source_site_curren_key UNIQUE (printing_id, source_site, currency, finish, card_condition, price_type, price_date),
  CONSTRAINT matchdeck_card_price_history_pkey PRIMARY KEY (id),
  CONSTRAINT matchdeck_card_price_history_capture_method_check CHECK ((capture_method IN ('api', 'website', 'browser_extension', 'manual', 'file_import'))),
  CONSTRAINT matchdeck_card_price_history_card_condition_check CHECK ((card_condition IN ('NM', 'LP', 'MP', 'HP', 'DMG', 'unspecified'))),
  CONSTRAINT matchdeck_card_price_history_currency_check CHECK ((currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]')),
  CONSTRAINT matchdeck_card_price_history_finish_check CHECK ((finish IN ('nonfoil', 'foil', 'etched', 'other'))),
  CONSTRAINT matchdeck_card_price_history_price_amount_check CHECK ((price_amount >= 0)),
  CONSTRAINT matchdeck_card_price_history_price_type_check CHECK ((price_type IN ('market', 'low', 'high', 'average', 'listing', 'completed_sale', 'other'))),
  CONSTRAINT matchdeck_card_price_history_source_site_check CHECK (((LEN(LTRIM(RTRIM(source_site))) >= 3) AND (LEN(LTRIM(RTRIM(source_site))) <= 180))),
  CONSTRAINT matchdeck_card_price_history_source_url_check CHECK (((source_url IS NULL) OR (source_url LIKE 'http://%' OR source_url LIKE 'https://%')))
);
GO

CREATE TABLE matchdeck_card_tags (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  tag_code NVARCHAR(150) NOT NULL,
  relation NVARCHAR(150) NOT NULL,
  source NVARCHAR(150) NOT NULL,
  confidence DECIMAL(4,3) CONSTRAINT DF_matchdeck_card_tags_confidence DEFAULT 0.900 NOT NULL,
  evidence NVARCHAR(MAX) NULL,
  extraction_version NVARCHAR(MAX) CONSTRAINT DF_matchdeck_card_tags_extraction_version DEFAULT N'tags_v1' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_card_tags_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_card_tags_pkey PRIMARY KEY NONCLUSTERED (oracle_id, tag_code, relation, source),
  CONSTRAINT matchdeck_card_tags_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT matchdeck_card_tags_relation_check CHECK ((relation IN ('intrinsic', 'grants', 'creates', 'supports', 'produces', 'references', 'conditional')))
);
GO

CREATE TABLE matchdeck_data_audits (
  id BIGINT IDENTITY(1,1) NOT NULL,
  audited_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_data_audits_audited_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  source NVARCHAR(MAX) NOT NULL,
  metrics NVARCHAR(MAX) NOT NULL CONSTRAINT CK_matchdeck_data_audits_metrics_json CHECK (ISJSON(metrics) = 1),
  findings NVARCHAR(MAX) NOT NULL CONSTRAINT CK_matchdeck_data_audits_findings_json CHECK (ISJSON(findings) = 1),
  status NVARCHAR(MAX) NOT NULL,
  CONSTRAINT matchdeck_data_audits_pkey PRIMARY KEY (id),
  CONSTRAINT matchdeck_data_audits_status_check CHECK ((status IN ('passed', 'needs_review', 'failed')))
);
GO

CREATE TABLE matchdeck_decisions (
  id UNIQUEIDENTIFIER CONSTRAINT DF_matchdeck_decisions_id DEFAULT NEWID() NOT NULL,
  user_id UNIQUEIDENTIFIER NOT NULL,
  deck_id UNIQUEIDENTIFIER NULL,
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  category_code NVARCHAR(150) NULL,
  decision NVARCHAR(MAX) NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_decisions_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_decisions_pkey PRIMARY KEY (id),
  CONSTRAINT matchdeck_decisions_decision_check CHECK ((decision IN ('accepted', 'rejected', 'maybe')))
);
GO

CREATE TABLE matchdeck_deck_optimization_trials (
  trial_id UNIQUEIDENTIFIER CONSTRAINT DF_matchdeck_deck_optimization_trials_trial_id DEFAULT NEWID() NOT NULL,
  experiment_id UNIQUEIDENTIFIER NOT NULL,
  format_code NVARCHAR(150) NOT NULL,
  deck_id NVARCHAR(MAX) NOT NULL,
  original_deck_hash NVARCHAR(MAX) NOT NULL,
  proposed_deck_hash NVARCHAR(MAX) NOT NULL,
  removed_oracle_id UNIQUEIDENTIFIER NULL,
  added_oracle_id UNIQUEIDENTIFIER NULL,
  original_cost_usd DECIMAL(12,2) NULL,
  proposed_cost_usd DECIMAL(12,2) NULL,
  evaluation_status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_deck_optimization_trials_evaluation_status DEFAULT N'awaiting_games' NOT NULL,
  original_wins INT NULL,
  original_games INT NULL,
  proposed_wins INT NULL,
  proposed_games INT NULL,
  approved BIT NULL,
  evaluation NVARCHAR(MAX) CONSTRAINT DF_matchdeck_deck_optimization_trials_evaluation DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_deck_optimization_trials_evaluation_json CHECK (ISJSON(evaluation) = 1),
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_deck_optimization_trials_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_deck_optimization_trials_pkey PRIMARY KEY (trial_id),
  CONSTRAINT matchdeck_deck_optimization_trials_check CHECK (((approved IS NULL OR approved = 0) OR (evaluation_status = 'verified_improvement'))),
  CONSTRAINT matchdeck_deck_optimization_trials_original_cost_usd_check CHECK ((original_cost_usd >= 0)),
  CONSTRAINT matchdeck_deck_optimization_trials_proposed_cost_usd_check CHECK ((proposed_cost_usd >= 0)),
  CONSTRAINT matchdeck_deck_optimization_trials_proposed_cost_usd_check1 CHECK (((proposed_cost_usd IS NULL) OR (proposed_cost_usd <= 1000)))
);
GO

CREATE TABLE matchdeck_engine_backends (
  engine_key NVARCHAR(150) NOT NULL,
  provider NVARCHAR(MAX) NOT NULL,
  integration_state NVARCHAR(MAX) NOT NULL,
  rules_reference NVARCHAR(150) NULL,
  capabilities NVARCHAR(MAX) CONSTRAINT DF_matchdeck_engine_backends_capabilities DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_engine_backends_capabilities_json CHECK (ISJSON(capabilities) = 1),
  notes NVARCHAR(MAX) CONSTRAINT DF_matchdeck_engine_backends_notes DEFAULT N'' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_engine_backends_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_engine_backends_pkey PRIMARY KEY (engine_key),
  CONSTRAINT matchdeck_engine_backends_integration_state_check CHECK ((integration_state IN ('experimental', 'adapter_ready', 'installed_unverified', 'verified')))
);
GO

CREATE TABLE matchdeck_evaluation_models (
  code NVARCHAR(150) NOT NULL,
  scope NVARCHAR(MAX) NOT NULL,
  format NVARCHAR(MAX) NOT NULL,
  criteria NVARCHAR(MAX) NOT NULL CONSTRAINT CK_matchdeck_evaluation_models_criteria_json CHECK (ISJSON(criteria) = 1),
  mandatory_checks NVARCHAR(MAX) CONSTRAINT DF_matchdeck_evaluation_models_mandatory_checks DEFAULT N'[]' NOT NULL CONSTRAINT CK_matchdeck_evaluation_models_mandatory_checks_json CHECK (ISJSON(mandatory_checks) = 1),
  status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_evaluation_models_status DEFAULT N'prototype' NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_evaluation_models_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_evaluation_models_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_evaluation_models_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_evaluation_models_format_check CHECK ((format IN ('both', 'standard', 'commander'))),
  CONSTRAINT matchdeck_evaluation_models_scope_check CHECK ((scope IN ('card', 'deck'))),
  CONSTRAINT matchdeck_evaluation_models_status_check CHECK ((status IN ('prototype', 'validated', 'active')))
);
GO

CREATE TABLE matchdeck_format_bans (
  format_code NVARCHAR(150) NOT NULL,
  snapshot_date DATE NOT NULL,
  card_name NVARCHAR(200) NOT NULL,
  card_name_normalized AS CAST(LOWER(TRIM(card_name)) AS NVARCHAR(200)) PERSISTED,
  ban_scope NVARCHAR(150) NOT NULL,
  source_url NVARCHAR(MAX) NOT NULL,
  CONSTRAINT matchdeck_format_bans_pkey PRIMARY KEY NONCLUSTERED (format_code, snapshot_date, card_name, ban_scope),
  CONSTRAINT matchdeck_format_bans_ban_scope_check CHECK ((ban_scope IN ('everywhere', 'as_commander', 'as_companion', 'in_library')))
);
GO

CREATE TABLE matchdeck_format_profiles (
  format_code NVARCHAR(150) NOT NULL,
  display_name NVARCHAR(MAX) NOT NULL,
  rules_source_url NVARCHAR(MAX) NOT NULL,
  banlist_source_url NVARCHAR(MAX) NOT NULL,
  banlist_effective_date DATE NOT NULL,
  last_verified_date DATE NOT NULL,
  players INT NOT NULL,
  starting_life INT NOT NULL,
  commander_damage_enabled BIT NOT NULL,
  first_player_skips_draw BIT NOT NULL,
  free_initial_mulligan BIT NOT NULL,
  match_best_of INT NOT NULL,
  allows_commander_swap BIT NOT NULL,
  single_command_zone_commander_cast BIT NOT NULL,
  budget_cap_usd DECIMAL(12,2) CONSTRAINT DF_matchdeck_format_profiles_budget_cap_usd DEFAULT 1000 NOT NULL,
  commander_excluded_from_budget BIT CONSTRAINT DF_matchdeck_format_profiles_commander_excluded_from_budget DEFAULT 1 NOT NULL,
  official_profile BIT NOT NULL,
  config NVARCHAR(MAX) CONSTRAINT DF_matchdeck_format_profiles_config DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_format_profiles_config_json CHECK (ISJSON(config) = 1),
  verified_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_format_profiles_verified_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_format_profiles_pkey PRIMARY KEY (format_code),
  CONSTRAINT matchdeck_format_profiles_budget_cap_usd_check CHECK ((budget_cap_usd > 0)),
  CONSTRAINT matchdeck_format_profiles_match_best_of_check CHECK ((match_best_of IN (1, 3, 5))),
  CONSTRAINT matchdeck_format_profiles_players_check CHECK (((players >= 2) AND (players <= 8))),
  CONSTRAINT matchdeck_format_profiles_starting_life_check CHECK ((starting_life > 0))
);
GO

CREATE TABLE matchdeck_price_fx_rates (
  currency NVARCHAR(150) NOT NULL,
  rate_date DATE NOT NULL,
  usd_per_unit DECIMAL(20,10) NOT NULL,
  source_site NVARCHAR(150) NOT NULL,
  source_url NVARCHAR(MAX) NULL,
  fetched_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_price_fx_rates_fetched_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_price_fx_rates_pkey PRIMARY KEY (currency, rate_date, source_site),
  CONSTRAINT matchdeck_price_fx_rates_currency_check CHECK ((currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]')),
  CONSTRAINT matchdeck_price_fx_rates_usd_per_unit_check CHECK ((usd_per_unit > 0))
);
GO

CREATE TABLE matchdeck_price_import_batches (
  batch_id BIGINT IDENTITY(1,1) NOT NULL,
  source_code NVARCHAR(150) NOT NULL,
  snapshot_date DATE NOT NULL,
  batch_no INT NOT NULL,
  state NVARCHAR(150) CONSTRAINT DF_matchdeck_price_import_batches_state DEFAULT N'queued' NOT NULL,
  attempts INT CONSTRAINT DF_matchdeck_price_import_batches_attempts DEFAULT 0 NOT NULL,
  available_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_price_import_batches_available_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  started_at DATETIMEOFFSET NULL,
  completed_at DATETIMEOFFSET NULL,
  scanned_printings INT CONSTRAINT DF_matchdeck_price_import_batches_scanned_printings DEFAULT 0 NOT NULL,
  imported_quotes INT CONSTRAINT DF_matchdeck_price_import_batches_imported_quotes DEFAULT 0 NOT NULL,
  missing_prices INT CONSTRAINT DF_matchdeck_price_import_batches_missing_prices DEFAULT 0 NOT NULL,
  last_error NVARCHAR(MAX) NULL,
  source_metadata NVARCHAR(MAX) CONSTRAINT DF_matchdeck_price_import_batches_source_metadata DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_price_import_batches_source_metadata_json CHECK (ISJSON(source_metadata) = 1),
  checkpoint_offset INT CONSTRAINT DF_matchdeck_price_import_batches_checkpoint_offset DEFAULT 0 NOT NULL,
  checkpoint_imported INT CONSTRAINT DF_matchdeck_price_import_batches_checkpoint_imported DEFAULT 0 NOT NULL,
  CONSTRAINT matchdeck_price_import_batche_source_code_snapshot_date_bat_key UNIQUE (source_code, snapshot_date, batch_no),
  CONSTRAINT matchdeck_price_import_batches_pkey PRIMARY KEY (batch_id),
  CONSTRAINT matchdeck_price_import_batches_attempts_check CHECK ((attempts >= 0)),
  CONSTRAINT matchdeck_price_import_batches_batch_no_check CHECK (((batch_no >= 0) AND (batch_no <= 19))),
  CONSTRAINT matchdeck_price_import_batches_source_code_check CHECK ((source_code IN ('scryfall', 'mtgjson', 'fx'))),
  CONSTRAINT matchdeck_price_import_batches_state_check CHECK ((state IN ('queued', 'running', 'retry_wait', 'completed', 'paused', 'disabled')))
);
GO

CREATE TABLE matchdeck_price_provider_registry (
  source_site NVARCHAR(150) NOT NULL,
  access_mode NVARCHAR(MAX) NOT NULL,
  connection_state NVARCHAR(MAX) NOT NULL,
  price_currency NVARCHAR(MAX) NOT NULL,
  feed_reference NVARCHAR(MAX) NULL,
  source_documentation_url NVARCHAR(MAX) NULL,
  api_credentials_required BIT CONSTRAINT DF_matchdeck_price_provider_registry_api_credentials_required DEFAULT 0 NOT NULL,
  technical_notes NVARCHAR(MAX) CONSTRAINT DF_matchdeck_price_provider_registry_technical_notes DEFAULT N'' NOT NULL,
  checked_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_price_provider_registry_checked_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_price_provider_registry_pkey PRIMARY KEY (source_site),
  CONSTRAINT matchdeck_price_provider_registry_access_mode_check CHECK ((access_mode IN ('direct_api', 'mtgjson_aggregate', 'third_party_api'))),
  CONSTRAINT matchdeck_price_provider_registry_connection_state_check CHECK ((connection_state IN ('active', 'credentials_required', 'not_configured', 'paused'))),
  CONSTRAINT matchdeck_price_provider_registry_price_currency_check CHECK ((price_currency COLLATE Latin1_General_BIN LIKE '[A-Z][A-Z][A-Z]'))
);
GO

CREATE TABLE matchdeck_price_refresh_audit (
  refresh_id BIGINT IDENTITY(1,1) NOT NULL,
  refreshed_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_price_refresh_audit_refreshed_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  selected_cards INT CONSTRAINT DF_matchdeck_price_refresh_audit_selected_cards DEFAULT 0 NOT NULL,
  candidate_quotes INT CONSTRAINT DF_matchdeck_price_refresh_audit_candidate_quotes DEFAULT 0 NOT NULL,
  skipped_stale_or_unconvertible INT CONSTRAINT DF_matchdeck_price_refresh_audit_skipped_stale_or_unconvertible DEFAULT 0 NOT NULL,
  process_note NVARCHAR(MAX) NULL,
  CONSTRAINT matchdeck_price_refresh_audit_pkey PRIMARY KEY (refresh_id)
);
GO

CREATE TABLE matchdeck_research_sources (
  code NVARCHAR(150) NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  url NVARCHAR(MAX) NOT NULL,
  content_scope NVARCHAR(MAX) NOT NULL,
  permission_status NVARCHAR(MAX) NOT NULL,
  terms_note NVARCHAR(MAX) NULL,
  checked_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_research_sources_checked_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_research_sources_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_research_sources_permission_status_check CHECK ((permission_status IN ('approved', 'reference_only', 'pending_permission', 'blocked')))
);
GO

CREATE TABLE matchdeck_rule_index (
  source_key NVARCHAR(150) NOT NULL,
  rule_number NVARCHAR(150) NOT NULL,
  section NVARCHAR(MAX) NULL,
  rule_text NVARCHAR(MAX) NOT NULL,
  page_number INT NULL,
  indexed_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_rule_index_indexed_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_rule_index_pkey PRIMARY KEY (source_key, rule_number)
);
GO

CREATE TABLE matchdeck_rules_sources (
  source_key NVARCHAR(150) NOT NULL,
  title NVARCHAR(MAX) NOT NULL,
  effective_date DATE NOT NULL,
  official_url NVARCHAR(MAX) NOT NULL,
  document_type NVARCHAR(MAX) NOT NULL,
  status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_rules_sources_status DEFAULT N'reference_registered' NOT NULL,
  checked_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_rules_sources_checked_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  notes NVARCHAR(MAX) NULL,
  CONSTRAINT matchdeck_rules_sources_pkey PRIMARY KEY (source_key)
);
GO

CREATE TABLE matchdeck_scoring_profiles (
  code NVARCHAR(150) NOT NULL,
  description NVARCHAR(MAX) NOT NULL,
  theme_synergy SMALLINT NOT NULL,
  category_need SMALLINT NOT NULL,
  deck_compatibility SMALLINT NOT NULL,
  player_preference SMALLINT NOT NULL,
  similar_decks_evidence SMALLINT NOT NULL,
  minimum_deck_samples INT CONSTRAINT DF_matchdeck_scoring_profiles_minimum_deck_samples DEFAULT 20 NOT NULL,
  adaptive BIT CONSTRAINT DF_matchdeck_scoring_profiles_adaptive DEFAULT 1 NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_scoring_profiles_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_scoring_profiles_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_scoring_weights_total CHECK ((((((theme_synergy + category_need) + deck_compatibility) + player_preference) + similar_decks_evidence) = 100))
);
GO

CREATE TABLE matchdeck_scoring_weights (
  factor NVARCHAR(150) NOT NULL,
  label NVARCHAR(MAX) NOT NULL,
  weight INT NOT NULL,
  priority INT NOT NULL,
  description NVARCHAR(MAX) NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_scoring_weights_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_scoring_weights_priority_key UNIQUE (priority),
  CONSTRAINT matchdeck_scoring_weights_pkey PRIMARY KEY (factor),
  CONSTRAINT matchdeck_scoring_weights_priority_check CHECK (((priority >= 1) AND (priority <= 5))),
  CONSTRAINT matchdeck_scoring_weights_weight_check CHECK (((weight >= 0) AND (weight <= 100)))
);
GO

CREATE TABLE matchdeck_simulation_jobs (
  job_id UNIQUEIDENTIFIER CONSTRAINT DF_matchdeck_simulation_jobs_job_id DEFAULT NEWID() NOT NULL,
  run_id UNIQUEIDENTIFIER NOT NULL,
  round_index INT NOT NULL,
  pod_index INT NOT NULL,
  seats NVARCHAR(MAX) NOT NULL CONSTRAINT CK_matchdeck_simulation_jobs_seats_json CHECK (ISJSON(seats) = 1),
  engine_key NVARCHAR(150) NOT NULL,
  state NVARCHAR(150) CONSTRAINT DF_matchdeck_simulation_jobs_state DEFAULT N'queued' NOT NULL,
  attempt_count INT CONSTRAINT DF_matchdeck_simulation_jobs_attempt_count DEFAULT 0 NOT NULL,
  winner_deck_id NVARCHAR(MAX) NULL,
  output_verified BIT CONSTRAINT DF_matchdeck_simulation_jobs_output_verified DEFAULT 0 NOT NULL,
  result_summary NVARCHAR(MAX) CONSTRAINT DF_matchdeck_simulation_jobs_result_summary DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_simulation_jobs_result_summary_json CHECK (ISJSON(result_summary) = 1),
  started_at DATETIMEOFFSET NULL,
  finished_at DATETIMEOFFSET NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_simulation_jobs_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_simulation_jobs_run_id_round_index_pod_index_key UNIQUE (run_id, round_index, pod_index),
  CONSTRAINT matchdeck_simulation_jobs_pkey PRIMARY KEY (job_id),
  CONSTRAINT matchdeck_simulation_jobs_attempt_count_check CHECK ((attempt_count >= 0)),
  CONSTRAINT matchdeck_simulation_jobs_pod_index_check CHECK ((pod_index > 0)),
  CONSTRAINT matchdeck_simulation_jobs_round_index_check CHECK ((round_index > 0)),
  CONSTRAINT matchdeck_simulation_jobs_seats_check CHECK ((ISJSON(seats) = 1 AND LEFT(LTRIM(seats), 1) = '[')),
  CONSTRAINT matchdeck_simulation_jobs_state_check CHECK ((state IN ('queued', 'running', 'unverified', 'completed', 'failed', 'timeout', 'cancelled'))),
  CONSTRAINT no_unverified_winner CHECK (((winner_deck_id IS NULL) OR (output_verified = 1))),
  CONSTRAINT verified_results_only CHECK (((state <> 'completed') OR (output_verified = 1)))
);
GO

CREATE TABLE matchdeck_simulation_runs (
  run_id UNIQUEIDENTIFIER CONSTRAINT DF_matchdeck_simulation_runs_run_id DEFAULT NEWID() NOT NULL,
  engine_version NVARCHAR(MAX) NOT NULL,
  mode NVARCHAR(MAX) NOT NULL,
  seed BIGINT NOT NULL,
  requested_decks INT NOT NULL,
  completed_decks INT CONSTRAINT DF_matchdeck_simulation_runs_completed_decks DEFAULT 0 NOT NULL,
  completed_games INT CONSTRAINT DF_matchdeck_simulation_runs_completed_games DEFAULT 0 NOT NULL,
  status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_simulation_runs_status DEFAULT N'planned' NOT NULL,
  report NVARCHAR(MAX) CONSTRAINT DF_matchdeck_simulation_runs_report DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_simulation_runs_report_json CHECK (ISJSON(report) = 1),
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_simulation_runs_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_simulation_runs_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_simulation_runs_pkey PRIMARY KEY (run_id),
  CONSTRAINT matchdeck_simulation_runs_mode_check CHECK ((mode IN ('heuristic', 'rules_partial', 'rules_full')))
);
GO

CREATE TABLE matchdeck_strategy_relations (
  strategy_code NVARCHAR(150) NOT NULL,
  complements_code NVARCHAR(150) NOT NULL,
  relation_type NVARCHAR(150) CONSTRAINT DF_matchdeck_strategy_relations_relation_type DEFAULT N'supports' NOT NULL,
  strength SMALLINT NOT NULL,
  explanation_pt NVARCHAR(MAX) NOT NULL,
  source NVARCHAR(MAX) CONSTRAINT DF_matchdeck_strategy_relations_source DEFAULT N'matchdeck_curated_v1' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_strategy_relations_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_strategy_relations_pkey PRIMARY KEY (strategy_code, complements_code, relation_type),
  CONSTRAINT matchdeck_strategy_relations_check CHECK ((strategy_code <> complements_code)),
  CONSTRAINT matchdeck_strategy_relations_strength_check CHECK (((strength >= 0) AND (strength <= 100)))
);
GO

CREATE TABLE matchdeck_synergy_guardrails (
  code NVARCHAR(150) NOT NULL,
  title_pt NVARCHAR(MAX) NOT NULL,
  description_pt NVARCHAR(MAX) NOT NULL,
  related_tags NVARCHAR(MAX) CONSTRAINT DF_matchdeck_synergy_guardrails_related_tags DEFAULT N'[]' NOT NULL CONSTRAINT CK_matchdeck_synergy_guardrails_related_tags_json CHECK (ISJSON(related_tags) = 1),
  enforcement NVARCHAR(MAX) NOT NULL,
  implemented BIT CONSTRAINT DF_matchdeck_synergy_guardrails_implemented DEFAULT 0 NOT NULL,
  source_url NVARCHAR(MAX) CONSTRAINT DF_matchdeck_synergy_guardrails_source_url DEFAULT N'https://magic.wizards.com/en/rules' NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_synergy_guardrails_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_synergy_guardrails_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_synergy_guardrails_enforcement_check CHECK ((enforcement IN ('manual_validation_required', 'must_enforce')))
);
GO

CREATE TABLE matchdeck_synergy_mechanisms (
  code NVARCHAR(150) NOT NULL,
  tag_a NVARCHAR(150) NOT NULL,
  tag_b NVARCHAR(150) NOT NULL,
  interaction_kind NVARCHAR(MAX) NOT NULL,
  base_strength SMALLINT NOT NULL,
  explanation_pt NVARCHAR(MAX) NOT NULL,
  required_context NVARCHAR(MAX) CONSTRAINT DF_matchdeck_synergy_mechanisms_required_context DEFAULT N'[]' NOT NULL CONSTRAINT CK_matchdeck_synergy_mechanisms_required_context_json CHECK (ISJSON(required_context) = 1),
  confidence DECIMAL(4,3) CONSTRAINT DF_matchdeck_synergy_mechanisms_confidence DEFAULT 0.80 NOT NULL,
  review_status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_synergy_mechanisms_review_status DEFAULT N'heuristic' NOT NULL,
  source NVARCHAR(MAX) CONSTRAINT DF_matchdeck_synergy_mechanisms_source DEFAULT N'matchdeck_oracle_analysis_v1' NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_synergy_mechanisms_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_synergy_mechanisms_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_synergy_different_tags CHECK ((tag_a <> tag_b)),
  CONSTRAINT matchdeck_synergy_mechanisms_base_strength_check CHECK (((base_strength >= 0) AND (base_strength <= 100))),
  CONSTRAINT matchdeck_synergy_mechanisms_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT matchdeck_synergy_mechanisms_review_status_check CHECK ((review_status IN ('heuristic', 'reviewed', 'validated')))
);
GO

CREATE TABLE matchdeck_tag_catalog (
  code NVARCHAR(150) NOT NULL,
  name_en NVARCHAR(200) NOT NULL,
  name_pt NVARCHAR(MAX) NULL,
  category NVARCHAR(150) NOT NULL,
  source NVARCHAR(MAX) NOT NULL,
  source_url NVARCHAR(MAX) NULL,
  description_pt NVARCHAR(MAX) NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_tag_catalog_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_tag_catalog_pkey PRIMARY KEY (code),
  CONSTRAINT matchdeck_tag_catalog_category_check CHECK ((category IN ('creature_type', 'keyword_ability', 'keyword_action', 'ability_word', 'effect', 'card_type', 'property', 'theme')))
);
GO

CREATE TABLE matchdeck_tag_detection_rules (
  id BIGINT IDENTITY(1,1) NOT NULL,
  tag_code NVARCHAR(150) NOT NULL,
  regex_pattern NVARCHAR(400) NOT NULL,
  relation NVARCHAR(150) NOT NULL,
  field_name NVARCHAR(200) CONSTRAINT DF_matchdeck_tag_detection_rules_field_name DEFAULT N'oracle_text' NOT NULL,
  confidence DECIMAL(4,3) CONSTRAINT DF_matchdeck_tag_detection_rules_confidence DEFAULT 0.800 NOT NULL,
  explanation NVARCHAR(MAX) NULL,
  rule_version NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tag_detection_rules_rule_version DEFAULT N'tags_v1' NOT NULL,
  active BIT CONSTRAINT DF_matchdeck_tag_detection_rules_active DEFAULT 1 NOT NULL,
  CONSTRAINT matchdeck_tag_detection_rules_tag_code_regex_pattern_relati_key UNIQUE (tag_code, regex_pattern, relation, field_name),
  CONSTRAINT matchdeck_tag_detection_rules_pkey PRIMARY KEY (id),
  CONSTRAINT matchdeck_tag_detection_rules_confidence_check CHECK (((confidence >= 0) AND (confidence <= 1))),
  CONSTRAINT matchdeck_tag_detection_rules_field_name_check CHECK ((field_name IN ('oracle_text', 'type_line'))),
  CONSTRAINT matchdeck_tag_detection_rules_relation_check CHECK ((relation IN ('intrinsic', 'grants', 'creates', 'supports', 'produces', 'references', 'conditional')))
);
GO

CREATE TABLE matchdeck_tournament_branches (
  experiment_id UNIQUEIDENTIFIER NOT NULL,
  format_code NVARCHAR(150) NOT NULL,
  status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_branches_status DEFAULT N'blocked_requirements' NOT NULL,
  planned_matches_per_round INT NOT NULL,
  games_per_match_max INT NOT NULL,
  generated_decks INT CONSTRAINT DF_matchdeck_tournament_branches_generated_decks DEFAULT 0 NOT NULL,
  completed_matches INT CONSTRAINT DF_matchdeck_tournament_branches_completed_matches DEFAULT 0 NOT NULL,
  backend_key NVARCHAR(150) NULL,
  notes NVARCHAR(MAX) NULL,
  CONSTRAINT matchdeck_tournament_branches_pkey PRIMARY KEY (experiment_id, format_code),
  CONSTRAINT matchdeck_tournament_branches_planned_matches_per_round_check CHECK ((planned_matches_per_round > 0))
);
GO

CREATE TABLE matchdeck_tournament_candidates (
  experiment_id UNIQUEIDENTIFIER NOT NULL,
  candidate_no INT NOT NULL,
  commander_oracle_id UNIQUEIDENTIFIER NOT NULL,
  commander_name NVARCHAR(MAX) NOT NULL,
  selection_seed BIGINT NOT NULL,
  eligibility_status NVARCHAR(150) CONSTRAINT DF_matchdeck_tournament_candidates_eligibility_status DEFAULT N'unverified' NOT NULL,
  deck_4p_status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_candidates_deck_4p_status DEFAULT N'waiting_for_usd_and_legalities' NOT NULL,
  deck_duel_status NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_candidates_deck_duel_status DEFAULT N'waiting_for_usd_and_legalities' NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_tournament_candidates_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_tournament_candidates_pkey PRIMARY KEY (experiment_id, candidate_no),
  CONSTRAINT matchdeck_tournament_candidates_candidate_no_check CHECK (((candidate_no >= 1) AND (candidate_no <= 100000))),
  CONSTRAINT matchdeck_tournament_candidates_eligibility_status_check CHECK ((eligibility_status IN ('unverified', 'verified', 'rejected')))
);
GO

CREATE TABLE matchdeck_tournament_experiments (
  experiment_id UNIQUEIDENTIFIER CONSTRAINT DF_matchdeck_tournament_experiments_experiment_id DEFAULT NEWID() NOT NULL,
  description NVARCHAR(MAX) NOT NULL,
  requested_decks INT NOT NULL,
  budget_cap_usd DECIMAL(12,2) NOT NULL,
  commander_excluded BIT CONSTRAINT DF_matchdeck_tournament_experiments_commander_excluded DEFAULT 1 NOT NULL,
  sample_seed INT NOT NULL,
  base_rules_source NVARCHAR(MAX) NOT NULL,
  state NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_experiments_state DEFAULT N'blocked_requirements' NOT NULL,
  block_reasons NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_experiments_block_reasons DEFAULT N'[]' NOT NULL CONSTRAINT CK_matchdeck_tournament_experiments_block_reasons_json CHECK (ISJSON(block_reasons) = 1),
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_tournament_experiments_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  preparation_progress NVARCHAR(MAX) CONSTRAINT DF_matchdeck_tournament_experiments_preparation_progress DEFAULT N'{}' NOT NULL CONSTRAINT CK_matchdeck_tournament_experiments_preparation_progress_json CHECK (ISJSON(preparation_progress) = 1),
  CONSTRAINT matchdeck_tournament_experiments_pkey PRIMARY KEY (experiment_id),
  CONSTRAINT matchdeck_tournament_experiments_budget_cap_usd_check CHECK ((budget_cap_usd > 0)),
  CONSTRAINT matchdeck_tournament_experiments_requested_decks_check CHECK (((requested_decks >= 2) AND (requested_decks <= 100000))),
  CONSTRAINT matchdeck_tournament_experiments_state_check CHECK ((state IN ('blocked_requirements', 'ready', 'running', 'completed', 'failed')))
);
GO

CREATE TABLE matchdeck_tournament_pairings (
  experiment_id UNIQUEIDENTIFIER NOT NULL,
  format_code NVARCHAR(150) NOT NULL,
  round_index INT NOT NULL,
  match_index INT NOT NULL,
  candidate_numbers NVARCHAR(MAX) NOT NULL CONSTRAINT CK_matchdeck_tournament_pairings_candidate_numbers_json CHECK (ISJSON(candidate_numbers) = 1),
  matches_best_of INT NOT NULL,
  status NVARCHAR(150) CONSTRAINT DF_matchdeck_tournament_pairings_status DEFAULT N'awaiting_verified_decks' NOT NULL,
  verified_winner_candidate_no INT NULL,
  verified_game_count INT CONSTRAINT DF_matchdeck_tournament_pairings_verified_game_count DEFAULT 0 NOT NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_matchdeck_tournament_pairings_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT matchdeck_tournament_pairings_pkey PRIMARY KEY (experiment_id, format_code, round_index, match_index),
  CONSTRAINT matchdeck_tournament_pairings_match_index_check CHECK ((match_index > 0)),
  CONSTRAINT matchdeck_tournament_pairings_matches_best_of_check CHECK ((matches_best_of IN (1, 3, 5))),
  CONSTRAINT matchdeck_tournament_pairings_round_index_check CHECK ((round_index > 0)),
  CONSTRAINT matchdeck_tournament_pairings_status_check CHECK ((status IN ('awaiting_verified_decks', 'ready', 'running', 'completed', 'unverified', 'cancelled'))),
  CONSTRAINT matchdeck_tournament_pairings_verified_game_count_check CHECK ((verified_game_count >= 0)),
  CONSTRAINT no_fake_pairing_games CHECK (((status = 'completed') OR (verified_game_count = 0))),
  CONSTRAINT no_fake_pairing_winner CHECK (((verified_winner_candidate_no IS NULL) OR (status = 'completed')))
);
GO

CREATE TABLE matchdeck_usd_price_quotes (
  printing_id UNIQUEIDENTIFIER NOT NULL,
  price_source NVARCHAR(150) NOT NULL,
  valuation_date DATE NOT NULL,
  price_usd DECIMAL(12,2) NOT NULL,
  observed_at DATETIMEOFFSET NOT NULL,
  finish NVARCHAR(150) NOT NULL,
  source_site NVARCHAR(MAX) NOT NULL,
  source_url NVARCHAR(MAX) NULL,
  CONSTRAINT matchdeck_usd_price_quotes_pkey PRIMARY KEY (printing_id, price_source, valuation_date, finish),
  CONSTRAINT matchdeck_usd_price_quotes_finish_check CHECK ((finish IN ('nonfoil', 'foil', 'etched'))),
  CONSTRAINT matchdeck_usd_price_quotes_price_source_check CHECK ((price_source IN ('scryfall_usd', 'tcgplayer_market'))),
  CONSTRAINT matchdeck_usd_price_quotes_price_usd_check CHECK ((price_usd >= 0)),
  CONSTRAINT matchdeck_usd_quote_source_site_nonempty CHECK (((LEN(LTRIM(RTRIM(source_site))) >= 3) AND (LEN(LTRIM(RTRIM(source_site))) <= 180))),
  CONSTRAINT matchdeck_usd_quote_source_url_http CHECK (((source_url IS NULL) OR (source_url LIKE 'http://%' OR source_url LIKE 'https://%')))
);
GO

CREATE TABLE metagame_snapshots (
  id BIGINT IDENTITY(1,1) NOT NULL,
  format NVARCHAR(150) NOT NULL,
  archetype_code NVARCHAR(150) NULL,
  source NVARCHAR(150) NOT NULL,
  period_start DATE NOT NULL,
  period_end DATE NOT NULL,
  sample_size INT NULL,
  metagame_share DECIMAL(5,4) NULL,
  win_rate DECIMAL(5,4) NULL,
  evidence_url NVARCHAR(MAX) NULL,
  CONSTRAINT metagame_snapshots_format_archetype_code_source_period_star_key UNIQUE (format, archetype_code, source, period_start, period_end),
  CONSTRAINT metagame_snapshots_pkey PRIMARY KEY (id),
  CONSTRAINT metagame_snapshots_format_check CHECK ((format IN ('commander', 'standard'))),
  CONSTRAINT metagame_snapshots_metagame_share_check CHECK (((metagame_share >= 0) AND (metagame_share <= 1))),
  CONSTRAINT metagame_snapshots_sample_size_check CHECK ((sample_size >= 0)),
  CONSTRAINT metagame_snapshots_win_rate_check CHECK (((win_rate >= 0) AND (win_rate <= 1)))
);
GO

CREATE TABLE mtg_card_localizations (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  lang NVARCHAR(150) NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  oracle_text NVARCHAR(MAX) NULL,
  type_line NVARCHAR(MAX) NULL,
  source_printing_id UNIQUEIDENTIFIER NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_mtg_card_localizations_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT mtg_card_localizations_pkey PRIMARY KEY (oracle_id, lang)
);
GO

CREATE TABLE mtg_cards (
  oracle_id UNIQUEIDENTIFIER NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  oracle_text NVARCHAR(MAX) NULL,
  type_line NVARCHAR(MAX) NULL,
  mana_cost NVARCHAR(MAX) NULL,
  cmc DECIMAL(19,6) NULL,
  colors NVARCHAR(MAX) NULL CONSTRAINT CK_mtg_cards_colors_json CHECK (ISJSON(colors) = 1),
  color_identity NVARCHAR(MAX) NULL CONSTRAINT CK_mtg_cards_color_identity_json CHECK (ISJSON(color_identity) = 1),
  updated_at DATETIMEOFFSET CONSTRAINT DF_mtg_cards_updated_at DEFAULT SYSDATETIMEOFFSET() NULL,
  layout NVARCHAR(MAX) NULL,
  card_faces NVARCHAR(MAX) NULL CONSTRAINT CK_mtg_cards_card_faces_json CHECK (ISJSON(card_faces) = 1),
  CONSTRAINT mtg_cards_pkey PRIMARY KEY (oracle_id)
);
GO

CREATE TABLE mtg_printings (
  id UNIQUEIDENTIFIER NOT NULL,
  oracle_id UNIQUEIDENTIFIER NULL,
  set_code NVARCHAR(150) NULL,
  collector_number NVARCHAR(MAX) NULL,
  name NVARCHAR(200) NOT NULL,
  lang NVARCHAR(150) NULL,
  rarity NVARCHAR(MAX) NULL,
  released_at DATE NULL,
  finishes NVARCHAR(MAX) NULL CONSTRAINT CK_mtg_printings_finishes_json CHECK (ISJSON(finishes) = 1),
  scryfall_uri NVARCHAR(MAX) NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_mtg_printings_updated_at DEFAULT SYSDATETIMEOFFSET() NULL,
  layout NVARCHAR(MAX) NULL,
  printed_name NVARCHAR(MAX) NULL,
  printed_text NVARCHAR(MAX) NULL,
  image_status NVARCHAR(MAX) NULL,
  promo BIT NULL,
  digital BIT NULL,
  games NVARCHAR(MAX) NULL CONSTRAINT CK_mtg_printings_games_json CHECK (ISJSON(games) = 1),
  source_updated_at DATETIMEOFFSET NULL,
  CONSTRAINT mtg_printings_pkey PRIMARY KEY (id)
);
GO

CREATE TABLE mtg_sets (
  code NVARCHAR(150) NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  released_at DATE NULL,
  set_type NVARCHAR(MAX) NULL,
  card_count INT NULL,
  scryfall_id UNIQUEIDENTIFIER NULL,
  parent_set_code NVARCHAR(MAX) NULL,
  CONSTRAINT mtg_sets_pkey PRIMARY KEY (code)
);
GO

CREATE TABLE mtgjson_card_records (
  mtgjson_uuid UNIQUEIDENTIFIER NOT NULL,
  printing_id UNIQUEIDENTIFIER NOT NULL,
  set_code NVARCHAR(150) NOT NULL,
  face_name NVARCHAR(MAX) NULL,
  side NVARCHAR(MAX) NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_mtgjson_card_records_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT mtgjson_card_records_pkey PRIMARY KEY (mtgjson_uuid)
);
GO

CREATE TABLE mtgjson_import_config (
  id BIT CONSTRAINT DF_mtgjson_import_config_id DEFAULT 1 NOT NULL,
  trigger_secret NVARCHAR(MAX) NOT NULL,
  initialized BIT CONSTRAINT DF_mtgjson_import_config_initialized DEFAULT 0 NOT NULL,
  enabled BIT CONSTRAINT DF_mtgjson_import_config_enabled DEFAULT 1 NOT NULL,
  last_tick_at DATETIMEOFFSET NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_mtgjson_import_config_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT mtgjson_import_config_pkey PRIMARY KEY (id),
  CONSTRAINT mtgjson_import_config_id_check CHECK (id = 1)
);
GO

CREATE TABLE mtgjson_import_queue (
  code NVARCHAR(150) NOT NULL,
  status NVARCHAR(150) CONSTRAINT DF_mtgjson_import_queue_status DEFAULT N'pending' NOT NULL,
  cursor_position INT CONSTRAINT DF_mtgjson_import_queue_cursor_position DEFAULT 0 NOT NULL,
  total_cards INT NULL,
  attempts INT CONSTRAINT DF_mtgjson_import_queue_attempts DEFAULT 0 NOT NULL,
  last_error NVARCHAR(MAX) NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_mtgjson_import_queue_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT mtgjson_import_queue_pkey PRIMARY KEY (code),
  CONSTRAINT mtgjson_import_queue_cursor_position_check CHECK ((cursor_position >= 0)),
  CONSTRAINT mtgjson_import_queue_status_check CHECK ((status IN ('pending', 'processing', 'done', 'failed')))
);
GO

CREATE TABLE recommendation_profiles (
  id BIGINT IDENTITY(1,1) NOT NULL,
  format NVARCHAR(150) NOT NULL,
  archetype_code NVARCHAR(150) NULL,
  tag_code NVARCHAR(150) NOT NULL,
  min_suggested INT CONSTRAINT DF_recommendation_profiles_min_suggested DEFAULT 0 NOT NULL,
  max_suggested INT CONSTRAINT DF_recommendation_profiles_max_suggested DEFAULT 0 NOT NULL,
  sort_order INT CONSTRAINT DF_recommendation_profiles_sort_order DEFAULT 0 NOT NULL,
  CONSTRAINT recommendation_profiles_format_archetype_code_tag_code_key UNIQUE (format, archetype_code, tag_code),
  CONSTRAINT recommendation_profiles_pkey PRIMARY KEY (id),
  CONSTRAINT recommendation_profiles_check CHECK ((max_suggested >= min_suggested)),
  CONSTRAINT recommendation_profiles_format_check CHECK ((format IN ('commander', 'standard')))
);
GO

CREATE TABLE spellbook_import_attempts (
  id BIGINT IDENTITY(1,1) NOT NULL,
  recorded_at DATETIMEOFFSET CONSTRAINT DF_spellbook_import_attempts_recorded_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  source_version NVARCHAR(MAX) NULL,
  source_etag NVARCHAR(MAX) NULL,
  source_timestamp DATETIMEOFFSET NULL,
  bytes_read BIGINT NOT NULL,
  total_bytes BIGINT NULL,
  processed_variants BIGINT NOT NULL,
  processed_aliases BIGINT NOT NULL,
  error_count INT NOT NULL,
  outcome NVARCHAR(MAX) NOT NULL,
  explanation NVARCHAR(MAX) NULL,
  CONSTRAINT spellbook_import_attempts_pkey PRIMARY KEY (id)
);
GO

CREATE TABLE spellbook_import_batches (
  id BIGINT IDENTITY(1,1) NOT NULL,
  from_byte BIGINT NOT NULL,
  to_byte BIGINT NOT NULL,
  variants_count INT NOT NULL,
  aliases_count INT CONSTRAINT DF_spellbook_import_batches_aliases_count DEFAULT 0 NOT NULL,
  phase NVARCHAR(MAX) NOT NULL,
  processed_at DATETIMEOFFSET CONSTRAINT DF_spellbook_import_batches_processed_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT spellbook_import_batches_pkey PRIMARY KEY (id)
);
GO

CREATE TABLE spellbook_import_checkpoints (
  attempt_started_at DATETIMEOFFSET NOT NULL,
  milestone_percent INT NOT NULL,
  variants_processed BIGINT NOT NULL,
  total_variants BIGINT NOT NULL,
  distinct_variants BIGINT NOT NULL,
  recorded_at DATETIMEOFFSET CONSTRAINT DF_spellbook_import_checkpoints_recorded_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT spellbook_import_checkpoints_pkey PRIMARY KEY (attempt_started_at, milestone_percent),
  CONSTRAINT spellbook_import_checkpoints_milestone_percent_check CHECK ((((milestone_percent >= 10) AND (milestone_percent <= 100)) AND ((milestone_percent % 10) = 0)))
);
GO

CREATE TABLE spellbook_import_control (
  id BIT CONSTRAINT DF_spellbook_import_control_id DEFAULT 1 NOT NULL,
  enabled BIT CONSTRAINT DF_spellbook_import_control_enabled DEFAULT 1 NOT NULL,
  status NVARCHAR(MAX) CONSTRAINT DF_spellbook_import_control_status DEFAULT N'pending' NOT NULL,
  source_url NVARCHAR(MAX) CONSTRAINT DF_spellbook_import_control_source_url DEFAULT N'https://json.commanderspellbook.com/variants.json' NOT NULL,
  chunk_bytes INT CONSTRAINT DF_spellbook_import_control_chunk_bytes DEFAULT 2097152 NOT NULL,
  next_byte BIGINT CONSTRAINT DF_spellbook_import_control_next_byte DEFAULT 0 NOT NULL,
  total_bytes BIGINT NULL,
  carry_base64 NVARCHAR(MAX) CONSTRAINT DF_spellbook_import_control_carry_base64 DEFAULT N'' NOT NULL,
  phase NVARCHAR(MAX) CONSTRAINT DF_spellbook_import_control_phase DEFAULT N'header' NOT NULL,
  source_etag NVARCHAR(MAX) NULL,
  source_last_modified NVARCHAR(MAX) NULL,
  source_version NVARCHAR(MAX) NULL,
  source_timestamp DATETIMEOFFSET NULL,
  variants_processed BIGINT CONSTRAINT DF_spellbook_import_control_variants_processed DEFAULT 0 NOT NULL,
  aliases_processed BIGINT CONSTRAINT DF_spellbook_import_control_aliases_processed DEFAULT 0 NOT NULL,
  variants_skipped BIGINT CONSTRAINT DF_spellbook_import_control_variants_skipped DEFAULT 0 NOT NULL,
  errors_count INT CONSTRAINT DF_spellbook_import_control_errors_count DEFAULT 0 NOT NULL,
  last_error NVARCHAR(MAX) NULL,
  trigger_secret NVARCHAR(MAX) CONSTRAINT DF_spellbook_import_control_trigger_secret DEFAULT LOWER(CONVERT(NVARCHAR(64), CRYPT_GEN_RANDOM(32), 2)) NOT NULL,
  lease_token UNIQUEIDENTIFIER NULL,
  lock_until DATETIMEOFFSET CONSTRAINT DF_spellbook_import_control_lock_until DEFAULT N'1970-01-01 00:00:00+00' NOT NULL,
  started_at DATETIMEOFFSET NULL,
  completed_at DATETIMEOFFSET NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_spellbook_import_control_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT spellbook_import_control_pkey PRIMARY KEY (id),
  CONSTRAINT spellbook_import_control_chunk_bytes_check CHECK (((chunk_bytes >= 131072) AND (chunk_bytes <= 4194304))),
  CONSTRAINT spellbook_import_control_id_check CHECK (id = 1),
  CONSTRAINT spellbook_import_control_next_byte_check CHECK ((next_byte >= 0)),
  CONSTRAINT spellbook_import_control_phase_check CHECK ((phase IN ('header', 'variants', 'aliases_header', 'aliases', 'done'))),
  CONSTRAINT spellbook_import_control_status_check CHECK ((status IN ('pending', 'running', 'done', 'paused', 'error')))
);
GO

CREATE TABLE spellbook_snapshot_control (
  id BIT CONSTRAINT DF_spellbook_snapshot_control_id DEFAULT 1 NOT NULL,
  status NVARCHAR(MAX) CONSTRAINT DF_spellbook_snapshot_control_status DEFAULT N'pending' NOT NULL,
  enabled BIT CONSTRAINT DF_spellbook_snapshot_control_enabled DEFAULT 0 NOT NULL,
  source_url NVARCHAR(MAX) CONSTRAINT DF_spellbook_snapshot_control_source_url DEFAULT N'https://json.commanderspellbook.com/variants.json.gz' NOT NULL,
  source_etag NVARCHAR(MAX) NOT NULL,
  total_bytes BIGINT NOT NULL,
  part_bytes INT CONSTRAINT DF_spellbook_snapshot_control_part_bytes DEFAULT 4194304 NOT NULL,
  next_part INT CONSTRAINT DF_spellbook_snapshot_control_next_part DEFAULT 0 NOT NULL,
  total_parts INT NOT NULL,
  snapshot_prefix NVARCHAR(MAX) NOT NULL,
  last_error NVARCHAR(MAX) NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_spellbook_snapshot_control_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  completed_at DATETIMEOFFSET NULL,
  CONSTRAINT spellbook_snapshot_control_pkey PRIMARY KEY (id),
  CONSTRAINT spellbook_snapshot_control_id_check CHECK (id = 1),
  CONSTRAINT spellbook_snapshot_control_status_check CHECK ((status IN ('pending', 'running', 'ready', 'error', 'paused')))
);
GO

CREATE TABLE spellbook_variant_aliases (
  alias_id NVARCHAR(150) NOT NULL,
  variant_id NVARCHAR(150) NULL,
  CONSTRAINT spellbook_variant_aliases_pkey PRIMARY KEY (alias_id)
);
GO

CREATE TABLE spellbook_variant_cards (
  variant_id NVARCHAR(150) NOT NULL,
  slot INT NOT NULL,
  spellbook_card_id INT NULL,
  oracle_id UNIQUEIDENTIFIER NULL,
  card_name NVARCHAR(200) NOT NULL,
  quantity INT CONSTRAINT DF_spellbook_variant_cards_quantity DEFAULT 1 NOT NULL,
  zone_locations NVARCHAR(MAX) CONSTRAINT DF_spellbook_variant_cards_zone_locations DEFAULT N'[]' NOT NULL CONSTRAINT CK_spellbook_variant_cards_zone_locations_json CHECK (ISJSON(zone_locations) = 1),
  must_be_commander BIT CONSTRAINT DF_spellbook_variant_cards_must_be_commander DEFAULT 0 NOT NULL,
  used_face NVARCHAR(MAX) NULL,
  source_oracle_id UNIQUEIDENTIFIER NULL,
  card_conditions NVARCHAR(MAX) CONSTRAINT DF_spellbook_variant_cards_card_conditions DEFAULT N'{}' NOT NULL CONSTRAINT CK_spellbook_variant_cards_card_conditions_json CHECK (ISJSON(card_conditions) = 1),
  CONSTRAINT spellbook_variant_cards_pkey PRIMARY KEY (variant_id, slot),
  CONSTRAINT spellbook_variant_cards_quantity_check CHECK ((quantity > 0)),
  CONSTRAINT spellbook_variant_cards_slot_check CHECK ((slot > 0))
);
GO

CREATE TABLE spellbook_variant_features (
  variant_id NVARCHAR(150) NOT NULL,
  slot INT NOT NULL,
  feature_id INT NULL,
  feature_name NVARCHAR(200) NOT NULL,
  quantity INT CONSTRAINT DF_spellbook_variant_features_quantity DEFAULT 1 NOT NULL,
  CONSTRAINT spellbook_variant_features_pkey PRIMARY KEY (variant_id, slot),
  CONSTRAINT spellbook_variant_features_slot_check CHECK ((slot > 0))
);
GO

CREATE TABLE spellbook_variant_requirements (
  variant_id NVARCHAR(150) NOT NULL,
  slot INT NOT NULL,
  requirement NVARCHAR(MAX) NOT NULL CONSTRAINT CK_spellbook_variant_requirements_requirement_json CHECK (ISJSON(requirement) = 1),
  CONSTRAINT spellbook_variant_requirements_pkey PRIMARY KEY (variant_id, slot),
  CONSTRAINT spellbook_variant_requirements_slot_check CHECK ((slot > 0))
);
GO

CREATE TABLE spellbook_variants (
  variant_id NVARCHAR(150) NOT NULL,
  status NVARCHAR(150) NOT NULL,
  [identity] NVARCHAR(150) NULL,
  bracket_tag NVARCHAR(MAX) NULL,
  mana_needed NVARCHAR(MAX) NULL,
  mana_value_needed DECIMAL(19,6) NULL,
  popularity INT NULL,
  salt DECIMAL(19,6) NULL,
  legalities NVARCHAR(MAX) CONSTRAINT DF_spellbook_variants_legalities DEFAULT N'{}' NOT NULL CONSTRAINT CK_spellbook_variants_legalities_json CHECK (ISJSON(legalities) = 1),
  base_combo_ids NVARCHAR(MAX) CONSTRAINT DF_spellbook_variants_base_combo_ids DEFAULT N'[]' NOT NULL CONSTRAINT CK_spellbook_variants_base_combo_ids_json CHECK (ISJSON(base_combo_ids) = 1),
  source_url NVARCHAR(MAX) NOT NULL,
  source_version NVARCHAR(MAX) NULL,
  imported_at DATETIMEOFFSET CONSTRAINT DF_spellbook_variants_imported_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT spellbook_variants_pkey PRIMARY KEY (variant_id)
);
GO

CREATE TABLE strategy_tags (
  code NVARCHAR(150) NOT NULL,
  name NVARCHAR(MAX) NOT NULL,
  description NVARCHAR(MAX) NULL,
  format NVARCHAR(MAX) CONSTRAINT DF_strategy_tags_format DEFAULT N'both' NOT NULL,
  sort_order INT CONSTRAINT DF_strategy_tags_sort_order DEFAULT 0 NOT NULL,
  family NVARCHAR(MAX) CONSTRAINT DF_strategy_tags_family DEFAULT N'general' NOT NULL,
  CONSTRAINT strategy_tags_pkey PRIMARY KEY (code),
  CONSTRAINT strategy_tags_format_check CHECK ((format IN ('commander', 'standard', 'both')))
);
GO

CREATE TABLE user_preferences (
  user_id UNIQUEIDENTIFIER NOT NULL,
  preferred_language NVARCHAR(MAX) NULL,
  created_at DATETIMEOFFSET CONSTRAINT DF_user_preferences_created_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  updated_at DATETIMEOFFSET CONSTRAINT DF_user_preferences_updated_at DEFAULT SYSDATETIMEOFFSET() NOT NULL,
  CONSTRAINT user_preferences_pkey PRIMARY KEY (user_id),
  CONSTRAINT preferred_language_format CHECK (((preferred_language IS NULL) OR ((LEN(preferred_language) >= 2) AND (LEN(preferred_language) <= 20))))
);
GO

-- Chaves estrangeiras
ALTER TABLE archetype_card_stats ADD CONSTRAINT archetype_card_stats_archetype_code_fkey FOREIGN KEY (archetype_code) REFERENCES deck_archetypes(code);
ALTER TABLE archetype_card_stats ADD CONSTRAINT archetype_card_stats_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE card_combo_members ADD CONSTRAINT card_combo_members_combo_id_fkey FOREIGN KEY (combo_id) REFERENCES card_combo_links(id) ON DELETE CASCADE;
ALTER TABLE card_combo_members ADD CONSTRAINT card_combo_members_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE card_strategy_affinity ADD CONSTRAINT card_strategy_affinity_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE card_strategy_affinity ADD CONSTRAINT card_strategy_affinity_strategy_code_fkey FOREIGN KEY (strategy_code) REFERENCES strategy_tags(code) ON DELETE CASCADE;
ALTER TABLE card_strategy_tags ADD CONSTRAINT card_strategy_tags_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE card_strategy_tags ADD CONSTRAINT card_strategy_tags_tag_code_fkey FOREIGN KEY (tag_code) REFERENCES strategy_tags(code);
ALTER TABLE commander_synergies ADD CONSTRAINT commander_synergies_card_oracle_id_fkey FOREIGN KEY (card_oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE commander_synergies ADD CONSTRAINT commander_synergies_commander_oracle_id_fkey FOREIGN KEY (commander_oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_deck_id_category_id_fkey FOREIGN KEY (deck_id, category_id) REFERENCES deck_categories(deck_id, id);
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_deck_id_fkey FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE;
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE NO ACTION;
ALTER TABLE deck_cards ADD CONSTRAINT deck_cards_printing_id_fkey FOREIGN KEY (printing_id) REFERENCES mtg_printings(id) ON DELETE NO ACTION;
ALTER TABLE deck_categories ADD CONSTRAINT deck_categories_deck_id_fkey FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE;
ALTER TABLE deck_change_history ADD CONSTRAINT deck_change_history_deck_id_fkey FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE;
ALTER TABLE deck_edit_locks ADD CONSTRAINT deck_edit_locks_deck_id_fkey FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE;
ALTER TABLE deck_reference_lists ADD CONSTRAINT deck_reference_lists_archetype_code_fkey FOREIGN KEY (archetype_code) REFERENCES deck_archetypes(code);
ALTER TABLE decks ADD CONSTRAINT decks_commander_oracle_id_fkey FOREIGN KEY (commander_oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE SET NULL;
ALTER TABLE matchdeck_card_format_legality ADD CONSTRAINT matchdeck_card_format_legality_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_card_pair_synergies ADD CONSTRAINT matchdeck_card_pair_synergies_card_a_fkey FOREIGN KEY (card_a) REFERENCES mtg_cards(oracle_id);
ALTER TABLE matchdeck_card_pair_synergies ADD CONSTRAINT matchdeck_card_pair_synergies_card_b_fkey FOREIGN KEY (card_b) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_card_preferred_price_usd ADD CONSTRAINT matchdeck_card_preferred_price_usd_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_card_preferred_price_usd ADD CONSTRAINT matchdeck_card_preferred_price_usd_printing_id_fkey FOREIGN KEY (printing_id) REFERENCES mtg_printings(id) ON DELETE NO ACTION;
ALTER TABLE matchdeck_card_price_history ADD CONSTRAINT matchdeck_card_price_history_printing_id_fkey FOREIGN KEY (printing_id) REFERENCES mtg_printings(id) ON DELETE NO ACTION;
ALTER TABLE matchdeck_card_tags ADD CONSTRAINT matchdeck_card_tags_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_card_tags ADD CONSTRAINT matchdeck_card_tags_tag_code_fkey FOREIGN KEY (tag_code) REFERENCES matchdeck_tag_catalog(code) ON DELETE CASCADE;
ALTER TABLE matchdeck_decisions ADD CONSTRAINT matchdeck_decisions_category_code_fkey FOREIGN KEY (category_code) REFERENCES strategy_tags(code);
ALTER TABLE matchdeck_decisions ADD CONSTRAINT matchdeck_decisions_deck_id_fkey FOREIGN KEY (deck_id) REFERENCES decks(id) ON DELETE CASCADE;
ALTER TABLE matchdeck_decisions ADD CONSTRAINT matchdeck_decisions_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE matchdeck_deck_optimization_trials ADD CONSTRAINT matchdeck_deck_optimization_trials_added_oracle_id_fkey FOREIGN KEY (added_oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE matchdeck_deck_optimization_trials ADD CONSTRAINT matchdeck_deck_optimization_trials_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES matchdeck_tournament_experiments(experiment_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_deck_optimization_trials ADD CONSTRAINT matchdeck_deck_optimization_trials_format_code_fkey FOREIGN KEY (format_code) REFERENCES matchdeck_format_profiles(format_code);
ALTER TABLE matchdeck_deck_optimization_trials ADD CONSTRAINT matchdeck_deck_optimization_trials_removed_oracle_id_fkey FOREIGN KEY (removed_oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE matchdeck_engine_backends ADD CONSTRAINT matchdeck_engine_backends_rules_reference_fkey FOREIGN KEY (rules_reference) REFERENCES matchdeck_rules_sources(source_key);
ALTER TABLE matchdeck_format_bans ADD CONSTRAINT matchdeck_format_bans_format_code_fkey FOREIGN KEY (format_code) REFERENCES matchdeck_format_profiles(format_code) ON DELETE CASCADE;
ALTER TABLE matchdeck_rule_index ADD CONSTRAINT matchdeck_rule_index_source_key_fkey FOREIGN KEY (source_key) REFERENCES matchdeck_rules_sources(source_key);
ALTER TABLE matchdeck_simulation_jobs ADD CONSTRAINT matchdeck_simulation_jobs_engine_key_fkey FOREIGN KEY (engine_key) REFERENCES matchdeck_engine_backends(engine_key);
ALTER TABLE matchdeck_simulation_jobs ADD CONSTRAINT matchdeck_simulation_jobs_run_id_fkey FOREIGN KEY (run_id) REFERENCES matchdeck_simulation_runs(run_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_strategy_relations ADD CONSTRAINT matchdeck_strategy_relations_complements_code_fkey FOREIGN KEY (complements_code) REFERENCES strategy_tags(code);
ALTER TABLE matchdeck_strategy_relations ADD CONSTRAINT matchdeck_strategy_relations_strategy_code_fkey FOREIGN KEY (strategy_code) REFERENCES strategy_tags(code) ON DELETE CASCADE;
ALTER TABLE matchdeck_synergy_mechanisms ADD CONSTRAINT matchdeck_synergy_mechanisms_tag_a_fkey FOREIGN KEY (tag_a) REFERENCES matchdeck_tag_catalog(code);
ALTER TABLE matchdeck_synergy_mechanisms ADD CONSTRAINT matchdeck_synergy_mechanisms_tag_b_fkey FOREIGN KEY (tag_b) REFERENCES matchdeck_tag_catalog(code);
ALTER TABLE matchdeck_tag_detection_rules ADD CONSTRAINT matchdeck_tag_detection_rules_tag_code_fkey FOREIGN KEY (tag_code) REFERENCES matchdeck_tag_catalog(code) ON DELETE CASCADE;
ALTER TABLE matchdeck_tournament_branches ADD CONSTRAINT matchdeck_tournament_branches_backend_key_fkey FOREIGN KEY (backend_key) REFERENCES matchdeck_engine_backends(engine_key);
ALTER TABLE matchdeck_tournament_branches ADD CONSTRAINT matchdeck_tournament_branches_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES matchdeck_tournament_experiments(experiment_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_tournament_branches ADD CONSTRAINT matchdeck_tournament_branches_format_code_fkey FOREIGN KEY (format_code) REFERENCES matchdeck_format_profiles(format_code);
ALTER TABLE matchdeck_tournament_candidates ADD CONSTRAINT matchdeck_tournament_candidates_commander_oracle_id_fkey FOREIGN KEY (commander_oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE matchdeck_tournament_candidates ADD CONSTRAINT matchdeck_tournament_candidates_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES matchdeck_tournament_experiments(experiment_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_tournament_pairings ADD CONSTRAINT matchdeck_tournament_pairings_experiment_id_fkey FOREIGN KEY (experiment_id) REFERENCES matchdeck_tournament_experiments(experiment_id) ON DELETE CASCADE;
ALTER TABLE matchdeck_tournament_pairings ADD CONSTRAINT matchdeck_tournament_pairings_format_code_fkey FOREIGN KEY (format_code) REFERENCES matchdeck_format_profiles(format_code);
ALTER TABLE matchdeck_usd_price_quotes ADD CONSTRAINT matchdeck_usd_price_quotes_printing_id_fkey FOREIGN KEY (printing_id) REFERENCES mtg_printings(id) ON DELETE CASCADE;
ALTER TABLE metagame_snapshots ADD CONSTRAINT metagame_snapshots_archetype_code_fkey FOREIGN KEY (archetype_code) REFERENCES deck_archetypes(code);
ALTER TABLE mtg_card_localizations ADD CONSTRAINT mtg_card_localizations_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id) ON DELETE CASCADE;
ALTER TABLE mtg_card_localizations ADD CONSTRAINT mtg_card_localizations_source_printing_id_fkey FOREIGN KEY (source_printing_id) REFERENCES mtg_printings(id) ON DELETE SET NULL;
ALTER TABLE mtg_printings ADD CONSTRAINT mtg_printings_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE mtg_printings ADD CONSTRAINT mtg_printings_set_code_fkey FOREIGN KEY (set_code) REFERENCES mtg_sets(code);
ALTER TABLE mtgjson_card_records ADD CONSTRAINT mtgjson_card_records_printing_id_fkey FOREIGN KEY (printing_id) REFERENCES mtg_printings(id) ON DELETE NO ACTION;
ALTER TABLE mtgjson_card_records ADD CONSTRAINT mtgjson_card_records_set_code_fkey FOREIGN KEY (set_code) REFERENCES mtg_sets(code) ON DELETE NO ACTION;
ALTER TABLE recommendation_profiles ADD CONSTRAINT recommendation_profiles_archetype_code_fkey FOREIGN KEY (archetype_code) REFERENCES deck_archetypes(code);
ALTER TABLE recommendation_profiles ADD CONSTRAINT recommendation_profiles_tag_code_fkey FOREIGN KEY (tag_code) REFERENCES strategy_tags(code);
ALTER TABLE spellbook_variant_aliases ADD CONSTRAINT spellbook_variant_aliases_variant_id_fkey FOREIGN KEY (variant_id) REFERENCES spellbook_variants(variant_id) ON DELETE CASCADE;
ALTER TABLE spellbook_variant_cards ADD CONSTRAINT spellbook_variant_cards_oracle_id_fkey FOREIGN KEY (oracle_id) REFERENCES mtg_cards(oracle_id);
ALTER TABLE spellbook_variant_cards ADD CONSTRAINT spellbook_variant_cards_variant_id_fkey FOREIGN KEY (variant_id) REFERENCES spellbook_variants(variant_id) ON DELETE CASCADE;
ALTER TABLE spellbook_variant_features ADD CONSTRAINT spellbook_variant_features_variant_id_fkey FOREIGN KEY (variant_id) REFERENCES spellbook_variants(variant_id) ON DELETE CASCADE;
ALTER TABLE spellbook_variant_requirements ADD CONSTRAINT spellbook_variant_requirements_variant_id_fkey FOREIGN KEY (variant_id) REFERENCES spellbook_variants(variant_id) ON DELETE CASCADE;
GO

-- Índices
CREATE NONCLUSTERED INDEX card_combo_members_oracle_id_lookup_idx ON card_combo_members (oracle_id, combo_id);
CREATE NONCLUSTERED INDEX card_strategy_affinity_rank_idx ON card_strategy_affinity (strategy_code, synergy_score DESC, oracle_id);
CREATE NONCLUSTERED INDEX card_strategy_affinity_card_idx ON card_strategy_affinity (oracle_id, synergy_score DESC);
CREATE NONCLUSTERED INDEX card_strategy_tags_tag_idx ON card_strategy_tags (tag_code, confidence DESC);
CREATE NONCLUSTERED INDEX deck_cards_deck_idx ON deck_cards (deck_id, board, sort_order);
CREATE NONCLUSTERED INDEX deck_cards_printing_idx ON deck_cards (printing_id);
CREATE NONCLUSTERED INDEX deck_cards_category_fk_idx ON deck_cards (deck_id, category_id);
CREATE NONCLUSTERED INDEX deck_cards_oracle_fk_idx ON deck_cards (oracle_id);
CREATE NONCLUSTERED INDEX deck_history_deck_idx ON deck_change_history (deck_id, created_at DESC);
CREATE NONCLUSTERED INDEX deck_history_user_fk_idx ON deck_change_history (user_id);
CREATE NONCLUSTERED INDEX deck_locks_expiry_idx ON deck_edit_locks (expires_at);
CREATE NONCLUSTERED INDEX deck_locks_user_fk_idx ON deck_edit_locks (user_id);
CREATE NONCLUSTERED INDEX decks_owner_updated_idx ON decks (user_id, updated_at DESC);
CREATE NONCLUSTERED INDEX decks_commander_fk_idx ON decks (commander_oracle_id);
CREATE NONCLUSTERED INDEX matchdeck_pair_synergies_b_idx ON matchdeck_card_pair_synergies (card_b, synergy_score DESC);
CREATE NONCLUSTERED INDEX matchdeck_pair_synergies_a_score_idx ON matchdeck_card_pair_synergies (card_a, synergy_score DESC);
CREATE NONCLUSTERED INDEX matchdeck_preferred_price_rank ON matchdeck_card_preferred_price_usd (usd_amount, oracle_id);
CREATE NONCLUSTERED INDEX matchdeck_card_price_history_lookup_idx ON matchdeck_card_price_history (printing_id, price_date DESC, source_site);
CREATE NONCLUSTERED INDEX matchdeck_card_price_history_source_idx ON matchdeck_card_price_history (source_site, price_date DESC);
CREATE NONCLUSTERED INDEX matchdeck_card_price_history_date_idx ON matchdeck_card_price_history (price_date DESC);
CREATE NONCLUSTERED INDEX matchdeck_card_tags_find_idx ON matchdeck_card_tags (tag_code, relation, oracle_id);
CREATE NONCLUSTERED INDEX matchdeck_decisions_owner_idx ON matchdeck_decisions (user_id, created_at DESC);
CREATE NONCLUSTERED INDEX matchdeck_format_bans_search ON matchdeck_format_bans (format_code, card_name_normalized);
CREATE NONCLUSTERED INDEX matchdeck_fx_rates_lookups ON matchdeck_price_fx_rates (currency, rate_date DESC);
CREATE NONCLUSTERED INDEX matchdeck_price_batch_queue_idx ON matchdeck_price_import_batches (state, available_at, snapshot_date, source_code, batch_no);
CREATE NONCLUSTERED INDEX matchdeck_sim_jobs_state_idx ON matchdeck_simulation_jobs (run_id, state, round_index, pod_index);
CREATE NONCLUSTERED INDEX matchdeck_strategy_relations_strength_idx ON matchdeck_strategy_relations (strategy_code, strength DESC);
CREATE NONCLUSTERED INDEX matchdeck_synergy_mechanisms_a_idx ON matchdeck_synergy_mechanisms (tag_a, base_strength DESC);
CREATE NONCLUSTERED INDEX matchdeck_synergy_mechanisms_b_idx ON matchdeck_synergy_mechanisms (tag_b, base_strength DESC);
CREATE NONCLUSTERED INDEX matchdeck_tag_catalog_category_idx ON matchdeck_tag_catalog (category, name_en);
CREATE NONCLUSTERED INDEX matchdeck_tag_rules_field_idx ON matchdeck_tag_detection_rules (field_name, active);
CREATE NONCLUSTERED INDEX matchdeck_candidates_commander_idx ON matchdeck_tournament_candidates (experiment_id, commander_oracle_id);
CREATE NONCLUSTERED INDEX matchdeck_candidate_elig_status_idx ON matchdeck_tournament_candidates (experiment_id, eligibility_status);
CREATE NONCLUSTERED INDEX matchdeck_pairing_status_idx ON matchdeck_tournament_pairings (experiment_id, format_code, status);
CREATE NONCLUSTERED INDEX matchdeck_price_quotes_date ON matchdeck_usd_price_quotes (valuation_date DESC, price_source);
CREATE NONCLUSTERED INDEX mtg_card_localizations_printing_idx ON mtg_card_localizations (source_printing_id);
CREATE NONCLUSTERED INDEX idx_mtg_printings_set ON mtg_printings (set_code);
CREATE NONCLUSTERED INDEX idx_mtg_printings_name ON mtg_printings (name);
CREATE NONCLUSTERED INDEX mtg_printings_oracle_lang_idx ON mtg_printings (oracle_id, lang, released_at DESC);
CREATE NONCLUSTERED INDEX mtgjson_records_printing_idx ON mtgjson_card_records (printing_id);
CREATE NONCLUSTERED INDEX mtgjson_records_set_idx ON mtgjson_card_records (set_code);
CREATE NONCLUSTERED INDEX mtgjson_queue_status_idx ON mtgjson_import_queue (status, updated_at);
CREATE UNIQUE NONCLUSTERED INDEX recommendation_profiles_default_unique ON recommendation_profiles (format, tag_code) WHERE archetype_code IS NULL;
CREATE NONCLUSTERED INDEX spellbook_variant_aliases_variant_idx ON spellbook_variant_aliases (variant_id);
CREATE NONCLUSTERED INDEX spellbook_variant_cards_oracle_idx ON spellbook_variant_cards (oracle_id, variant_id) WHERE oracle_id IS NOT NULL;
CREATE NONCLUSTERED INDEX spellbook_variant_cards_cardname_idx ON spellbook_variant_cards (card_name);
CREATE NONCLUSTERED INDEX spellbook_variant_features_name_idx ON spellbook_variant_features (feature_name, variant_id);
CREATE NONCLUSTERED INDEX spellbook_variants_status_identity_idx ON spellbook_variants (status, [identity]);
CREATE NONCLUSTERED INDEX spellbook_variants_popularity_idx ON spellbook_variants (popularity DESC);
GO

-- Ajustes em relação ao Supabase:
--   cardorama_saved_searches: FK para auth.users removida (usuário vem do token do Entra External ID)
--   cardorama_saved_searches: chave primária NONCLUSTERED (chave passa de 900 bytes)
--   deck_change_history: FK para auth.users removida (usuário vem do token do Entra External ID)
--   deck_edit_locks: FK para auth.users removida (usuário vem do token do Entra External ID)
--   decks: FK para auth.users removida (usuário vem do token do Entra External ID)
--   matchdeck_card_pair_synergies.matchdeck_card_pair_synergies_card_a_fkey: ON DELETE trocado por NO ACTION (SQL Server não aceita dois caminhos de cascata), a API apaga os filhos antes
--   matchdeck_card_tags: chave primária NONCLUSTERED (chave passa de 900 bytes)
--   matchdeck_decisions: FK para auth.users removida (usuário vem do token do Entra External ID)
--   matchdeck_format_bans: chave primária NONCLUSTERED (chave passa de 900 bytes)
--   matchdeck_strategy_relations.matchdeck_strategy_relations_complements_code_fkey: ON DELETE trocado por NO ACTION (SQL Server não aceita dois caminhos de cascata), a API apaga os filhos antes
--   user_preferences: FK para auth.users removida (usuário vem do token do Entra External ID)
--   índice idx_mtg_printings_oracle não recriado: coberto por mtg_printings_oracle_lang_idx
--   índice matchdeck_card_tags_card_idx não recriado: coberto pela chave primária
--   índice matchdeck_combo_member_oracle_idx não recriado: duplicado de card_combo_members_oracle_id_lookup_idx
--   índice matchdeck_printings_price_bucket_idx não recriado: nunca usado
--   índice matchdeck_rule_index_search não recriado: busca textual: usar índice full-text do SQL Server depois, se necessário
