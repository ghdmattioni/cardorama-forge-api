/**
 * Aplica as migrações em ./migrations no banco configurado.
 * Uso: pnpm db:migrate   (lê TURSO_DATABASE_URL e TURSO_AUTH_TOKEN do .env)
 */
import { fileURLToPath } from "node:url";
import { migrate } from "drizzle-orm/libsql/migrator";
import { createDb, databaseUrl } from "../src/index";

const db = createDb();
const migrationsFolder = fileURLToPath(new URL("../migrations", import.meta.url));

console.log(`Aplicando migrações em ${databaseUrl().replace(/\?.*/, "")}...`);
await migrate(db, { migrationsFolder });
console.log("Migrações aplicadas.");
