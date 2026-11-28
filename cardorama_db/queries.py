"""Read helpers shared by the CRUD and simulation layers."""
import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session, aliased

from .models import BOARDS, Deck, DeckCard, MtgCard, MtgPrinting, normalize_name

LINE_BOARDS = ("commander", *BOARDS)  # "commander" comes from decks.commander_oracle_id


def resolve_card(session: Session, name: str) -> MtgCard | None:
    """Find an Oracle card by English name, case/space-insensitive. Also matches the front face of split/DFC cards."""
    key = normalize_name(name)
    lowered = func.lower(MtgCard.name)
    card = session.scalars(select(MtgCard).where(lowered == key).limit(1)).first()
    if card is None and " // " not in key:
        pattern = key.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + " // %"
        card = session.scalars(select(MtgCard).where(lowered.like(pattern, escape="\\")).limit(1)).first()
    return card


def get_user_deck(session: Session, deck_id: uuid.UUID, user_id: uuid.UUID) -> Deck | None:
    """A deck only if it belongs to user_id and is not deleted. Direct connections bypass Supabase RLS,
    so this ownership check is the application's responsibility."""
    return session.scalars(
        select(Deck).where(Deck.id == deck_id, Deck.user_id == user_id, Deck.deleted_at.is_(None))
    ).first()


def active_decks(session: Session, user_id: uuid.UUID) -> list[Deck]:
    """User decks not deleted nor archived, most recently updated first."""
    return list(session.scalars(
        select(Deck).where(Deck.user_id == user_id, Deck.deleted_at.is_(None), Deck.archived_at.is_(None))
        .order_by(Deck.updated_at.desc())
    ))


def deck_lines(session: Session, deck_id: uuid.UUID) -> list[tuple[str, int, str]]:
    """[(board, quantity, card_name)]: the commander (decks.commander_oracle_id) first, then main, sideboard,
    maybeboard. The English Oracle name is preferred (via oracle_id, or the printing's oracle_id), falling back to
    deck_cards.card_name. Rows of the same card and board are summed. Does not check ownership."""
    oracle = aliased(MtgCard)
    rows = session.execute(
        select(DeckCard.board, DeckCard.quantity, func.coalesce(oracle.name, DeckCard.card_name))
        .outerjoin(MtgPrinting, MtgPrinting.id == DeckCard.printing_id)
        .outerjoin(oracle, oracle.oracle_id == func.coalesce(DeckCard.oracle_id, MtgPrinting.oracle_id))
        .where(DeckCard.deck_id == deck_id)
    ).all()
    merged: dict[tuple[str, str], int] = {}
    for board, qty, name in rows:
        merged[(board, name)] = merged.get((board, name), 0) + int(qty)
    order = {b: i for i, b in enumerate(LINE_BOARDS)}
    lines = sorted(((b, q, n) for (b, n), q in merged.items()), key=lambda r: (order[r[0]], r[2]))
    commander = session.execute(
        select(MtgCard.name).join(Deck, Deck.commander_oracle_id == MtgCard.oracle_id).where(Deck.id == deck_id)
    ).scalar()
    return ([("commander", 1, commander)] if commander else []) + lines


def to_decklist_text(lines: list[tuple[str, int, str]], include=("commander", "main")) -> str:
    """Plain text decklist with [Commander]/[Main] headings (accepted by api.convert)."""
    out = []
    for board in LINE_BOARDS:
        if board not in include:
            continue
        block = [f"{q} {n}" for b, q, n in lines if b == board]
        if block:
            out += [f"[{board.capitalize()}]", *block]
    return "\n".join(out) + "\n"
