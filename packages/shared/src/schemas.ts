import { z } from "zod";

export const FINISHES = ["nonfoil", "foil", "etched"] as const;
export const CONDITIONS = ["NM", "SP", "MP", "HP", "D"] as const;

export const cardSearchQuery = z.object({
  q: z.string().trim().max(100).default(""),
  set: z.string().trim().max(10).optional(),
  page: z.coerce.number().int().min(1).max(500).default(1),
});

export const addItemInput = z.object({
  cardId: z.string().min(1),
  owned: z.boolean().default(true),
  finish: z.enum(FINISHES).default("nonfoil"),
  language: z.string().min(2).max(5).default("en"),
  condition: z.enum(CONDITIONS).default("NM"),
  pricePaid: z.number().nonnegative().nullable().optional(),
  purchasedAt: z.string().max(10).nullable().optional(),
  notes: z.string().max(500).nullable().optional(),
  binderId: z.string().nullable().optional(),
  page: z.number().int().min(1).nullable().optional(),
  slot: z.number().int().min(0).nullable().optional(),
});

// Sem valores padrão: só altera o que foi enviado.
export const updateItemInput = z.object({
  owned: z.boolean().optional(),
  finish: z.enum(FINISHES).optional(),
  language: z.string().min(2).max(5).optional(),
  condition: z.enum(CONDITIONS).optional(),
  pricePaid: z.number().nonnegative().nullable().optional(),
  purchasedAt: z.string().max(10).nullable().optional(),
  notes: z.string().max(500).nullable().optional(),
});

export const binderInput = z.object({
  name: z.string().trim().min(1).max(80),
  pages: z.number().int().min(1).max(200).default(20),
  pocketsPerPage: z.number().int().refine((n) => [4, 9, 12, 16].includes(n), "Use 4, 9, 12 ou 16 bolsos").default(9),
});

export const binderUpdateInput = z.object({
  name: z.string().trim().min(1).max(80).optional(),
  pages: z.number().int().min(1).max(200).optional(),
  pocketsPerPage: z
    .number()
    .int()
    .refine((n) => [4, 9, 12, 16].includes(n), "Use 4, 9, 12 ou 16 bolsos")
    .optional(),
});

/** Coloca um exemplar num bolso. Se o bolso estiver ocupado, os dois trocam de lugar. */
export const placeItemInput = z.object({
  itemId: z.string().min(1),
  page: z.number().int().min(1),
  slot: z.number().int().min(0),
});

export type CardSearchQuery = z.infer<typeof cardSearchQuery>;
export type AddItemInput = z.input<typeof addItemInput>;
export type UpdateItemInput = z.input<typeof updateItemInput>;
export type BinderInput = z.input<typeof binderInput>;
export type PlaceItemInput = z.infer<typeof placeItemInput>;
