import { expo } from "@better-auth/expo";
import { createDb, schema } from "@cardorama/db";
import { betterAuth } from "better-auth";
import { drizzleAdapter } from "better-auth/adapters/drizzle";

export const db = createDb();

const webOrigin = process.env.BETTER_AUTH_URL ?? "http://localhost:3000";

export const auth = betterAuth({
  baseURL: webOrigin,
  secret: process.env.BETTER_AUTH_SECRET,
  database: drizzleAdapter(db, {
    provider: "sqlite",
    schema: {
      user: schema.user,
      session: schema.session,
      account: schema.account,
      verification: schema.verification,
    },
  }),
  user: {
    additionalFields: {
      language: { type: "string", required: false, defaultValue: "pt", input: true },
    },
  },
  socialProviders: {
    google: {
      clientId: process.env.GOOGLE_CLIENT_ID ?? "",
      clientSecret: process.env.GOOGLE_CLIENT_SECRET ?? "",
      prompt: "select_account",
    },
  },
  // Login por e-mail/senha só para testes locais (ALLOW_EMAIL_LOGIN=true).
  emailAndPassword: { enabled: process.env.ALLOW_EMAIL_LOGIN === "true" },
  trustedOrigins: [
    webOrigin,
    "cardorama://",
    ...(process.env.NODE_ENV !== "production" ? ["exp://"] : []),
  ],
  plugins: [expo()],
});

export type AuthSession = typeof auth.$Infer.Session;
