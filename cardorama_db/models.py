"""Partial ORM mappings of existing Supabase tables (schema public). No DDL is ever issued from here.

Mirrors /mnt/project-files/schema/supabase.md (dump of 2026-11-28). Columns not listed keep their database
defaults on insert. CHECK constraints are repeated here so the local test stub behaves like Supabase.

RLS: decks/deck_cards are owner-only via auth.uid() in Supabase, but a direct Postgres connection with the
service/postgres role bypasses RLS. Code using these models MUST filter by user_id itself.
"""
import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (ARRAY, BigInteger, CheckConstraint, Date, DateTime, ForeignKey, ForeignKeyConstraint, Integer,
                        Numeric, Text, UniqueConstraint, func, text)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

# deck_cards.board CHECK values. The commander is not a board: it is decks.commander_oracle_id.
BOARDS = ("main", "sideboard", "maybeboard")
FINISHES = ("nonfoil", "foil", "etched")
DECK_FORMATS = ("commander",)  # decks.format CHECK (format = 'commander')


def _now():
    return mapped_column(DateTime(timezone=True), nullable=False, server_default=func.now())


class Base(DeclarativeBase):
    pass


def normalize_name(name: str) -> str:
    return " ".join(name.strip().lower().split())


class MtgCard(Base):
    """Oracle card. PK = Scryfall oracle_id."""
    __tablename__ = "mtg_cards"
    oracle_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    oracle_text: Mapped[str | None] = mapped_column(Text)
    type_line: Mapped[str | None] = mapped_column(Text)
    mana_cost: Mapped[str | None] = mapped_column(Text)
    cmc: Mapped[Decimal | None] = mapped_column(Numeric)
    colors: Mapped[list[str] | None] = mapped_column(ARRAY(Text))
    color_identity: Mapped[list[str] | None] = mapped_column(ARRAY(Text))
    layout: Mapped[str | None] = mapped_column(Text)
    card_faces: Mapped[list | None] = mapped_column(JSONB)
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class MtgSet(Base):
    __tablename__ = "mtg_sets"
    code: Mapped[str] = mapped_column(Text, primary_key=True)
    name: Mapped[str | None] = mapped_column(Text)
    released_at: Mapped[date | None] = mapped_column(Date)
    set_type: Mapped[str | None] = mapped_column(Text)
    parent_set_code: Mapped[str | None] = mapped_column(Text)


class MtgPrinting(Base):
    """Scryfall card object (set + collector number + language). PK = Scryfall id."""
    __tablename__ = "mtg_printings"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True)
    oracle_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_cards.oracle_id"))
    set_code: Mapped[str | None] = mapped_column(ForeignKey("mtg_sets.code"))
    collector_number: Mapped[str | None] = mapped_column(Text)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    printed_name: Mapped[str | None] = mapped_column(Text)
    lang: Mapped[str | None] = mapped_column(Text)
    rarity: Mapped[str | None] = mapped_column(Text)
    released_at: Mapped[date | None] = mapped_column(Date)
    finishes: Mapped[list[str] | None] = mapped_column(ARRAY(Text))
    image_uris: Mapped[dict | None] = mapped_column(JSONB)
    prices: Mapped[dict | None] = mapped_column(JSONB)
    card: Mapped[MtgCard] = relationship()


class MtgCardLocalization(Base):
    __tablename__ = "mtg_card_localizations"
    oracle_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("mtg_cards.oracle_id", ondelete="CASCADE"), primary_key=True)
    lang: Mapped[str] = mapped_column(Text, primary_key=True)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    oracle_text: Mapped[str | None] = mapped_column(Text)
    type_line: Mapped[str | None] = mapped_column(Text)


class Deck(Base):
    __tablename__ = "decks"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, server_default=text("gen_random_uuid()"))
    user_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), nullable=False)  # FK auth.users (not mapped)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    format: Mapped[str] = mapped_column(Text, nullable=False, server_default="commander")
    description: Mapped[str | None] = mapped_column(Text)
    commander_oracle_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_cards.oracle_id", ondelete="SET NULL"))
    archived_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    revision: Mapped[int] = mapped_column(BigInteger, nullable=False, server_default="0")
    created_at: Mapped[datetime] = _now()
    updated_at: Mapped[datetime] = _now()
    cards: Mapped[list["DeckCard"]] = relationship(back_populates="deck", cascade="all, delete-orphan")
    commander: Mapped[MtgCard | None] = relationship()
    __table_args__ = (
        CheckConstraint("char_length(btrim(name)) BETWEEN 1 AND 120", name="decks_name_check"),
        CheckConstraint("format = 'commander'", name="decks_format_check"),
        CheckConstraint("revision >= 0", name="decks_revision_check"),
        UniqueConstraint("id", "user_id"),
    )


class DeckCategory(Base):
    __tablename__ = "deck_categories"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, server_default=text("gen_random_uuid()"))
    deck_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("decks.id", ondelete="CASCADE"), nullable=False)
    name: Mapped[str] = mapped_column(Text, nullable=False)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    __table_args__ = (UniqueConstraint("deck_id", "id"), UniqueConstraint("deck_id", "name"),
                      CheckConstraint("char_length(name) BETWEEN 1 AND 80", name="deck_categories_name_check"))


class DeckCard(Base):
    __tablename__ = "deck_cards"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, server_default=text("gen_random_uuid()"))
    deck_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("decks.id", ondelete="CASCADE"), nullable=False)
    oracle_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_cards.oracle_id", ondelete="RESTRICT"))
    printing_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_printings.id", ondelete="RESTRICT"))
    card_name: Mapped[str] = mapped_column(Text, nullable=False)
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, server_default="1")
    finish: Mapped[str | None] = mapped_column(Text)
    board: Mapped[str] = mapped_column(Text, nullable=False, server_default="main")
    category_id: Mapped[uuid.UUID | None] = mapped_column(UUID(as_uuid=True))
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    created_at: Mapped[datetime] = _now()
    updated_at: Mapped[datetime] = _now()
    deck: Mapped[Deck] = relationship(back_populates="cards")
    card: Mapped[MtgCard | None] = relationship()
    printing: Mapped[MtgPrinting | None] = relationship()
    __table_args__ = (
        CheckConstraint("char_length(btrim(card_name)) > 0", name="deck_cards_card_name_check"),
        CheckConstraint("quantity BETWEEN 1 AND 100", name="deck_cards_quantity_check"),
        CheckConstraint("finish IN ('nonfoil', 'foil', 'etched')", name="deck_cards_finish_check"),
        CheckConstraint("board IN ('main', 'sideboard', 'maybeboard')", name="deck_cards_board_check"),
        CheckConstraint("oracle_id IS NOT NULL OR printing_id IS NOT NULL", name="card_reference_present"),
        ForeignKeyConstraint(["deck_id", "category_id"], ["deck_categories.deck_id", "deck_categories.id"]),
    )
