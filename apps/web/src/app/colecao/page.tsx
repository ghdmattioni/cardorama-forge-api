"use client";

import type { ItemDTO } from "@cardorama/shared";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import { CardCaption, CardView } from "@/components/card-view";
import { RequireLogin } from "@/components/header";
import { ItemMenu } from "@/components/item-menu";
import { api } from "@/lib/client";

function Collection() {
  const [items, setItems] = useState<ItemDTO[] | null>(null);
  const [filter, setFilter] = useState<"all" | "owned" | "missing">("all");

  const load = useCallback(() => api.listItems().then(setItems), []);
  useEffect(() => {
    load();
  }, [load]);

  // Quantos exemplares existem de cada impressão (para o ícone de duplicata).
  const copies = useMemo(() => {
    const map = new Map<string, ItemDTO[]>();
    for (const i of items ?? []) map.set(i.cardId, [...(map.get(i.cardId) ?? []), i]);
    return map;
  }, [items]);

  async function toggle(item: ItemDTO) {
    setItems((prev) => prev?.map((i) => (i.id === item.id ? { ...i, owned: !i.owned } : i)) ?? null);
    await api.updateItem(item.id, { owned: !item.owned });
  }

  if (!items) return <p className="opacity-60">Carregando...</p>;
  if (items.length === 0) {
    return (
      <p>
        Sua coleção está vazia. <Link href="/catalogo" className="text-accent underline">Busque cartas no catálogo</Link>.
      </p>
    );
  }

  const shown = items.filter((i) => (filter === "all" ? true : filter === "owned" ? i.owned : !i.owned));
  const owned = items.filter((i) => i.owned).length;

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center gap-3 text-sm">
        <p>
          <strong>{owned}</strong> de {items.length} exemplares que você tem
        </p>
        <div className="ml-auto flex gap-1">
          {(["all", "owned", "missing"] as const).map((f) => (
            <button
              key={f}
              onClick={() => setFilter(f)}
              className={`rounded px-2 py-1 ${filter === f ? "bg-ink text-white" : "border border-black/20"}`}
            >
              {f === "all" ? "Todos" : f === "owned" ? "Tenho" : "Não tenho"}
            </button>
          ))}
        </div>
      </div>
      <p className="text-xs opacity-60">Clique na carta para alternar entre Tenho (colorida) e Não tenho (preto e branco).</p>
      <ul className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
        {shown.map((item) => {
          const others = (copies.get(item.cardId) ?? []).filter((o) => o.id !== item.id);
          return (
            <li key={item.id}>
              <button onClick={() => toggle(item)} className="block w-full" title={item.owned ? "Tenho" : "Não tenho"}>
                <CardView card={item.card} missing={!item.owned} />
              </button>
              <div className="flex items-start gap-1">
                <div className="min-w-0 flex-1">
                  <CardCaption card={item.card} />
                </div>
                {others.length > 0 && (
                  <span
                    className="mt-1 rounded bg-black/10 px-1 text-[11px]"
                    title={others
                      .map((o) => (o.binderId ? `Pasta: página ${o.page}, bolso ${(o.slot ?? 0) + 1}` : "Fora de pastas"))
                      .join("\n")}
                  >
                    ×{others.length + 1}
                  </span>
                )}
                <ItemMenu item={item} onChanged={load} />
              </div>
            </li>
          );
        })}
      </ul>
    </div>
  );
}

export default function CollectionPage() {
  return (
    <RequireLogin>
      <Collection />
    </RequireLogin>
  );
}
