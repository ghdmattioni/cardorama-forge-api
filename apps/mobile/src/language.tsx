import { getLocales } from "expo-localization";
import * as SecureStore from "expo-secure-store";
import { createContext, useContext, useEffect, useState } from "react";

const KEY = "cardorama.language";

type LanguageCtx = { language: string; setLanguage: (lang: string) => void };
const Ctx = createContext<LanguageCtx>({ language: "pt", setLanguage: () => {} });

/** Idioma dos nomes das cartas: padrão é o idioma do aparelho; o usuário pode trocar. */
export function LanguageProvider({ children }: { children: React.ReactNode }) {
  const device = getLocales()[0]?.languageCode === "pt" ? "pt" : "en";
  const [language, setLanguageState] = useState(device);

  useEffect(() => {
    SecureStore.getItemAsync(KEY)
      .then((saved) => saved && setLanguageState(saved))
      .catch(() => {});
  }, []);

  const setLanguage = (lang: string) => {
    setLanguageState(lang);
    SecureStore.setItemAsync(KEY, lang).catch(() => {});
  };

  return <Ctx.Provider value={{ language, setLanguage }}>{children}</Ctx.Provider>;
}

export const useLanguage = () => useContext(Ctx);
