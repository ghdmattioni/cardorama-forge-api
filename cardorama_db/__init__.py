"""Cardorama data access layer over the existing Supabase ("MatchDeck") Postgres tables.

This package does NOT own the schema: tables are created and migrated in Supabase, and the Scryfall
catalog is already imported there (catalog_sync_runs). Models here map only the columns we use.
Independent from the Forge simulation bridge (api.py / parsing.py / details.py).
"""
