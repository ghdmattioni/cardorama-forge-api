import { mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createClient } from "@libsql/client";
import { drizzle } from "drizzle-orm/libsql";
import * as schema from "./schema";

export * from "./schema";
export { schema };

/** Arquivo SQLite local usado em desenvolvimento: <raiz>/data/local.db */
export const LOCAL_DB_FILE = fileURLToPath(new URL("../../../data/local.db", import.meta.url));

export function databaseUrl() {
  const url = process.env.TURSO_DATABASE_URL;
  if (url) return url;
  mkdirSync(fileURLToPath(new URL("../../../data/", import.meta.url)), { recursive: true });
  return `file:${LOCAL_DB_FILE}`;
}

/**
 * Cria a conexão com o Turso.
 * Em desenvolvimento, sem TURSO_DATABASE_URL, usa o arquivo SQLite local.
 */
export function createDb(url = databaseUrl(), authToken = process.env.TURSO_AUTH_TOKEN) {
  const client = createClient({ url, authToken });
  return drizzle(client, { schema });
}

export type Db = ReturnType<typeof createDb>;
