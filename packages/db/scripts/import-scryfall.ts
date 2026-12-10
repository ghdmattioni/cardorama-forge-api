/**
 * Importa o catálogo de Magic a partir dos "bulk data" do Scryfall.
 *
 *   pnpm db:import                      # baixa "default_cards" (uma impressão por carta, em inglês)
 *   pnpm db:import -- --with-pt         # também baixa "all_cards" e preenche os nomes em português
 *   pnpm db:import -- --file cards.json # importa de um arquivo local já baixado
 *
 * O arquivo é lido em streaming, então não precisa caber na memória.
 * Rodar de novo atualiza as cartas existentes (inclusive o último preço).
 */
import { createReadStream } from "node:fs";
import { Readable } from "node:stream";
import { sql } from "drizzle-orm";
import StreamArray from "stream-json/streamers/StreamArray.js";
import { cards, createDb, type NewCard } from "../src/index";

const USER_AGENT = "Cardorama/0.1 (+https://cardorama.com.br)";
const BATCH = 400;

type ScryfallCard = {
  id: string;
  oracle_id?: string;
  name: string;
  printed_name?: string;
  lang: string;
  set: string;
  set_name: string;
  collector_number: string;
  rarity: string;
  colors?: string[];
  color_identity?: string[];
  type_line?: string;
  mana_cost?: string;
  oracle_text?: string;
  cmc?: number;
  layout?: string;
  finishes?: string[];
  released_at?: string;
  image_uris?: { small?: string; normal?: string };
  card_faces?: Array<{
    name?: string;
    printed_name?: string;
    mana_cost?: string;
    type_line?: string;
    oracle_text?: string;
    colors?: string[];
    image_uris?: { small?: string; normal?: string };
  }>;
  prices?: { usd?: string | null; usd_foil?: string | null };
  digital?: boolean;
};

const args = process.argv.slice(2);
const flag = (name: string) => args.includes(name);
const option = (name: string) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};

const db = createDb();

async function bulkUri(type: "default_cards" | "all_cards") {
  const res = await fetch(`https://api.scryfall.com/bulk-data/${type}`, {
    headers: { "User-Agent": USER_AGENT, Accept: "application/json" },
  });
  if (!res.ok) throw new Error(`Scryfall respondeu ${res.status} para ${type}`);
  const info = (await res.json()) as { download_uri: string; size: number };
  console.log(`${type}: ${(info.size / 1e6).toFixed(0)} MB`);
  return info.download_uri;
}

async function openStream(source: string): Promise<NodeJS.ReadableStream> {
  if (!source.startsWith("http")) return createReadStream(source);
  const res = await fetch(source, { headers: { "User-Agent": USER_AGENT } });
  if (!res.ok || !res.body) throw new Error(`Falha ao baixar ${source}: ${res.status}`);
  return Readable.fromWeb(res.body as never);
}

async function* readCards(source: string): AsyncGenerator<ScryfallCard> {
  const stream = (await openStream(source)).pipe(StreamArray.withParser());
  for await (const chunk of stream as AsyncIterable<{ value: ScryfallCard }>) {
    yield chunk.value;
  }
}

const price = (v?: string | null) => (v ? Number(v) : null);

export function toRow(c: ScryfallCard): NewCard {
  const face = c.card_faces?.[0];
  const images = c.image_uris ?? face?.image_uris;
  const colors = c.colors ?? face?.colors ?? [];
  return {
    id: c.id,
    game: "mtg",
    oracleId: c.oracle_id ?? null,
    name: c.name,
    setCode: c.set,
    setName: c.set_name,
    collectorNumber: c.collector_number,
    rarity: c.rarity,
    colors: colors.join(""),
    colorIdentity: (c.color_identity ?? []).join(""),
    typeLine: c.type_line ?? face?.type_line ?? null,
    manaCost: c.mana_cost ?? c.card_faces?.map((f) => f.mana_cost).filter(Boolean).join(" // ") ?? null,
    oracleText:
      c.oracle_text ?? c.card_faces?.map((f) => f.oracle_text).filter(Boolean).join("\n//\n") ?? null,
    cmc: c.cmc ?? null,
    layout: c.layout ?? null,
    finishes: (c.finishes ?? ["nonfoil"]).join(","),
    releasedAt: c.released_at ?? null,
    imageSmall: images?.small ?? null,
    imageNormal: images?.normal ?? null,
    priceUsd: price(c.prices?.usd),
    priceUsdFoil: price(c.prices?.usd_foil),
    updatedAt: new Date(),
  };
}

async function upsert(rows: NewCard[]) {
  if (rows.length === 0) return;
  await db
    .insert(cards)
    .values(rows)
    .onConflictDoUpdate({
      target: cards.id,
      set: {
        name: sql`excluded.name`,
        setName: sql`excluded.set_name`,
        rarity: sql`excluded.rarity`,
        colors: sql`excluded.colors`,
        colorIdentity: sql`excluded.color_identity`,
        typeLine: sql`excluded.type_line`,
        manaCost: sql`excluded.mana_cost`,
        oracleText: sql`excluded.oracle_text`,
        cmc: sql`excluded.cmc`,
        finishes: sql`excluded.finishes`,
        imageSmall: sql`excluded.image_small`,
        imageNormal: sql`excluded.image_normal`,
        priceUsd: sql`excluded.price_usd`,
        priceUsdFoil: sql`excluded.price_usd_foil`,
        updatedAt: sql`excluded.updated_at`,
      },
    });
}

async function importCards(source: string) {
  let batch: NewCard[] = [];
  let total = 0;
  for await (const card of readCards(source)) {
    if (card.digital) continue; // só cartas de papel
    batch.push(toRow(card));
    if (batch.length >= BATCH) {
      await upsert(batch);
      total += batch.length;
      batch = [];
      if (total % 10_000 < BATCH) console.log(`  ${total} cartas...`);
    }
  }
  await upsert(batch);
  total += batch.length;
  console.log(`Catálogo: ${total} cartas importadas/atualizadas.`);
}

/** Preenche name_pt usando as impressões em português do "all_cards". */
async function importPortugueseNames(source: string) {
  let updates: Array<{ set: string; num: string; name: string }> = [];
  let total = 0;
  const flush = async () => {
    if (updates.length === 0) return;
    await db.transaction(async (tx) => {
      for (const u of updates) {
        await tx
          .update(cards)
          .set({ namePt: u.name })
          .where(sql`${cards.setCode} = ${u.set} AND ${cards.collectorNumber} = ${u.num}`);
      }
    });
    total += updates.length;
    updates = [];
  };
  for await (const c of readCards(source)) {
    if (c.lang !== "pt") continue;
    const name = c.printed_name ?? c.card_faces?.map((f) => f.printed_name).filter(Boolean).join(" // ");
    if (!name) continue;
    updates.push({ set: c.set, num: c.collector_number, name });
    if (updates.length >= BATCH) await flush();
  }
  await flush();
  console.log(`Nomes em português: ${total} impressões atualizadas.`);
}

const file = option("--file");
console.log("Importando catálogo do Scryfall...");
await importCards(file ?? (await bulkUri("default_cards")));

const ptFile = option("--pt-file");
if (flag("--with-pt") || ptFile) {
  console.log("Importando nomes em português (arquivo grande, pode demorar)...");
  await importPortugueseNames(ptFile ?? (await bulkUri("all_cards")));
}
