import { Hono } from "hono";
import { cors } from "hono/cors";
import { logger } from "hono/logger";
import { ZodError } from "zod";
import { auth, type AuthSession } from "./auth";
import { binderRoutes } from "./routes/binders";
import { cardRoutes } from "./routes/cards";
import { collectionRoutes } from "./routes/collection";

export type AppEnv = {
  Variables: {
    user: AuthSession["user"] | null;
    session: AuthSession["session"] | null;
  };
};

export const app = new Hono<AppEnv>().basePath("/api");

app.use(logger());

// O site acessa a API pela mesma origem (proxy do Next.js); o CORS cobre acessos diretos em dev.
app.use(
  "*",
  cors({
    origin: (origin) => {
      const allowed = [process.env.BETTER_AUTH_URL ?? "http://localhost:3000", "http://localhost:8081"];
      return allowed.includes(origin) ? origin : null;
    },
    credentials: true,
  }),
);

app.on(["GET", "POST"], "/auth/*", (c) => auth.handler(c.req.raw));

app.use("*", async (c, next) => {
  const result = await auth.api.getSession({ headers: c.req.raw.headers });
  c.set("user", result?.user ?? null);
  c.set("session", result?.session ?? null);
  await next();
});

app.get("/health", (c) => c.json({ ok: true }));
app.get("/me", (c) => c.json({ user: c.get("user") }));

app.route("/cards", cardRoutes);
app.route("/collection", collectionRoutes);
app.route("/binders", binderRoutes);

app.onError((err, c) => {
  if (err instanceof ZodError) {
    return c.json({ error: err.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ") }, 400);
  }
  if ("status" in err && typeof err.status === "number" && err.status < 500) {
    return c.json({ error: err.message }, err.status as 400);
  }
  console.error(err);
  return c.json({ error: "Erro interno" }, 500);
});

app.notFound((c) => c.json({ error: "Não encontrado" }, 404));
