import type { AddItemInput, BinderInput, PlaceItemInput, UpdateItemInput } from "./schemas";
import type { BinderDTO, BinderDetailDTO, CardDTO, ItemDTO, Paged } from "./types";

export class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}

export type ApiClientOptions = {
  /** Origem pública (ex.: https://cardorama.com.br). Vazio = mesma origem (site). */
  baseUrl?: string;
  /** Cabeçalhos extras por requisição — no app, o cookie de sessão do Better Auth. */
  headers?: () => Record<string, string> | undefined | Promise<Record<string, string> | undefined>;
};

/** Cliente da API usado igualmente pelo site e pelo app. */
export function createApiClient({ baseUrl = "", headers }: ApiClientOptions = {}) {
  async function request<T>(method: string, path: string, body?: unknown): Promise<T> {
    const extra = await headers?.();
    const res = await fetch(`${baseUrl}/api${path}`, {
      method,
      credentials: "include",
      headers: {
        ...(body !== undefined ? { "Content-Type": "application/json" } : {}),
        ...extra,
      },
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
    if (!res.ok) {
      let message = res.statusText;
      try {
        const data = (await res.json()) as { error?: string };
        message = data.error ?? message;
      } catch {}
      throw new ApiError(res.status, message);
    }
    return (res.status === 204 ? undefined : await res.json()) as T;
  }

  return {
    searchCards: (q: string, page = 1, set?: string) => {
      const params = new URLSearchParams({ q, page: String(page) });
      if (set) params.set("set", set);
      return request<Paged<CardDTO>>("GET", `/cards?${params}`);
    },
    getCard: (id: string) => request<CardDTO>("GET", `/cards/${encodeURIComponent(id)}`),

    listItems: () => request<ItemDTO[]>("GET", "/collection"),
    addItem: (input: AddItemInput) => request<ItemDTO>("POST", "/collection", input),
    updateItem: (id: string, input: UpdateItemInput) => request<ItemDTO>("PATCH", `/collection/${id}`, input),
    duplicateItem: (id: string) => request<ItemDTO>("POST", `/collection/${id}/duplicate`),
    deleteItem: (id: string) => request<void>("DELETE", `/collection/${id}`),

    listBinders: () => request<BinderDTO[]>("GET", "/binders"),
    getBinder: (id: string) => request<BinderDetailDTO>("GET", `/binders/${id}`),
    createBinder: (input: BinderInput) => request<BinderDTO>("POST", "/binders", input),
    updateBinder: (id: string, input: Partial<BinderInput>) => request<BinderDTO>("PATCH", `/binders/${id}`, input),
    deleteBinder: (id: string) => request<void>("DELETE", `/binders/${id}`),
    placeItem: (binderId: string, input: PlaceItemInput) =>
      request<BinderDetailDTO>("PUT", `/binders/${binderId}/pockets`, input),
    removeFromBinder: (binderId: string, itemId: string) =>
      request<BinderDetailDTO>("DELETE", `/binders/${binderId}/pockets/${itemId}`),
  };
}

export type ApiClient = ReturnType<typeof createApiClient>;
