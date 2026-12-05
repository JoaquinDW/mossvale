// Mossvale cloud API: one save per signed-in player, plus account deletion.
// Every /v1 route needs a Neon Auth JWT (Authorization: Bearer); the user id comes only from that token.
import { Hono } from "hono";
import { Pool } from "pg";
import { attachDatabasePool } from "@neon/functions";
import { createRemoteJWKSet, jwtVerify } from "jose";

const need = (k: string) => {
  const v = process.env[k];
  if (!v) throw new Error(`${k} is not set`);
  return v;
};

const pool = new Pool({ connectionString: need("DATABASE_URL"), max: 5 });
attachDatabasePool(pool);
const jwks = createRemoteJWKSet(new URL(need("NEON_AUTH_JWKS_URL")));
const authOrigin = new URL(need("NEON_AUTH_BASE_URL")).origin;
const MAX_SAVE_BYTES = 2_000_000;

type Env = { Variables: { userId: string } };
const app = new Hono<Env>();

app.get("/", (c) => c.json({ service: "mossvale-cloud", api: 1 }));

app.use("/v1/*", async (c, next) => {
  const header = c.req.header("authorization") ?? "";
  if (!header.toLowerCase().startsWith("bearer ")) return c.json({ error: "unauthorized" }, 401);
  try {
    const { payload } = await jwtVerify(header.slice(7), jwks, { issuer: authOrigin, audience: authOrigin });
    if (!payload.sub) return c.json({ error: "unauthorized" }, 401);
    c.set("userId", payload.sub);
  } catch {
    return c.json({ error: "unauthorized" }, 401);
  }
  await next();
});

type Row = { player_id: string; total_actions: number; saved_at: Date; updated_at: Date; app_version: string | null; data: string };
const summary = (r: Row) => ({
  playerId: r.player_id,
  totalActions: r.total_actions,
  savedAt: r.saved_at.getTime() / 1000,
  updatedAt: r.updated_at.getTime() / 1000,
  appVersion: r.app_version,
});

/** Who is signed in, and whether they get the developer tools. */
app.get("/v1/me", async (c) => {
  const { rowCount } = await pool.query(`select 1 from admins where user_id = $1`, [c.get("userId")]);
  return c.json({ userId: c.get("userId"), admin: (rowCount ?? 0) > 0 });
});

/** The player's cloud save, or 404 when there is none yet. */
app.get("/v1/save", async (c) => {
  const { rows } = await pool.query<Row>(
    `select player_id, total_actions, saved_at, updated_at, app_version, data from cloud_saves where user_id = $1`,
    [c.get("userId")],
  );
  if (!rows[0]) return c.json({ error: "not_found" }, 404);
  return c.json({ ...summary(rows[0]), data: rows[0].data });
});

/**
 * Upload the farm. A copy with less progress than the one in the cloud is refused with 409 and the
 * cloud copy's summary, so the app can ask the player; `force: true` replaces it anyway.
 */
app.put("/v1/save", async (c) => {
  const len = Number(c.req.header("content-length") ?? 0);
  if (len > MAX_SAVE_BYTES + 4096) return c.json({ error: "too_large" }, 413);
  let body: { playerId?: unknown; totalActions?: unknown; savedAt?: unknown; appVersion?: unknown; data?: unknown; force?: unknown };
  try { body = await c.req.json(); } catch { return c.json({ error: "bad_json" }, 400); }
  const { playerId, totalActions, savedAt, appVersion, data } = body;
  const force = body.force === true;
  if (typeof playerId !== "string" || !playerId || playerId.length > 200) return c.json({ error: "bad_player_id" }, 400);
  if (typeof totalActions !== "number" || !Number.isInteger(totalActions) || totalActions < 0) return c.json({ error: "bad_total_actions" }, 400);
  if (typeof savedAt !== "number" || !Number.isFinite(savedAt)) return c.json({ error: "bad_saved_at" }, 400);
  if (typeof data !== "string" || !data) return c.json({ error: "bad_data" }, 400);
  if (Buffer.byteLength(data, "utf8") > MAX_SAVE_BYTES) return c.json({ error: "too_large" }, 413);
  try { JSON.parse(data); } catch { return c.json({ error: "bad_data" }, 400); }
  const version = typeof appVersion === "string" ? appVersion.slice(0, 40) : null;

  const { rows } = await pool.query<{ updated_at: Date }>(
    `insert into cloud_saves (user_id, player_id, total_actions, saved_at, app_version, data, updated_at)
     values ($1, $2, $3, to_timestamp($4), $5, $6, now())
     on conflict (user_id) do update set
       player_id = excluded.player_id, total_actions = excluded.total_actions, saved_at = excluded.saved_at,
       app_version = excluded.app_version, data = excluded.data, updated_at = now()
     where $7 or cloud_saves.total_actions <= excluded.total_actions
     returning updated_at`,
    [c.get("userId"), playerId, totalActions, savedAt, version, data, force],
  );
  if (rows[0]) return c.json({ updatedAt: rows[0].updated_at.getTime() / 1000 });

  const cur = await pool.query<Row>(
    `select player_id, total_actions, saved_at, updated_at, app_version, '' as data from cloud_saves where user_id = $1`,
    [c.get("userId")],
  );
  return c.json({ error: "cloud_has_more_progress", cloud: cur.rows[0] ? summary(cur.rows[0]) : null }, 409);
});

/** Deletes the cloud save and the account itself (sessions and linked logins go with it). */
app.delete("/v1/account", async (c) => {
  const client = await pool.connect();
  try {
    await client.query("begin");
    await client.query(`delete from cloud_saves where user_id = $1`, [c.get("userId")]);
    await client.query(`delete from admins where user_id = $1`, [c.get("userId")]);
    await client.query(`delete from neon_auth."user" where id = $1::uuid`, [c.get("userId")]);
    await client.query("commit");
    return c.body(null, 204);
  } catch (e) {
    await client.query("rollback").catch(() => {});
    console.error("account delete failed", e);
    return c.json({ error: "delete_failed" }, 500);
  } finally {
    client.release();
  }
});

app.onError((e, c) => {
  console.error(e);
  return c.json({ error: "server_error" }, 500);
});

export default app;
