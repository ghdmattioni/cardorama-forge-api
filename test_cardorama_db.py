"""Integration tests for cardorama_db against a throwaway local Postgres (TEST_DATABASE_URL).

The real schema lives in Supabase; here the partial models create a stub of it in the test database only.
Skipped when TEST_DATABASE_URL is absent. Never point it at Supabase: the tables are dropped and recreated."""
import os
import uuid

import pytest

URL = os.getenv("TEST_DATABASE_URL")
pytestmark = pytest.mark.skipif(not URL, reason="TEST_DATABASE_URL não configurada")
SOL, FIRE, ELDA = (uuid.UUID(int=i) for i in (1, 2, 3))
USER = uuid.UUID(int=99)


@pytest.fixture(scope="module")
def engine():
    if "supabase" in URL:
        pytest.exit("TEST_DATABASE_URL aponta para o Supabase; use um banco local descartável")
    os.environ["DATABASE_URL"] = URL
    from cardorama_db import db
    from cardorama_db.models import Base
    db.get_engine.cache_clear(); db._factory.cache_clear()
    eng = db.get_engine()
    Base.metadata.drop_all(eng)
    Base.metadata.create_all(eng)
    yield eng
    Base.metadata.drop_all(eng)


@pytest.fixture
def session(engine):
    from sqlalchemy.orm import Session
    from cardorama_db.models import MtgCard
    with engine.connect() as conn:
        trans = conn.begin()
        s = Session(bind=conn, join_transaction_mode="create_savepoint")
        s.add_all([MtgCard(oracle_id=SOL, name="Sol Ring"), MtgCard(oracle_id=FIRE, name="Fire // Ice"),
                   MtgCard(oracle_id=ELDA, name="Elda, Conjurer of Spectacle")])
        s.flush()
        yield s
        s.close()
        trans.rollback()


def test_resolve_card(session):
    from cardorama_db.queries import resolve_card
    assert resolve_card(session, "  SOL   ring ").oracle_id == SOL
    assert resolve_card(session, "Fire").oracle_id == FIRE
    assert resolve_card(session, "fire // ice").oracle_id == FIRE
    assert resolve_card(session, "Black Lotus") is None


def test_deck_lines_text_and_ownership(session):
    from datetime import datetime, timezone
    import sqlalchemy.exc
    from cardorama_db.models import Deck, DeckCard, MtgPrinting, MtgSet
    from cardorama_db.queries import active_decks, deck_lines, get_user_deck, to_decklist_text
    session.add(MtgSet(code="cmm", name="Commander Masters")); session.flush()
    printing = MtgPrinting(id=uuid.UUID(int=10), oracle_id=FIRE, set_code="cmm", collector_number="1", name="Fire // Ice")
    session.add(printing); session.flush()
    deck = Deck(user_id=USER, name="Slivers", commander_oracle_id=ELDA)
    deck.cards = [DeckCard(oracle_id=SOL, card_name="sol ring", quantity=1),
                  DeckCard(printing_id=printing.id, card_name="Feu // Glace", quantity=1, finish="foil"),
                  DeckCard(oracle_id=FIRE, card_name="Fire // Ice", quantity=1),
                  DeckCard(oracle_id=SOL, card_name="Sol Ring", board="sideboard", quantity=1)]
    gone = Deck(user_id=USER, name="Old", deleted_at=datetime.now(timezone.utc))
    session.add_all([deck, gone]); session.flush()
    lines = deck_lines(session, deck.id)
    assert lines == [("commander", 1, "Elda, Conjurer of Spectacle"), ("main", 2, "Fire // Ice"),
                     ("main", 1, "Sol Ring"), ("sideboard", 1, "Sol Ring")]
    assert to_decklist_text(lines) == ("[Commander]\n1 Elda, Conjurer of Spectacle\n"
                                       "[Main]\n2 Fire // Ice\n1 Sol Ring\n")
    assert [d.name for d in active_decks(session, USER)] == ["Slivers"]
    assert get_user_deck(session, deck.id, USER) is deck
    assert get_user_deck(session, deck.id, uuid.UUID(int=7)) is None
    assert get_user_deck(session, gone.id, USER) is None
    for bad in (dict(oracle_id=SOL, card_name="Sol Ring", board="commander", quantity=1),
                dict(card_name="Sol Ring", quantity=1)):  # no oracle_id nor printing_id
        with pytest.raises(sqlalchemy.exc.IntegrityError):
            with session.begin_nested():
                session.add(DeckCard(deck_id=deck.id, **bad)); session.flush()


def test_decklist_text_accepted_by_forge_converter():
    from api import convert
    from cardorama_db.queries import to_decklist_text
    text = to_decklist_text([("commander", 1, "Elda, Conjurer of Spectacle"), ("main", 4, "Sol Ring")])
    assert "[Commander]" in convert(text, "t", "constructed")
