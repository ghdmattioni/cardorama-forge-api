"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { authClient, signInWithGoogle } from "@/lib/client";
import { useLanguage } from "@/lib/language";

const LINKS = [
  { href: "/catalogo", label: "Catálogo" },
  { href: "/colecao", label: "Coleção" },
  { href: "/pastas", label: "Pastas" },
];

export function Header() {
  const pathname = usePathname();
  const { data: session, isPending } = authClient.useSession();
  const { language, setLanguage } = useLanguage();

  return (
    <header className="border-b border-black/10 bg-white/70 backdrop-blur">
      <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-4 px-4 py-3">
        <Link href="/" className="text-lg font-bold tracking-tight text-accent">
          Cardorama
        </Link>
        <nav className="flex gap-3 text-sm">
          {LINKS.map((l) => (
            <Link
              key={l.href}
              href={l.href}
              className={pathname.startsWith(l.href) ? "font-semibold underline underline-offset-4" : "opacity-70"}
            >
              {l.label}
            </Link>
          ))}
        </nav>
        <div className="ml-auto flex items-center gap-3 text-sm">
          <select
            aria-label="Idioma dos nomes"
            value={language}
            onChange={(e) => setLanguage(e.target.value)}
            className="rounded border border-black/15 bg-white px-1 py-0.5"
          >
            <option value="pt">PT</option>
            <option value="en">EN</option>
          </select>
          {isPending ? null : session ? (
            <>
              <span className="hidden sm:inline">{session.user.name}</span>
              <button onClick={() => authClient.signOut()} className="opacity-70 hover:opacity-100">
                Sair
              </button>
            </>
          ) : (
            <button onClick={() => signInWithGoogle()} className="rounded bg-ink px-3 py-1 text-white">
              Entrar com Google
            </button>
          )}
        </div>
      </div>
    </header>
  );
}

/** Mostra o conteúdo só para quem está logado. */
export function RequireLogin({ children }: { children: React.ReactNode }) {
  const { data: session, isPending } = authClient.useSession();
  if (isPending) return <p className="opacity-60">Carregando...</p>;
  if (!session) {
    return (
      <div className="rounded-lg border border-black/10 bg-white p-6 text-center">
        <p className="mb-3">Entre para ver e organizar sua coleção.</p>
        <button onClick={() => signInWithGoogle()} className="rounded bg-ink px-4 py-2 text-white">
          Entrar com Google
        </button>
      </div>
    );
  }
  return <>{children}</>;
}
