// `yayh board --web`: the board on 127.0.0.1. Node built-ins only. Every /api call needs
// the token `yayh board --web` printed, a local Host and, when sent, a local Origin;
// it runs yayh with execFile and checked arguments, never a shell. With --phone, Tailscale
// serve proxies this machine's tailnet name to it: that Host and Origin are allowed too, and
// a call through it must come from the tailnet user signed in on this machine.
"use strict";
const http = require("http");
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { execFile } = require("child_process");

const arg = (k, d) => (process.argv.find((a) => a.startsWith(`--${k}=`)) || "").split("=")[1] || d;
const PORT = Number(arg("port", "4387"));
const TOKEN = process.env.YAY_BOARD_TOKEN || "";
const YAYH = process.env.YAY_BOARD_YAYH;
const REPO = process.env.YAY_REPO;
const DIR = __dirname;
if (!TOKEN || !YAYH || !REPO) { console.error("yayh: start the board with `yayh board --web`"); process.exit(1); }

const ID = /^(R|P|BS|B|UX)-[0-9]+$/;
const SLUG = /^[A-Za-z0-9._-]+$/;
const TS_HOST = process.env.YAY_BOARD_HOST || "";
const TS_LOGIN = process.env.YAY_BOARD_TS_LOGIN || "";
const LOCAL = new Set([`127.0.0.1:${PORT}`, `localhost:${PORT}`]);
const hostOk = (h) => LOCAL.has(h) || (!!TS_HOST && h === TS_HOST);
const originOk = (o) => LOCAL.has(o.replace(/^http:\/\//, "")) || (!!TS_HOST && o === `https://${TS_HOST}`);

function yayh(args, opts = {}) {
  return new Promise((resolve, reject) => {
    const env = { ...process.env, YAY_REPO: opts.cwd || REPO };
    delete env.YAY_BOARD_TOKEN;
    execFile(YAYH, args, { cwd: opts.cwd || REPO, env, maxBuffer: 8 << 20, timeout: opts.timeout || 60000 }, (err, out, errOut) => {
      if (err && (err.killed || err.code !== 1)) { const e = new Error(err.killed ? "yayh timed out" : `yayh failed: ${(errOut || err.message).trim().split("\n").pop()}`); e.code = 500; reject(e); }
      else if (err) { const e = new Error((errOut || err.message).trim().replace(/^yayh: /gm, "").split("\n").pop()); e.code = 400; reject(e); }
      else resolve(out);
    });
  });
}
const tsv = (out) => out.split("\n").filter(Boolean).map((l) => l.split("\t"));

// The plugins and their sprints change rarely and take seconds to read: kept for a minute.
let metaCache = null, metaAt = 0;
function meta() {
  if (!metaCache || Date.now() - metaAt > 60000) { metaAt = Date.now(); metaCache = readMeta().catch((e) => { metaCache = null; throw e; }); }
  return metaCache;
}

async function readMeta() {
  const repos = [], bySlug = {};
  for (const [kind, ...f] of tsv(await yayh(["board", "repos"]))) {
    if (kind === "R") { const r = { slug: f[0], name: f[1], path: f[2], capacity: Number(f[3]) || 8, current: f[4], sprints: [] }; repos.push(r); bySlug[r.slug] = r; }
    if (kind === "S" && bySlug[f[0]]) bySlug[f[0]].sprints.push({ n: f[1], start: f[2], end: f[3] });
  }
  return { repos, bySlug };
}

// One load per plugin list at a time: calls that arrive while it runs share its result.
const loading = new Map();
function board(q) {
  const k = q.get("repos") || "";
  if (!loading.has(k)) loading.set(k, loadBoard(q).finally(() => loading.delete(k)));
  return loading.get(k);
}

async function loadBoard(q) {
  const want = (q.get("repos") || "").split(",").filter(Boolean);
  if (!want.every((s) => SLUG.test(s))) throw Object.assign(new Error("bad plugin name"), { code: 400 });
  const cols = ["repo", "sprint", "id", "stage", "size", "title", "next", "pr", "ci", "owner", "session", "target", "prstate", "ask", "since", "active", "claim", "mine"];
  const [{ repos }, data, qOut, sOut] = await Promise.all([meta(), yayh(["board", "data", ...(want.length ? ["--repos=" + want.join(",")] : [])]),
    yayh(["session", "queue"]).catch(() => ""), yayh(["session", "slots"]).catch(() => "")]);
  const items = tsv(data).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
  const today = new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
  const pending = [];
  const slugs = [...new Set([repos[0] && repos[0].slug, ...items.map((i) => i.repo)])].filter(Boolean);
  const all = await Promise.all(slugs.map((slug) => pendingOf(slug)));
  slugs.forEach((slug, n) => {
    overlay(slug, items, all[n]);
    for (const p of all[n]) pending.push({ repo: slug, id: p.id, label: p.label });
  });
  const queue = tsv(qOut).map(([repo, , id, added]) => ({ repo, id, added }));
  const slots = (tsv(sOut).find((l) => l[0] === "slots") || []).slice(1).map(Number);
  return { remoteControl: process.env.YAY_REMOTE_CONTROL === "1", today, home: repos[0] && repos[0].slug, repos: repos.map(({ path: _p, ...r }) => r), items, pending, queue, slots: slots.length === 2 ? { working: slots[0], max: slots[1] } : null };
}

async function knownRepo(slug) {
  if (typeof slug !== "string" || !SLUG.test(slug)) throw Object.assign(new Error("bad plugin name"), { code: 400 });
  const { bySlug } = await meta();
  if (!bySlug[slug]) throw Object.assign(new Error(`no plugin ${slug}`), { code: 400 });
  return bySlug[slug];
}

async function session(op, body) {
  const r = await knownRepo(body.repo);
  const id = String(body.id || "");
  if (!ID.test(id)) throw Object.assign(new Error("bad item id"), { code: 400 });
  const args = ["session", op, id, "--repo=" + r.slug];
  if (op === "stop") args.push("--yes");
  if (op === "start" && body.force === true) args.push("--force");
  const out = tsv(await yayh(args));
  const attach = (out.find((l) => l[0] === "attach") || [])[1];
  const shown = (out.find((l) => l[0] === "shown") || [])[1];
  return { ok: true, result: (out.find((l) => l[0] !== "attach" && l[0] !== "shown") || [])[0], attach, shown };
}

// Queue items (explicit ids only, never "all"); they start while fewer than YAY_MAX_SESSIONS work.
async function queue(op, body) {
  const r = await knownRepo(body.repo);
  const ids = op === "queue" ? body.ids : [body.id];
  if (!Array.isArray(ids) || !ids.length || ids.length > 20 || !ids.every((i) => typeof i === "string" && ID.test(i))) throw Object.assign(new Error("bad item ids"), { code: 400 });
  const out = tsv(await yayh(["session", op, ...ids, "--repo=" + r.slug], { timeout: 120000 }));
  return { ok: true, started: out.filter((l) => l[0] === "started").map((l) => l[1]), queued: out.filter((l) => l[0] === "queued").map((l) => l[1]), skipped: out.filter((l) => l[0] === "skipped").map((l) => l.slice(1).join(": ")) };
}

async function openPr(body) {
  const r = await knownRepo(body.repo);
  if (!/^[0-9]+$/.test(String(body.pr))) throw Object.assign(new Error("bad PR number"), { code: 400 });
  await yayh(["board", "pr", r.slug, String(body.pr)]);
  return { ok: true };
}

// The board reads the base roadmap, so it lays the waiting edits, and the ones this server
// saved into a PR that isn't merged yet, over it.
const saved = {};
const locks = {};
const serial = (slug, fn) => { const run = (locks[slug] || Promise.resolve()).then(fn, fn); locks[slug] = run.catch(() => {}); return run; };
const TEXT = (v, max) => typeof v === "string" && v.trim() && v.length <= max && !/[\x00-\x1f\\]/.test(v);
const bad = (m) => Object.assign(new Error(m), { code: 400 });

async function roadmap(body) {
  const r = await knownRepo(body.repo);
  const { op, id } = body;
  let args;
  if (op === "add") {
    if (!TEXT(body.title, 120)) throw bad("the title needs 1 to 120 characters on one line, without backslashes");
    if (!/^([0-9]+|later)$/.test(String(body.sprint))) throw bad("bad sprint");
    if (!["S", "M", "L"].includes(body.size)) throw bad("size must be S, M or L");
    for (const k of ["why", "acceptance"]) if (body[k] && !TEXT(body[k], 300)) throw bad(`${k} must be one line of up to 300 characters`);
    args = ["add", body.title, String(body.sprint), body.size, body.why || "", body.acceptance || ""];
  } else {
    if (!/^R-[0-9]+$/.test(String(id))) throw bad("bad item id");
    if (op === "move") { if (!/^([0-9]+|later)$/.test(String(body.sprint))) throw bad("bad sprint"); args = ["move", id, String(body.sprint)]; }
    else if (op === "retarget") { if (!/^[0-9]+\.[0-9]+(\.[0-9]+)?$/.test(String(body.target))) throw bad("the version must look like 2.2.0"); args = ["retarget", id, body.target]; }
    else if (op === "drop") { if (!TEXT(body.note, 300)) throw bad("say why in one line"); args = ["drop", id, body.note]; }
    else throw bad("unknown change");
  }
  return serial(r.slug, async () => {
    const out = tsv(await yayh(["board", "edit", r.slug, ...args], { timeout: 120000 }));
    return { ok: true, id: (out.find((l) => l[0] === "ok") || [])[1] || id };
  });
}

async function pendingOf(slug) {
  const cols = ["op", "id", "label", "sprint", "target", "title", "size"];
  const r = (await meta()).bySlug[slug];
  return tsv(await yayh(["board", "pending", r ? r.path : slug])).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
}

async function discard(body) {
  const r = await knownRepo(body.repo);
  return serial(r.slug, async () => { await yayh(["board", "edit", r.slug, "discard"]); return { ok: true }; });
}

async function save(body) {
  const r = await knownRepo(body.repo);
  return serial(r.slug, async () => {
    const before = await pendingOf(r.slug);
    const out = tsv(await yayh(["board", "save", r.slug], { timeout: 180000 }));
    const pr = out.find((l) => l[0] === "pr");
    const skipped = out.find((l) => l[0] === "skipped");
    saved[r.slug] = saved[r.slug] || {};
    for (const p of before) if (p.id !== "-") saved[r.slug][p.id] = { ...p, tag: pr ? `In PR #${pr[1]}` : "Saved on docs branch" };
    return { ok: true, pr: pr ? pr[1] : null, url: pr && /^https:\/\//.test(pr[2] || "") ? pr[2] : null, skipped: skipped ? skipped[1] : null };
  });
}

function overlay(slug, items, pending) {
  const added = (p, tag) => { const it = { repo: slug, sprint: p.sprint, id: p.id, stage: "todo", size: p.size, title: p.title, next: "-", pr: "-", ci: "-", owner: "-", session: "-", claim: "-", mine: "-", target: p.target || "-", tags: [tag] }; items.push(it); return it; };
  for (const p of Object.values(saved[slug] || {})) {
    const it = items.find((i) => i.repo === slug && i.id === p.id) || (p.op === "add" ? added(p, "new") : null);
    if (it) it.tags = [...(it.tags || []), p.tag];
  }
  for (const p of pending) {
    let it = items.find((i) => i.repo === slug && i.id === p.id);
    if (!it && p.op === "add") it = added(p, "new");
    if (!it) continue;
    it.dirty = true;
    if (p.op === "move") it.sprint = p.sprint;
    if (p.op === "retarget") it.target = p.target;
    if (p.op === "drop") it.dropped = true;
  }
}

async function sessions() {
  const cols = ["session", "repo", "item", "state", "pane", "updated", "note", "since", "active", "slug"];
  return tsv(await yayh(["session", "list"])).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
}

const ROUTES = {
  "GET /api/board": (q) => board(q),
  "GET /api/sessions": () => sessions(),
  "POST /api/session/start": (q, b) => session("start", b),
  "POST /api/session/jump": (q, b) => session("jump", b),
  "POST /api/session/stop": (q, b) => session("stop", b),
  "POST /api/session/unclaim": (q, b) => session("unclaim", b),
  "POST /api/session/queue": (q, b) => queue("queue", b),
  "POST /api/session/unqueue": (q, b) => queue("unqueue", b),
  "POST /api/pr": (q, b) => openPr(b),
  "POST /api/roadmap": (q, b) => roadmap(b),
  "POST /api/roadmap/discard": (q, b) => discard(b),
  "POST /api/roadmap/save": (q, b) => save(b),
};

const STATIC = { "/app.js": "application/javascript", "/style.css": "text/css" };
const HEAD = '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><script>window.YAY_API=1</script>';

function send(res, code, body, type = "application/json") {
  res.writeHead(code, {
    "Content-Type": type + "; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "Content-Security-Policy": "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' https://fonts.googleapis.com; font-src https://fonts.gstatic.com; connect-src 'self'; frame-ancestors 'none'",
  });
  res.end(typeof body === "string" ? body : JSON.stringify(body));
}

function tokenOk(got) {
  const a = Buffer.from(String(got || "")), b = Buffer.from(TOKEN);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let s = "";
    req.on("data", (c) => { s += c; if (s.length > 65536) { req.destroy(); reject(Object.assign(new Error("body too large"), { code: 413 })); } });
    req.on("aborted", () => reject(Object.assign(new Error("request aborted"), { code: 400 })));
    req.on("end", () => { try { resolve(s ? JSON.parse(s) : {}); } catch (e) { reject(Object.assign(new Error("bad JSON"), { code: 400 })); } });
  });
}

async function handle(req, res) {
  const url = new URL(req.url, "http://localhost");
  if (!hostOk(req.headers.host || "")) return send(res, 403, { error: "the board only answers on 127.0.0.1" });
  const tsUser = req.headers["tailscale-user-login"];
  if (TS_HOST && (req.headers.host === TS_HOST || tsUser) && tsUser !== TS_LOGIN) return send(res, 403, { error: "only the Tailscale user signed in on this machine can use its board" });
  if (req.method === "GET" && (url.pathname === "/" || url.pathname === "/index.html")) {
    return send(res, 200, HEAD + fs.readFileSync(path.join(DIR, "index.html"), "utf8"), "text/html");
  }
  if (req.method === "GET" && STATIC[url.pathname]) return send(res, 200, fs.readFileSync(path.join(DIR, url.pathname.slice(1)), "utf8"), STATIC[url.pathname]);
  if (!url.pathname.startsWith("/api/")) return send(res, 404, { error: "not found" });
  const origin = req.headers.origin;
  if (origin && !originOk(origin)) return send(res, 403, { error: "foreign origin" });
  if (!tokenOk(req.headers["x-yay-token"])) return send(res, 401, { error: "missing or wrong token: open the link `yayh board --web` printed" });
  const route = ROUTES[`${req.method} ${url.pathname}`];
  if (!route) return send(res, 404, { error: "not found" });
  const body = req.method === "POST" ? await readBody(req) : {};
  send(res, 200, await route(url.searchParams, body));
}

const server = http.createServer((req, res) => {
  handle(req, res).catch((e) => { if (!res.headersSent) send(res, e.code >= 400 && e.code < 600 ? e.code : 500, { error: e.message }); });
});
server.on("error", (e) => { console.error(`yayh: the board can't listen on port ${PORT}: ${e.code || e.message}`); process.exit(1); });

if (require.main === module) {
  // The board runs the queue: a slot that frees up goes to the next queued item.
  setInterval(() => { yayh(["session", "drain"], { timeout: 120000 }).catch(() => {}); }, 15000).unref();
  server.listen(PORT, "127.0.0.1", () => {
    console.log(`board\thttp://127.0.0.1:${PORT}/#t=${TOKEN}`);
    if (TS_HOST) console.log(`phone\thttps://${TS_HOST}/#t=${TOKEN}`);
    console.log("stop\tctrl-c");
  });
}
