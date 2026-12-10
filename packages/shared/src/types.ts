/** Formato das respostas da API (JSON). */

export type CardDTO = {
  id: string;
  name: string;
  namePt: string | null;
  setCode: string;
  setName: string;
  collectorNumber: string;
  rarity: string;
  colors: string;
  typeLine: string | null;
  manaCost: string | null;
  oracleText: string | null;
  finishes: string;
  releasedAt: string | null;
  imageSmall: string | null;
  imageNormal: string | null;
  priceUsd: number | null;
  priceUsdFoil: number | null;
};

export type ItemDTO = {
  id: string;
  cardId: string;
  owned: boolean;
  finish: string;
  language: string;
  condition: string;
  pricePaid: number | null;
  purchasedAt: string | null;
  notes: string | null;
  binderId: string | null;
  page: number | null;
  slot: number | null;
  card: CardDTO;
};

export type BinderDTO = {
  id: string;
  name: string;
  pages: number;
  pocketsPerPage: number;
  itemCount: number;
};

export type BinderDetailDTO = BinderDTO & { items: ItemDTO[] };

export type Paged<T> = { data: T[]; page: number; hasMore: boolean };

export type SessionUser = {
  id: string;
  name: string;
  email: string;
  image?: string | null;
};
