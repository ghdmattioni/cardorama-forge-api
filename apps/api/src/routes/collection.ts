import { binders, cards, collectionItems } from "@cardorama/db";
import { addItemInput, updateItemInput } from "@cardorama/shared";
import { and, asc, eq } from "drizzle-orm";
import { Hono } from "hono";
import { HTTPException } from "hono/http-exception";
import type { AppEnv } from "../app";
import { db } from "../auth";
import { cardColumns, itemColumns, notFound, requireUser } from "../lib";

export async function getItem(userId: string, itemId: string) {
  const [row] = await db
    .select({ ...itemColumns, card: cardColumns })
    .from(collectionItems)
    .innerJoin(cards, eq(cards.id, collectionItems.cardId))
    .where(and(eq(collectionItems.id, itemId), eq(collectionItems.userId, userId)));
  return row ?? null;
}

export const collectionRoutes = new Hono<AppEnv>()
  /** Todos os exemplares do usuário, com os dados da carta. */
  .get("/", async (c) => {
    const user = requireUser(c);
    const rows = await db
      .select({ ...itemColumns, card: cardColumns })
      .from(collectionItems)
      .innerJoin(cards, eq(cards.id, collectionItems.cardId))
      .where(eq(collectionItems.userId, user.id))
      .orderBy(asc(cards.name), asc(collectionItems.createdAt));
    return c.json(rows);
  })
  /** Adiciona um exemplar (duplicatas são permitidas). */
  .post("/", async (c) => {
    const user = requireUser(c);
    const input = addItemInput.parse(await c.req.json());
    const [card] = await db.select({ id: cards.id }).from(cards).where(eq(cards.id, input.cardId));
    if (!card) notFound("Carta não encontrada");

    if (input.binderId) {
      const [binder] = await db
        .select()
        .from(binders)
        .where(and(eq(binders.id, input.binderId), eq(binders.userId, user.id)));
      if (!binder) notFound("Pasta não encontrada");
      if (input.page == null || input.slot == null) {
        throw new HTTPException(400, { message: "Informe página e bolso" });
      }
      if (input.page > binder.pages || input.slot >= binder.pocketsPerPage) {
        throw new HTTPException(400, { message: "Bolso fora da pasta" });
      }
      const [taken] = await db
        .select({ id: collectionItems.id })
        .from(collectionItems)
        .where(
          and(
            eq(collectionItems.binderId, input.binderId),
            eq(collectionItems.page, input.page),
            eq(collectionItems.slot, input.slot),
          ),
        );
      if (taken) throw new HTTPException(409, { message: "Esse bolso já está ocupado" });
    } else {
      // Sem pasta, a carta não ocupa bolso.
      input.page = null;
      input.slot = null;
    }

    const id = crypto.randomUUID();
    await db.insert(collectionItems).values({ ...input, id, userId: user.id });
    return c.json(await getItem(user.id, id), 201);
  })
  .patch("/:id", async (c) => {
    const user = requireUser(c);
    const input = updateItemInput.parse(await c.req.json());
    const id = c.req.param("id");
    const result = await db
      .update(collectionItems)
      .set(input)
      .where(and(eq(collectionItems.id, id), eq(collectionItems.userId, user.id)))
      .returning({ id: collectionItems.id });
    if (result.length === 0) notFound("Exemplar não encontrado");
    return c.json(await getItem(user.id, id));
  })
  /** Duplica um exemplar (a cópia fica fora de pastas). */
  .post("/:id/duplicate", async (c) => {
    const user = requireUser(c);
    const [orig] = await db
      .select()
      .from(collectionItems)
      .where(and(eq(collectionItems.id, c.req.param("id")), eq(collectionItems.userId, user.id)));
    if (!orig) notFound("Exemplar não encontrado");
    const id = crypto.randomUUID();
    const { createdAt: _c, updatedAt: _u, ...rest } = orig;
    await db.insert(collectionItems).values({ ...rest, id, binderId: null, page: null, slot: null });
    return c.json(await getItem(user.id, id), 201);
  })
  .delete("/:id", async (c) => {
    const user = requireUser(c);
    const result = await db
      .delete(collectionItems)
      .where(and(eq(collectionItems.id, c.req.param("id")), eq(collectionItems.userId, user.id)))
      .returning({ id: collectionItems.id });
    if (result.length === 0) notFound("Exemplar não encontrado");
    return c.body(null, 204);
  });
