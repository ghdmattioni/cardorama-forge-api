import { cards } from "@cardorama/db";
import { cardSearchQuery, type CardDTO, type Paged } from "@cardorama/shared";
import { and, asc, desc, eq, like, or, sql } from "drizzle-orm";
import { Hono } from "hono";
import type { AppEnv } from "../app";
import { db } from "../auth";
import { cardColumns, notFound } from "../lib";

const PAGE_SIZE = 30;

export const cardRoutes = new Hono<AppEnv>()
  /** Busca no catálogo por nome em inglês ou português; filtro opcional por edição. */
  .get("/", async (c) => {
    const { q, set, page } = cardSearchQuery.parse(c.req.query());
    const conditions = [];
    if (q) {
      const pattern = `%${q.replace(/[%_]/g, "")}%`;
      conditions.push(or(like(cards.name, pattern), like(cards.namePt, pattern)));
    }
    if (set) conditions.push(eq(cards.setCode, set.toLowerCase()));

    const rows = await db
      .select(cardColumns)
      .from(cards)
      .where(conditions.length ? and(...conditions) : undefined)
      .orderBy(
        // Nome exato primeiro, depois ordem alfabética e edições mais novas.
        q ? desc(sql`(lower(${cards.name}) = lower(${q}) OR lower(${cards.namePt}) = lower(${q}))`) : asc(cards.name),
        asc(cards.name),
        desc(cards.releasedAt),
      )
      .limit(PAGE_SIZE + 1)
      .offset((page - 1) * PAGE_SIZE);

    const body: Paged<CardDTO> = { data: rows.slice(0, PAGE_SIZE), page, hasMore: rows.length > PAGE_SIZE };
    return c.json(body);
  })
  .get("/:id", async (c) => {
    const [card] = await db.select(cardColumns).from(cards).where(eq(cards.id, c.req.param("id")));
    if (!card) notFound("Carta não encontrada");
    return c.json(card);
  });
