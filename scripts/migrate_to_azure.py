"""Copia os dados do Supabase (Postgres) e do Turso (libSQL) para o Azure SQL Database.

Uso:
    pip install -r scripts/requirements-migration.txt   # e o "ODBC Driver 18 for SQL Server"
    python scripts/migrate_to_azure.py --migrate          # aplica os arquivos SQL ainda não aplicados
    python scripts/migrate_to_azure.py --dry-run          # só conta linhas
    python scripts/migrate_to_azure.py                    # copia

Variáveis de ambiente:
    SUPABASE_DB_URL               string de conexão Postgres do Supabase (origem principal)
    AZURE_SQL_CONNECTION_STRING   string ODBC do Azure SQL (portal: Connection strings > ODBC)
    TURSO_DATABASE_URL            opcional: libsql://<banco>.turso.io (origem extra)
    TURSO_AUTH_TOKEN              opcional: token de leitura do Turso

A cópia é idempotente: cada lote vai para uma tabela temporária e só entram as linhas
cuja chave primária ainda não existe no destino. Pode ser repetida depois de uma falha.

Atenção à cota grátis do Azure SQL (100 mil vCore-segundos por mês): a cópia inteira
gasta uma parte dela. Rode num momento sem outras cargas.
"""
from __future__ import annotations

import argparse
import datetime as dt
import decimal
import json
import os
import pathlib
import re
import sys
import uuid
from collections import defaultdict

import psycopg
import pyodbc
import requests

ROOT = pathlib.Path(__file__).resolve().parent.parent
MIGRATIONS_DIR = ROOT / "migrations/azure-sql"

# Dados que não vão para o banco novo (experimentos encerrados).
SKIP_DATA = {
    "matchdeck_tournament_experiments",
    "matchdeck_tournament_branches",
    "matchdeck_tournament_candidates",
    "matchdeck_tournament_pairings",
    "matchdeck_deck_optimization_trials",
}
# Idiomas gravados por extenso no Supabase -> código ISO.
LANG_FIXES = {"Portuguese (Brazil)": "pt"}
BATCH = 2000


def sql_blocks(text: str):
    """Divide um arquivo T-SQL nos lotes separados por GO, sem lotes só de comentário."""
    for block in re.split(r"^GO\s*$", text, flags=re.M):
        if any(l.strip() and not l.strip().startswith("--") for l in block.splitlines()):
            yield block


def migrate(dst) -> list[str]:
    """Aplica, em ordem, os arquivos de migrations/azure-sql que ainda não rodaram.

    Cada arquivo roda numa transação e fica registrado em schema_migrations; se falhar,
    nada dele fica no banco. Rodar de novo não repete o que já foi aplicado.
    """
    cur = dst.cursor()
    cur.execute(
        "if object_id('schema_migrations') is null "
        "create table schema_migrations (filename nvarchar(200) not null primary key, "
        "applied_at datetimeoffset not null default sysdatetimeoffset())"
    )
    dst.commit()
    done = {r[0] for r in cur.execute("select filename from schema_migrations").fetchall()}
    applied = []
    for path in sorted(MIGRATIONS_DIR.glob("*.sql")):
        if path.name in done:
            continue
        try:
            for block in sql_blocks(path.read_text()):
                cur.execute(block)
            cur.execute("insert into schema_migrations (filename) values (?)", path.name)
            dst.commit()
        except Exception:
            dst.rollback()
            print("falhou:", path.name)
            raise
        applied.append(path.name)
        print("aplicado:", path.name)
    if not applied:
        print("nenhuma migração pendente")
    return applied


def target_tables(dst):
    """Colunas graváveis do destino, tipo, se é identity, e a chave primária."""
    cur = dst.cursor()
    cols = defaultdict(list)
    for table, col, typ, is_identity in cur.execute(
        """
        select t.name, c.name, ty.name, c.is_identity
        from sys.tables t
        join sys.columns c on c.object_id = t.object_id
        join sys.types ty on ty.user_type_id = c.user_type_id
        where c.is_computed = 0
        order by t.name, c.column_id
        """
    ).fetchall():
        cols[table].append((col, typ, bool(is_identity)))
    pks = defaultdict(list)
    for table, col in cur.execute(
        """
        select t.name, c.name
        from sys.indexes i
        join sys.tables t on t.object_id = i.object_id
        join sys.index_columns ic on ic.object_id = i.object_id and ic.index_id = i.index_id
        join sys.columns c on c.object_id = ic.object_id and c.column_id = ic.column_id
        where i.is_primary_key = 1
        order by t.name, ic.key_ordinal
        """
    ).fetchall():
        pks[table].append(col)
    return cols, pks


def fk_order(dst, tables):
    deps = defaultdict(set)
    for child, parent in dst.cursor().execute(
        "select object_name(parent_object_id), object_name(referenced_object_id) from sys.foreign_keys"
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
    """Converte um valor do Postgres/Turso para o que o pyodbc grava no SQL Server."""
    if value is None:
        return None
    if typ == "uniqueidentifier":
        return str(value)
    if typ == "nvarchar":
        if isinstance(value, (dict, list)):
            return json.dumps(value, ensure_ascii=False)
        return str(value)
    if typ == "bit":
        return bool(int(value)) if isinstance(value, (int, str)) else bool(value)
    if typ == "datetimeoffset":
        if isinstance(value, dt.datetime):
            if value.tzinfo is None:
                value = value.replace(tzinfo=dt.timezone.utc)
            return value.isoformat(sep=" ")
        return str(value)
    if typ == "decimal" and not isinstance(value, decimal.Decimal):
        return decimal.Decimal(str(value))
    return value


def insert_rows(dst, table, cols, pk, rows) -> int:
    """Grava em lotes via tabela temporária, ignorando chaves já existentes."""
    names = ", ".join(f"[{c}]" for c, _, _ in cols)
    has_identity = any(ident for _, _, ident in cols)
    cur = dst.cursor()
    cur.fast_executemany = True
    # TOP 0 ... UNION ALL tira a propriedade IDENTITY da cópia temporária.
    cur.execute(f"select top 0 {names} into #stage from [{table}] union all select top 0 {names} from [{table}]")
    match = " and ".join(f"t.[{c}] = s.[{c}]" for c in pk) or "1 = 0"
    insert = (
        (f"set identity_insert [{table}] on; " if has_identity else "")
        + f"insert into [{table}] ({names}) select {names} from #stage s "
        + f"where not exists (select 1 from [{table}] t where {match})"
        + (f"; set identity_insert [{table}] off;" if has_identity else ";")
    )
    placeholders = ", ".join("?" for _ in cols)
    written, batch = 0, []

    def flush():
        nonlocal written, batch
        if not batch:
            return
        cur.executemany(f"insert into #stage ({names}) values ({placeholders})", batch)
        cur.execute(insert)
        cur.execute("truncate table #stage")
        dst.commit()
        written += len(batch)
        batch = []

    for row in rows:
        batch.append([convert(v, typ) for v, (_, typ, _) in zip(row, cols)])
        if len(batch) >= BATCH:
            flush()
    flush()
    cur.execute("drop table #stage")
    dst.commit()
    return written


def copy_from_supabase(src, dst, table, cols, pk, dry_run) -> int:
    src_cols = {r[0] for r in src.execute(
        "select column_name from information_schema.columns where table_schema='public' and table_name=%s",
        (table,),
    )}
    usable = [c for c in cols if c[0] in src_cols]
    if not usable:
        return 0
    total = src.execute(f'select count(*) from "{table}"').fetchone()[0]
    if dry_run or total == 0:
        return total
    select = ", ".join(f'"{c}"' for c, _, _ in usable)
    with src.cursor(name=f"cur_{table}") as cur:
        cur.itersize = BATCH
        cur.execute(f'select {select} from "{table}"')
        rows = cur
        if table == "mtg_card_localizations":
            i = [c for c, _, _ in usable].index("lang")
            rows = ([*r[:i], LANG_FIXES.get(r[i], r[i]), *r[i + 1:]] for r in cur)
        insert_rows(dst, table, usable, pk, rows)
    return total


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
        return {r[0] for r in self.query("select name from sqlite_master where type='table'")[1]}

    def columns(self, table: str) -> set[str]:
        return {r[1] for r in self.query(f'pragma table_info("{table}")')[1]}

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


def turso_value_fix(cols):
    """O Turso guarda JSON e arrays como texto: carrega para revalidar antes de gravar."""
    def fix(row):
        out = []
        for v, (_, typ, _) in zip(row, cols):
            if typ == "nvarchar" and isinstance(v, str) and v[:1] in "[{":
                try:
                    v = json.loads(v)
                except ValueError:
                    pass
            out.append(v)
        return out
    return fix


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--migrate", "--apply-schema", action="store_true",
                    help="aplica os arquivos SQL pendentes no Azure SQL e sai")
    ap.add_argument("--dry-run", action="store_true", help="só conta linhas na origem e no destino")
    ap.add_argument("--only", nargs="*", help="copiar só estas tabelas")
    args = ap.parse_args()

    dst = pyodbc.connect(os.environ["AZURE_SQL_CONNECTION_STRING"], autocommit=False)
    if args.migrate:
        migrate(dst)
        return 0
    src = psycopg.connect(os.environ["SUPABASE_DB_URL"])
    turso = None
    if os.environ.get("TURSO_DATABASE_URL") and os.environ.get("TURSO_AUTH_TOKEN"):
        turso = Turso(os.environ["TURSO_DATABASE_URL"], os.environ["TURSO_AUTH_TOKEN"])
    turso_tables = turso.tables() if turso else set()

    cols_by_table, pks = target_tables(dst)
    print(f"{'tabela':45} {'supabase':>10} {'turso':>10} {'destino':>10}")
    for table in fk_order(dst, list(cols_by_table)):
        if args.only and table not in args.only:
            continue
        if table in SKIP_DATA:
            print(f"{table:45} {'(pulada)':>10}")
            continue
        cols = cols_by_table[table]
        n_sup = copy_from_supabase(src, dst, table, cols, pks[table], args.dry_run)
        n_turso = 0
        if table in turso_tables:
            n_turso = turso.count(table)
            if not args.dry_run and n_turso > n_sup:
                tcols = [c for c in cols if c[0] in turso.columns(table)]
                fix = turso_value_fix(tcols)
                rows = (fix(r) for r in turso.rows(table, [c for c, _, _ in tcols]))
                insert_rows(dst, table, tcols, pks[table], rows)
        n_dst = dst.cursor().execute(f"select count(*) from [{table}]").fetchone()[0]
        print(f"{table:45} {n_sup:>10} {n_turso:>10} {n_dst:>10}")
    extra = sorted(turso_tables - set(cols_by_table) - {"sqlite_sequence"})
    if extra:
        print("\nTabelas só no Turso, sem destino no schema novo:", ", ".join(extra))
    return 0


if __name__ == "__main__":
    sys.exit(main())
