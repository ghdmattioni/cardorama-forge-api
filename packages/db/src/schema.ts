import { sql } from "drizzle-orm";
import {
  index,
  integer,
  real,
  sqliteTable,
  text,
  uniqueIndex,
} from "drizzle-orm/sqlite-core";

const timestamps = {
  createdAt: integer("created_at", { mode: "timestamp_ms" })
    .notNull()
    .default(sql`(unixepoch() * 1000)`),
  updatedAt: integer("updated_at", { mode: "timestamp_ms" })
    .notNull()
    .default(sql`(unixepoch() * 1000)`)
    .$onUpdate(() => new Date()),
};

/* ------------------------------------------------------------------ */
/* Login (tabelas exigidas pelo Better Auth)                           */
/* ------------------------------------------------------------------ */

export const user = sqliteTable("user", {
  id: text("id").primaryKey(),
  name: text("name").notNull(),
  email: text("email").notNull().unique(),
  emailVerified: integer("email_verified", { mode: "boolean" }).notNull().default(false),
  image: text("image"),
  /** Idioma preferido para nomes de cartas ("pt", "en"...). */
  language: text("language").notNull().default("pt"),
  ...timestamps,
});

export const session = sqliteTable(
  "session",
  {
    id: text("id").primaryKey(),
    expiresAt: integer("expires_at", { mode: "timestamp_ms" }).notNull(),
    token: text("token").notNull().unique(),
    ipAddress: text("ip_address"),
    userAgent: text("user_agent"),
    userId: text("user_id")
      .notNull()
      .references(() => user.id, { onDelete: "cascade" }),
    ...timestamps,
  },
  (t) => [index("session_user_idx").on(t.userId)],
);

export const account = sqliteTable(
  "account",
  {
    id: text("id").primaryKey(),
    accountId: text("account_id").notNull(),
    providerId: text("provider_id").notNull(),
    userId: text("user_id")
      .notNull()
      .references(() => user.id, { onDelete: "cascade" }),
    accessToken: text("access_token"),
    refreshToken: text("refresh_token"),
    idToken: text("id_token"),
    accessTokenExpiresAt: integer("access_token_expires_at", { mode: "timestamp_ms" }),
    refreshTokenExpiresAt: integer("refresh_token_expires_at", { mode: "timestamp_ms" }),
    scope: text("scope"),
    password: text("password"),
    ...timestamps,
  },
  (t) => [index("account_user_idx").on(t.userId)],
);

export const verification = sqliteTable("verification", {
  id: text("id").primaryKey(),
  identifier: text("identifier").notNull(),
  value: text("value").notNull(),
  expiresAt: integer("expires_at", { mode: "timestamp_ms" }).notNull(),
  ...timestamps,
});

/* ------------------------------------------------------------------ */
/* Catálogo (importado do Scryfall)                                    */
/* ------------------------------------------------------------------ */

/** Uma impressão de carta. O id é o id do Scryfall. */
export const cards = sqliteTable(
  "cards",
  {
    id: text("id").primaryKey(),
    game: text("game").notNull().default("mtg"),
    oracleId: text("oracle_id"),
    name: text("name").notNull(),
    /** Nome impresso em português, quando existir. */
    namePt: text("name_pt"),
    setCode: text("set_code").notNull(),
    setName: text("set_name").notNull(),
    collectorNumber: text("collector_number").notNull(),
    rarity: text("rarity").notNull(),
    /** Cores como texto ("WU", "" para incolor). */
    colors: text("colors").notNull().default(""),
    colorIdentity: text("color_identity").notNull().default(""),
    typeLine: text("type_line"),
    manaCost: text("mana_cost"),
    oracleText: text("oracle_text"),
    cmc: real("cmc"),
    layout: text("layout"),
    /** Acabamentos disponíveis, separados por vírgula ("nonfoil,foil,etched"). */
    finishes: text("finishes").notNull().default("nonfoil"),
    releasedAt: text("released_at"),
    imageSmall: text("image_small"),
    imageNormal: text("image_normal"),
    /** Último preço conhecido (USD) — o histórico pode virar outra tabela. */
    priceUsd: real("price_usd"),
    priceUsdFoil: real("price_usd_foil"),
    updatedAt: integer("updated_at", { mode: "timestamp_ms" })
      .notNull()
      .default(sql`(unixepoch() * 1000)`),
  },
  (t) => [
    index("cards_name_idx").on(t.name),
    index("cards_name_pt_idx").on(t.namePt),
    index("cards_set_idx").on(t.setCode, t.collectorNumber),
    index("cards_oracle_idx").on(t.oracleId),
  ],
);

/* ------------------------------------------------------------------ */
/* Coleção e pasta virtual                                             */
/* ------------------------------------------------------------------ */

/** Pasta (fichário) do usuário. */
export const binders = sqliteTable(
  "binders",
  {
    id: text("id").primaryKey(),
    userId: text("user_id")
      .notNull()
      .references(() => user.id, { onDelete: "cascade" }),
    name: text("name").notNull(),
    pages: integer("pages").notNull().default(20),
    pocketsPerPage: integer("pockets_per_page").notNull().default(9),
    ...timestamps,
  },
  (t) => [index("binders_user_idx").on(t.userId)],
);

/**
 * Um exemplar físico (ou desejado) de uma carta.
 * Duplicatas são permitidas: cada linha é um exemplar.
 * Opcionalmente ocupa um bolso (página + posição) de uma pasta.
 */
export const collectionItems = sqliteTable(
  "collection_items",
  {
    id: text("id").primaryKey(),
    userId: text("user_id")
      .notNull()
      .references(() => user.id, { onDelete: "cascade" }),
    cardId: text("card_id")
      .notNull()
      .references(() => cards.id),
    /** true = Tenho (colorida); false = Não tenho (preto e branco). */
    owned: integer("owned", { mode: "boolean" }).notNull().default(true),
    finish: text("finish").notNull().default("nonfoil"),
    language: text("language").notNull().default("en"),
    condition: text("condition").notNull().default("NM"),
    pricePaid: real("price_paid"),
    purchasedAt: text("purchased_at"),
    notes: text("notes"),
    binderId: text("binder_id").references(() => binders.id, { onDelete: "set null" }),
    /** Página da pasta, começando em 1. */
    page: integer("page"),
    /** Bolso dentro da página, começando em 0. */
    slot: integer("slot"),
    ...timestamps,
  },
  (t) => [
    index("items_user_idx").on(t.userId),
    index("items_card_idx").on(t.cardId),
    uniqueIndex("items_pocket_uniq").on(t.binderId, t.page, t.slot),
  ],
);

export type Card = typeof cards.$inferSelect;
export type NewCard = typeof cards.$inferInsert;
export type Binder = typeof binders.$inferSelect;
export type CollectionItem = typeof collectionItems.$inferSelect;
