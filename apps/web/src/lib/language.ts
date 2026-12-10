"use client";

import { useEffect, useState } from "react";

const KEY = "cardorama.language";

/** Idioma dos nomes das cartas: padrão é o idioma do aparelho; o usuário pode trocar. */
export function useLanguage() {
  const [language, setLanguageState] = useState("pt");

  useEffect(() => {
    let saved: string | null = null;
    try {
      saved = localStorage.getItem(KEY);
    } catch {}
    setLanguageState(saved ?? (navigator.language?.toLowerCase().startsWith("pt") ? "pt" : "en"));
  }, []);

  const setLanguage = (lang: string) => {
    setLanguageState(lang);
    try {
      localStorage.setItem(KEY, lang);
    } catch {}
    window.dispatchEvent(new Event("cardorama-language"));
  };

  useEffect(() => {
    const sync = () => {
      try {
        const saved = localStorage.getItem(KEY);
        if (saved) setLanguageState(saved);
      } catch {}
    };
    window.addEventListener("cardorama-language", sync);
    return () => window.removeEventListener("cardorama-language", sync);
  }, []);

  return { language, setLanguage };
}
