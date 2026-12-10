"use client";

import type { BinderDTO } from "@cardorama/shared";
import Link from "next/link";
import { useEffect, useState } from "react";
import { RequireLogin } from "@/components/header";
import { api } from "@/lib/client";

function Binders() {
  const [binders, setBinders] = useState<BinderDTO[] | null>(null);
  const [name, setName] = useState("");
  const [pages, setPages] = useState(20);
  const [pockets, setPockets] = useState(9);

  const load = () => api.listBinders().then(setBinders);
  useEffect(() => {
    load();
  }, []);

  async function create(e: React.FormEvent) {
    e.preventDefault();
    if (!name.trim()) return;
    await api.createBinder({ name, pages, pocketsPerPage: pockets });
    setName("");
    load();
  }

  return (
    <div className="space-y-6">
      <form onSubmit={create} className="flex flex-wrap items-end gap-3 rounded-lg border border-black/10 bg-white p-4">
        <label className="flex flex-1 flex-col text-sm">
          Nome da pasta
          <input value={name} onChange={(e) => setName(e.target.value)} className="rounded border px-2 py-1" placeholder="Ex.: Fractius" />
        </label>
        <label className="flex flex-col text-sm">
          Páginas
          <input type="number" min={1} max={200} value={pages} onChange={(e) => setPages(Number(e.target.value))} className="w-24 rounded border px-2 py-1" />
        </label>
        <label className="flex flex-col text-sm">
          Bolsos por página
          <select value={pockets} onChange={(e) => setPockets(Number(e.target.value))} className="rounded border px-2 py-1">
            {[4, 9, 12, 16].map((n) => (
              <option key={n} value={n}>
                {n}
              </option>
            ))}
          </select>
        </label>
        <button className="rounded bg-accent px-4 py-1.5 text-white">Criar pasta</button>
      </form>

      {!binders ? (
        <p className="opacity-60">Carregando...</p>
      ) : binders.length === 0 ? (
        <p className="opacity-70">Você ainda não tem pastas.</p>
      ) : (
        <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
          {binders.map((b) => (
            <li key={b.id}>
              <Link href={`/pastas/${b.id}`} className="block rounded-lg border border-black/10 bg-white p-4 hover:shadow">
                <p className="font-semibold">{b.name}</p>
                <p className="text-sm opacity-70">
                  {b.itemCount} de {b.pages * b.pocketsPerPage} bolsos ocupados · {b.pages} {b.pages === 1 ? "página" : "páginas"} de {b.pocketsPerPage}
                </p>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

export default function BindersPage() {
  return (
    <RequireLogin>
      <Binders />
    </RequireLogin>
  );
}
