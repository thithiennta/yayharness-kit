// `yayh board --web`: the board on 127.0.0.1. Node built-ins only. Every /api call needs
// the token `yayh board --web` printed, a local Host and, when sent, a local Origin;
// it runs yayh with execFile and checked arguments, never a shell.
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
const LOCAL = new Set([`127.0.0.1:${PORT}`, `localhost:${PORT}`]);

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

async function meta() {
  const repos = [], bySlug = {};
  for (const [kind, ...f] of tsv(await yayh(["board", "repos"]))) {
    if (kind === "R") { const r = { slug: f[0], name: f[1], path: f[2], capacity: Number(f[3]) || 8, current: f[4], sprints: [] }; repos.push(r); bySlug[r.slug] = r; }
    if (kind === "S" && bySlug[f[0]]) bySlug[f[0]].sprints.push({ n: f[1], start: f[2], end: f[3] });
  }
  return { repos, bySlug };
}

async function board(q) {
  const want = (q.get("repos") || "").split(",").filter(Boolean);
  if (!want.every((s) => SLUG.test(s))) throw Object.assign(new Error("bad plugin name"), { code: 400 });
  const { repos } = await meta();
  const cols = ["repo", "sprint", "id", "stage", "size", "title", "next", "pr", "ci", "owner", "session"];
  const items = tsv(await yayh(["board", "data", ...(want.length ? ["--repos=" + want.join(",")] : [])])).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
  const today = new Date(Date.now() - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
  return { today, home: repos[0] && repos[0].slug, repos: repos.map(({ path: _p, ...r }) => r), items };
}

async function knownRepo(slug) {
  if (typeof slug !== "string" || !SLUG.test(slug)) throw Object.assign(new Error("bad plugin name"), { code: 400 });
  const { bySlug } = await meta();
  if (!bySlug[slug]) throw Object.assign(new Error(`no plugin ${slug}`), { code: 400 });
  return bySlug[slug];
}

async function session(op, body) {
  const r = await knownRepo(body.repo);
  const [id, brief] = String(body.id || "").split(":");
  if (!ID.test(id) || (brief && brief !== "brief")) throw Object.assign(new Error("bad item id"), { code: 400 });
  const args = ["session", op, id, "--repo=" + r.slug];
  if (brief) args.push("--brief");
  if (op === "stop") args.push("--yes");
  const out = tsv(await yayh(args));
  const attach = (out.find((l) => l[0] === "attach") || [])[1];
  return { ok: true, result: (out.find((l) => l[0] !== "attach") || [])[0], attach };
}

async function openPr(body) {
  const r = await knownRepo(body.repo);
  if (!/^[0-9]+$/.test(String(body.pr))) throw Object.assign(new Error("bad PR number"), { code: 400 });
  await yayh(["board", "pr", r.slug, String(body.pr)]);
  return { ok: true };
}

async function sessions() {
  const cols = ["session", "repo", "item", "state", "pane", "updated"];
  return tsv(await yayh(["session", "list"])).map((r) => Object.fromEntries(cols.map((c, i) => [c, r[i] ?? "-"])));
}

const ROUTES = {
  "GET /api/board": (q) => board(q),
  "GET /api/sessions": () => sessions(),
  "POST /api/session/start": (q, b) => session("start", b),
  "POST /api/session/jump": (q, b) => session("jump", b),
  "POST /api/session/stop": (q, b) => session("stop", b),
  "POST /api/pr": (q, b) => openPr(b),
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
  if (!LOCAL.has(req.headers.host || "")) return send(res, 403, { error: "the board only answers on 127.0.0.1" });
  if (req.method === "GET" && (url.pathname === "/" || url.pathname === "/index.html")) {
    return send(res, 200, HEAD + fs.readFileSync(path.join(DIR, "index.html"), "utf8"), "text/html");
  }
  if (req.method === "GET" && STATIC[url.pathname]) return send(res, 200, fs.readFileSync(path.join(DIR, url.pathname.slice(1)), "utf8"), STATIC[url.pathname]);
  if (!url.pathname.startsWith("/api/")) return send(res, 404, { error: "not found" });
  const origin = req.headers.origin;
  if (origin && !LOCAL.has(origin.replace(/^http:\/\//, ""))) return send(res, 403, { error: "foreign origin" });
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
  server.listen(PORT, "127.0.0.1", () => {
    console.log(`board\thttp://127.0.0.1:${PORT}/#t=${TOKEN}`);
    console.log("stop\tctrl-c");
  });
}
