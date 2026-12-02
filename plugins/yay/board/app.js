{
const COLS = [["todo", "To do"], ["bs", "Brainstorm"], ["plan", "Plan"], ["build", "Build"], ["review", "Review"], ["done", "Done"]];
// yayh's stage is the next step; the column is what's already there: a brainstorm (decide, plan),
// a plan not started (implement), work in progress, a PR.
const STAGE = { todo: "todo", brainstorm: "todo", decide: "bs", plan: "bs", implement: "plan", draft: "plan", ready: "plan", continue: "build", "in-progress": "build", debug: "build", fix: "build", finished: "review", "in-review": "review", done: "done" };
const FILL = { todo: 0, bs: 0.25, plan: 0.5, build: 0.75, review: 0.9, done: 1 };
const DAYS = { S: 1, M: 1.5, L: 2.5 };
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const fmt = (d) => new Date(d + "T00:00:00").toLocaleDateString("en-GB", { day: "numeric", month: "short" });
const ic = {
  pr: '<svg viewBox="0 0 16 16"><circle cx="4" cy="3.5" r="1.5"/><circle cx="4" cy="12.5" r="1.5"/><circle cx="12" cy="12.5" r="1.5"/><path d="M4 5v6M12 11V6.5A2 2 0 0 0 10 4.5H7.5M9 3 7.5 4.5 9 6"/></svg>',
  merged: '<svg viewBox="0 0 16 16"><circle cx="4" cy="3.5" r="1.5"/><circle cx="4" cy="12.5" r="1.5"/><circle cx="12" cy="8" r="1.5"/><path d="M4 5v6M4 5a5 3 0 0 0 6.5 3"/></svg>',
  closed: '<svg viewBox="0 0 16 16"><circle cx="4" cy="3.5" r="1.5"/><circle cx="4" cy="12.5" r="1.5"/><circle cx="12" cy="12.5" r="1.5"/><path d="M4 5v6M12 11V8.5M10 3l4 4M14 3l-4 4"/></svg>',
  draft: '<svg viewBox="0 0 16 16"><circle cx="4" cy="3.5" r="1.5"/><circle cx="4" cy="12.5" r="1.5"/><circle cx="12" cy="12.5" r="1.5"/><path d="M4 5v6M12 3.5v.5M12 6.5v1M12 9.5v1"/></svg>',
  pass: '<svg class="ci" viewBox="0 0 16 16"><path d="m3.5 8.5 3 3 6-7"/></svg>',
  fail: '<svg class="ci" viewBox="0 0 16 16"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7"/></svg>',
  pending: '<svg class="ci" viewBox="0 0 16 16"><circle cx="8" cy="8" r="5"/><path d="M8 5.5V8l1.8 1.2"/></svg>',
  play: '<svg viewBox="0 0 16 16"><path d="M5 3.5v9l7-4.5z"/></svg>',
  jump: '<svg viewBox="0 0 16 16"><path d="M6 3.5h6.5V10M12.5 3.5 4 12"/></svg>',
  reply: '<svg viewBox="0 0 16 16"><path d="M2.5 4.5h11v6h-6l-3 2.5v-2.5h-2z"/></svg>',
  dots: '<svg viewBox="0 0 16 16"><circle cx="3.5" cy="8" r=".9" fill="currentColor"/><circle cx="8" cy="8" r=".9" fill="currentColor"/><circle cx="12.5" cy="8" r=".9" fill="currentColor"/></svg>',
  move: '<svg viewBox="0 0 16 16"><path d="M2.5 8h11M10 4.5 13.5 8 10 11.5"/></svg>',
  later: '<svg viewBox="0 0 16 16"><rect x="2.5" y="3.5" width="11" height="10" rx="2"/><path d="M2.5 6.5h11M5.5 2v3M10.5 2v3"/></svg>',
  tag: '<svg viewBox="0 0 16 16"><path d="M2.5 2.5h5l6 6-5 5-6-6z"/><circle cx="5.5" cy="5.5" r=".9" fill="currentColor"/></svg>',
  stop: '<svg viewBox="0 0 16 16"><rect x="4" y="4" width="8" height="8" rx="1.5"/></svg>',
  drop: '<svg viewBox="0 0 16 16"><path d="M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 9h5.6l.7-9"/></svg>',
};
const glyph = (k) => {
  const c = `g st-${k}`, f = FILL[k];
  if (f === 1) return `<svg viewBox="0 0 16 16" class="${c}"><circle cx="8" cy="8" r="6.5" fill="currentColor" stroke="none"/><path d="m5.2 8.2 2 2 3.8-4.2" stroke="var(--card)" stroke-width="1.8"/></svg>`;
  if (!f) return `<svg viewBox="0 0 16 16" class="${c}"><circle cx="8" cy="8" r="6" stroke-dasharray="2.2 2"/></svg>`;
  const a = f * 2 * Math.PI, x = 8 + 3.6 * Math.sin(a), y = 8 - 3.6 * Math.cos(a);
  return `<svg viewBox="0 0 16 16" class="${c}"><circle cx="8" cy="8" r="6"/><path d="M8 8V4.4A3.6 3.6 0 ${f > 0.5 ? 1 : 0} 1 ${x.toFixed(2)} ${y.toFixed(2)}Z" fill="currentColor" stroke="none"/></svg>`;
};
const avatar = (name) => `<span class="av" title="@${esc(name)}">${esc(name.slice(0, 2).toUpperCase())}</span>`;

let data = { today: "", home: "", repos: [], items: [] };
let shown = [];
let view = "now";
const pref = (k, d, ok) => { try { const v = localStorage.getItem(k); return ok.includes(v) ? v : d; } catch (e) { return d; } };
const keep = (k, v) => { try { localStorage.setItem(k, v); } catch (e) {} };
let layout = pref("yay-layout", "list", ["list", "columns"]);
let scope = pref("yay-scope", "current", ["current", "next", "later", "all"]);
const folds = new Map();
// Phones always get the list: six kanban columns don't fit.
const mode = () => (view === "now" ? "now" : innerWidth <= 600 ? "list" : layout);
const focusOne = () => mode() !== "columns";
let nowPlug = "";
let ended = [];
const alerted = new Set();
let firstLoad = true;
let loadError = "";
let query = "";
let pending = [];
const busy = new Map();
const loadingRepos = new Set();
let loads = 0;
const key = (it) => it.repo + "/" + it.id;
const spin = '<span class="spin" aria-hidden="true"></span>';

function track(p) {
  loads++; $("bar").hidden = false;
  return p.finally(() => { if (--loads === 0) $("bar").hidden = true; });
}

async function onCard(it, label, fn) {
  busy.set(key(it), label); render();
  try { await track(fn()); } catch (err) { toast(err.message); }
  await refresh(true);
  busy.delete(key(it)); render();
}

async function onButton(b, label, fn) {
  const was = b.innerHTML; b.disabled = true; b.innerHTML = spin + label;
  try { await track(fn()); } catch (err) { toast(err.message); }
  b.disabled = false; b.innerHTML = was;
}

const skeleton = () => `<section class="lane"><div class="cols">${COLS.map(([k, name], n) => `<section class="col"><div class="col-head">${glyph(k)}${name}</div><div class="stack">${n < 4 ? '<div class="sk"></div>'.repeat(n % 2 + 1) : ""}</div></section>`).join("")}</div></section>`;

const api = {
  load: (repos) => call("GET", "/api/board?repos=" + encodeURIComponent(repos.join(","))),
  sessions: () => call("GET", "/api/sessions"),
  queue: (repo, ids) => call("POST", "/api/session/queue", { repo, ids }),
  unqueue: (repo, id) => call("POST", "/api/session/unqueue", { repo, id }),
  session: (op, repo, id, force) => call("POST", "/api/session/" + op, force ? { repo, id, force: true } : { repo, id }),
  roadmap: (repo, op, args) => call("POST", "/api/roadmap", { repo, op, ...args }),
  save: (repo) => call("POST", "/api/roadmap/save", { repo }),
  discard: (repo) => call("POST", "/api/roadmap/discard", { repo }),
  pr: (repo, pr) => call("POST", "/api/pr", { repo, pr }),
};

async function call(method, url, body) {
  let token = "";
  try { token = sessionStorage.getItem("yay-token") || ""; } catch (e) {}
  const r = await fetch(url, { method, headers: { "X-Yay-Token": token, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const j = await r.json().catch(() => ({ error: r.statusText }));
  if (!r.ok) throw new Error(j.error || r.statusText);
  return j;
}

const repo = (slug) => data.repos.find((r) => r.slug === slug) || { slug, name: slug, sprints: [], current: "", capacity: 8 };
const find = (slug, id) => data.items.find((i) => i.repo === slug && i.id === id);
const col = (it) => (it.dropped ? "todo" : STAGE[it.stage] || "todo");

function sprintFor(r) {
  if (scope === "current") return r.current;
  if (scope === "next") return String(Number(r.current) + 1);
  if (scope === "later") return "later";
  return null;
}

function inView(it) {
  if (it.dropped && !it.dirty) return false;
  if (query && !(it.id + " " + it.title).toLowerCase().includes(query)) return false;
  const want = sprintFor(repo(it.repo));
  if (want === null) return true;
  if (it.sprint === "-") return scope === "current";
  return it.sprint === want;
}

// A teammate claimed it: their board started it, so yours doesn't offer to.
const taken = (it) => !!it.claim && it.claim !== "-" && (!it.session || it.session === "-");

function action(it) {
  if (it.session === "waiting") return ["answer", ic.reply + "Answer Claude", "jump"];
  if (it.session === "running" || it.session === "idle" || it.session === "open" || it.session === "stalled") return ["", ic.jump + "Open session", "jump"];
  if (/^gh pr view/.test(it.next)) return ["", ic.pr + "Review PR", "pr"];
  if (it.stage === "done" || it.dropped || taken(it)) return null;
  const n = it.next === "-" ? "/yay:brainstorm" : it.next;
  const label = /^\/yay:brainstorm/.test(n) ? "Brainstorm"
    : /^\/yay:plan/.test(n) ? (it.stage === "decide" ? "Pick a direction" : "Write the plan")
    : /^\/yay:implement .*--continue/.test(n) ? "Continue building"
    : /^\/yay:implement/.test(n) ? "Start building"
    : /^\/yay:debug/.test(n) ? "Find the cause"
    : /^\/yay:fix/.test(n) ? "Fix it"
    : /^git push/.test(n) ? "Open the PR" : "";
  return label ? ["", ic.play + label, "start"] : null;
}

const PRS = { open: "Open", draft: "Draft", merged: "Merged", closed: "Closed" };
const CIS = { pass: "Checks passing", fail: "Checks failing", pending: "Checks running" };
const prBadge = (n, st) => `<span class="prb ${esc(st)}" title="Pull request ${PRS[st] ? PRS[st].toLowerCase() : ""}">${ic[st] || ic.pr}${n === null ? PRS[st] : "#" + esc(n)}</span>`;
const ciBadge = (c) => `<span class="cib ${c}" title="${CIS[c]}">${ic[c]}</span>`;

function card(it) {
  const a = action(it);
  const k = col(it);
  const sess = SESS[it.session];
  const ci = CIS[it.ci] ? it.ci : "";
  const st = PRS[it.prstate] ? it.prstate : "open";
  const meta = [
    it.size && it.size !== "-" ? `<span class="size" title="Size">${esc(it.size)}</span>` : "",
    it.target && it.target !== "-" ? `<span class="ver" title="Target version">${ic.tag}v${esc(it.target)}</span>` : "",
    it.pr && it.pr !== "-" ? prBadge(it.pr, st) + (ci ? ciBadge(ci) : "") : "",
    ...(it.tags || []).map((t) => `<span class="pill new">${esc(t)}</span>`),
    sess ? `<span class="claude s-${esc(it.session)}"><i></i>${sess}</span>` : "",
    taken(it) ? `<span class="pill taken" title="Claimed by @${esc(it.claim.split(",").join(", @"))}">Taken by @${esc(it.claim.split(",")[0])}</span>` : "",
    it.owner && it.owner !== "-" ? avatar(it.owner) : "",
  ].join("");
  const b = busy.get(key(it));
  return `<article class="card${b ? " busy" : ""}${it.session === "waiting" ? " wait" : ""}${it.dirty ? " dirty" : ""}${it.dropped ? " dropped" : ""} st-${k}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    <div class="c-top">${glyph(k)}<span class="c-id">${esc(it.id)}</span><button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button></div>
    <div class="c-title">${esc(it.title)}</div>
    ${it.session === "waiting" && it.ask && it.ask !== "-" ? `<div class="c-ask" title="${esc(it.ask)}">${esc(it.ask)}</div>` : ""}
    ${meta ? `<div class="c-row">${meta}</div>` : ""}
    ${b ? `<div class="c-busy">${spin}${esc(b)}</div>` : a ? `<div class="c-act"><button class="act ${a[0]}" data-do="main">${a[1]}</button></div>` : ""}
  </article>`;
}

function sprintText(r, items) {
  const want = sprintFor(r);
  const sp = r.sprints.find((s) => s.n === want);
  const parts = [];
  if (want === "later") parts.push("Later: not scheduled yet");
  else if (want === null) parts.push("Every sprint");
  else if (!sp) parts.push(`Sprint ${want} isn't planned yet`);
  else {
    let t = `Sprint ${sp.n} · ${fmt(sp.start)} – ${fmt(sp.end)}`;
    if (scope === "current") { const left = Math.round((new Date(sp.end) - new Date(data.today)) / 864e5) + 1; t += left > 0 ? ` · ${left} day${left === 1 ? "" : "s"} left` : " · ended"; }
    parts.push(esc(t));
    const used = items.filter((i) => /^R-/.test(i.id) && !i.dropped).reduce((s, i) => s + (DAYS[i.size] || 0), 0);
    const over = used > r.capacity;
    parts.push(`<span class="cap${over ? " over" : ""}" title="Planned dev-days against capacity"><span class="cap-bar"><i data-w="${Math.min(100, (used / r.capacity) * 100)}"></i></span>${used} / ${r.capacity} dev-days${over ? ", over capacity" : ""}</span>`);
  }
  return parts.map((p) => `<span>${p}</span>`).join("");
}

const SESS = { running: "Claude working", waiting: "Needs your answer", idle: "Your turn", open: "Session open", stalled: "No activity" };
const ago = (iso) => {
  if (!iso || iso === "-") return "";
  const m = Math.max(0, Math.round((Date.now() - new Date(iso)) / 6e4));
  return m < 60 ? `${m}m` : m < 1440 ? `${Math.round(m / 60)}h` : `${Math.round(m / 1440)}d`;
};

// The Now view: what needs a person, across every plugin, most urgent first.
function nowGroups() {
  const items = data.items.filter((i) => !i.dropped && (!nowPlug || i.repo === nowPlug) && (!query || (i.id + " " + i.title).toLowerCase().includes(query)));
  const by = (s) => items.filter((i) => i.session === s).sort((a, b) => (a.since || "").localeCompare(b.since || ""));
  const cur = (i) => i.sprint === "-" || i.sprint === repo(i.repo).current;
  const queued = (i) => (data.queue || []).some((q) => q.repo === i.repo && q.id === i.id);
  return [
    ["needs", "Needs your answer", by("waiting"), (i) => i.ask && i.ask !== "-" ? i.ask : "Asked for a permission or a choice", true],
    ["stalled", "No activity", by("stalled"), () => "Running, but no tool use for a while: stuck, or a long command", true],
    ["turn", "Your turn", by("idle"), () => "Finished its turn: read it, then reply or move on", true],
    ["pr", "Pull requests that need you", items.filter((i) => i.ci === "fail" && /^(open|draft)$/.test(i.prstate) && i.stage !== "done"), () => "Checks failing", true],
    ["working", "Working", items.filter((i) => /^(running|open)$/.test(i.session)), () => "", false],
    ["ready", "Ready to start in this sprint", items.filter((i) => cur(i) && (!i.session || i.session === "-") && (action(i) || [])[2] === "start" && i.ci !== "fail" && !queued(i)), () => "", false],
  ];
}

function nowRow(it, why, age, act) {
  const a = act || action(it), b = busy.get(key(it)), k = col(it);
  return `<div class="nrow${it.session === "waiting" ? " wait" : ""}${b ? " busy" : ""}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    ${glyph(k)}<span class="n-main"><span class="n-head"><span class="n-plug">${esc(repo(it.repo).name)}</span><span class="n-id">${esc(it.id)}</span><span class="n-title">${esc(it.title)}</span></span>${why ? `<span class="n-why">${esc(why)}</span>` : ""}</span>
    ${it.pr && it.pr !== "-" ? prBadge(it.pr, PRS[it.prstate] ? it.prstate : "open") + (CIS[it.ci] ? ciBadge(it.ci) : "") : ""}
    ${age ? `<span class="n-age">${age}</span>` : ""}
    ${b ? `<span class="c-busy">${spin}${esc(b)}</span>` : a ? `<button class="act ${a[0]}" data-do="${act ? a[2] : "main"}">${a[1]}</button>` : ""}
    <button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button>
  </div>`;
}

function nowView() {
  const groups = nowGroups();
  const urgent = groups.filter((g) => g[4]).reduce((n, g) => n + g[2].length, 0);
  let html = urgent ? "" : `<div class="calm">${ic.pass}<b>Nothing needs you right now.</b> ${groups[4][2].length ? `${groups[4][2].length} session${groups[4][2].length === 1 ? "" : "s"} working.` : ""}</div>`;
  const q = (data.queue || []).filter((x) => !nowPlug || x.repo === nowPlug);
  if (q.length) html += `<section class="ngroup g-queue"><h3>Queued<span class="n">${q.length}</span><span class="h-note">starts when a slot frees up</span></h3><div class="nlist">${q.map((x, n) => nowRow(find(x.repo, x.id) || { repo: x.repo, id: x.id, title: "", stage: "todo" }, `#${n + 1} in line`, ago(x.added), ["", "Remove", "unqueue"])).join("")}</div></section>`;
  const free = data.slots ? Math.max(0, data.slots.max - data.slots.working) : 0;
  for (const [id, title, list, why, loud] of groups) {
    if (!list.length) continue;
    const max = id === "ready" ? 8 : 50;
    const fill = id === "ready" && data.slots ? `<button class="btn fill" data-do="fill" data-n="${Math.min(free || 1, list.length)}" title="Start the top items, or queue them when every slot is busy">${ic.play}${free ? `Start next ${Math.min(free, list.length)}` : "Queue the next one"}</button>` : "";
    html += `<section class="ngroup g-${id}"><h3>${title}<span class="n">${list.length}</span>${fill}</h3><div class="nlist">${list.slice(0, max).map((i) => nowRow(i, why(i), loud ? ago(id === "stalled" ? i.active : i.since) : "")).join("")}</div>${list.length > max ? `<p class="more-n">and ${list.length - max} more in Roadmap</p>` : ""}</section>`;
  }
  const done = ended.filter((s) => (!nowPlug || s.slug === nowPlug) && Date.now() - new Date(s.updated) < 864e5
    && (!query || (s.item + " " + ((find(s.slug, s.item) || {}).title || "")).toLowerCase().includes(query)));
  if (done.length) html += `<section class="ngroup g-done"><h3>Finished in the last day<span class="n">${done.length}</span></h3><div class="nlist">${done.slice(0, 10).map((s) => { const it = find(s.slug, s.item); return `<div class="nrow quiet">${glyph(it ? col(it) : "done")}<span class="n-main"><span class="n-head"><span class="n-plug">${esc(repo(s.slug).name)}</span><span class="n-id">${esc(s.item)}</span><span class="n-title">${esc(it ? it.title : "")}</span></span><span class="n-why">Session ended</span></span><span class="n-age">${ago(s.updated)}</span></div>`; }).join("")}</div></section>`;
  return { html, urgent, groups };
}

function notify(groups) {
  const now = groups.filter((g) => g[0] === "needs" || g[0] === "stalled").flatMap((g) => g[2].map((i) => [g[0] + ":" + key(i) + ":" + i.since, g[1], i]));
  for (const [k, what, i] of now) {
    if (alerted.has(k)) continue;
    alerted.add(k);
    if (firstLoad || typeof Notification === "undefined" || Notification.permission !== "granted") continue;
    try { new Notification(`${i.id} · ${what}`, { body: `${repo(i.repo).name}: ${i.ask && i.ask !== "-" ? i.ask : i.title}`, tag: k }); } catch (e) {}
  }
  firstLoad = false;
}

function render() {
  const all = nowGroups();
  const attention = all.filter((g) => g[4]).reduce((n, g) => n + g[2].length, 0);
  document.title = attention ? `(${attention}) Yay board` : "Yay board";
  notify(all);
  $("notify").hidden = typeof Notification === "undefined" || Notification.permission !== "default";
  if (view === "now") return renderNow();
  if (mode() === "list") return renderList();
  const lanes = shown.map((slug) => {
    const r = repo(slug);
    if (loadingRepos.has(slug)) return `<div class="lane-head"><h2>${esc(r.name)}</h2><span>${spin}Loading…</span></div>` + skeleton();
    const items = data.items.filter((i) => i.repo === slug && inView(i));
    const cols = COLS.map(([k, name]) => {
      const list = items.filter((i) => col(i) === k);
      return `<section class="col st-${k}"><div class="col-head">${glyph(k)}${name}<span class="n">${list.length}</span></div><div class="stack">${list.map(card).join("") || `<div class="empty">No items</div>`}</div></section>`;
    }).join("");
    const head = shown.length > 1 ? `<div class="lane-head"><h2>${esc(r.name)}</h2>${sprintText(r, items)}</div>` : "";
    return `<section class="lane">${head}<div class="cols">${cols}</div></section>`;
  }).join("");
  if (lanes !== render.lanes) { $("lanes").innerHTML = lanes; render.lanes = lanes; }
  const one = shown.length === 1 ? repo(shown[0]) : null;
  $("h-title").textContent = one ? one.name : `${shown.length} plugins`;
  $("h-meta").innerHTML = one ? sprintText(one, data.items.filter((i) => i.repo === one.slug && inView(i))) : `<span>${{ current: "Current sprint of each plugin", next: "Next sprint of each plugin", later: "Later", all: "Every sprint" }[scope]}</span>`;
  tabs();
  plugins();
  $("add").hidden = false;
  const waiting = data.items.filter((i) => shown.includes(i.repo) && i.session === "waiting");
  $("waiting").hidden = !waiting.length;
  $("waiting").textContent = waiting.length === 1 ? "1 session needs you" : `${waiting.length} sessions need you`;
  footer();
}

function tabs() {
  const seg = (list, on, attr) => list.map(([k, l]) => `<button role="tab" aria-selected="${on === k}" data-${attr}="${k}">${l}</button>`).join("");
  const t = seg([["now", "Now"], ["roadmap", "Roadmap"]], view, "view");
  if (t !== tabs.t) { $("tabs").innerHTML = t; tabs.t = t; }
  const o = view === "now" ? "" : `<div class="seg" role="tablist" aria-label="Layout">${seg([["list", "List"], ["columns", "Columns"]], mode(), "layout")}</div>`
    + (mode() === "columns" ? `<div class="seg" role="tablist" aria-label="Sprint">${seg([["current", "Current sprint"], ["next", "Next sprint"], ["later", "Later"], ["all", "All"]], scope, "scope")}</div>` : "");
  if (o !== tabs.o) { $("opts").innerHTML = o; tabs.o = o; }
}

// The list: one box per plugin, its sprints as groups (the current one open), one line per item.
const URGENT = /^(waiting|stalled|idle)$/;
function sprintName(r, n) {
  if (n === "later") return ["Later", "Not scheduled yet"];
  const sp = r.sprints.find((x) => x.n === n);
  return [`Sprint ${n}`, sp ? `${fmt(sp.start)} – ${fmt(sp.end)}` : ""];
}
function listRow(it) {
  const a = action(it), b = busy.get(key(it)), k = col(it);
  const note = it.session === "waiting" ? (it.ask && it.ask !== "-" ? it.ask : "Needs your answer")
    : it.session === "stalled" ? `No activity for ${ago(it.active)}` : it.session === "idle" ? "Your turn"
    : taken(it) ? `Taken by @${it.claim.split(",")[0]}` : (it.tags || []).join(" · ");
  const live = it.session && it.session !== "-";
  return `<div class="lrow${it.session === "waiting" ? " wait" : ""}${b ? " busy" : ""}${it.dirty ? " dirty" : ""}${it.dropped ? " dropped" : ""}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    ${glyph(k)}<span class="l-id">${esc(it.id)}</span><span class="l-title">${esc(it.title)}${note ? `<span class="l-note${URGENT.test(it.session) ? " hot" : ""}">${esc(note)}</span>` : ""}</span>
    <span class="l-meta">${it.size && it.size !== "-" ? `<span class="size">${esc(it.size)}</span>` : ""}${it.target && it.target !== "-" ? `<span class="ver">${ic.tag}v${esc(it.target)}</span>` : ""}${it.pr && it.pr !== "-" ? prBadge(it.pr, PRS[it.prstate] ? it.prstate : "open") + (CIS[it.ci] ? ciBadge(it.ci) : "") : ""}${/^(running|open)$/.test(it.session) ? `<span class="claude s-${esc(it.session)}" title="${SESS[it.session]}"><i></i></span>` : ""}${it.owner && it.owner !== "-" ? avatar(it.owner) : ""}</span>
    ${b ? `<span class="c-busy">${spin}${esc(b)}</span>` : live && a ? `<button class="act ${a[0]}" data-do="main">${a[1]}</button>` : ""}
    <button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button>
  </div>`;
}
function plugBox(r, items) {
  const open = items.filter((i) => col(i) !== "done" && !i.dropped);
  const hot = items.filter((i) => URGENT.test(i.session));
  const working = items.filter((i) => /^(running|open)$/.test(i.session));
  const state = hot.length ? ["needs", "Needs you"] : working.length ? ["working", `${working.length} working`] : open.length ? ["", ""] : ["done", "Done"];
  const groups = [...new Set(items.map((i) => (i.sprint === "-" ? r.current || "later" : i.sprint)))]
    .sort((a, b) => (a === "later") - (b === "later") || Number(a) - Number(b));
  const body = groups.map((n) => {
    const list = items.filter((i) => (i.sprint === "-" ? r.current || "later" : i.sprint) === n)
      .sort((a, b) => (URGENT.test(b.session) - URGENT.test(a.session)) || (COLS.findIndex((c) => c[0] === col(b)) - COLS.findIndex((c) => c[0] === col(a))) || a.id.localeCompare(b.id, "en", { numeric: true }));
    const done = list.filter((i) => col(i) === "done").length;
    const g = r.slug + "|" + n;
    const isOpen = query ? true : folds.has(g) ? folds.get(g) : n === r.current || list.some((i) => i.session && i.session !== "-");
    const [name, dates] = sprintName(r, n);
    const past = n !== "later" && Number(n) < Number(r.current);
    const sum = n === "later" ? `${list.length} item${list.length === 1 ? "" : "s"}` : done === list.length ? "Done" : `${done}/${list.length} done`;
    return `<div class="sgroup${isOpen ? " open" : ""}${n === r.current ? " cur" : ""}"><button class="s-head" data-do="fold" data-g="${esc(g)}" aria-expanded="${isOpen}">
      <svg class="chev" viewBox="0 0 16 16" aria-hidden="true"><path d="m6 4 4 4-4 4"/></svg>${glyph(done === list.length && n !== "later" ? "done" : n === r.current ? "build" : "todo")}<b>${name}</b><span>${sum}</span>${dates ? `<span class="s-dates">${dates}${n === r.current ? " · now" : past ? " · ended" : ""}</span>` : ""}</button>
      ${isOpen ? `<div class="s-list">${list.map(listRow).join("")}</div>` : ""}</div>`;
  }).join("");
  const top = hot[0];
  const cur = r.sprints.find((x) => x.n === r.current);
  const used = items.filter((i) => i.sprint === r.current && /^R-/.test(i.id) && !i.dropped).reduce((t, i) => t + (DAYS[i.size] || 0), 0);
  return `<section class="pbox${state[0] ? " " + state[0] : ""}">
    <header class="p-head"><h2>${esc(r.name)}</h2>${state[1] ? `<span class="p-state">${state[1]}</span>` : ""}</header>
    ${cur ? `<p class="p-sprint">Sprint ${esc(cur.n)} · ${fmt(cur.start)} – ${fmt(cur.end)}<span class="cap${used > r.capacity ? " over" : ""}" title="Planned dev-days against capacity"><span class="cap-bar"><i data-w="${Math.min(100, (used / r.capacity) * 100)}"></i></span>${used}/${r.capacity}</span></p>` : ""}
    ${top ? `<div class="p-need" data-repo="${esc(top.repo)}" data-id="${esc(top.id)}"><span>${esc(top.id)}: ${esc(top.session === "waiting" && top.ask && top.ask !== "-" ? top.ask : SESS[top.session])}${hot.length > 1 ? ` <i>and ${hot.length - 1} more</i>` : ""}</span><button class="act answer" data-do="main">${action(top)[1]}</button></div>` : ""}
    ${body || `<p class="p-empty">No items</p>`}
  </section>`;
}
function renderList() {
  const rank = (b) => (b.includes("pbox needs") ? 0 : b.includes("pbox working") ? 1 : b.includes("pbox done") ? 3 : 2);
  const boxes = data.repos.filter((r) => !nowPlug || r.slug === nowPlug).map((r) => {
    const items = data.items.filter((i) => i.repo === r.slug && (!i.dropped || i.dirty) && (!query || (i.id + " " + i.title).toLowerCase().includes(query)));
    return query && !items.length ? "" : plugBox(r, items);
  }).filter(Boolean).sort((a, b) => rank(a) - rank(b));
  const out = !data.repos.length ? (loadError ? `<div class="now"><div class="calm err"><b>Couldn't load the board.</b> ${esc(loadError)}</div></div>` : skeleton())
    : `<div class="plist">${boxes.join("") || `<div class="calm">Nothing matches.</div>`}</div>`;
  if (out !== render.lanes) { $("lanes").innerHTML = out; render.lanes = out; }
  $("h-title").textContent = nowPlug ? repo(nowPlug).name : "Roadmap";
  $("h-meta").innerHTML = `<span>${nowPlug ? "One plugin" : `${data.repos.length} plugin${data.repos.length === 1 ? "" : "s"}`} · every sprint, the current one open</span>`;
  tabs(); plugins(); $("add").hidden = false; $("waiting").hidden = true;
  footer();
}

function renderNow() {
  const { html, urgent, groups } = nowView();
  // Never say "nothing needs you" about a board that didn't load.
  const out = !data.repos.length ? (loadError ? `<div class="now"><div class="calm err"><b>Couldn't load the board.</b> ${esc(loadError)}</div></div>` : skeleton()) : `<div class="now">${html}</div>`;
  if (out !== render.lanes) { $("lanes").innerHTML = out; render.lanes = out; }
  $("h-title").textContent = nowPlug ? `Now · ${repo(nowPlug).name}` : "Now";
  const working = data.slots ? `${data.slots.working} of ${data.slots.max} sessions working` : `${groups[4][2].length} working`;
  $("h-meta").innerHTML = !data.repos.length ? `<span>${loadError ? "Not loaded" : "Loading…"}</span>` : `<span>${urgent ? `${urgent} need${urgent === 1 ? "s" : ""} you` : "Nothing needs you"} · ${working} · ${nowPlug ? "one plugin" : `${data.repos.length} plugin${data.repos.length === 1 ? "" : "s"}`}</span>`;
  tabs(); plugins(); $("add").hidden = true; $("waiting").hidden = true;
  footer();
}

function footer() {
  $("savebar").hidden = !pending.length;
  $("pending").textContent = `${pending.length} unsaved change${pending.length === 1 ? "" : "s"}: ${pending.map((p) => p.label).join(", ")}`;
  document.querySelectorAll("[data-w]").forEach((el) => { el.style.width = el.dataset.w + "%"; });
  $("note").textContent = `Updated ${new Date().toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}. Refreshes every 10 s.`;
}

function plugins() {
  const now = focusOne();
  const plugs = data.repos.map((r) => {
    const on = now ? !nowPlug || nowPlug === r.slug : shown.includes(r.slug), home = r.slug === data.home;
    const open = on ? data.items.filter((i) => i.repo === r.slug && i.stage !== "done" && !i.dropped).length : "";
    const w = data.items.filter((i) => i.repo === r.slug && /^(waiting|stalled|idle)$/.test(i.session)).length;
    return `<li><button class="plug${on ? " on" : ""}${home ? " home" : ""}" data-plug="${esc(r.slug)}" aria-pressed="${on}" title="${now ? (nowPlug === r.slug ? "Show every plugin" : "Only this plugin") : home ? "This repo" : on ? "Hide" : "Show"}">${loadingRepos.has(r.slug) ? spin : '<span class="box"></span>'}${esc(r.name)}${w ? `<span class="w">${w}</span>` : ""}<span class="n">${open}</span></button></li>`;
  }).join("");
  if (plugs !== render.plugs) { $("plugins").innerHTML = plugs; render.plugs = plugs; }
}

function toast(msg, link, ms) {
  const t = $("toast"); t.textContent = msg;
  if (link && /^https:\/\//.test(link.href)) { const a = document.createElement("a"); a.href = link.href; a.target = "_blank"; a.rel = "noopener"; a.textContent = link.text; t.append(" ", a); }
  t.hidden = false; clearTimeout(toast.t); toast.t = setTimeout(() => (t.hidden = true), ms || (link ? 9000 : 4200));
}

function ask(title, body, ok, onOk, danger) {
  $("m-title").textContent = title; $("m-body").innerHTML = body; $("m-ok").textContent = ok;
  $("m-ok").className = "btn " + (danger ? "danger" : "primary");
  $("modal").hidden = false;
  ($("sheet").querySelector("input,select,textarea") || $("m-ok")).focus();
  $("sheet").onsubmit = (e) => { e.preventDefault(); const v = Object.fromEntries(new FormData($("sheet"))); $("modal").hidden = true; onOk(v); };
}
$("m-cancel").onclick = () => ($("modal").hidden = true);
$("modal").addEventListener("click", (e) => { if (e.target.id === "modal") $("modal").hidden = true; });

function menu(anchor, entries) {
  const m = $("menu");
  m.innerHTML = entries.map((e, n) => e === "-" ? "<hr>" : typeof e === "string" ? `<div class="label">${esc(e)}</div>` : `<button role="menuitem" data-n="${n}" class="${e.danger ? "danger" : ""}">${e.icon || ""}${esc(e.label)}</button>`).join("");
  m.hidden = false;
  const b = anchor.getBoundingClientRect();
  m.style.left = Math.max(8, Math.min(b.left, innerWidth - m.offsetWidth - 8)) + "px";
  m.style.top = (b.bottom + m.offsetHeight + 8 > innerHeight ? b.top - m.offsetHeight - 4 : b.bottom + 4) + "px";
  anchor.setAttribute("aria-expanded", "true");
  m.onclick = (e) => { const n = e.target.closest("button")?.dataset.n; if (n === undefined) return; closeMenu(); entries[n].run(); };
  m.querySelector("button")?.focus();
}
function closeMenu() { $("menu").hidden = true; document.querySelectorAll("[aria-expanded=true]").forEach((x) => x.setAttribute("aria-expanded", "false")); }
document.addEventListener("click", (e) => { if (!e.target.closest("#menu,[data-do=menu]")) closeMenu(); });
document.addEventListener("keydown", (e) => { if (e.key === "Escape") { closeMenu(); $("modal").hidden = true; } });

const EDITING = { move: "Moving…", retarget: "Setting version…", drop: "Dropping…" };
function edit(it, op, args) {
  if (op === "add") return track(api.roadmap(it.repo, op, { id: it.id, ...args }).catch((err) => toast(err.message))).then(() => refresh(true));
  return onCard(it, EDITING[op] || "Saving…", () => api.roadmap(it.repo, op, { id: it.id, ...args }));
}

function itemMenu(btn, it) {
  const r = repo(it.repo);
  const e = [];
  const a = action(it);
  if (a) e.push({ icon: (a[1].match(/^<svg[\s\S]*?<\/svg>/) || [""])[0], label: a[1].replace(/^<svg[\s\S]*?<\/svg>/, ""), run: () => (a[2] === "pr" ? openPr(it) : sessionDo(a[2], it)) }, "-");
  if (/^R-/.test(it.id)) {
    e.push("Move to");
    r.sprints.filter((s) => s.end >= data.today && s.n !== it.sprint).forEach((s) =>
      e.push({ icon: ic.move, label: `Sprint ${s.n} · ${fmt(s.start)} – ${fmt(s.end)}`, run: () => edit(it, "move", { sprint: s.n }) }));
    if (it.sprint !== "later") e.push({ icon: ic.later, label: "Later", run: () => edit(it, "move", { sprint: "later" }) });
    e.push("-");
    e.push({ icon: ic.tag, label: "Set target version…", run: () => ask(`Target version for ${it.id}`, `<label>Version<input name="target" placeholder="2.2.0" pattern="[0-9]+\\.[0-9]+(\\.[0-9]+)?" required></label><p>The release that ships it. The sprint stays the same.</p>`, "Set version", (v) => edit(it, "retarget", { target: v.target })) });
  }
  if (it.pr && it.pr !== "-") e.push({ icon: ic.pr, label: `Open PR #${it.pr}`, run: () => openPr(it) });
  const inQueue = (data.queue || []).some((q) => q.repo === it.repo && q.id === it.id);
  if (inQueue) e.push({ icon: ic.later, label: "Remove from the queue", run: () => onCard(it, "Removing…", () => api.unqueue(it.repo, it.id)) });
  else if ((!it.session || it.session === "-") && (action(it) || [])[2] === "start") e.push({ icon: ic.later, label: "Add to the queue", run: () => onCard(it, "Queueing…", () => queueItems([it])) });
  if (taken(it) && it.stage !== "done" && !it.dropped) e.push({ icon: ic.play, label: `Start anyway (claimed by @${it.claim.split(",")[0]})…`, run: () => ask(`Start ${it.id} anyway?`, `<p>@${esc(it.claim.split(",").join(", @"))} claimed it from their board. Check with them first, or you may do the same work twice.</p>`, "Start anyway", () => sessionDo("start", it, true), true) });
  if (it.mine === "yes" && (!it.session || it.session === "-")) e.push({ icon: ic.drop, label: "Release my claim", run: () => onCard(it, "Releasing…", async () => { await api.session("unclaim", it.repo, it.id); toast(`Released ${it.id}: teammates can take it`); }) });
  if (it.session && it.session !== "-") e.push({ icon: ic.stop, label: "Stop Claude session", run: () => ask(`Stop Claude on ${it.id}?`, `<p>The tmux window closes. You can pick the conversation up again with <b>claude --resume</b>.</p>`, "Stop session", () => sessionDo("stop", it), true) });
  if (/^R-/.test(it.id) && !it.dropped) e.push("-", { icon: ic.drop, label: "Drop item…", danger: true, run: () => ask(`Drop ${it.id}?`, `<p>${esc(it.title)}</p><label>Reason<input name="note" required placeholder="Covered by R-12 instead"></label>`, "Drop item", (v) => edit(it, "drop", { note: v.note }), true) });
  menu(btn, e.length ? e : [{ label: "No actions for this item", run: () => {} }]);
}

// Queues items per plugin; the board starts them while slots are free.
async function queueItems(list) {
  const out = { started: [], queued: [], skipped: [] };
  for (const r of [...new Set(list.map((i) => i.repo))]) {
    const res = await api.queue(r, list.filter((i) => i.repo === r).map((i) => i.id));
    for (const k of Object.keys(out)) out[k].push(...res[k]);
  }
  const waiting = out.queued.filter((n) => !out.started.includes(n));
  toast([out.started.length ? `Started ${out.started.join(", ")}` : "", waiting.length ? `Queued ${waiting.join(", ")}` : "", out.skipped.length ? `Skipped ${out.skipped.join("; ")}` : ""].filter(Boolean).join(". ") || "Nothing to start", null, 8000);
  await refresh(true);
}

function openPr(it) {
  return onCard(it, `Opening PR #${it.pr}…`, async () => { await api.pr(it.repo, it.pr); toast(`Opened PR #${it.pr} in your browser`); });
}

const SESSION = { start: "Starting Claude…", jump: "Opening session…", stop: "Stopping…" };
// Opened through Tailscale (yayh board --web --phone): the sessions run on the Mac, so answer them in
// the Claude app when Remote Control is on.
const REMOTE = !/^(127\.0\.0\.1|localhost)$/.test(location.hostname);
function sessionDo(op, it, force) {
  if (op === "jump" && REMOTE) {
    if (data.remoteControl) { window.open("https://claude.ai/code", "_blank", "noopener"); return toast(`Open ${repo(it.repo).slug}/${it.id} in the Claude app's session list to answer it.`, null, 9000); }
    return toast("Its session runs in tmux on your Mac. To answer from your phone, start sessions with Remote Control on: export YAY_REMOTE_CONTROL=1, then restart the board.", null, 12000);
  }
  return onCard(it, SESSION[op], async () => {
    const r = await api.session(op, it.repo, it.id, force);
    if (op === "stop") toast(`Stopped Claude on ${it.id}`);
    else if (REMOTE) toast(`Started ${it.id} on your Mac${data.remoteControl ? ": it shows up in the Claude app" : ""}`);
    else if (r.shown) toast(`${op === "start" ? "Started" : "Opened"} ${it.id} in iTerm2`);
    else toast(r.attach ? `Claude runs in tmux. To see it, run in iTerm2: ${r.attach}` : `Claude is on ${it.id}`, null, 15000);
  });
}

$("lanes").addEventListener("click", (e) => {
  const b = e.target.closest("button"); if (!b) return;
  if (b.dataset.do === "fold") { const g = b.dataset.g; folds.set(g, b.getAttribute("aria-expanded") !== "true"); return render(); }
  if (b.dataset.do === "fill") {
    const ready = nowGroups().find((g) => g[0] === "ready")[2].slice(0, Number(b.dataset.n) || 1);
    return onButton(b, "Starting…", () => queueItems(ready));
  }
  const c = b.closest("[data-id]"); const it = c && find(c.dataset.repo, c.dataset.id); if (!it || busy.has(key(it))) return;
  if (b.dataset.do === "menu") return itemMenu(b, it);
  if (b.dataset.do === "unqueue") return onCard(it, "Removing…", () => api.unqueue(it.repo, it.id));
  const kind = (action(it) || [])[2];
  if (kind === "pr") openPr(it); else if (kind) sessionDo(kind, it);
});
$("tabs").addEventListener("click", (e) => {
  const v = e.target.dataset.view; if (!v || v === view) return;
  const all = focusOne(); view = v; render();
  if (all !== focusOne() || v === "now") refresh(true);
});
$("opts").addEventListener("click", (e) => {
  const b = e.target.closest("button"); if (!b) return;
  const all = focusOne();
  if (b.dataset.layout) { layout = b.dataset.layout; keep("yay-layout", layout); }
  else if (b.dataset.scope) { scope = b.dataset.scope; keep("yay-scope", scope); }
  else return;
  render();
  if (all !== focusOne()) refresh(true);
});
addEventListener("resize", () => { const all = focusOne(); clearTimeout(render.r); render.r = setTimeout(() => { render(); if (all !== focusOne()) refresh(true); }, 150); });
$("q").addEventListener("input", (e) => { query = e.target.value.trim().toLowerCase(); render(); });
$("plugins").addEventListener("click", (e) => {
  const s = e.target.closest("[data-plug]")?.dataset.plug; if (!s) return;
  if (focusOne()) { nowPlug = nowPlug === s ? "" : s; return render(); }
  if (s === data.home) return;
  if (shown.includes(s)) { shown = shown.filter((x) => x !== s); render(); return refresh(); }
  shown = [...shown, s]; loadingRepos.add(s); render();
  refresh(true).finally(() => { loadingRepos.delete(s); render(); });
});
$("notify").onclick = () => { try { Notification.requestPermission().then(render); } catch (e) {} };
$("waiting").onclick = () => { const w = document.querySelector(".wait .act"); if (w) { w.scrollIntoView({ block: "center", behavior: "smooth" }); w.focus(); } };
$("discard").onclick = () => onButton($("discard"), "Discarding…", async () => {
  try { for (const r of [...new Set(pending.map((p) => p.repo))]) await api.discard(r); } finally { await refresh(); }
});
$("save").onclick = () => onButton($("save"), "Saving and opening PR…", async () => {
  try {
    const out = [];
    let skipped = "", url = "";
    for (const r of [...new Set(pending.map((p) => p.repo))]) {
      const res = await api.save(r);
      if (res.pr) { out.push(`${repo(r).name} #${res.pr}`); url = res.url || url; } else skipped = res.skipped;
    }
    toast(out.length ? `Roadmap PR: ${out.join(", ")}. It waits for a dev's review.` : `Committed on the docs branch, but not pushed (${skipped}). Save again once that's fixed.`, url ? { href: url, text: "Open PR" } : null);
  } finally { await refresh(); }
});
$("add").onclick = () => {
  const r = repo(focusOne() ? nowPlug || data.home : shown[0]);
  const opts = r.sprints.filter((s) => s.end >= data.today).map((s) => `<option value="${esc(s.n)}">Sprint ${esc(s.n)} · ${fmt(s.start)}</option>`).join("");
  ask(`New item in ${r.name}`, `<label>Title<input name="title" required placeholder="Gift message on the order email"></label>
    <div class="row"><label>Sprint<select name="sprint">${opts}<option value="later" selected>Later</option></select></label>
    <label>Size<select name="size"><option value="S">S · about a day</option><option value="M" selected>M · a day and a half</option><option value="L">L · two to three days</option></select></label></div>
    <label>Why<input name="why" placeholder="3 support tickets this month"></label>
    <label>Done when<textarea name="acceptance" placeholder="What a merchant can see or do when it's done"></textarea></label>`, "Add item", (v) => {
    edit({ repo: r.slug, id: "-" }, "add", v);
  });
};

function legend() {
  const row = (sym, label) => `<li>${sym}<span>${label}</span></li>`;
  const meaning = { todo: "Not started", bs: "Brainstormed, no plan yet", plan: "Planned, not built", build: "Being built", review: "PR waiting for review", done: "Merged" };
  if (innerWidth <= 900) $("legend").open = false;
  $("legend").innerHTML = `<summary>Legend</summary>
    <p>Stage</p><ul>${COLS.map(([k, n]) => row(glyph(k), `<b>${n}</b> ${meaning[k]}`)).join("")}</ul>
    <p>Pull request</p><ul>${Object.keys(PRS).map((s) => row(prBadge(null, s), "")).join("")}${Object.keys(CIS).map((c) => row(ciBadge(c), CIS[c])).join("")}</ul>
    <p>Claude session</p><ul>${row('<span class="claude s-running"><i></i></span>', "Working")}${row('<span class="claude s-waiting"><i></i></span>', "Needs your answer: a question or a permission")}${row('<span class="claude s-idle"><i></i></span>', "Your turn: finished, waiting for you")}${row('<span class="claude s-stalled"><i></i></span>', "No activity: running, but no tool use for 20 min")}${row('<span class="claude s-open"><i></i></span>', "Session open: its window is there, its state isn't tracked")}</ul>
    <p>Card</p><ul>${row('<span class="size">S</span><span class="size">M</span><span class="size">L</span>', "Size: 1, 1.5, 2.5 days")}${row(`<span class="ver">${ic.tag}v1.2.0</span>`, "Target version")}${row('<span class="lg-card dirty"></span>', "Unsaved change")}${row('<span class="lg-card dropped"></span>', "Dropped")}</ul>`;
}

async function refresh(visible) {
  if (refresh.busy && !visible) return;
  refresh.busy = true;
  const p = Promise.all([api.load(focusOne() ? ["all"] : shown), view === "now" ? api.sessions().catch(() => []) : Promise.resolve(ended)]);
  try { const [d, s] = await (visible ? track(p) : p); data = d; pending = d.pending || []; ended = (s || []).filter((x) => x.state === "ended"); loadError = ""; } catch (err) { loadError = err.message; toast(err.message); }
  refresh.busy = false;
  render();
}

function readToken() {
  try { const m = location.hash.match(/t=([\w-]+)/); if (m) { sessionStorage.setItem("yay-token", m[1]); history.replaceState(null, "", location.pathname); return true; } } catch (e) {}
  return false;
}
addEventListener("hashchange", () => { if (readToken()) refresh(true); });

(async () => {
  readToken();
  $("lanes").innerHTML = skeleton();
  try { data = await track(api.load([])); pending = data.pending || []; } catch (err) { loadError = err.message; toast(err.message); }
  shown = [data.home || (data.repos[0] || {}).slug].filter(Boolean);
  legend();
  await refresh(true);
  setInterval(() => { if ($("modal").hidden && $("menu").hidden) refresh(); }, 10000);
})();
}
