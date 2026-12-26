import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";
import pg from "pg";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const webRoot = path.join(root, "web");
const port = Number(process.env.PORT || 8787);
const host = "0.0.0.0";
const pagesOrigin = "https://machine10101-vibes.github.io";
const hulls = {
  vesper: "Needle",
  anvil: "Barn",
  kestrel: "Beak",
};
const attempts = new Map();

if (!process.env.DATABASE_URL) {
  console.error("DATABASE_URL is required.");
  process.exit(1);
}

const pool = new pg.Pool({
  connectionString: withoutSslMode(process.env.DATABASE_URL),
  max: 5,
  ssl: needsTls(process.env.DATABASE_URL) ? { rejectUnauthorized: false } : false,
});

function withoutSslMode(url) {
  return String(url)
    .replace(/([?&])sslmode=[^&]*/g, "$1")
    .replace(/[?&]$/, "")
    .replace(/\?&/, "?");
}

function needsTls(url) {
  return /render\.com|supabase\.co|pooler\.supabase\.com|sslmode=require/.test(url);
}

function id() {
  return crypto.randomUUID();
}

function token() {
  return crypto.randomBytes(32).toString("hex");
}

function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const hash = crypto.scryptSync(password, salt, 32);
  return `${salt.toString("hex")}:${hash.toString("hex")}`;
}

function checkPassword(password, stored) {
  const [saltHex, hashHex] = String(stored).split(":");
  if (!saltHex || !hashHex) return false;
  const hash = crypto.scryptSync(password, Buffer.from(saltHex, "hex"), 32);
  const expected = Buffer.from(hashHex, "hex");
  return hash.length === expected.length && crypto.timingSafeEqual(hash, expected);
}

function normalizeEmail(value) {
  return String(value || "").trim().toLowerCase();
}

function validEmail(email) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) && email.length <= 120;
}

function clientIp(req) {
  const forwarded = String(req.headers["x-forwarded-for"] || "").split(",")[0].trim();
  return forwarded || req.socket.remoteAddress || "unknown";
}

function limited(req) {
  const key = clientIp(req);
  const now = Date.now();
  const row = attempts.get(key) || { count: 0, start: now };
  if (now - row.start > 60_000) {
    row.count = 0;
    row.start = now;
  }
  row.count += 1;
  attempts.set(key, row);
  return row.count > 30;
}

function send(res, status, body, headers = {}) {
  const payload = typeof body === "string" ? body : JSON.stringify(body);
  res.writeHead(status, {
    "content-type": typeof body === "string" ? "text/plain; charset=utf-8" : "application/json; charset=utf-8",
    "cache-control": "no-store",
    ...headers,
  });
  res.end(payload);
}

function cors(req, res) {
  const origin = req.headers.origin;
  if (origin === pagesOrigin) {
    res.setHeader("access-control-allow-origin", origin);
    res.setHeader("vary", "Origin");
    res.setHeader("access-control-allow-headers", "authorization, content-type");
    res.setHeader("access-control-allow-methods", "GET, POST, PUT, OPTIONS");
  }
}

function blockedWrite(req) {
  if (req.method === "GET" || req.method === "HEAD" || req.method === "OPTIONS") return false;
  const site = req.headers["sec-fetch-site"];
  if (!site || site === "same-origin" || site === "none") return false;
  return req.headers.origin !== pagesOrigin;
}

async function readJson(req, limit = 4_000_000) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > limit) {
      const error = new Error("too_large");
      error.status = 413;
      throw error;
    }
    chunks.push(chunk);
  }
  if (!chunks.length) return {};
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    const error = new Error("bad_json");
    error.status = 400;
    throw error;
  }
}

async function accountFor(req) {
  const header = String(req.headers.authorization || "");
  const value = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!/^[a-f0-9]{64}$/.test(value)) return null;
  const found = await pool.query(
    `SELECT accounts.id, accounts.email
     FROM sessions
     JOIN accounts ON accounts.id = sessions.account_id
     WHERE sessions.token = $1 AND sessions.expires_at > now()`,
    [value],
  );
  return found.rows[0] || null;
}

async function requireAccount(req, res) {
  const account = await accountFor(req);
  if (!account) {
    send(res, 401, { error: "Sign in to continue." });
    return null;
  }
  return account;
}

function publicShip(row) {
  return {
    id: row.id,
    name: row.name,
    class_id: row.class_id,
    callsign: hulls[row.class_id] || row.name,
    has_save: Boolean(row.save_json),
    updated_at: row.updated_at,
  };
}

async function migrate() {
  const sql = fs.readFileSync(path.join(root, "server", "schema.sql"), "utf8");
  try {
    await pool.query(sql);
  } catch (error) {
    const ready = await pool.query("SELECT to_regclass('public.accounts') AS accounts");
    if (!ready.rows[0].accounts) throw error;
    await pool.query(
      `INSERT INTO worlds (id, name, status)
       VALUES ('world-1', 'World 1', 'available')
       ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, status = EXCLUDED.status`,
    );
  }
}

function clipNum(value, lo, hi) {
  const n = Number(value);
  if (!Number.isFinite(n)) return 0;
  return Math.min(hi, Math.max(lo, n));
}

function pair(value) {
  const row = Array.isArray(value) ? value : [];
  return [clipNum(row[0], -2_000_000, 2_000_000), clipNum(row[1], -2_000_000, 2_000_000)];
}

function packEvent(row) {
  if (!row || typeof row !== "object") return null;
  const kind = String(row.kind || "").slice(0, 24);
  if (!["shot", "salvo", "aegis"].includes(kind)) return null;
  const payload = {
    origin: pair(row.origin),
    target: pair(row.target),
  };
  if (kind === "shot") {
    payload.vel = pair(row.vel);
    payload.damage = clipNum(row.damage, 0, 80);
    payload.ttl = clipNum(row.ttl, 0.05, 4);
    payload.style = String(row.style || "pulse").slice(0, 24);
  }
  if (kind === "salvo") {
    payload.weapon = String(row.weapon || "").slice(0, 24);
    if (!["arc", "broadside", "starfall", "seeker", "flak"].includes(payload.weapon)) return null;
    payload.charge = clipNum(row.charge, 0, 1);
  }
  return { kind, payload };
}

async function api(req, res, url) {
  cors(req, res);
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }
  if (blockedWrite(req)) {
    send(res, 403, { error: "That request did not come from the game." });
    return;
  }

  if (url.pathname === "/api/health" && req.method === "GET") {
    await pool.query("SELECT 1");
    send(res, 200, { ok: true, world: "world-1" });
    return;
  }

  if (url.pathname === "/api/register" && req.method === "POST") {
    if (limited(req)) {
      send(res, 429, { error: "Too many attempts. Wait a minute and try again." });
      return;
    }
    const body = await readJson(req, 8_000);
    const email = normalizeEmail(body.email);
    const password = String(body.password || "");
    if (!validEmail(email)) {
      send(res, 400, { error: "Enter a valid email address." });
      return;
    }
    if (password.length < 8 || password.length > 72) {
      send(res, 400, { error: "Use a password of 8 to 72 characters." });
      return;
    }
    const accountId = id();
    try {
      await pool.query(
        "INSERT INTO accounts (id, email, password_hash) VALUES ($1, $2, $3)",
        [accountId, email, hashPassword(password)],
      );
    } catch (error) {
      if (error.code === "23505") {
        send(res, 409, { error: "That email already has an account. Sign in instead." });
        return;
      }
      throw error;
    }
    send(res, 201, await openSession(accountId, email));
    return;
  }

  if (url.pathname === "/api/login" && req.method === "POST") {
    if (limited(req)) {
      send(res, 429, { error: "Too many attempts. Wait a minute and try again." });
      return;
    }
    const body = await readJson(req, 8_000);
    const email = normalizeEmail(body.email);
    const password = String(body.password || "");
    const found = await pool.query("SELECT id, email, password_hash FROM accounts WHERE email = $1", [email]);
    const row = found.rows[0];
    if (!row || !checkPassword(password, row.password_hash)) {
      send(res, 401, { error: "Email or password is wrong." });
      return;
    }
    send(res, 200, await openSession(row.id, row.email));
    return;
  }

  if (url.pathname === "/api/logout" && req.method === "POST") {
    const header = String(req.headers.authorization || "");
    const value = header.startsWith("Bearer ") ? header.slice(7) : "";
    if (value) await pool.query("DELETE FROM sessions WHERE token = $1", [value]);
    send(res, 200, { ok: true });
    return;
  }

  if (url.pathname === "/api/session" && req.method === "GET") {
    const account = await requireAccount(req, res);
    if (!account) return;
    send(res, 200, { email: account.email });
    return;
  }

  if (url.pathname === "/api/motherships" && req.method === "GET") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const rows = await pool.query(
      "SELECT id, name, class_id, save_json IS NOT NULL AS saved, updated_at FROM motherships WHERE account_id = $1 ORDER BY updated_at DESC",
      [account.id],
    );
    send(res, 200, {
      motherships: rows.rows.map((row) => publicShip({ ...row, save_json: row.saved })),
    });
    return;
  }

  if (url.pathname === "/api/motherships" && req.method === "POST") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const body = await readJson(req, 8_000);
    const classId = String(body.class_id || "");
    if (!hulls[classId]) {
      send(res, 400, { error: "Choose Needle, Barn, or Beak." });
      return;
    }
    const count = await pool.query("SELECT count(*)::int AS n FROM motherships WHERE account_id = $1", [account.id]);
    if (count.rows[0].n >= 8) {
      send(res, 400, { error: "This account already holds eight motherships." });
      return;
    }
    const name = String(body.name || hulls[classId]).trim().slice(0, 32) || hulls[classId];
    const shipId = id();
    const inserted = await pool.query(
      `INSERT INTO motherships (id, account_id, name, class_id)
       VALUES ($1, $2, $3, $4)
       RETURNING id, name, class_id, save_json, updated_at`,
      [shipId, account.id, name, classId],
    );
    send(res, 201, { mothership: publicShip(inserted.rows[0]) });
    return;
  }

  const shipMatch = url.pathname.match(/^\/api\/motherships\/([0-9a-f-]{36})$/);
  if (shipMatch && req.method === "GET") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const found = await pool.query(
      "SELECT id, name, class_id, save_json, updated_at FROM motherships WHERE id = $1 AND account_id = $2",
      [shipMatch[1], account.id],
    );
    if (!found.rows[0]) {
      send(res, 404, { error: "That mothership is not on this account." });
      return;
    }
    send(res, 200, { mothership: publicShip(found.rows[0]), save: found.rows[0].save_json });
    return;
  }

  const saveMatch = url.pathname.match(/^\/api\/motherships\/([0-9a-f-]{36})\/save$/);
  if (saveMatch && req.method === "PUT") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const body = await readJson(req);
    if (!body.save || typeof body.save !== "object" || Array.isArray(body.save)) {
      send(res, 400, { error: "The mothership log is missing." });
      return;
    }
    const updated = await pool.query(
      `UPDATE motherships
       SET save_json = $1::jsonb, updated_at = now()
       WHERE id = $2 AND account_id = $3
       RETURNING id, name, class_id, save_json, updated_at`,
      [JSON.stringify(body.save), saveMatch[1], account.id],
    );
    if (!updated.rows[0]) {
      send(res, 404, { error: "That mothership is not on this account." });
      return;
    }
    send(res, 200, { mothership: publicShip(updated.rows[0]) });
    return;
  }

  if (url.pathname === "/api/worlds" && req.method === "GET") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const rows = await pool.query(
      `SELECT worlds.id, worlds.name, worlds.status,
              count(presence.account_id) FILTER (WHERE presence.updated_at > now() - interval '20 seconds')::int AS pilots
       FROM worlds
       LEFT JOIN presence ON presence.world_id = worlds.id
       GROUP BY worlds.id
       ORDER BY worlds.name`,
    );
    send(res, 200, { worlds: rows.rows });
    return;
  }

  const enterMatch = url.pathname.match(/^\/api\/worlds\/([a-z0-9-]+)\/enter$/);
  if (enterMatch && req.method === "POST") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const body = await readJson(req, 8_000);
    const world = await pool.query("SELECT id, name, status FROM worlds WHERE id = $1", [enterMatch[1]]);
    if (!world.rows[0] || world.rows[0].status !== "available") {
      send(res, 404, { error: "That world is not open." });
      return;
    }
    const ship = await pool.query(
      "SELECT id, name, class_id, save_json, updated_at FROM motherships WHERE id = $1 AND account_id = $2",
      [String(body.mothership_id || ""), account.id],
    );
    if (!ship.rows[0]) {
      send(res, 404, { error: "Choose a mothership on this account." });
      return;
    }
    await pool.query(
      `INSERT INTO presence (account_id, world_id, mothership_id, callsign, class_id, updated_at)
       VALUES ($1, $2, $3, $4, $5, now())
       ON CONFLICT (account_id, world_id) DO UPDATE
       SET mothership_id = EXCLUDED.mothership_id,
           callsign = EXCLUDED.callsign,
           class_id = EXCLUDED.class_id,
           updated_at = now()`,
      [account.id, world.rows[0].id, ship.rows[0].id, ship.rows[0].name, ship.rows[0].class_id],
    );
    send(res, 200, {
      world: world.rows[0],
      mothership: publicShip(ship.rows[0]),
      save: ship.rows[0].save_json,
    });
    return;
  }

  const presenceMatch = url.pathname.match(/^\/api\/worlds\/([a-z0-9-]+)\/presence$/);
  if (presenceMatch && req.method === "GET") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const rows = await pool.query(
      `SELECT account_id, mothership_id, callsign, class_id, x, y, rot, vx, vy, hp, thrusting, shield
       FROM presence
       WHERE world_id = $1
         AND account_id <> $2
         AND updated_at > now() - interval '20 seconds'`,
      [presenceMatch[1], account.id],
    );
    send(res, 200, { pilots: rows.rows });
    return;
  }

  if (presenceMatch && req.method === "POST") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const body = await readJson(req, 8_000);
    await pool.query(
      `UPDATE presence
       SET x = $1, y = $2, rot = $3, vx = $4, vy = $5, hp = $6, thrusting = $7, shield = $8, updated_at = now()
       WHERE account_id = $9 AND world_id = $10`,
      [
        clipNum(body.x, -2_000_000, 2_000_000),
        clipNum(body.y, -2_000_000, 2_000_000),
        clipNum(body.rot, -10, 10),
        clipNum(body.vx, -4000, 4000),
        clipNum(body.vy, -4000, 4000),
        clipNum(body.hp, 0, 400),
        Boolean(body.thrusting),
        clipNum(body.shield, 0, 4),
        account.id,
        presenceMatch[1],
      ],
    );
    send(res, 200, { ok: true });
    return;
  }

  const syncMatch = url.pathname.match(/^\/api\/worlds\/([a-z0-9-]+)\/sync$/);
  if (syncMatch && req.method === "POST") {
    const account = await requireAccount(req, res);
    if (!account) return;
    const worldId = syncMatch[1];
    const body = await readJson(req, 48_000);
    const here = await pool.query("SELECT account_id FROM presence WHERE account_id = $1 AND world_id = $2", [
      account.id,
      worldId,
    ]);
    if (!here.rows[0]) {
      send(res, 404, { error: "Enter the world before flying it." });
      return;
    }
    await pool.query(
      `UPDATE presence
       SET x = $1, y = $2, rot = $3, vx = $4, vy = $5, hp = $6, thrusting = $7, shield = $8, updated_at = now()
       WHERE account_id = $9 AND world_id = $10`,
      [
        clipNum(body.x, -2_000_000, 2_000_000),
        clipNum(body.y, -2_000_000, 2_000_000),
        clipNum(body.rot, -10, 10),
        clipNum(body.vx, -4000, 4000),
        clipNum(body.vy, -4000, 4000),
        clipNum(body.hp, 0, 400),
        Boolean(body.thrusting),
        clipNum(body.shield, 0, 4),
        account.id,
        worldId,
      ],
    );
    const packed = Array.isArray(body.events) ? body.events.slice(0, 16).map(packEvent).filter(Boolean) : [];
    for (const event of packed) {
      await pool.query(
        `INSERT INTO world_events (world_id, account_id, kind, payload)
         VALUES ($1, $2, $3, $4::jsonb)`,
        [worldId, account.id, event.kind, JSON.stringify(event.payload)],
      );
    }
    const since = Number.isFinite(Number(body.since)) ? Math.max(0, Math.floor(Number(body.since))) : 0;
    const events = await pool.query(
      `SELECT id, account_id, kind, payload
       FROM world_events
       WHERE world_id = $1
         AND account_id <> $2
         AND id > $3
         AND created_at > now() - interval '4 seconds'
       ORDER BY id ASC
       LIMIT 40`,
      [worldId, account.id, since],
    );
    const seq = await pool.query("SELECT COALESCE(MAX(id), 0)::bigint AS seq FROM world_events WHERE world_id = $1", [
      worldId,
    ]);
    const pilots = await pool.query(
      `SELECT account_id, mothership_id, callsign, class_id, x, y, rot, vx, vy, hp, thrusting, shield
       FROM presence
       WHERE world_id = $1
         AND account_id <> $2
         AND updated_at > now() - interval '8 seconds'`,
      [worldId, account.id],
    );
    await pool.query("DELETE FROM world_events WHERE created_at < now() - interval '8 seconds'");
    send(res, 200, {
      seq: Number(seq.rows[0].seq),
      pilots: pilots.rows,
      events: events.rows,
    });
    return;
  }

  const leaveMatch = url.pathname.match(/^\/api\/worlds\/([a-z0-9-]+)\/leave$/);
  if (leaveMatch && req.method === "POST") {
    const account = await requireAccount(req, res);
    if (!account) return;
    await pool.query("DELETE FROM presence WHERE account_id = $1 AND world_id = $2", [account.id, leaveMatch[1]]);
    send(res, 200, { ok: true });
    return;
  }

  send(res, 404, { error: "No such route." });
}

async function openSession(accountId, email) {
  const value = token();
  await pool.query(
    "INSERT INTO sessions (token, account_id, expires_at) VALUES ($1, $2, now() + interval '30 days')",
    [value, accountId],
  );
  return { token: value, email };
}

const types = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".wasm": "application/wasm",
  ".pck": "application/octet-stream",
  ".png": "image/png",
  ".webp": "image/webp",
  ".ttf": "font/ttf",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
};

function safeFile(urlPath) {
  const decoded = decodeURIComponent(urlPath.split("?")[0]);
  const relative = decoded === "/" ? "/index.html" : decoded;
  const resolved = path.normalize(path.join(webRoot, relative));
  if (!resolved.startsWith(webRoot)) return null;
  return resolved;
}

function serveStatic(req, res, url) {
  const file = safeFile(url.pathname);
  if (!file || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    send(res, 404, "Not found");
    return;
  }
  let body = fs.readFileSync(file);
  const ext = path.extname(file);
  if (ext === ".html") {
    const hostHeader = String(req.headers.host || "");
    const base = hostHeader.includes("github.io") ? "/dark-sector/" : "/";
    body = Buffer.from(body.toString("utf8").replace(/<base href="[^"]*">/, `<base href="${base}">`));
  }
  res.writeHead(200, {
    "content-type": types[ext] || "application/octet-stream",
    "cache-control": ext === ".html" || ext === ".json" ? "no-store" : "public, max-age=60",
  });
  res.end(body);
}

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);
    if (url.pathname === "/healthz") {
      await pool.query("SELECT 1");
      send(res, 200, { ok: true });
      return;
    }
    if (url.pathname === "/config.json") {
      send(res, 200, { api: "" });
      return;
    }
    if (url.pathname.startsWith("/api/")) {
      await api(req, res, url);
      return;
    }
    serveStatic(req, res, url);
  } catch (error) {
    const status = error.status || 500;
    if (status >= 500) console.error(error);
    send(res, status, { error: status === 413 ? "That log is too large." : "The server could not finish that request." });
  }
});

await migrate();
server.listen(port, host, () => {
  console.log(`Dark Sector online on ${host}:${port}`);
});
