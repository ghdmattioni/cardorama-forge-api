"use client";

import {
  displayNames,
  gridColumns,
  pagePockets,
  pageSide,
  type BinderDetailDTO,
  type ItemDTO,
} from "@cardorama/shared";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import { CardView } from "@/components/card-view";
import { RequireLogin } from "@/components/header";
import { ItemMenu } from "@/components/item-menu";
import { api } from "@/lib/client";
import { useLanguage } from "@/lib/language";

function Binder({ id }: { id: string }) {
  const { language } = useLanguage();
  const [binder, setBinder] = useState<BinderDetailDTO | null>(null);
  const [page, setPage] = useState(1);
  const [flip, setFlip] = useState<"next" | "prev" | null>(null);
  const [dragging, setDragging] = useState<string | null>(null);
  const [picking, setPicking] = useState<number | null>(null);
  const [loose, setLoose] = useState<ItemDTO[]>([]);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(() => api.getBinder(id).then(setBinder), [id]);
  useEffect(() => {
    load().catch((e) => setError(e.message));
  }, [load]);

  if (error) return <p className="text-red-700">{error}</p>;
  if (!binder) return <p className="opacity-60">Carregando...</p>;

  const pockets = pagePockets(binder.items, page, binder.pocketsPerPage);
  const cols = gridColumns(binder.pocketsPerPage);
  const side = pageSide(page);

  // Folhear: ímpar vai da direita para a esquerda, par no sentido oposto. Cliques repetidos se somam.
  function go(delta: number) {
    if (!binder) return;
    const next = Math.min(binder.pages, Math.max(1, page + delta));
    if (next === page) return;
    setFlip(delta > 0 ? "next" : "prev");
    setPage(next);
  }

  async function place(itemId: string, slot: number) {
    setError(null);
    try {
      setBinder(await api.placeItem(id, { itemId, page, slot }));
    } catch (e) {
      setError(e instanceof Error ? e.message : "Erro ao mover a carta");
    }
  }

  async function toggle(item: ItemDTO) {
    setBinder((b) => b && { ...b, items: b.items.map((i) => (i.id === item.id ? { ...i, owned: !i.owned } : i)) });
    await api.updateItem(item.id, { owned: !item.owned });
  }

  async function openPicker(slot: number) {
    setPicking(slot);
    const all = await api.listItems();
    setLoose(all.filter((i) => !i.binderId));
  }

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center gap-3">
        <Link href="/pastas" className="text-sm opacity-60">
          ← Pastas
        </Link>
        <h1 className="text-xl font-bold">{binder.name}</h1>
        <span className="text-sm opacity-60">
          {binder.itemCount} {binder.itemCount === 1 ? "carta" : "cartas"} · {binder.pages}{" "}
          {binder.pages === 1 ? "página" : "páginas"}
        </span>
      </div>

      {error && <p className="rounded bg-red-50 px-3 py-2 text-sm text-red-800">{error}</p>}

      <div className="flex items-center justify-center gap-4">
        <button onClick={() => go(-1)} disabled={page === 1} className="rounded border px-3 py-1 disabled:opacity-30">
          ←
        </button>
        <span className="text-sm">
          Página {page} de {binder.pages}
        </span>
        <button
          onClick={() => go(1)}
          disabled={page === binder.pages}
          className="rounded border px-3 py-1 disabled:opacity-30"
        >
          →
        </button>
      </div>

      <div className="relative mx-auto max-w-lg" style={{ perspective: "1600px" }}>
        {/* Marcador lateral: à esquerda nas páginas ímpares, à direita nas pares */}
        <div
          className={`absolute top-6 h-16 w-2 rounded bg-accent ${side === "right" ? "-left-3" : "-right-3"}`}
          aria-hidden
        />
        <div
          key={page}
          className="grid gap-2 rounded-lg bg-[#2b2622] p-3 shadow-inner"
          style={{
            gridTemplateColumns: `repeat(${cols}, minmax(0, 1fr))`,
            animation: flip ? `flip-${flip} 1s ease` : undefined,
            transformOrigin: flip === "next" ? "left center" : "right center",
          }}
          onAnimationEnd={() => setFlip(null)}
        >
          {pockets.map((item, slot) => (
            <div
              key={slot}
              onDragOver={(e) => e.preventDefault()}
              onDrop={(e) => {
                e.preventDefault();
                const itemId = e.dataTransfer.getData("text/plain");
                setDragging(null);
                if (itemId) place(itemId, slot);
              }}
              className={`relative rounded-md bg-black/30 p-1 ${dragging ? "outline-1 outline-dashed outline-white/30" : ""}`}
            >
              {item ? (
                <div
                  draggable
                  onDragStart={(e) => {
                    e.dataTransfer.setData("text/plain", item.id);
                    setDragging(item.id);
                  }}
                  onDragEnd={() => setDragging(null)}
                  className="group cursor-grab"
                >
                  <button onClick={() => toggle(item)} className="block w-full" title={displayNames(item.card, language).title}>
                    <CardView card={item.card} missing={!item.owned} />
                  </button>
                  <div className="absolute right-1 top-1 rounded bg-white/90 opacity-0 transition group-hover:opacity-100">
                    <ItemMenu item={item} onChanged={load} />
                  </div>
                </div>
              ) : (
                <button
                  onClick={() => openPicker(slot)}
                  className="flex aspect-[63/88] w-full items-center justify-center rounded text-2xl text-white/30 hover:text-white/70"
                  aria-label={`Bolso ${slot + 1} vazio`}
                >
                  +
                </button>
              )}
            </div>
          ))}
        </div>
      </div>
      <p className="text-center text-xs opacity-60">
        Arraste para trocar de bolso. Clique na carta para alternar Tenho / Não tenho.
      </p>

      {picking !== null && (
        <div className="fixed inset-0 z-30 flex items-center justify-center bg-black/40 p-4" onClick={() => setPicking(null)}>
          <div className="max-h-[80vh] w-full max-w-lg overflow-auto rounded-lg bg-white p-4" onClick={(e) => e.stopPropagation()}>
            <h2 className="mb-2 font-semibold">
              Colocar no bolso {picking + 1} da página {page}
            </h2>
            {loose.length === 0 ? (
              <p className="text-sm opacity-70">
                Todas as suas cartas já estão em pastas.{" "}
                <Link href="/catalogo" className="text-accent underline">
                  Adicione pelo catálogo
                </Link>
                .
              </p>
            ) : (
              <ul className="divide-y">
                {loose.map((i) => (
                  <li key={i.id}>
                    <button
                      className="w-full px-2 py-1.5 text-left hover:bg-black/5"
                      onClick={async () => {
                        await place(i.id, picking);
                        setPicking(null);
                      }}
                    >
                      {displayNames(i.card, language).title}{" "}
                      <span className="text-xs opacity-60">
                        {i.card.setCode.toUpperCase()} #{i.card.collectorNumber}
                        {i.finish !== "nonfoil" ? ` · ${i.finish}` : ""}
                      </span>
                    </button>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

export default function BinderPage() {
  const { id } = useParams<{ id: string }>();
  return <RequireLogin>{id ? <Binder id={id} /> : null}</RequireLogin>;
}
