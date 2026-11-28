"""Partial ORM mappings of existing Supabase tables (schema public). No DDL is ever issued from here.

Columns not listed are left to their database defaults on insert. Types of columns whose exact Postgres
type was not confirmed (marked "assumed") are mapped as text/integer.
"""
import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import ARRAY, BigInteger, Date, DateTime, ForeignKey, Integer, Numeric, Text
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

# Board names expected in deck_cards.board (assumed; not confirmed against the data).
BOARD_ORDER = ("commander", "main", "sideboard", "maybeboard")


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
    name: Mapped[str] = mapped_column(Text)
    released_at: Mapped[date | None] = mapped_column(Date)
    set_type: Mapped[str | None] = mapped_column(Text)
    parent_set_code: Mapped[str | None] = mapped_column(Text)


class MtgPrinting(Base):
    """Scryfall card object (set + collector number + language). PK = Scryfall id."""
    __tablename__ = "mtg_printings"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True)
    oracle_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("mtg_cards.oracle_id"))
    set_code: Mapped[str] = mapped_column(Text)
    collector_number: Mapped[str] = mapped_column(Text)
    name: Mapped[str | None] = mapped_column(Text)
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
    oracle_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("mtg_cards.oracle_id"), primary_key=True)
    lang: Mapped[str] = mapped_column(Text, primary_key=True)  # PK (oracle_id, lang) assumed
    name: Mapped[str | None] = mapped_column(Text)
    oracle_text: Mapped[str | None] = mapped_column(Text)
    type_line: Mapped[str | None] = mapped_column(Text)


class Deck(Base):
    __tablename__ = "decks"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True))  # Supabase auth.users.id (assumed)
    name: Mapped[str] = mapped_column(Text)
    format: Mapped[str | None] = mapped_column(Text)
    description: Mapped[str | None] = mapped_column(Text)
    commander_oracle_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_cards.oracle_id"))
    archived_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    revision: Mapped[int | None] = mapped_column(BigInteger)
    created_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    cards: Mapped[list["DeckCard"]] = relationship(back_populates="deck")


class DeckCategory(Base):
    __tablename__ = "deck_categories"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    deck_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("decks.id"))
    name: Mapped[str] = mapped_column(Text)
    sort_order: Mapped[int | None] = mapped_column(Integer)


class DeckCard(Base):
    __tablename__ = "deck_cards"
    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    deck_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("decks.id"))
    oracle_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_cards.oracle_id"))
    printing_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("mtg_printings.id"))
    card_name: Mapped[str | None] = mapped_column(Text)
    quantity: Mapped[int] = mapped_column(Integer)
    finish: Mapped[str | None] = mapped_column(Text)  # assumed text
    board: Mapped[str | None] = mapped_column(Text)  # assumed text, see BOARD_ORDER
    category_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("deck_categories.id"))
    sort_order: Mapped[int | None] = mapped_column(Integer)
    created_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    updated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    deck: Mapped[Deck] = relationship(back_populates="cards")
    card: Mapped[MtgCard | None] = relationship()
