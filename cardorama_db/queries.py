"""Read helpers shared by the CRUD and simulation layers."""
import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .models import BOARD_ORDER, Deck, DeckCard, MtgCard, normalize_name

# Spellings that map onto BOARD_ORDER (assumed; adjust once real values are confirmed).
BOARD_ALIASES = {"mainboard": "main", "deck": "main", "side": "sideboard", "maybe": "maybeboard",
                 "commanders": "commander"}


def resolve_card(session: Session, name: str) -> MtgCard | None:
    """Find an Oracle card by English name, case/space-insensitive. Also matches the front face of split/DFC cards."""
    key = normalize_name(name)
    lowered = func.lower(MtgCard.name)
    card = session.scalars(select(MtgCard).where(lowered == key).limit(1)).first()
    if card is None and " // " not in key:
        card = session.scalars(select(MtgCard).where(lowered.like(key.replace("%", r"\%") + " // %")).limit(1)).first()
    return card


def _board(raw: str | None) -> str:
    b = (raw or "main").strip().lower()
    return BOARD_ALIASES.get(b, b)


def deck_lines(session: Session, deck_id: uuid.UUID) -> list[tuple[str, int, str]]:
    """[(board, quantity, card_name)] for a deck, commander first. Uses mtg_cards.name, falling back to
    deck_cards.card_name when the row has no oracle_id. Quantities of the same card/board are summed."""
    rows = session.execute(
        select(DeckCard.board, DeckCard.quantity, func.coalesce(MtgCard.name, DeckCard.card_name))
        .outerjoin(MtgCard, MtgCard.oracle_id == DeckCard.oracle_id)
        .where(DeckCard.deck_id == deck_id)
    ).all()
    merged: dict[tuple[str, str], int] = {}
    for board, qty, name in rows:
        if name:
            key = (_board(board), name)
            merged[key] = merged.get(key, 0) + int(qty)
    order = {b: i for i, b in enumerate(BOARD_ORDER)}
    return sorted(((b, q, n) for (b, n), q in merged.items()), key=lambda r: (order.get(r[0], len(order)), r[2]))


def active_decks(session: Session, user_id: uuid.UUID) -> list[Deck]:
    """User decks not deleted nor archived, most recently updated first."""
    return list(session.scalars(
        select(Deck).where(Deck.user_id == user_id, Deck.deleted_at.is_(None), Deck.archived_at.is_(None))
        .order_by(Deck.updated_at.desc().nulls_last())
    ))


def to_decklist_text(lines: list[tuple[str, int, str]], include=("commander", "main")) -> str:
    """Plain text decklist with [Commander]/[Main] headings (accepted by api.convert)."""
    out = []
    for board in BOARD_ORDER:
        if board not in include:
            continue
        block = [f"{q} {n}" for b, q, n in lines if b == board]
        if block:
            out += [f"[{board.capitalize()}]", *block]
    return "\n".join(out) + "\n"
