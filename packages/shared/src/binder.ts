import type { ItemDTO } from "./types";

/** Colunas da grade conforme o número de bolsos por página. */
export function gridColumns(pocketsPerPage: number) {
  return pocketsPerPage === 4 ? 2 : pocketsPerPage === 9 ? 3 : 4;
}

/** Monta a página como uma lista de bolsos (null = bolso vazio). */
export function pagePockets(items: ItemDTO[], page: number, pocketsPerPage: number): Array<ItemDTO | null> {
  const pockets: Array<ItemDTO | null> = Array.from({ length: pocketsPerPage }, () => null);
  for (const item of items) {
    if (item.page === page && item.slot !== null && item.slot < pocketsPerPage) {
      pockets[item.slot] = item;
    }
  }
  return pockets;
}

/** Primeiro bolso livre a partir de uma página, ou null se a pasta estiver cheia. */
export function firstFreePocket(items: ItemDTO[], pages: number, pocketsPerPage: number, fromPage = 1) {
  const used = new Set(items.map((i) => `${i.page}:${i.slot}`));
  for (let page = fromPage; page <= pages; page++) {
    for (let slot = 0; slot < pocketsPerPage; slot++) {
      if (!used.has(`${page}:${slot}`)) return { page, slot };
    }
  }
  return null;
}

/** Páginas ímpares ficam à direita, pares à esquerda (como numa pasta aberta). */
export function pageSide(page: number): "left" | "right" {
  return page % 2 === 1 ? "right" : "left";
}
