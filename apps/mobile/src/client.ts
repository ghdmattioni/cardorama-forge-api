import { expoClient } from "@better-auth/expo/client";
import { createApiClient } from "@cardorama/shared";
import { createAuthClient } from "better-auth/react";
import * as SecureStore from "expo-secure-store";

/**
 * Endereço público do site (o mesmo que repassa /api para a API).
 * Em desenvolvimento no celular, use o IP do seu computador, ex.: http://192.168.0.10:3000
 */
export const BASE_URL = process.env.EXPO_PUBLIC_API_URL ?? "http://localhost:3000";

export const authClient = createAuthClient({
  baseURL: BASE_URL,
  plugins: [
    expoClient({
      scheme: "cardorama",
      storagePrefix: "cardorama",
      storage: SecureStore,
    }),
  ],
});

/** Mesma API do site; o cookie de sessão vem do armazenamento seguro do aparelho. */
export const api = createApiClient({
  baseUrl: BASE_URL,
  headers: async () => {
    const cookie = await authClient.getCookie();
    return cookie ? { Cookie: cookie } : undefined;
  },
});

export function signInWithGoogle() {
  return authClient.signIn.social({ provider: "google", callbackURL: "/" });
}
