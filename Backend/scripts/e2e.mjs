// End-to-end check against the deployed branch: two players sign in through Neon Auth, get JWTs,
// and use the cloud function. Proves auth, isolation between users, the conflict rule and deletion.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

const AUTH = process.env.NEON_AUTH_BASE_URL;
const API = (process.env.NEON_FUNCTION_CLOUD_BASE_URL ?? "").replace(/\/$/, "");
const ORIGIN = new URL(API).origin; // the app identifies itself with the function's origin (a trusted domain)
assert.ok(AUTH && API, "run `neon env pull` first");

async function signUp(tag) {
  const email = `mossvale-e2e-${tag}-${randomBytes(4).toString("hex")}@example.com`;
  const res = await fetch(`${AUTH}/sign-up/email`, {
    method: "POST",
    headers: { "content-type": "application/json", origin: ORIGIN },
    body: JSON.stringify({ email, password: randomBytes(12).toString("hex"), name: `E2E ${tag}` }),
  });
  assert.equal(res.status, 200, `sign-up ${tag}: ${res.status} ${await res.clone().text()}`);
  const cookie = res.headers.getSetCookie().map((c) => c.split(";")[0]).find((c) => c.includes("session_token"));
  assert.ok(cookie, "session cookie");
  const tok = await fetch(`${AUTH}/token`, { headers: { cookie } });
  assert.equal(tok.status, 200, "token");
  const { token } = await tok.json();
  const user = (await res.json()).user;
  return { email, cookie, token, id: user.id };
}

const api = (path, { token, method = "GET", body } = {}) =>
  fetch(`${API}${path}`, {
    method,
    headers: { ...(token ? { authorization: `Bearer ${token}` } : {}), ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });

const save = (playerId, totalActions, extra = {}) => ({
  playerId, totalActions, savedAt: Date.now() / 1000, appVersion: "0.1.0",
  data: JSON.stringify({ farmerName: playerId, totalActions }), ...extra,
});

const step = (name) => console.log(`✔ ${name}`);

let r = await api("/");
assert.equal(r.status, 200); step("health check answers");

r = await api("/v1/save");
assert.equal(r.status, 401); step("no token → 401");
r = await api("/v1/save", { token: "not.a.jwt" });
assert.equal(r.status, 401); step("forged token → 401");

const a = await signUp("a");
const b = await signUp("b");
step("two players signed up and got JWTs");

r = await api("/v1/me", { token: a.token });
assert.equal(r.status, 200);
assert.deepEqual(await r.json(), { userId: a.id, admin: false }); step("a new player is not an admin");

r = await api("/v1/save", { token: a.token });
assert.equal(r.status, 404); step("A has no cloud save yet → 404");

r = await api("/v1/save", { token: a.token, method: "PUT", body: save("farm-a", 100) });
assert.equal(r.status, 200, await r.clone().text()); step("A uploads a farm with 100 actions");

r = await api("/v1/save", { token: a.token });
let got = await r.json();
assert.equal(r.status, 200);
assert.equal(got.playerId, "farm-a");
assert.equal(got.totalActions, 100);
assert.deepEqual(JSON.parse(got.data), { farmerName: "farm-a", totalActions: 100 });
step("A downloads exactly what was uploaded");

r = await api("/v1/save", { token: b.token });
assert.equal(r.status, 404); step("B cannot see A's farm (own save only) → 404");

r = await api("/v1/save", { token: b.token, method: "PUT", body: save("farm-b", 7) });
assert.equal(r.status, 200);
r = await api("/v1/save", { token: a.token });
got = await r.json();
assert.equal(got.playerId, "farm-a"); step("B's upload did not touch A's row");

r = await api("/v1/save", { token: a.token, method: "PUT", body: save("new-phone", 3) });
assert.equal(r.status, 409);
got = await r.json();
assert.equal(got.cloud.totalActions, 100); step("a copy with less progress is refused (409) with the cloud summary");

r = await api("/v1/save", { token: a.token, method: "PUT", body: save("new-phone", 3, { force: true }) });
assert.equal(r.status, 200);
r = await api("/v1/save", { token: a.token });
assert.equal((await r.json()).playerId, "new-phone"); step("force: true replaces it");

r = await api("/v1/save", { token: a.token, method: "PUT", body: { ...save("x", 1), data: "{not json" } });
assert.equal(r.status, 400); step("broken JSON → 400");

for (const p of [a, b]) {
  r = await api("/v1/account", { token: p.token, method: "DELETE" });
  assert.equal(r.status, 204, `delete ${await r.clone().text()}`);
  const s = await fetch(`${AUTH}/get-session`, { headers: { cookie: p.cookie } });
  assert.equal(await s.text(), "null");
}
step("both accounts deleted: sessions gone");
r = await api("/v1/save", { token: a.token });
assert.equal(r.status, 404); step("A's cloud save is gone too");

console.log("\nAll cloud checks passed.");
