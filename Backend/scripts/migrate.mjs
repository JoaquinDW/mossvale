// Applies db/*.sql in order, once each. Uses the direct (unpooled) connection.
import { readdir, readFile } from "node:fs/promises";
import pg from "pg";

const url = process.env.DATABASE_URL_UNPOOLED ?? process.env.DATABASE_URL;
if (!url) throw new Error("DATABASE_URL_UNPOOLED is not set (run `neon env pull`)");
const client = new pg.Client({ connectionString: url });
await client.connect();
try {
  await client.query(`create table if not exists schema_migrations (name text primary key, applied_at timestamptz not null default now())`);
  const done = new Set((await client.query(`select name from schema_migrations`)).rows.map((r) => r.name));
  const files = (await readdir(new URL("../db/", import.meta.url))).filter((f) => f.endsWith(".sql")).sort();
  for (const f of files) {
    if (done.has(f)) { console.log(`= ${f}`); continue; }
    const sql = await readFile(new URL(`../db/${f}`, import.meta.url), "utf8");
    await client.query("begin");
    await client.query(sql);
    await client.query(`insert into schema_migrations (name) values ($1)`, [f]);
    await client.query("commit");
    console.log(`+ ${f}`);
  }
} catch (e) {
  await client.query("rollback").catch(() => {});
  throw e;
} finally {
  await client.end();
}
