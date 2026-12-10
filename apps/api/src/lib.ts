import { cards, collectionItems } from "@cardorama/db";
import type { CardDTO, ItemDTO } from "@cardorama/shared";
import type { Context } from "hono";
import { HTTPException } from "hono/http-exception";
import type { AppEnv } from "./app";

export function requireUser(c: Context<AppEnv>) {
  const user = c.get("user");
  if (!user) throw new HTTPException(401, { message: "Faça login para continuar" });
  return user;
}

export function notFound(message = "Registro não encontrado"): never {
  throw new HTTPException(404, { message });
}

/** Colunas da carta devolvidas pela API. */
export const cardColumns = {
  id: cards.id,
  name: cards.name,
  namePt: cards.namePt,
  setCode: cards.setCode,
  setName: cards.setName,
  collectorNumber: cards.collectorNumber,
  rarity: cards.rarity,
  colors: cards.colors,
  typeLine: cards.typeLine,
  manaCost: cards.manaCost,
  oracleText: cards.oracleText,
  finishes: cards.finishes,
  releasedAt: cards.releasedAt,
  imageSmall: cards.imageSmall,
  imageNormal: cards.imageNormal,
  priceUsd: cards.priceUsd,
  priceUsdFoil: cards.priceUsdFoil,
};

export const itemColumns = {
  id: collectionItems.id,
  cardId: collectionItems.cardId,
  owned: collectionItems.owned,
  finish: collectionItems.finish,
  language: collectionItems.language,
  condition: collectionItems.condition,
  pricePaid: collectionItems.pricePaid,
  purchasedAt: collectionItems.purchasedAt,
  notes: collectionItems.notes,
  binderId: collectionItems.binderId,
  page: collectionItems.page,
  slot: collectionItems.slot,
};

type ItemRow = Omit<ItemDTO, "card"> & { card: CardDTO };
export const toItemDTO = (row: ItemRow): ItemDTO => row;
