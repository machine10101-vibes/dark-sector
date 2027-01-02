import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import test from "node:test";

const port = 8791;
const base = `http://127.0.0.1:${port}`;

function waitFor(child) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("server did not start")), 8000);
    child.stdout.on("data", (chunk) => {
      if (String(chunk).includes("Dark Sector online")) {
        clearTimeout(timer);
        resolve();
      }
    });
    child.stderr.on("data", (chunk) => {
      clearTimeout(timer);
      reject(new Error(String(chunk)));
    });
    child.on("exit", (code) => {
      clearTimeout(timer);
      reject(new Error(`server exited ${code}`));
    });
  });
}

async function call(path, { method = "GET", token, body } = {}) {
  const response = await fetch(base + path, {
    method,
    headers: {
      "content-type": "application/json",
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await response.json();
  return { status: response.status, data };
}

test("accounts, motherships, and World 1", async (t) => {
  const child = spawn(process.execPath, ["server/index.js"], {
    env: {
      ...process.env,
      PORT: String(port),
      DATABASE_URL: process.env.DATABASE_URL || "postgres://darksector:darksector@127.0.0.1:5432/darksector",
    },
    stdio: ["ignore", "pipe", "pipe"],
  });
  t.after(() => child.kill("SIGTERM"));
  await waitFor(child);

  const health = await call("/api/health");
  assert.equal(health.status, 200);
  assert.equal(health.data.world, "world-1");

  const email = `pilot-${Date.now()}@example.com`;
  const created = await call("/api/register", {
    method: "POST",
    body: { email, password: "reach-pass" },
  });
  assert.equal(created.status, 201);
  assert.equal(created.data.email, email);
  const token = created.data.token;

  const again = await call("/api/register", {
    method: "POST",
    body: { email, password: "reach-pass" },
  });
  assert.equal(again.status, 409);

  const bad = await call("/api/login", {
    method: "POST",
    body: { email, password: "wrong-pass" },
  });
  assert.equal(bad.status, 401);

  const login = await call("/api/login", {
    method: "POST",
    body: { email, password: "reach-pass" },
  });
  assert.equal(login.status, 200);

  const empty = await call("/api/motherships", { token });
  assert.equal(empty.status, 200);
  assert.equal(empty.data.motherships.length, 0);

  const made = await call("/api/motherships", {
    method: "POST",
    token,
    body: { class_id: "kestrel" },
  });
  assert.equal(made.status, 201);
  assert.equal(made.data.mothership.callsign, "Beak");
  const shipId = made.data.mothership.id;

  const worlds = await call("/api/worlds", { token });
  assert.equal(worlds.status, 200);
  assert.equal(worlds.data.worlds.length, 1);
  assert.equal(worlds.data.worlds[0].id, "world-1");
  assert.equal(worlds.data.worlds[0].name, "World 1");

  const entered = await call("/api/worlds/world-1/enter", {
    method: "POST",
    token,
    body: { mothership_id: shipId },
  });
  assert.equal(entered.status, 200);
  assert.equal(entered.data.world.name, "World 1");
  assert.equal(entered.data.save, null);

  const saved = await call(`/api/motherships/${shipId}/save`, {
    method: "PUT",
    token,
    body: { save: { version: 1, marker: "world-1" } },
  });
  assert.equal(saved.status, 200);
  assert.equal(saved.data.mothership.has_save, true);

  const loaded = await call(`/api/motherships/${shipId}`, { token });
  assert.equal(loaded.data.save.marker, "world-1");

  const beat = await call("/api/worlds/world-1/presence", {
    method: "POST",
    token,
    body: { x: 12, y: -4, rot: 0.5, vx: 40, vy: -8, hp: 64, thrusting: true },
  });
  assert.equal(beat.status, 200);

  const otherEmail = `wing-${Date.now()}@example.com`;
  const other = await call("/api/register", {
    method: "POST",
    body: { email: otherEmail, password: "reach-pass" },
  });
  const otherShip = await call("/api/motherships", {
    method: "POST",
    token: other.data.token,
    body: { class_id: "vesper" },
  });
  await call("/api/worlds/world-1/enter", {
    method: "POST",
    token: other.data.token,
    body: { mothership_id: otherShip.data.mothership.id },
  });
  const seen = await call("/api/worlds/world-1/presence", { token: other.data.token });
  assert.equal(seen.status, 200);
  assert.equal(seen.data.pilots.length, 1);
  assert.equal(seen.data.pilots[0].callsign, "Beak");
  assert.equal(seen.data.pilots[0].thrusting, true);

  const fired = await call("/api/worlds/world-1/sync", {
    method: "POST",
    token,
    body: {
      x: 12,
      y: -4,
      rot: 0.5,
      since: 0,
      events: [
        {
          kind: "salvo",
          weapon: "starfall",
          origin: [12, -4],
          target: [80, 10],
        },
        {
          kind: "shot",
          origin: [12, -4],
          vel: [760, 0],
          damage: 5,
          ttl: 1.1,
          style: "pulse",
        },
      ],
    },
  });
  assert.equal(fired.status, 200);

  const watch = await call("/api/worlds/world-1/sync", {
    method: "POST",
    token: other.data.token,
    body: { x: 80, y: 10, rot: 3.1, since: 0, events: [] },
  });
  assert.equal(watch.status, 200);
  assert.equal(watch.data.pilots.length, 1);
  const kinds = watch.data.events.map((row) => row.kind).sort();
  assert.deepEqual(kinds, ["salvo", "shot"]);
  assert.equal(watch.data.events.find((row) => row.kind === "salvo").payload.weapon, "starfall");

  // Three volleys fill one page and spill eight effects onto the next.
  const sync = (pilot, since, events = []) =>
    call("/api/worlds/world-1/sync", { method: "POST", token: pilot, body: { since, events } });
  const volley = Array.from({ length: 16 }, () => ({ kind: "aegis", origin: [12, -4] }));
  for (let i = 0; i < 3; i++) assert.equal((await sync(token, 0, volley)).status, 200);
  const first = (await sync(other.data.token, watch.data.seq)).data;
  const next = (await sync(other.data.token, first.seq)).data;
  assert.equal(first.events.length, 40);
  assert.equal(next.events.length, 8);
  assert.equal(new Set([...first.events, ...next.events].map((row) => row.id)).size, 48);
  assert.deepEqual((await sync(other.data.token, next.seq)).data.events, []);

  const left = await call("/api/worlds/world-1/leave", { method: "POST", token, body: {} });
  assert.equal(left.status, 200);
  assert.equal((await sync(token, next.seq)).status, 404);
  assert.equal((await sync(other.data.token, next.seq)).data.pilots.length, 0);

  const closed = await call("/api/worlds/world-2/enter", {
    method: "POST",
    token,
    body: { mothership_id: shipId },
  });
  assert.equal(closed.status, 404);
});
