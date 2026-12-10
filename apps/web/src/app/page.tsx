import Link from "next/link";

export default function Home() {
  return (
    <div className="space-y-6">
      <h1 className="text-3xl font-bold">Sua coleção de Magic, organizada.</h1>
      <p className="max-w-xl opacity-80">
        Busque qualquer carta, marque o que você tem e monte pastas virtuais com nove bolsos por página — no site e
        no app.
      </p>
      <div className="flex gap-3">
        <Link href="/catalogo" className="rounded bg-accent px-4 py-2 text-white">
          Buscar cartas
        </Link>
        <Link href="/pastas" className="rounded border border-black/20 px-4 py-2">
          Minhas pastas
        </Link>
      </div>
    </div>
  );
}
