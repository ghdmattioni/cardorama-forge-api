"use client";

import { createApiClient } from "@cardorama/shared";
import { createAuthClient } from "better-auth/react";

/** Login (Better Auth) — mesma origem do site; o Next repassa /api para a API. */
export const authClient = createAuthClient();

/** Chamadas à API do Cardorama. */
export const api = createApiClient();

export function signInWithGoogle(callbackURL = "/colecao") {
  return authClient.signIn.social({ provider: "google", callbackURL });
}
