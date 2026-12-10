import { binders, cards, collectionItems } from "@cardorama/db";
import { binderInput, binderUpdateInput, placeItemInput, type BinderDetailDTO } from "@cardorama/shared";
import { and, asc, count, eq, gt, isNotNull, or } from "drizzle-orm";
import { Hono } from "hono";
import { HTTPException } from "hono/http-exception";
import type { AppEnv } from "../app";
import { db } from "../auth";
import { cardColumns, itemColumns, notFound, requireUser } from "../lib";

const binderColumns = {
  id: binders.id,
  name: binders.name,
  pages: binders.pages,
  pocketsPerPage: binders.pocketsPerPage,
};

async function ownBinder(userId: string, binderId: string) {
  const [binder] = await db
    .select(binderColumns)
    .from(binders)
    .where(and(eq(binders.id, binderId), eq(binders.userId, userId)));
  if (!binder) notFound("Pasta não encontrada");
  return binder;
}

async function binderDetail(userId: string, binderId: string): Promise<BinderDetailDTO> {
  const binder = await ownBinder(userId, binderId);
  const items = await db
    .select({ ...itemColumns, card: cardColumns })
    .from(collectionItems)
    .innerJoin(cards, eq(cards.id, collectionItems.cardId))
    .where(and(eq(collectionItems.binderId, binderId), eq(collectionItems.userId, userId)))
    .orderBy(asc(collectionItems.page), asc(collectionItems.slot));
  return { ...binder, itemCount: items.length, items };
}

export const binderRoutes = new Hono<AppEnv>()
  .get("/", async (c) => {
    const user = requireUser(c);
    const rows = await db
      .select({ ...binderColumns, itemCount: count(collectionItems.id) })
      .from(binders)
      .leftJoin(collectionItems, eq(collectionItems.binderId, binders.id))
      .where(eq(binders.userId, user.id))
      .groupBy(binders.id)
      .orderBy(asc(binders.createdAt));
    return c.json(rows);
  })
  .post("/", async (c) => {
    const user = requireUser(c);
    const input = binderInput.parse(await c.req.json());
    const id = crypto.randomUUID();
    await db.insert(binders).values({ ...input, id, userId: user.id });
    return c.json({ id, ...input, itemCount: 0 }, 201);
  })
  .get("/:id", async (c) => {
    const user = requireUser(c);
    return c.json(await binderDetail(user.id, c.req.param("id")));
  })
  .patch("/:id", async (c) => {
    const user = requireUser(c);
    const id = c.req.param("id");
    const input = binderUpdateInput.parse(await c.req.json());
    const current = await ownBinder(user.id, id);

    // Não deixa encolher a pasta se isso deixar cartas fora das páginas/bolsos.
    const pages = input.pages ?? current.pages;
    const pockets = input.pocketsPerPage ?? current.pocketsPerPage;
    const [outside] = await db
      .select({ n: count() })
      .from(collectionItems)
      .where(
        and(
          eq(collectionItems.binderId, id),
          isNotNull(collectionItems.page),
          or(gt(collectionItems.page, pages), gt(collectionItems.slot, pockets - 1)),
        ),
      );
    if ((outside?.n ?? 0) > 0) {
      throw new HTTPException(409, { message: "Há cartas em páginas ou bolsos que deixariam de existir" });
    }

    await db.update(binders).set(input).where(eq(binders.id, id));
    const [updated] = await db
      .select({ ...binderColumns, itemCount: count(collectionItems.id) })
      .from(binders)
      .leftJoin(collectionItems, eq(collectionItems.binderId, binders.id))
      .where(eq(binders.id, id))
      .groupBy(binders.id);
    return c.json(updated);
  })
  /** Exclui a pasta; as cartas continuam na coleção, fora de pastas. */
  .delete("/:id", async (c) => {
    const user = requireUser(c);
    const id = c.req.param("id");
    await ownBinder(user.id, id);
    await db.transaction(async (tx) => {
      await tx
        .update(collectionItems)
        .set({ binderId: null, page: null, slot: null })
        .where(eq(collectionItems.binderId, id));
      await tx.delete(binders).where(eq(binders.id, id));
    });
    return c.body(null, 204);
  })
  /**
   * Coloca um exemplar num bolso. Se o bolso já tiver outra carta, as duas trocam de lugar
   * (se o exemplar vinha de fora da pasta, a outra carta sai da pasta).
   */
  .put("/:id/pockets", async (c) => {
    const user = requireUser(c);
    const binderId = c.req.param("id");
    const { itemId, page, slot } = placeItemInput.parse(await c.req.json());
    const binder = await ownBinder(user.id, binderId);
    if (page > binder.pages || slot >= binder.pocketsPerPage) {
      throw new HTTPException(400, { message: "Bolso fora da pasta" });
    }

    await db.transaction(async (tx) => {
      const [moving] = await tx
        .select()
        .from(collectionItems)
        .where(and(eq(collectionItems.id, itemId), eq(collectionItems.userId, user.id)));
      if (!moving) notFound("Exemplar não encontrado");

      const [occupant] = await tx
        .select({ id: collectionItems.id })
        .from(collectionItems)
        .where(
          and(eq(collectionItems.binderId, binderId), eq(collectionItems.page, page), eq(collectionItems.slot, slot)),
        );
      if (occupant?.id === itemId) return;

      const cameFromThisBinder = moving.binderId === binderId && moving.page != null && moving.slot != null;

      // Libera o bolso de origem antes de mexer no destino (índice único por bolso).
      await tx
        .update(collectionItems)
        .set({ binderId: null, page: null, slot: null })
        .where(eq(collectionItems.id, itemId));

      if (occupant) {
        await tx
          .update(collectionItems)
          .set(
            cameFromThisBinder
              ? { binderId, page: moving.page, slot: moving.slot }
              : { binderId: null, page: null, slot: null },
          )
          .where(eq(collectionItems.id, occupant.id));
      }

      await tx.update(collectionItems).set({ binderId, page, slot }).where(eq(collectionItems.id, itemId));
    });

    return c.json(await binderDetail(user.id, binderId));
  })
  /** Tira a carta da pasta (ela continua na coleção). */
  .delete("/:id/pockets/:itemId", async (c) => {
    const user = requireUser(c);
    const binderId = c.req.param("id");
    await ownBinder(user.id, binderId);
    await db
      .update(collectionItems)
      .set({ binderId: null, page: null, slot: null })
      .where(
        and(
          eq(collectionItems.id, c.req.param("itemId")),
          eq(collectionItems.userId, user.id),
          eq(collectionItems.binderId, binderId),
        ),
      );
    return c.json(await binderDetail(user.id, binderId));
  });
