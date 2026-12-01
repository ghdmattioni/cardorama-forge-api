"""Copia os dados do Supabase (Postgres) e do Turso (libSQL) para o Azure Database for PostgreSQL.

Uso:
    pip install -r scripts/requirements-migration.txt
    python scripts/migrate_to_azure.py --dry-run      # só conta linhas
    python scripts/migrate_to_azure.py                # copia

Variáveis de ambiente:
    SUPABASE_DB_URL         string de conexão Postgres do Supabase (origem principal)
    AZURE_PG_URL  string de conexão do Azure Postgres (destino), com sslmode=require
    TURSO_DATABASE_URL      opcional: libsql://<banco>.turso.io (origem extra)
    TURSO_AUTH_TOKEN        opcional: token de leitura do Turso

O schema de destino precisa existir antes (migrations/azure/001 e 002).
A cópia é idempotente: usa INSERT ... ON CONFLICT DO NOTHING, então pode ser repetida.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from collections import defaultdict

import psycopg
import requests

# Dados que não vão para o banco novo (experimentos já encerrados).
SKIP_DATA = {
    "matchdeck_tournament_experiments",
    "matchdeck_tournament_branches",
    "matchdeck_tournament_candidates",
    "matchdeck_tournament_pairings",
    "matchdeck_deck_optimization_trials",
}
# Colunas removidas no schema novo.
DROPPED_COLUMNS = {"mtg_printings": {"prices", "image_uris", "card_faces"}}
# Idiomas gravados por extenso no Supabase -> código ISO.
LANG_FIXES = {"Portuguese (Brazil)": "pt"}

BATCH = 1000


def target_tables(conn) -> dict[str, list[tuple[str, str, bool]]]:
    """Colunas do destino por tabela: (nome, tipo, é gerada)."""
    rows = conn.execute(
        """
        select c.table_name, c.column_name, c.data_type, c.udt_name,
               coalesce(c.is_generated, 'NEVER') <> 'NEVER'
        from information_schema.columns c
        join information_schema.tables t
          on t.table_schema = c.table_schema and t.table_name = c.table_name
        where c.table_schema = 'public' and t.table_type = 'BASE TABLE'
          and c.column_name <> 'rowid'
        order by c.table_name, c.ordinal_position
        """
    ).fetchall()
    out: dict[str, list[tuple[str, str, bool]]] = defaultdict(list)
    for table, col, data_type, udt, generated in rows:
        typ = udt.lstrip("_") + "[]" if data_type == "ARRAY" else data_type
        out[table].append((col, typ, generated))
    return out


def fk_order(conn, tables: list[str]) -> list[str]:
    """Ordena as tabelas para que as referenciadas venham antes."""
    deps = defaultdict(set)
    for child, parent in conn.execute(
        """
        select tc.table_name, ccu.table_name
        from information_schema.table_constraints tc
        join information_schema.constraint_column_usage ccu
          on ccu.constraint_name = tc.constraint_name and ccu.table_schema = tc.table_schema
        where tc.constraint_type = 'FOREIGN KEY' and tc.table_schema = 'public'
        """
    ).fetchall():
        if child != parent:
            deps[child].add(parent)
    ordered, seen = [], set()

    def visit(t, stack=()):
        if t in seen or t in stack:
            return
        for p in sorted(deps[t]):
            visit(p, stack + (t,))
        seen.add(t)
        ordered.append(t)

    for t in sorted(tables):
        visit(t)
    return [t for t in ordered if t in tables]


def convert(value, typ: str):
    if value is None:
        return None
    if typ == "jsonb":
        if isinstance(value, str):
            value = json.loads(value)
        return psycopg.types.json.Jsonb(value)
    if typ.endswith("[]") and isinstance(value, str):
        return json.loads(value)
    if typ == "boolean" and isinstance(value, int):
        return bool(value)
    return value


def insert_rows(dst, table: str, cols: list[tuple[str, str]], rows) -> int:
    names = ", ".join(c for c, _ in cols)
    params = ", ".join(f"%s::{t}" for _, t in cols)
    sql = f"insert into {table} ({names}) values ({params}) on conflict do nothing"
    batch, written = [], 0
    for row in rows:
        batch.append([convert(v, t) for v, (_, t) in zip(row, cols)])
        if len(batch) >= BATCH:
            with dst.cursor() as cur:
                cur.executemany(sql, batch)
            dst.commit()
            written += len(batch)
            batch = []
    if batch:
        with dst.cursor() as cur:
            cur.executemany(sql, batch)
        dst.commit()
        written += len(batch)
    return written


def copy_from_supabase(src, dst, table, cols, dry_run) -> int:
    src_cols = {r[0] for r in src.execute(
        "select column_name from information_schema.columns where table_schema='public' and table_name=%s",
        (table,),
    )}
    usable = [(c, t) for c, t in cols if c in src_cols]
    if not usable:
        return 0
    total = src.execute(f"select count(*) from {table}").fetchone()[0]
    if dry_run or total == 0:
        return total
    select = ", ".join(c for c, _ in usable)
    with src.cursor(name=f"cur_{table}") as cur:
        cur.itersize = BATCH
        cur.execute(f"select {select} from {table}")
        rows = cur
        if table == "mtg_card_localizations":
            idx = [c for c, _ in usable].index("lang")
            rows = ([*r[:idx], LANG_FIXES.get(r[idx], r[idx]), *r[idx + 1:]] for r in cur)
        return insert_rows(dst, table, usable, rows)


class Turso:
    def __init__(self, url: str, token: str):
        self.url = url.replace("libsql://", "https://").rstrip("/") + "/v2/pipeline"
        self.headers = {"Authorization": f"Bearer {token}"}

    def query(self, sql: str):
        body = {"requests": [{"type": "execute", "stmt": {"sql": sql}}, {"type": "close"}]}
        r = requests.post(self.url, headers=self.headers, json=body, timeout=120)
        r.raise_for_status()
        res = r.json()["results"][0]
        if res["type"] != "ok":
            raise RuntimeError(res)
        result = res["response"]["result"]
        cols = [c["name"] for c in result["cols"]]
        rows = [[None if v["type"] == "null" else v.get("value") for v in row] for row in result["rows"]]
        return cols, rows

    def tables(self) -> set[str]:
        _, rows = self.query("select name from sqlite_master where type='table'")
        return {r[0] for r in rows}

    def count(self, table: str) -> int:
        return int(self.query(f'select count(*) from "{table}"')[1][0][0])

    def rows(self, table: str, cols: list[str], page: int = 5000):
        names = ", ".join(f'"{c}"' for c in cols)
        offset = 0
        while True:
            _, rows = self.query(f'select {names} from "{table}" limit {page} offset {offset}')
            yield from rows
            if len(rows) < page:
                return
            offset += page


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dry-run", action="store_true", help="só conta linhas na origem e no destino")
    ap.add_argument("--only", nargs="*", help="copiar só estas tabelas")
    args = ap.parse_args()

    dst = psycopg.connect(os.environ["AZURE_PG_URL"])
    src = psycopg.connect(os.environ["SUPABASE_DB_URL"])
    turso = None
    if os.environ.get("TURSO_DATABASE_URL") and os.environ.get("TURSO_AUTH_TOKEN"):
        turso = Turso(os.environ["TURSO_DATABASE_URL"], os.environ["TURSO_AUTH_TOKEN"])
    turso_tables = turso.tables() if turso else set()

    schema = target_tables(dst)
    order = fk_order(dst, list(schema))
    print(f"{'tabela':45} {'supabase':>10} {'turso':>10} {'destino':>10}")
    for table in order:
        if args.only and table not in args.only:
            continue
        cols = [(c, t) for c, t, gen in schema[table]
                if not gen and c not in DROPPED_COLUMNS.get(table, set())]
        if table in SKIP_DATA:
            print(f"{table:45} {'(pulada)':>10}")
            continue
        n_sup = copy_from_supabase(src, dst, table, cols, args.dry_run)
        n_turso = 0
        if table in turso_tables:
            n_turso = turso.count(table)
            if not args.dry_run and n_turso > n_sup:
                tcols_names = set(turso.query(f'select * from "{table}" limit 1')[0])
                tcols = [(c, t) for c, t in cols if c in tcols_names]
                insert_rows(dst, table, tcols, turso.rows(table, [c for c, _ in tcols]))
        n_dst = dst.execute(f"select count(*) from {table}").fetchone()[0]
        print(f"{table:45} {n_sup:>10} {n_turso:>10} {n_dst:>10}")
    if not args.dry_run:
        # Ids copiados explicitamente: avança as sequências das colunas identity.
        for table, col in dst.execute(
            "select table_name, column_name from information_schema.columns "
            "where table_schema='public' and is_identity='YES'"
        ).fetchall():
            dst.execute(
                f"select setval(pg_get_serial_sequence('{table}', '{col}'), "
                f"coalesce((select max({col}) from {table}), 0) + 1, false)"
            )
        dst.commit()
    # Tabelas que só existem no Turso: listar para decidir o destino.
    extra = sorted(turso_tables - set(schema) - {"sqlite_sequence"})
    if extra:
        print("\nTabelas só no Turso, sem destino no schema novo:", ", ".join(extra))
    return 0


if __name__ == "__main__":
    sys.exit(main())
