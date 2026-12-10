"use client";

import { firstFreePocket, formatUsd, type BinderDTO, type CardDTO } from "@cardorama/shared";
import { useEffect, useState } from "react";
import { CardCaption, CardView } from "@/components/card-view";
import { api, authClient } from "@/lib/client";

export default function CatalogPage() {
  const { data: session } = authClient.useSession();
  const [q, setQ] = useState("");
  const [page, setPage] = useState(1);
  const [results, setResults] = useState<CardDTO[]>([]);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(false);
  const [binders, setBinders] = useState<BinderDTO[]>([]);
  const [target, setTarget] = useState("");
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    if (session) api.listBinders().then(setBinders).catch(() => {});
  }, [session]);

  useEffect(() => {
    const t = setTimeout(async () => {
      if (q.trim().length < 2) {
        setResults([]);
        setHasMore(false);
        return;
      }
      setLoading(true);
      try {
        const res = await api.searchCards(q, page);
        setResults((prev) => (page === 1 ? res.data : [...prev, ...res.data]));
        setHasMore(res.hasMore);
      } finally {
        setLoading(false);
      }
    }, 300);
    return () => clearTimeout(t);
  }, [q, page]);

  async function add(card: CardDTO) {
    setMessage(null);
    try {
      let pocket: { binderId: string; page: number; slot: number } | null = null;
      if (target) {
        const binder = await api.getBinder(target);
        const free = firstFreePocket(binder.items, binder.pages, binder.pocketsPerPage);
        if (!free) {
          setMessage(`A pasta "${binder.name}" está cheia.`);
          return;
        }
        pocket = { binderId: binder.id, ...free };
      }
      await api.addItem({ cardId: card.id, ...pocket });
      setMessage(
        pocket
          ? `${card.name} adicionada à pasta (página ${pocket.page}, bolso ${pocket.slot + 1}).`
          : `${card.name} adicionada à coleção.`,
      );
    } catch (err) {
      setMessage(err instanceof Error ? err.message : "Não foi possível adicionar.");
    }
  }

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center gap-3">
        <input
          autoFocus
          value={q}
          onChange={(e) => {
            setQ(e.target.value);
            setPage(1);
          }}
          placeholder="Nome da carta, em português ou inglês"
          className="min-w-64 flex-1 rounded border border-black/20 bg-white px-3 py-2"
        />
        {session && (
          <label className="flex items-center gap-2 text-sm">
            Adicionar em
            <select
              value={target}
              onChange={(e) => setTarget(e.target.value)}
              className="rounded border border-black/20 bg-white px-2 py-1"
            >
              <option value="">Só na coleção</option>
              {binders.map((b) => (
                <option key={b.id} value={b.id}>
                  Pasta: {b.name}
                </option>
              ))}
            </select>
          </label>
        )}
      </div>

      {message && <p className="rounded bg-white px-3 py-2 text-sm shadow-sm">{message}</p>}

      <ul className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
        {results.map((card) => (
          <li key={card.id} className="flex flex-col">
            <CardView card={card} />
            <CardCaption card={card} />
            <div className="mt-1 flex items-center justify-between text-xs">
              <span className="opacity-60">{formatUsd(card.priceUsd)}</span>
              {session && (
                <button onClick={() => add(card)} className="rounded bg-accent px-2 py-0.5 text-white">
                  Adicionar
                </button>
              )}
            </div>
          </li>
        ))}
      </ul>

      {loading && <p className="opacity-60">Buscando...</p>}
      {!loading && q.trim().length >= 2 && results.length === 0 && <p className="opacity-60">Nenhuma carta.</p>}
      {hasMore && !loading && (
        <button onClick={() => setPage((p) => p + 1)} className="rounded border border-black/20 px-4 py-2">
          Carregar mais
        </button>
      )}
    </div>
  );
}
