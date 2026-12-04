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

// One load per plugin list at a time: calls that arrive while it runs share its result. The last
// board answers at once (kept on disk, so a restart opens at once too) while a new one loads behind
// it; ?fresh=1 waits for the new one.
const loading = new Map();
const CACHE = path.join(process.env.YAY_HOME || path.join(require("os").homedir(), ".yay"), "cache", "board", `web-${PORT}.json`);
let last = {};
try { last = JSON.parse(fs.readFileSync(CACHE, "utf8")) || {}; } catch (e) {}
function keepLast() {
  try { fs.mkdirSync(path.dirname(CACHE), { recursive: true }); fs.writeFileSync(CACHE + ".tmp", JSON.stringify(last), { mode: 0o600 }); fs.renameSync(CACHE + ".tmp", CACHE); } catch (e) {}
}
function board(q) {
  const k = q.get("repos") || "";
  const load = () => {
    if (!loading.has(k)) loading.set(k, loadBoard(q).then((v) => { last[k] = { ...v, updated: Date.now() }; keepLast(); return last[k]; }).finally(() => loading.delete(k)));
    return loading.get(k);
  };
  const have = last[k];
  // After an action, a load that started before it can't show it: wait for it, then read again.
  if (q.get("fresh") === "1") return (loading.get(k) || Promise.resolve()).catch(() => {}).then(load);
  if (!have) return load();
  if (Date.now() - have.updated > 10000) load().catch(() => {});
  return { ...have, stale: loading.has(k) };
}

async function loadBoard(q) {
  const want = (q.get("repos") || "").split(",").filter(Boolean);
  if (!want.every((s) => SLUG.test(s))) throw Object.assign(new Error("bad plugin name"), { code: 400 });
  const cols = ["repo", "sprint", "id", "stage", "size", "title", "next", "pr", "ci", "owner", "session", "target", "prstate", "ask", "since", "active", "claim", "mine", "prby", "more", "rank", "docs", "base", "prrepo"];
  const [{ repos }, data, qOut, sOut, rOut, bOut] = await Promise.all([meta(), yayh(["board", "data", ...(want.length ? ["--repos=" + want.join(",")] : [])]),
    yayh(["session", "queue"]).catch(() => ""), yayh(["session", "slots"]).catch(() => ""), yayh(["session", "run", "--status"]).catch(() => ""), yayh(["board", "behind"]).catch(() => "")]);
  const items = tsv(data).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
  const today = new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
  const queue = tsv(qOut).map(([repo, , id, added]) => ({ repo, id, added }));
  const slots = (tsv(sOut).find((l) => l[0] === "slots") || []).slice(1).map(Number);
  return { remoteControl: process.env.YAY_REMOTE_CONTROL === "1", today, home: repos[0] && repos[0].slug, repos: repos.map(({ path: _p, ...r }) => r), items, queue, slots: slots.length === 2 ? { working: slots[0], max: slots[1] } : null, run: runOf(rOut), behind: Object.fromEntries(tsv(bOut).map(([slug, base, n]) => [slug, { base, n: Number(n) }])) };
}

// `yayh session run --status` -> { repo, mode, scope, started, items: [{ id, state, reason }], live }, or null.
function runOf(out) {
  const rows = tsv(out), head = rows.find((l) => l[0] === "run");
  if (!head) return null;
  return { repo: head[1], mode: head[3], scope: head[4], started: head[5],
    items: rows.filter((l) => l[0] === "item").map(([, id, state, reason]) => ({ id, state, reason: reason === "-" ? "" : reason })),
    live: (rows.find((l) => l[0] === "live") || [])[1] === "yes" };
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
  if (op === "start" && body.replace === true) args.push("--replace");
  const out = tsv(await yayh(args));
  const attach = (out.find((l) => l[0] === "attach") || [])[1];
  const shown = (out.find((l) => l[0] === "shown") || [])[1];
  // start --replace prints the old window's "stopped" before "started".
  const lines = out.filter((l) => l[0] !== "attach" && l[0] !== "shown");
  return { ok: true, result: (lines.find((l) => l[0] !== "stopped") || lines[0] || [])[0], attach, shown };
}

// Queue items (explicit ids only, never "all"); they start while fewer than YAY_MAX_SESSIONS work.
async function queue(op, body) {
  const r = await knownRepo(body.repo);
  const ids = op === "queue" ? body.ids : [body.id];
  if (!Array.isArray(ids) || !ids.length || ids.length > 20 || !ids.every((i) => typeof i === "string" && ID.test(i))) throw Object.assign(new Error("bad item ids"), { code: 400 });
  const out = tsv(await yayh(["session", op, ...ids, "--repo=" + r.slug], { timeout: 120000 }));
  return { ok: true, started: out.filter((l) => l[0] === "started").map((l) => l[1]), queued: out.filter((l) => l[0] === "queued").map((l) => l[1]), skipped: out.filter((l) => l[0] === "skipped").map((l) => l.slice(1).join(": ")) };
}

// Run a sprint or target one item at a time: without yes, the items it would run; with yes, it starts.
async function run(body) {
  const r = await knownRepo(body.repo);
  if (!["brainstorm", "plan", "build", "items"].includes(body.mode)) throw Object.assign(new Error("bad run mode"), { code: 400 });
  let scope;
  if (body.sprint !== undefined && /^([0-9]+|later)$/.test(String(body.sprint))) scope = "--sprint=" + body.sprint;
  else if (body.target !== undefined && /^[0-9]+\.[0-9]+(\.[0-9]+)?$/.test(String(body.target))) scope = "--target=" + body.target;
  else throw Object.assign(new Error("bad sprint or target"), { code: 400 });
  const out = tsv(await yayh(["session", "run", body.mode, scope, "--repo=" + r.slug, ...(body.yes === true ? ["--yes"] : [])], { timeout: 120000 }));
  return { ok: true, added: out.some((l) => l[0] === "added"), items: out.filter((l) => l[0] === "item").map(([, id, , title]) => ({ id, title })),
    skips: out.filter((l) => l[0] === "skip").map(([, id, reason]) => ({ id, reason })), chains: out.filter((l) => l[0] === "chain").map(([, id, dep]) => ({ id, dep })) };
}

// The run's last 50 decisions (yayh session run --log), newest last.
async function runLog() {
  const rows = tsv(await yayh(["session", "run", "--log"]).catch(() => ""));
  return { log: rows.slice(-50).map(([time, id, stage, pr, session, action, kind, reason]) => ({ time, id, stage, pr, session, action, kind, reason })) };
}

async function runOp(op, body) {
  const id = String((body && body.id) || "");
  if (op === "skip" && !ID.test(id)) throw Object.assign(new Error("bad item id"), { code: 400 });
  await yayh(["session", "run", op === "skip" ? "--skip=" + id : "--" + op]);
  return { ok: true };
}

// Move an open PR whose base branch merged onto the repo's base branch (yayh checks it again).
async function retarget(body) {
  const r = await knownRepo(body.repo);
  if (!/^[0-9]+$/.test(String(body.pr))) throw Object.assign(new Error("bad PR number"), { code: 400 });
  const out = tsv(await yayh(["board", "retarget", r.slug, String(body.pr)]));
  return { ok: true, base: ((out.find((l) => l[0] === "retargeted") || [])[2]) || "" };
}

// Fast-forward a plugin's base branch checkout that is behind origin (yayh checks it's clean).
async function pull(body) {
  const r = await knownRepo(body.repo);
  await yayh(["board", "pull", r.slug], { timeout: 120000 });
  return { ok: true };
}

async function openPr(body) {
  const r = await knownRepo(body.repo);
  if (!/^[0-9]+$/.test(String(body.pr))) throw Object.assign(new Error("bad PR number"), { code: 400 });
  await yayh(["board", "pr", r.slug, String(body.pr)]);
  return { ok: true };
}

// Accept a plan (yayh plan accept), in the repo its item's code lives in.
async function accept(body) {
  const r = await knownRepo(body.repo);
  const id = String(body.id || ""), item = String(body.item || "");
  if (!/^P-[0-9]+$/.test(id)) throw Object.assign(new Error("bad plan id"), { code: 400 });
  if (item && !/^R-[0-9]+$/.test(item)) throw Object.assign(new Error("bad item id"), { code: 400 });
  const cwd = item ? (await yayh(["roadmap", "repo", item], { cwd: r.path })).trim() || r.path : r.path;
  const out = tsv(await yayh(["plan", "accept", id], { cwd }));
  return { ok: true, accepted: ((out.find((l) => l[0] === "accepted") || [])[2]) || "" };
}

async function sessions() {
  const cols = ["session", "repo", "item", "state", "pane", "updated", "note", "since", "active", "slug"];
  return tsv(await yayh(["session", "list"])).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
}

const ROUTES = {
  "GET /api/board": (q) => board(q),
  "GET /api/sessions": () => sessions(),
  "GET /api/run/log": () => runLog(),
  "POST /api/session/start": (q, b) => session("start", b),
  "POST /api/session/jump": (q, b) => session("jump", b),
  "POST /api/session/stop": (q, b) => session("stop", b),
  "POST /api/session/unclaim": (q, b) => session("unclaim", b),
  "POST /api/session/queue": (q, b) => queue("queue", b),
  "POST /api/session/unqueue": (q, b) => queue("unqueue", b),
  "POST /api/pr": (q, b) => openPr(b),
  "POST /api/pr/retarget": (q, b) => retarget(b),
  "POST /api/plan/accept": (q, b) => accept(b),
  "POST /api/pull": (q, b) => pull(b),
  "POST /api/run": (q, b) => run(b),
  "POST /api/run/stop": () => runOp("stop"),
  "POST /api/run/skip": (q, b) => runOp("skip", b),
  "POST /api/run/continue": () => runOp("continue"),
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
