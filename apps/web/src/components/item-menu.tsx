"use client";

import type { ItemDTO } from "@cardorama/shared";
import { useState } from "react";
import { api } from "@/lib/client";

type Props = {
  item: ItemDTO;
  onChanged: () => void;
};

/** Menu do exemplar: editar data, preço e descrição, duplicar e remover. */
export function ItemMenu({ item, onChanged }: Props) {
  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState(false);
  const [price, setPrice] = useState(item.pricePaid?.toString() ?? "");
  const [date, setDate] = useState(item.purchasedAt ?? "");
  const [notes, setNotes] = useState(item.notes ?? "");

  async function save() {
    await api.updateItem(item.id, {
      pricePaid: price ? Number(price.replace(",", ".")) : null,
      purchasedAt: date || null,
      notes: notes || null,
    });
    setEditing(false);
    setOpen(false);
    onChanged();
  }

  return (
    <div className="relative">
      <button
        aria-label="Opções"
        onClick={(e) => {
          e.stopPropagation();
          setOpen((o) => !o);
        }}
        className="rounded px-1.5 text-lg leading-none hover:bg-black/10"
      >
        ⋯
      </button>
      {open && (
        <div
          className="absolute right-0 z-20 mt-1 w-56 rounded border border-black/10 bg-white p-2 text-sm shadow-lg"
          onClick={(e) => e.stopPropagation()}
        >
          {editing ? (
            <div className="space-y-2">
              <label className="block">
                Preço pago (R$)
                <input value={price} onChange={(e) => setPrice(e.target.value)} className="w-full rounded border px-2 py-1" />
              </label>
              <label className="block">
                Data da compra
                <input type="date" value={date} onChange={(e) => setDate(e.target.value)} className="w-full rounded border px-2 py-1" />
              </label>
              <label className="block">
                Descrição
                <textarea value={notes} onChange={(e) => setNotes(e.target.value)} className="w-full rounded border px-2 py-1" />
              </label>
              <div className="flex justify-end gap-2">
                <button onClick={() => setEditing(false)}>Cancelar</button>
                <button onClick={save} className="rounded bg-ink px-2 py-1 text-white">
                  Salvar
                </button>
              </div>
            </div>
          ) : (
            <ul>
              <li>
                <button className="w-full px-2 py-1 text-left hover:bg-black/5" onClick={() => setEditing(true)}>
                  Editar data, preço e descrição
                </button>
              </li>
              <li>
                <button
                  className="w-full px-2 py-1 text-left hover:bg-black/5"
                  onClick={async () => {
                    await api.duplicateItem(item.id);
                    setOpen(false);
                    onChanged();
                  }}
                >
                  Duplicar
                </button>
              </li>
              <li>
                <button
                  className="w-full px-2 py-1 text-left text-red-700 hover:bg-black/5"
                  onClick={async () => {
                    const where = item.binderId ? ` (pasta, página ${item.page}, bolso ${(item.slot ?? 0) + 1})` : "";
                    if (!confirm(`Remover este exemplar de ${item.card.name}${where}?`)) return;
                    await api.deleteItem(item.id);
                    setOpen(false);
                    onChanged();
                  }}
                >
                  Remover
                </button>
              </li>
            </ul>
          )}
        </div>
      )}
    </div>
  );
}
