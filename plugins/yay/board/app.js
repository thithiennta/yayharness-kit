{
const COLS = [["todo", "To do"], ["bs", "Brainstorm"], ["plan", "Plan"], ["build", "Build"], ["review", "Review"], ["done", "Done"]];
// yayh's stage is the next step; the column is what's already there: a brainstorm (decide, plan),
// a plan not started (implement), work in progress, a PR.
const STAGE = { todo: "todo", brainstorm: "todo", decide: "bs", plan: "bs", implement: "plan", draft: "plan", ready: "plan", continue: "build", "in-progress": "build", debug: "build", fix: "build", finished: "review", "in-review": "review", review: "review", done: "done", shipped: "done" };
// What's already there, on an item's line: only while it's under way.
const FILL = { todo: 0, bs: 0.25, plan: 0.5, build: 0.75, review: 0.9, done: 1 };
const DAYS = { S: 1, M: 1.5, L: 2.5 };
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const fmt = (d) => new Date(d + "T00:00:00").toLocaleDateString("en-GB", { day: "numeric", month: "short" });
const ic = {
  pr: '<svg viewBox="0 0 16 16"><circle cx="4" cy="3.5" r="1.5"/><circle cx="4" cy="12.5" r="1.5"/><circle cx="12" cy="12.5" r="1.5"/><path d="M4 5v6M12 11V6.5A2 2 0 0 0 10 4.5H7.5M9 3 7.5 4.5 9 6"/></svg>',
  pass: '<svg class="ci" viewBox="0 0 16 16"><path d="m3.5 8.5 3 3 6-7"/></svg>',
  fail: '<svg class="ci" viewBox="0 0 16 16"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7"/></svg>',
  pending: '<svg class="ci" viewBox="0 0 16 16"><circle cx="8" cy="8" r="5"/><path d="M8 5.5V8l1.8 1.2"/></svg>',
  play: '<svg viewBox="0 0 16 16"><path d="M5 3.5v9l7-4.5z"/></svg>',
  jump: '<svg viewBox="0 0 16 16"><path d="M6 3.5h6.5V10M12.5 3.5 4 12"/></svg>',
  reply: '<svg viewBox="0 0 16 16"><path d="M2.5 4.5h11v6h-6l-3 2.5v-2.5h-2z"/></svg>',
  warn: '<svg class="i-warn" viewBox="0 0 16 16"><path d="M8 2.5 14 13H2z"/><path d="M8 6.5v3M8 11.3v.2"/></svg>',
  dots: '<svg viewBox="0 0 16 16"><circle cx="3.5" cy="8" r=".9" fill="currentColor"/><circle cx="8" cy="8" r=".9" fill="currentColor"/><circle cx="12.5" cy="8" r=".9" fill="currentColor"/></svg>',
  later: '<svg viewBox="0 0 16 16"><rect x="2.5" y="3.5" width="11" height="10" rx="2"/><path d="M2.5 6.5h11M5.5 2v3M10.5 2v3"/></svg>',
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
// The server's whole board; `data` is the part for the plugins you chose (kept in this browser).
let full = data;
let chosen = null;
try { const v = JSON.parse(localStorage.getItem("yay-plugins") || "null"); if (Array.isArray(v) && v.length) chosen = v; } catch (e) {}
let picking = false;
function narrow() {
  const on = (slug) => !chosen || chosen.includes(slug);
  data = { ...full, repos: full.repos.filter((r) => on(r.slug)), items: full.items.filter((i) => on(i.repo)), queue: (full.queue || []).filter((q) => on(q.repo)) };
}
const pref = (k, d, ok) => { try { const v = localStorage.getItem(k); return ok.includes(v) ? v : d; } catch (e) { return d; } };
const keep = (k, v) => { try { localStorage.setItem(k, v); } catch (e) {} };
let layout = pref("yay-layout", "board", ["board", "columns"]);
let scope = pref("yay-scope", "current", ["current", "next", "later", "all"]);
let tab = "";
const folds = new Map();
// Phones always get the board: six kanban columns don't fit.
const mode = () => (innerWidth <= 600 ? "board" : layout);
let plug = "";
let showQuiet = false;
const alerted = new Set();
let firstLoad = true;
let loadError = "";
let query = "";
const busy = new Map();
let loads = 0;
const key = (it) => it.repo + "/" + it.id;
const spin = '<span class="spin" aria-hidden="true"></span>';
const hit = (it) => !query || (it.id + " " + it.title).toLowerCase().includes(query);

function track(p) {
  loads++; $("bar").hidden = false;
  return p.finally(() => { if (--loads === 0) $("bar").hidden = true; });
}

// An item's action shows on it while it runs, then a tick with what happened while the board catches up.
// `quick` (an action that changes nothing on the board) clears the tick after a moment without a fresh read.
async function onCard(it, label, fn, done, quick) {
  const k = key(it);
  busy.set(k, { label, t0: Date.now() }); render();
  try {
    const r = await track(fn());
    if (done) { busy.set(k, { label: typeof done === "function" ? done(r) : done, ok: true }); render(); }
  } catch (err) { toast(err.message); }
  const shown = new Promise((ok) => setTimeout(ok, 1200));
  if (quick) { await shown; refresh(); } else await Promise.all([refresh(true), shown]);
  busy.delete(k); render();
}
const busyView = (it) => {
  const b = busy.get(key(it));
  return b ? `<span class="bz${b.ok ? " ok" : ""}" data-k="${esc(key(it))}" role="status">${b.ok ? ic.pass : spin}<span class="bz-l">${esc(b.label)}</span></span>` : "";
};
// Every second: a step that takes long says so, and a tooltip whose anchor re-rendered goes away.
setInterval(() => {
  busy.forEach((b, k) => {
    const s = Math.round((Date.now() - b.t0) / 1000);
    if (b.ok || s < 8) return;
    document.querySelectorAll(`.bz[data-k="${CSS.escape(k)}"]`).forEach((el) => { el.classList.add("slow"); el.querySelector(".bz-l").textContent = `${b.label} ${s}s`; });
  });
  if (tipAt && !tipAt.isConnected) hideTip();
}, 1000);

async function onButton(b, label, fn) {
  const was = b.innerHTML; b.disabled = true; b.innerHTML = spin + label;
  try { await track(fn()); } catch (err) { toast(err.message); }
  b.disabled = false; b.innerHTML = was;
}

const skeleton = () => `<div class="desk"><div class="plist">${'<div class="sk"></div>'.repeat(4)}</div><aside class="rail"><div class="sk"></div></aside></div>`;

const api = {
  load: (fresh) => call("GET", "/api/board?repos=all" + (fresh ? "&fresh=1" : "")),
  queue: (repo, ids) => call("POST", "/api/session/queue", { repo, ids }),
  unqueue: (repo, id) => call("POST", "/api/session/unqueue", { repo, id }),
  session: (op, repo, id, opts) => call("POST", "/api/session/" + op, { repo, id, ...(opts || {}) }),
  pr: (repo, pr) => call("POST", "/api/pr", { repo, pr }),
  accept: (repo, id, item) => call("POST", "/api/plan/accept", { repo, id, item }),
  run: (body) => call("POST", "/api/run", body),
  retarget: (repo, pr) => call("POST", "/api/pr/retarget", { repo, pr }),
  pull: (repo) => call("POST", "/api/pull", { repo }),
  runOp: (op, id) => call("POST", "/api/run/" + op, id ? { id } : {}),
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
const col = (it) => STAGE[it.stage] || "todo";
const isDone = (it) => col(it) === "done";
const live = (it) => it.session && it.session !== "-";
const URGENT = /^(waiting|stalled|idle)$/;
// The run going on this plugin that sprint n can join (same plugin, not one of its sprints yet), or null.
const runJoin = (r, n) => {
  const x = data.run && data.run.live && data.run.repo === r.slug ? data.run : null;
  const m = x && x.scope.match(/^sprint=(.*)$/);
  return x && !(m && m[1].split(",").includes(n)) ? x : null;
};
const runGate = (it) => (data.run && data.run.live && data.run.repo === it.repo && data.run.items.find((x) => x.id === it.id && x.state === "waiting")) || null;
// A session waiting on you; one that finished with its PR open leaves the PR to review, not a turn to take.
const asks = (it) => (URGENT.test(it.session) && !(it.session === "idle" && col(it) === "review")) || !!runGate(it);
const failing = (it) => it.ci === "fail" && /^(open|draft)$/.test(it.prstate) && !isDone(it);
// The roadmap files' order (its priority); items not on the roadmap (plans, bugs) after it.
const rankOf = (it) => (/^[0-9]+$/.test(it.rank) ? Number(it.rank) : Infinity);
const byRank = (a, b) => rankOf(a) - rankOf(b) || a.id.localeCompare(b.id, "en", { numeric: true });
const queued = (it) => (data.queue || []).some((q) => q.repo === it.repo && q.id === it.id);
// Items with no sprint belong to the current one.
const spOf = (it) => { const r = repo(it.repo); return it.sprint === "-" && r.current && r.current !== "-" ? r.current : it.sprint; };
const current = (it) => spOf(it) === repo(it.repo).current || it.sprint === "-";

// A teammate claimed it from their board, or has a PR open for it: yours doesn't offer to start it.
const takenBy = (it) => (it.claim && it.claim !== "-" ? it.claim.split(",")[0] : it.prby && it.prby !== "-" ? it.prby : "");
const taken = (it) => !!takenBy(it) && !live(it);
// Yours: you claimed it, your open PR names it, or a session on this machine works on it.
const isMine = (it) => it.mine === "yes" || it.mine === "pr" || live(it);
const YOU = `<span class="you" title="You're on it">You</span>`;
// Who is on it, the same everywhere: You, else whoever took it or owns it.
const who = (it) => isMine(it) ? YOU : takenBy(it) ? avatar(takenBy(it)) : it.owner && it.owner !== "-" ? avatar(it.owner) : "";
const takenWhy = (it) => (it.claim && it.claim !== "-" ? `claimed by @${takenBy(it)}` : `PR #${it.pr} by @${takenBy(it)}`);

// The item's next step, from `yayh next`: what pressing it runs. "" when there's nothing to start.
function step(it) {
  // A merged PR on an unfinished item means its files lag behind (the plan isn't marked done): nothing to start.
  if (isDone(it) || /^gh pr view/.test(it.next) || it.prstate === "merged") return "";
  // No next step from yayh: only an item not started yet has one (its brainstorm).
  if (it.next === "-" && col(it) !== "todo") return "";
  const n = it.next === "-" ? "/yay:brainstorm" : it.next;
  return /^\/yay:brainstorm/.test(n) ? "Brainstorm"
    : /^\/yay:plan/.test(n) ? (it.stage === "decide" ? "Pick a direction" : "Write the plan")
    : /^\/yay:implement .*--continue/.test(n) ? "Continue building"
    : /^\/yay:implement/.test(n) ? "Start building"
    : /^\/yay:debug/.test(n) ? "Find the cause"
    : /^\/yay:fix/.test(n) ? "Fix it"
    : /^git push/.test(n) ? "Open the PR" : "";
}

// The one thing to do now. A session still working or asking keeps you on it; one that finished its step
// (or a window whose state isn't tracked) offers the next step, which starts in a new session.
function action(it) {
  if (it.session === "waiting") return ["answer", ic.reply + "Answer Claude", "jump"];
  if (it.session === "running" || it.session === "stalled") return ["", ic.jump + "Open session", "jump"];
  if (stacked(it) && !live(it)) return ["", ic.pr + "Retarget PR", "retarget"];
  if (/^gh pr view/.test(it.next)) return ["", ic.pr + (isMine(it) ? "Open PR" : "Review PR"), "pr"];
  const s = taken(it) ? "" : step(it);
  if (live(it)) return s ? ["", ic.play + s, "next"] : ["", ic.jump + "Open session", "jump"];
  return s ? ["", ic.play + s, "start"] : null;
}
// An item with a session always has a way into it, next to whatever its main button does.
// Buttons: btn (32px) or btn sm (28px); primary (one per place), plain (outlined), ghost, urgent (Answer only), icon.
const actBtn = (a, main) => `<button class="btn sm ${a[0] === "answer" ? "urgent" : main ? "primary" : ""}" data-do="${a[2]}" title="${esc(a[1].replace(/<svg[\s\S]*?<\/svg>/, ""))}">${a[1]}</button>`;
const peek = (it, a) => (live(it) && (!a || a[2] !== "jump") ? `<button class="btn sm ghost icon" data-do="jump" title="Open session" aria-label="Open the session of ${esc(it.id)}">${ic.jump}</button>` : "");
const startable = (it) => (action(it) || [])[2] === "start" && !live(it);

const PRS = { open: "Open", draft: "Draft", merged: "Merged", closed: "Closed" };
const CIS = { pass: "Checks passing", fail: "Checks failing", pending: "Checks running" };
// The item's PR, the same everywhere: #n with its checks (✓ ✗ ●), purple once merged, grey as a draft.
const prChip = (it) => {
  if (!it.pr || it.pr === "-") return "";
  const st = PRS[it.prstate] ? it.prstate : "open", c = CIS[it.ci] && /^(open|draft)$/.test(st) ? it.ci : "";
  // A click opens it on GitHub (the row's own click opens the drawer, not a link).
  const web = (docsOf(it).find((d) => d.kind === "web") || {}).url, tag = web ? "a" : "span";
  return `<${tag} class="prc ${esc(st)}${c ? " ci-" + c : ""}"${web ? ` href="${esc(`${web}/pull/${encodeURIComponent(it.pr)}`)}" target="_blank" rel="noopener"` : ""} title="${esc(`Pull request #${it.pr}: ${PRS[st].toLowerCase()}${c ? ", " + CIS[c].toLowerCase() : ""}${web ? ". Open on GitHub" : ""}`)}">${c ? ic[c] : ""}#${esc(it.pr)}</${tag}>`
    + (it.more && it.more !== "-" ? `<span class="prmore" title="More open pull requests name this item">+${esc(it.more)}</span>` : "");
};
// Where the item is, in grey: the columns' words. Colour is only for what it needs (its dot and why).
const stageTag = (it) => (/^(todo|done)$/.test(col(it)) ? "" : `<span class="stg">${COLS.find(([k]) => k === col(it))[1]}</span>`);
const facts = (it, long) => [it.size && it.size !== "-" ? (long ? "Size " : "") + esc(it.size) : "", it.target && it.target !== "-" ? `v${esc(it.target)}` : ""].filter(Boolean).join(" · ");

const SESS = { running: "Claude working", waiting: "Needs your answer", idle: "Your turn", open: "Session open", stalled: "No activity" };
const ago = (iso) => {
  if (!iso || iso === "-") return "";
  const m = Math.max(0, Math.round((Date.now() - new Date(iso)) / 6e4));
  return m < 60 ? `${m}m` : m < 1440 ? `${Math.round(m / 60)}h` : `${Math.round(m / 1440)}d`;
};

// One dot per item, Desk's colors: red needs you, amber waits for review, blue works, ring ready, dashed to do, green done.
const DOTS = [["need", "needs you"], ["review", "review ready"], ["work", "working"], ["ready", "ready"], ["todo", "to do"], ["done", "done"]];
function dotOf(it) {
  if (isDone(it)) return "done";
  if (asks(it) || failing(it)) return "need";
  if (/^(running|open)$/.test(it.session) || taken(it) || col(it) === "build") return "work";
  if (col(it) === "review" || /^(open|draft)$/.test(it.prstate)) return "review";
  return current(it) && startable(it) ? "ready" : "todo";
}
const dot = (k) => `<i class="dot d-${k}" aria-hidden="true"></i>`;
// An item whose status just changed (Claude asked, finished, a PR opened) flashes once where it shows.
const seenDot = new Map(), changedAt = new Map();
function noteChanges() {
  for (const it of data.items) {
    const k = key(it), d = dotOf(it);
    if (seenDot.has(k) && seenDot.get(k) !== d) changedAt.set(k, Date.now());
    seenDot.set(k, d);
  }
}
const flash = (it) => (Date.now() - (changedAt.get(key(it)) || 0) < 4000 ? " flash" : "");

// Its open PR still targets a branch that merged: it must move to the base before it merges.
const stacked = (it) => !!it.base && it.base !== "-" && /^(open|draft)$/.test(it.prstate);

// Why an item is where it is, in a few words.
function why(it) {
  const g = runGate(it);
  if (g) return g.reason;
  if (it.session === "waiting") return it.ask && it.ask !== "-" ? it.ask : "Asked for a permission or a choice";
  if (it.session === "stalled") return `No activity for ${ago(it.active)}`;
  if (it.session === "idle") return asks(it) ? "Your turn: Claude finished" : `Claude finished: PR #${it.pr} waits for review`;
  if (stacked(it)) return `Base PR merged: PR #${it.pr} still targets ${it.base}`;
  if (failing(it)) return `Checks failing on PR #${it.pr}`;
  if (taken(it)) return `Taken: ${takenWhy(it)}`;
  if (SESS[it.session]) return SESS[it.session];
  return col(it) === "review" && /^(open|draft)$/.test(it.prstate) ? `PR #${it.pr} waits for review` : "";
}
// Why, in its dot's colour: red when it needs you, amber when a PR waits.
const whyLine = (it, cls) => { const w = why(it); return w ? `<span class="why w-${dotOf(it)}${cls ? " " + cls : ""}" title="${esc(w)}">${esc(w)}</span>` : ""; };

// One item from each plugin in turn, so "Start next N" moves every plugin, not the first one.
function fair(list) {
  const by = new Map();
  for (const i of list) { if (!by.has(i.repo)) by.set(i.repo, []); by.get(i.repo).push(i); }
  const out = [], queues = [...by.values()];
  for (let n = 0; out.length < list.length; n++) for (const q of queues) if (q[n]) out.push(q[n]);
  return out;
}

// The rail: what needs a person, across every plugin (or the one picked), most urgent first.
function railGroups() {
  const items = data.items.filter((i) => (!plug || i.repo === plug) && hit(i) && i.stage !== "shipped");
  const since = (a, b) => (a.since || "").localeCompare(b.since || "");
  const q = (data.queue || []).filter((x) => !plug || x.repo === plug).map((x, n) => ({ ...(find(x.repo, x.id) || { repo: x.repo, id: x.id, title: "", stage: "todo" }), _q: n + 1, since: x.added }));
  return [
    ["needs", "Needs you", [...items.filter((i) => asks(i)).sort(since), ...items.filter((i) => (failing(i) || stacked(i)) && !asks(i))]],
    ["ready", "Ready", fair(items.filter((i) => current(i) && startable(i) && !failing(i) && !queued(i)))],
    ["working", "Working", [...items.filter((i) => /^(running|open)$/.test(i.session)), ...q]],
    ["waiting", "Waiting", items.filter((i) => (!live(i) || !asks(i) && i.session === "idle") && !failing(i) && (taken(i) || (col(i) === "review" && /^(open|draft)$/.test(i.prstate))))],
  ];
}

function railRow(it, g) {
  const b = busy.get(key(it));
  const a = it._q ? ["", "Remove", "unqueue"] : g === "ready" || g === "needs" || g === "working" ? action(it) : null;
  const note = it._q ? `<span class="why">#${it._q} in the queue: starts when a slot frees up</span>` : whyLine(it);
  const age = g === "needs" || it._q ? ago(it.session === "stalled" ? it.active : it.since) : "";
  return `<div class="rrow${it.session === "waiting" ? " wait" : ""}${b ? " busy" : ""}${flash(it)}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    ${dot(dotOf(it))}<span class="r-main"><span class="r-head"><span class="r-plug">${esc(repo(it.repo).name)}</span><span class="r-id">${esc(it.id)}</span>${prChip(it)}${who(it)}${age ? `<span class="r-age">${age}</span>` : ""}</span><span class="r-title">${esc(it.title)}</span>${note}</span>
    ${b ? busyView(it) : (a ? actBtn(a) : "") + peek(it, a)}
    <button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button>
  </div>`;
}

function rail(groups) {
  if (!groups.some((g) => g[0] === tab)) tab = "";
  const on = tab || (groups.find((g) => g[2].length) || groups[0])[0];
  const [, , list] = groups.find((g) => g[0] === on);
  const free = data.slots ? Math.max(0, data.slots.max - data.slots.working) : 0;
  const fill = on === "ready" && list.length && data.slots ? `<button class="btn fill" data-do="fill" data-n="${Math.min(free || 1, list.length)}" title="Start the top items, one per plugin in turn, or queue them when every slot is busy">${ic.play}${free ? `Start next ${Math.min(free, list.length)}` : "Queue the next one"}</button>` : "";
  const empty = { needs: "Nothing needs you right now.", ready: "Nothing ready in this sprint.", working: "No Claude session working.", waiting: "Nothing waiting on others." }[on];
  return `<aside class="rail"><div class="r-tabs" role="tablist">${groups.map(([k, name, l]) => `<button role="tab" data-tab="${k}" aria-selected="${k === on}" class="${k === "needs" && l.length ? "hot" : ""}">${name}<span class="n">${l.length}</span></button>`).join("")}</div>
    ${fill ? `<div class="r-fill">${fill}</div>` : ""}${on === "working" && data.run && data.run.live ? `<p class="r-run">Run: ${esc(RUN[data.run.mode] ? RUN[data.run.mode][1] : data.run.mode)} ${esc(repo(data.run.repo).name)} ${esc(data.run.scope.replace(/^sprint=/, "Sprint ").replace(/^target=/, "v"))}</p>` : ""}
    <div class="r-list">${list.slice(0, 40).map((i) => railRow(i, on)).join("") || `<p class="r-empty">${empty}</p>`}</div>
    ${list.length > 40 ? `<p class="r-empty">and ${list.length - 40} more</p>` : ""}
    ${data.slots ? `<p class="r-foot" title="Change it with: yayh session max <n>">Up to ${data.slots.max} sessions at once: ${data.slots.max - data.slots.working > 0 ? `${data.slots.max - data.slots.working} free` : "all busy, new ones queue"}</p>` : ""}</aside>`;
}

// A plugin card: its target version, what it needs now, then its sprints as folding chunks.
const vnum = (v) => v.split(/[.-]/).map((x) => Number(x) || 0);
const vcmp = (a, b) => { const x = vnum(a), y = vnum(b); for (let n = 0; n < Math.max(x.length, y.length); n++) if ((x[n] || 0) !== (y[n] || 0)) return (x[n] || 0) - (y[n] || 0); return 0; };
function target(items) {
  const open = items.filter((i) => !isDone(i) && i.target && i.target !== "-");
  const pick = (l) => l.map((i) => i.target).sort(vcmp)[0];
  const t = pick(open.filter(current)) || pick(open);
  if (!t) return null;
  const all = items.filter((i) => i.target === t);
  return { v: t, done: all.filter(isDone).length, total: all.length };
}

function itemRow(it) {
  const b = busy.get(key(it)), k = dotOf(it);
  const tip = [it.id, it.title, facts(it, true), why(it)].filter(Boolean).join(" · ");
  return `<div class="irow${b ? " busy" : ""}${flash(it)}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}" title="${esc(tip)}">
    ${dot(k)}<span class="i-id">${esc(it.id)}</span><span class="i-main"><span class="i-title">${esc(it.title)}</span>${k === "need" || k === "review" ? whyLine(it) : ""}</span>
    ${stageTag(it)}${busyView(it)}${prChip(it)}${who(it)}${b ? "" : peek(it)}
    <button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button>
  </div>`;
}

// Run a sprint one item at a time (yayh session run): which runs a sprint's items allow, and its strip.
const RUN = { brainstorm: ["Brainstorm the sprint", "Brainstorming"], plan: ["Plan the sprint", "Planning"], build: ["Build the sprint", "Building"], items: ["Finish each item", "Finishing each item of"] };
function runModes(rows) {
  const n = { brainstorm: 0, plan: 0, build: 0, items: 0 };
  for (const i of rows) {
    if (!/^R-/.test(i.id) || isDone(i) || col(i) === "review") continue;
    n.items++;
    const m = (i.next || "").match(/^\/yay:(brainstorm|plan|implement)\b/);
    if (m) n[m[1] === "implement" ? "build" : m[1]]++;
  }
  return Object.fromEntries(Object.entries(n).filter(([, c]) => c));
}
function runStrip(r) {
  const x = data.run;
  if (!x || x.repo !== r.slug) return "";
  const done = x.items.filter((i) => i.state === "done").length, skipped = x.items.filter((i) => i.state === "skipped").length;
  const cur = x.items.find((i) => i.state !== "done" && i.state !== "skipped");
  const what = `${RUN[x.mode] ? RUN[x.mode][1] : x.mode} ${x.scope.replace(/^sprint=/, "Sprint ").replace(/^target=/, "v")}`;
  if (!x.live) {
    if (!cur && Date.now() - Date.parse(x.started) > 864e5) return "";
    return `<div class="notice">${dot(cur ? "todo" : "done")}<span>${esc(what)}: ${cur ? `stopped at ${esc(cur.id)}` : "finished"} · ${done} done${skipped ? `, ${skipped} skipped` : ""}</span>${cur ? `<button class="btn sm" data-do="runcontinue">${ic.play}Continue</button>` : ""}</div>`;
  }
  const work = x.items.filter((i) => i.state === "running").length, waits = x.items.filter((i) => i.state === "waiting");
  const head = `<div class="notice${waits.length ? " t-need" : ""}">${dot(waits.length ? "need" : "work")}<span>${esc(what)} · ${done}/${x.items.length} done${work ? ` · ${work} working` : ""}${waits.length ? ` · ${waits.length} waiting for you` : ""}</span><button class="btn sm ghost" data-do="runlog">Log</button><button class="btn sm ghost" data-do="runstop">${ic.stop}Stop</button></div>`;
  return head + waits.map((w) => gateRow(r, w)).join("");
}
// One gate of the run: its reason (the advisor's recommendation included) and the button that settles it.
function gateRow(r, w) {
  const it = find(r.slug, w.id), pr = (w.reason.match(/\(PR #([0-9]+)\)$/) || [])[1];
  const b = /^accept P-[0-9]+/.test(w.reason) ? `<button class="btn sm urgent" data-do="runaccept" data-plan="${esc(w.reason.split(/[ :]/)[1])}">Accept plan</button>`
    : /^its base PR merged/.test(w.reason) && it ? `<button class="btn sm urgent" data-do="retarget">${ic.pr}Retarget</button>`
    : pr && it ? `<button class="btn sm urgent" data-do="pr">${ic.pr}Open PR</button>`
    : it && live(it) ? `<button class="btn sm urgent" data-do="jump">${ic.jump}Answer</button>` : "";
  const [why, rec] = w.reason.split(" · Recommended: ");
  return `<div class="notice t-need" data-repo="${esc(r.slug)}" data-id="${esc(w.id)}">${dot("need")}<span><b>${esc(w.id)}</b> ${esc(why)}${rec ? `<br><i>Recommended: ${esc(rec)}</i>` : ""}</span>${b}<button class="btn sm ghost" data-do="runskip">Skip</button></div>`;
}
// The checkout's base branch lacks commits that are on GitHub (a merged roadmap PR, say): the board reads it.
function behindLine(r) {
  const x = (data.behind || {})[r.slug];
  return x ? `<div class="notice">${ic.warn}<span>${esc(x.base)} is ${x.n} commit${x.n === 1 ? "" : "s"} behind GitHub: the board shows the old files</span><button class="btn sm" data-do="pull" data-repo="${esc(r.slug)}">Pull</button></div>` : "";
}
function runMenu(b) {
  const r = repo(b.dataset.repo), n = b.dataset.sp;
  const join = runJoin(r, n), modes = runModes(data.items.filter((i) => i.repo === r.slug && spOf(i) === n));
  if (join) for (const m of Object.keys(modes)) if (m !== join.mode) delete modes[m];
  menu(b, [`${r.name} · ${n === "later" ? "Later" : "Sprint " + n}`, ...Object.entries(modes).map(([m, c]) => ({ icon: ic.play, label: `${RUN[m][0]} · ${c}`, run: () => runAsk(r, n, m) }))]);
}
async function runAsk(r, n, mode) {
  const body = { repo: r.slug, mode, sprint: n }, join = runJoin(r, n);
  let p;
  toast(`Checking ${r.name}'s ${n === "later" ? "Later items" : "Sprint " + n}…`, null, 60000);
  try { p = await api.run(body); } catch (err) { return toast(err.message); }
  $("toast").hidden = true;
  const chain = (id) => p.chains.filter((c) => c.id === id).map((c) => ` <i>builds on ${esc(c.dep)}</i>`).join("");
  const many = `${p.items.length} item${p.items.length === 1 ? "" : "s"}`;
  ask(`${join ? "Add to the run" : RUN[mode][0]}: ${r.name}, ${n === "later" ? "Later" : "Sprint " + n}`,
    `<p>${join ? `${many} join the run going, alongside its other items.` : mode === "items" ? `${many}, all at once up to your session limit, each in its own Claude session, until each PR is ready to merge. It stops only where you decide.` : `${many}, one at a time, each in its own Claude session. When one asks you something or stops short, the run waits for you.`}</p>
    <ol class="run-list">${p.items.map((i) => `<li><b>${esc(i.id)}</b> ${esc(i.title)}${chain(i.id)}</li>`).join("")}</ol>
    ${p.skips.length ? `<p>Skipped: ${p.skips.map((s) => `${esc(s.id)} (${esc(s.reason)})`).join(", ")}</p>` : ""}`,
    join ? "Add to the run" : "Start the run", async () => {
      try { const res = await api.run({ ...body, yes: true }); toast(res.added ? "Added to the run going" : `Run started: ${RUN[mode][0].toLowerCase()}`); } catch (err) { toast(err.message); }
      refresh(true);
    });
}
// The run's journal: what it decided for each item and why.
async function runLogView() {
  let l;
  try { l = (await call("GET", "/api/run/log")).log; } catch (err) { return toast(err.message); }
  ask("What the run decided", l.length ? `<ol class="run-list">${l.map((e) => `<li><b>${esc(e.id)}</b> ${esc(e.time.slice(11, 16))} ${esc(e.action)}${e.kind === "auto" ? "" : ` <i>(${esc(e.kind)})</i>`}: ${esc(e.reason)}</li>`).join("")}</ol>` : "<p>Nothing decided yet.</p>", "Close", () => {});
}
async function runDo(op, id) {
  try { await api.runOp(op, id); toast(op === "stop" ? "Run stopped: the sessions stay open" : op === "continue" ? "The run goes on" : "Skipped: the run goes on"); } catch (err) { toast(err.message); }
  refresh(true);
}

function plugCard(r, items) {
  const open = items.filter((i) => i.stage !== "shipped");
  const hot = open.filter((i) => asks(i)).concat(open.filter((i) => (failing(i) || stacked(i)) && !asks(i)));
  const working = open.filter((i) => /^(running|open)$/.test(i.session));
  const next = fair(open.filter((i) => current(i) && startable(i) && !failing(i) && !queued(i)))[0];
  const left = open.filter((i) => !isDone(i));
  const state = hot.length ? "need" : working.length ? "work" : left.length ? "" : "done";
  const t = target(items);
  const top = hot[0] || working[0] || next;
  const ta = top && (failing(top) && !live(top) ? ["", ic.pr + "Open PR", "pr"] : action(top));
  const plus = (l) => (l.length > 1 ? ` <i>+${l.length - 1} more</i>` : "");
  const line = !top ? "" : hot[0] ? esc(`${top.id}: ${why(top)}`) + plus(hot) : working[0] ? esc(`${top.id} ${top.title}: ${SESS[top.session]}`) + plus(working) : esc(`Next: ${top.id} ${top.title}`);
  const groups = [...new Set(items.map(spOf))].sort((a, b) => (a === "-") - (b === "-") || (a === "later") - (b === "later") || Number(a) - Number(b));
  const body = groups.map((n) => {
    const all = items.filter((i) => spOf(i) === n);
    const rows = all.filter((i) => i.stage !== "shipped");
    const done = all.filter(isDone).length;
    const sp = r.sprints.find((x) => x.n === n);
    const ended = sp && data.today && sp.end < data.today;
    const g = r.slug + "|" + n;
    const isOpen = rows.length > 0 && (query ? true : folds.has(g) ? folds.get(g) : n === r.current || rows.some((i) => live(i) || failing(i)));
    const name = n === "later" ? "Later" : n === "-" ? "No sprint" : `Sprint ${n}`;
    const sum = n === "later" || n === "-" ? `${all.length} item${all.length === 1 ? "" : "s"}` : done === all.length ? "Done" : `${done}/${all.length} done`;
    const k = n !== "later" && n !== "-" && done === all.length ? "done" : n === r.current ? "work" : ended ? "need" : "todo";
    const canRun = n !== "-" && (!(data.run && data.run.live) || (runJoin(r, n) && runModes(rows)[data.run.mode])) && Object.keys(runModes(rows)).length;
    return `<div class="chunk${isOpen ? " open" : ""}"><div class="ch-bar"><button class="ch-head" data-do="fold" data-g="${esc(g)}" aria-expanded="${isOpen}"${rows.length ? "" : " disabled"}>
      <svg class="chev" viewBox="0 0 16 16" aria-hidden="true"><path d="m6 4 4 4-4 4"/></svg>${dot(k)}<b>${name}</b><span>${sum}</span>${sp ? `<span class="ch-dates">${fmt(sp.start)} – ${fmt(sp.end)}${n === r.current ? " · now" : ""}</span>` : ""}</button>${canRun ? `<button class="btn sm ghost" data-do="runmenu" data-repo="${esc(r.slug)}" data-sp="${esc(n)}" aria-haspopup="menu" title="Run this sprint one item at a time">${ic.play}Run</button>` : ""}</div>
      ${isOpen ? `<div class="ch-list">${rows.map(itemRow).join("")}</div>` : ""}</div>`;
  }).join("");
  const cur = r.sprints.find((x) => x.n === r.current);
  const used = items.filter((i) => i.sprint === r.current && /^R-/.test(i.id)).reduce((s, i) => s + (DAYS[i.size] || 0), 0);
  return `<section class="pcard${state ? " pc-" + state : ""}">
    <header class="p-head">${state ? dot(state) : ""}<h2>${esc(r.name)}</h2></header>
    <p class="p-target">${t ? `Target ${esc(t.v)} <span>${t.done}/${t.total} done</span>` : "No target version"}</p>
    ${cur ? `<p class="p-sprint">Sprint ${esc(cur.n)} · ${fmt(cur.start)} – ${fmt(cur.end)}<span class="cap${used > r.capacity ? " over" : ""}" title="Planned dev-days against capacity"><span class="cap-bar"><i data-w="${Math.min(100, (used / r.capacity) * 100)}"></i></span>${used}/${r.capacity} days</span></p>` : ""}
    ${behindLine(r)}${runStrip(r)}
    ${top ? `<div class="notice${hot[0] ? " t-need" : ""}" data-repo="${esc(top.repo)}" data-id="${esc(top.id)}">${dot(dotOf(top))}<span>${line}</span>${busy.get(key(top)) ? busyView(top) : (ta ? actBtn(ta, true) : "") + peek(top, ta)}</div>` : ""}
    ${body || `<p class="p-empty">No items</p>`}
  </section>`;
}

function renderBoard(groups) {
  const rank = (s) => (s.includes("pcard pc-need") ? 0 : s.includes("pcard pc-work") ? 1 : s.includes("pcard pc-done") ? 3 : 2);
  const quiet = [];
  const cards = data.repos.filter((r) => !plug || r.slug === plug).map((r) => {
    const items = data.items.filter((i) => i.repo === r.slug && hit(i));
    if (query && !items.length) return "";
    // Nothing open in its current sprint and no session: one line at the end, not a card.
    const busyNow = items.some((i) => live(i) || (current(i) && !isDone(i)));
    if (!busyNow && !query && !plug && !showQuiet) { quiet.push(r); return ""; }
    return plugCard(r, items);
  }).filter(Boolean).sort((a, b) => rank(a) - rank(b));
  if (quiet.length || showQuiet) cards.push(`<button class="quiet-line" data-do="quiet">${showQuiet ? "Hide the plugins with nothing in this sprint" : `${quiet.length} plugin${quiet.length === 1 ? "" : "s"} with nothing in this sprint: ${quiet.map((r) => esc(r.name)).join(", ")}`}</button>`);
  return `<div class="desk"><div class="plist">${cards.join("") || `<div class="calm">Nothing matches.</div>`}</div>${rail(groups)}</div>`;
}

// Columns: a kanban per plugin for one sprint scope.
function sprintFor(r) {
  if (scope === "current") return r.current;
  if (scope === "next") return String(Number(r.current) + 1);
  if (scope === "later") return "later";
  return null;
}
function inScope(it) {
  if (!hit(it) || it.stage === "shipped") return false;
  const want = sprintFor(repo(it.repo));
  if (want === null) return true;
  if (it.sprint === "-") return scope === "current";
  return it.sprint === want;
}
function card(it) {
  const a = action(it), k = col(it), b = busy.get(key(it)), f = facts(it);
  const meta = (f ? `<span class="facts" title="Size · target version">${f}</span>` : "") + prChip(it) + who(it);
  return `<article class="card${b ? " busy" : ""}${flash(it)}${it.session === "waiting" ? " wait" : ""} st-${k}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    <div class="c-top">${dot(dotOf(it))}<span class="c-id">${esc(it.id)}</span><button class="more" data-do="menu" aria-label="Actions for ${esc(it.id)}" aria-haspopup="menu">${ic.dots}</button></div>
    <div class="c-title">${esc(it.title)}</div>
    ${whyLine(it, "c-why")}
    ${meta ? `<div class="c-row">${meta}</div>` : ""}
    ${b ? `<div class="c-busy">${busyView(it)}</div>` : a || live(it) ? `<div class="c-act">${a ? actBtn(a) : ""}${peek(it, a)}</div>` : ""}
  </article>`;
}
function renderColumns() {
  const lanes = data.repos.filter((r) => !plug || r.slug === plug).map((r) => {
    const items = data.items.filter((i) => i.repo === r.slug && inScope(i));
    if (!items.length && !plug) return "";
    const want = sprintFor(r), sp = r.sprints.find((s) => s.n === want);
    const head = want === "later" ? "Later" : want === null ? "Every sprint" : sp ? `Sprint ${sp.n} · ${fmt(sp.start)} – ${fmt(sp.end)}` : `Sprint ${want} isn't planned yet`;
    const cols = COLS.map(([k, name]) => {
      const list = items.filter((i) => col(i) === k);
      return `<section class="col st-${k}"><div class="col-head">${glyph(k)}${name}<span class="n">${list.length}</span></div><div class="stack">${list.map(card).join("") || `<div class="empty">No items</div>`}</div></section>`;
    }).join("");
    return `<section class="lane"><div class="lane-head"><h2>${esc(r.name)}</h2><span>${esc(head)}</span></div><div class="cols">${cols}</div></section>`;
  }).join("");
  return lanes || `<div class="calm">Nothing in this sprint scope.</div>`;
}

// Which plugins the board shows: the first screen until you choose, then the Plugins button.
function picker() {
  const sel = (r) => (chosen ? chosen.includes(r.slug) : false);
  const rows = full.repos.map((r) => {
    const its = full.items.filter((i) => i.repo === r.slug && i.stage !== "shipped");
    const cur = its.filter((i) => i.sprint === r.current && !isDone(i)).length, hot = its.filter((i) => asks(i)).length;
    return `<label class="pk-row"><input type="checkbox" name="plug" value="${esc(r.slug)}"${sel(r) ? " checked" : ""}><b>${esc(r.name)}</b><span>${hot ? `<em>${hot} need${hot === 1 ? "s" : ""} you</em> · ` : ""}${cur} open in sprint ${esc(r.current || "-")}</span></label>`;
  }).join("");
  return `<form class="picker" id="picker"><h2>Which plugins do you want to see?</h2><p>The board shows only these. Change it any time with <b>Plugins</b> at the top.</p>
    <div class="pk-all"><button type="button" class="btn" data-pk="all">Select all</button><button type="button" class="btn" data-pk="none">Clear</button></div>
    <div class="pk-list">${rows}</div>
    <div class="pk-go">${chosen ? `<button type="button" class="btn" data-pk="cancel">Cancel</button>` : ""}<button type="submit" class="btn primary">Show the board</button></div></form>`;
}

function needsStrip(groups) {
  const hot = data.repos.map((r) => [r, groups[0][2].filter((i) => i.repo === r.slug).length]).filter(([, n]) => n);
  if (plug) return `<span class="nd-label n-plain">Showing</span><button class="chip on" data-plug="${esc(plug)}" title="Show every plugin"><b>${esc(repo(plug).name)}</b><span>×</span></button>`;
  if (!hot.length) return "";
  return `<span class="nd-label">Needs you</span>${hot.map(([r, n]) => `<button class="chip hot" data-plug="${esc(r.slug)}" title="Only this plugin"><b>${esc(r.name)}</b><span class="n">${n}</span></button>`).join("")}`;
}

function notify(groups) {
  const now = groups[0][2].filter((i) => i.session === "waiting" || i.session === "stalled").map((i) => [i.session + ":" + key(i) + ":" + i.since, SESS[i.session], i]);
  for (const [k, what, i] of now) {
    if (alerted.has(k)) continue;
    alerted.add(k);
    if (firstLoad || typeof Notification === "undefined" || Notification.permission !== "granted") continue;
    try { new Notification(`${i.id} · ${what}`, { body: `${repo(i.repo).name}: ${i.ask && i.ask !== "-" ? i.ask : i.title}`, tag: k }); } catch (e) {}
  }
  firstLoad = false;
}

function render() {
  noteChanges();
  const groups = railGroups();
  const attention = groups[0][2].length;
  document.title = attention ? `(${attention}) Yay board` : "Yay board";
  notify(groups);
  $("notify").hidden = typeof Notification === "undefined" || Notification.permission !== "default";
  // Never say "nothing needs you" about a board that didn't load.
  const pickNow = !!full.repos.length && (picking || !chosen);
  const out = pickNow ? ($("picker") ? render.out : picker()) : !data.repos.length ? (loadError ? `<div class="calm err"><b>Couldn't load the board.</b> ${esc(loadError)}</div>` : skeleton())
    : mode() === "columns" ? renderColumns() : renderBoard(groups);
  if (out !== render.out) { $("lanes").innerHTML = out; render.out = out; }
  const nd = pickNow ? "" : needsStrip(groups);
  if (nd !== render.nd) { $("needs").innerHTML = nd; $("needs").hidden = !nd; $("needs").classList.toggle("t-need", !plug); render.nd = nd; }
  const seg = (list, on, attr) => list.map(([k, l]) => `<button role="tab" aria-selected="${on === k}" data-${attr}="${k}">${l}</button>`).join("");
  const o = (innerWidth > 600 ? `<div class="seg" role="tablist" aria-label="Layout">${seg([["board", "Board"], ["columns", "Columns"]], mode(), "layout")}</div>` : "")
    + (mode() === "columns" ? `<div class="seg" role="tablist" aria-label="Sprint">${seg([["current", "Current"], ["next", "Next"], ["later", "Later"], ["all", "All"]], scope, "scope")}</div>` : "");
  if (o !== render.o) { $("opts").innerHTML = o; render.o = o; }
  $("pick").hidden = !full.repos.length || picking || !chosen;
  $("pick").textContent = `Plugins ${data.repos.length}/${full.repos.length}`;
  const n = data.repos.length;
  $("h-meta").innerHTML = !n ? (loadError ? "Not loaded" : "Loading…") : `${n} plugin${n === 1 ? "" : "s"} · ${attention ? `<b class="hot">${attention} need${attention === 1 ? "s" : ""} you</b>` : "nothing needs you"}${data.updated ? ` · updated ${(ago(new Date(data.updated).toISOString()) || "0m") === "0m" ? "just now" : ago(new Date(data.updated).toISOString()) + " ago"}` : ""}`;
  document.querySelectorAll("[data-w]").forEach((el) => { el.style.width = el.dataset.w + "%"; });
  drawerRender();
}

function legend() {
  $("legend").innerHTML = DOTS.map(([k, l]) => `<li>${dot(k)}${l}</li>`).join("") + `<li>${YOU}you're on it</li>`;
}

// An item's brief, brainstorm, bug and plans: kind:id:url from the server, url - until it's on GitHub.
const docsOf = (it) => (it.docs && it.docs !== "-" ? it.docs.split(" ") : []).map((t) => {
  const m = t.match(/^(\w+):([^:]*):(.*)$/);
  return m && { kind: m[1], id: m[2], url: /^https:\/\//.test(m[3]) ? m[3] : "" };
}).filter(Boolean);
const docLink = (d, label) => d.url ? `<a href="${esc(d.url)}" target="_blank" rel="noopener" title="Open on GitHub">${esc(label)} ↗</a>` : `<span class="nogh" title="Not on GitHub yet: it shows once its branch is pushed">${esc(label)}</span>`;

// The item drawer: its stages (each one done links to its file on GitHub) and its actions.
let shown = "";
function drawer() {
  const it = shown && data.items.find((i) => key(i) === shown);
  if (!it) return "";
  const d = docsOf(it), of = (k) => d.filter((x) => x.kind === k);
  const web = (d.find((x) => x.kind === "web") || {}).url;
  const pr = it.pr && it.pr !== "-" ? [{ id: "#" + it.pr, url: web ? `${web}/pull/${encodeURIComponent(it.pr)}` : "" }] : [];
  const files = { todo: of("brief").map((x) => ({ ...x, id: "Brief" })), bs: [...of("bs"), ...of("bug")], plan: of("plan"), build: [], review: pr, done: [] };
  const names = { bs: of("bug").length && !of("bs").length ? "Bug" : "Brainstorm" };
  const at = COLS.findIndex(([k]) => k === col(it));
  const steps = COLS.map(([k, name], n) => {
    const st = isDone(it) || n < at ? "past" : n === at ? "now" : "next";
    const f = files[k].map((x) => docLink(x, x.id)).join(" ");
    return `<li class="step ${st} st-${k}"><i aria-hidden="true"></i><span>${esc(names[k] || name)}</span>${f ? `<span class="s-files">${f}</span>` : ""}</li>`;
  }).join("");
  const a = action(it), w = why(it), b = busy.get(key(it));
  const meta = [facts(it, true), spOf(it) === "later" ? "Later" : spOf(it) && spOf(it) !== "-" ? `Sprint ${esc(spOf(it))}` : ""].filter(Boolean).join(" · ") + prChip(it) + who(it);
  return `<div class="dr-in" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    <div class="dr-head"><span>${esc(repo(it.repo).name)}</span><b>${esc(it.id)}</b><button class="dr-x" data-do="close" aria-label="Close">×</button></div>
    <h2 class="dr-title">${esc(it.title)}</h2>
    ${meta ? `<p class="dr-meta">${meta}</p>` : ""}
    ${w ? `<p class="dr-why">${dot(dotOf(it))}${whyLine(it)}</p>` : ""}
    <div class="dr-acts">${b ? busyView(it) : (a ? `<button class="btn primary" data-do="${a[2]}">${a[1]}</button>` : "") + (live(it) && (!a || a[2] !== "jump") ? `<button class="btn" data-do="jump">${ic.jump}Open session</button>` : "")}<button class="btn" data-do="menu" aria-haspopup="menu">More ${ic.dots}</button></div>
    <ol class="steps k-${dotOf(it)}">${steps}</ol>
  </div>`;
}
function drawerRender() {
  const h = drawer();
  if (shown && !h && data.items.length) shown = "";
  if (h !== drawerRender.h) { $("drawer").innerHTML = h; drawerRender.h = h; }
  $("drawer").hidden = !h;
}
// A second click right after a menu pick or a drawer opening lands on whatever is under it now: it never
// starts a session.
let calmUntil = 0;
const calm = () => { calmUntil = performance.now() + 600; };
function openItem(it) {
  calm();
  const was = shown; shown = key(it);
  try { history[was ? "replaceState" : "pushState"]({ item: shown }, "", "#item=" + encodeURIComponent(shown)); } catch (e) {}
  drawerRender(); $("drawer").querySelector(".dr-x")?.focus();
}
function closeItem() {
  if (!shown) return;
  shown = "";
  try { if (history.state?.item) history.back(); else history.replaceState(null, "", location.pathname); } catch (e) {}
  drawerRender();
}
const hashItem = () => { const m = location.hash.match(/^#item=(.+)$/); return m ? decodeURIComponent(m[1]) : ""; };
addEventListener("popstate", () => { shown = hashItem(); drawerRender(); });

// Tooltips are the page's own: they show at once once one is up, follow the theme and work from the
// keyboard. Markup keeps plain `title` attributes; the first hover moves each to data-tip.
let tipAt = null, tipT = 0, tipGone = 0;
function showTip(el) {
  if (el.title) { el.dataset.tip = el.title; el.removeAttribute("title"); }
  const t = $("tip"), text = el.dataset.tip;
  if (!text) return;
  tipAt = el; t.textContent = text; t.hidden = false; el.setAttribute("aria-describedby", "tip");
  const r = el.getBoundingClientRect(), up = r.top - t.offsetHeight - 8 >= 0;
  t.style.left = Math.max(8, Math.min(r.left + r.width / 2 - t.offsetWidth / 2, innerWidth - t.offsetWidth - 8)) + "px";
  t.style.top = (up ? r.top - t.offsetHeight - 6 : r.bottom + 6) + "px";
  t.dataset.side = up ? "top" : "bottom";
}
function hideTip() {
  clearTimeout(tipT);
  if (!tipAt) return;
  tipAt.removeAttribute("aria-describedby"); tipAt = null; $("tip").hidden = true; tipGone = performance.now();
}
document.addEventListener("pointerover", (e) => {
  if (e.pointerType !== "mouse") return;
  const el = e.target.closest("[title],[data-tip]");
  if (el === tipAt) return;
  hideTip();
  if (el) { el.dataset.tip = el.title || el.dataset.tip; el.removeAttribute("title"); tipT = setTimeout(() => showTip(el), performance.now() - tipGone < 400 ? 0 : 350); }
});
document.addEventListener("focusin", (e) => { const el = e.target.closest("[title],[data-tip]"); if (el && el.matches(":focus-visible")) showTip(el); });
document.addEventListener("focusout", hideTip);
document.addEventListener("pointerdown", hideTip);
addEventListener("scroll", hideTip, true);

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
  m.onclick = (e) => { const n = e.target.closest("button")?.dataset.n; if (n === undefined) return; calm(); closeMenu(); entries[n].run(); };
  // Only a keyboard user lands on the first entry: a stray Enter must not start a session.
  if (anchor.matches(":focus-visible")) m.querySelector("button")?.focus();
}
function closeMenu() { $("menu").hidden = true; document.querySelectorAll(".more[aria-expanded=true]").forEach((x) => x.setAttribute("aria-expanded", "false")); }
document.addEventListener("click", (e) => { if (!e.target.closest("#menu,[data-do=menu],[data-do=runmenu]")) closeMenu(); });
document.addEventListener("keydown", (e) => {
  if (e.key !== "Escape") return;
  if (!$("menu").hidden || !$("modal").hidden) { closeMenu(); $("modal").hidden = true; } else closeItem();
});

function itemMenu(btn, it) {
  const e = [];
  const a = action(it);
  if (a) e.push({ icon: (a[1].match(/^<svg[\s\S]*?<\/svg>/) || [""])[0], label: a[1].replace(/^<svg[\s\S]*?<\/svg>/, ""), run: () => (a[2] === "pr" ? openPr(it) : a[2] === "retarget" ? retarget(it) : sessionDo(a[2], it)) }, "-");
  if (live(it) && a && a[2] !== "jump") e.push({ icon: ic.jump, label: "Open session", run: () => sessionDo("jump", it) });
  if (it.pr && it.pr !== "-" && !(a && a[2] === "pr")) e.push({ icon: ic.pr, label: `Open PR #${it.pr}`, run: () => openPr(it) });
  if (queued(it)) e.push({ icon: ic.later, label: "Remove from the queue", run: () => onCard(it, "Removing…", () => api.unqueue(it.repo, it.id)) });
  else if (startable(it)) e.push({ icon: ic.later, label: "Add to the queue", run: () => onCard(it, "Queueing…", () => queueItems([it])) });
  if (taken(it) && !isDone(it)) e.push({ icon: ic.play, label: `Start anyway (${takenWhy(it)})…`, run: () => ask(`Start ${it.id} anyway?`, `<p>${it.claim && it.claim !== "-" ? `@${esc(it.claim.split(",").join(", @"))} claimed it from their board` : `@${esc(it.prby)} has PR #${esc(it.pr)} open for it`}. Check with them first, or you may do the same work twice.</p>`, "Start anyway", () => sessionDo("start", it, true), true) });
  if (it.mine === "yes" && !live(it)) e.push({ icon: ic.drop, label: "Release my claim", run: () => onCard(it, "Releasing…", async () => { await api.session("unclaim", it.repo, it.id); toast(`Released ${it.id}: teammates can take it`); }) });
  if (live(it)) e.push({ icon: ic.stop, label: "Stop Claude session", run: () => ask(`Stop Claude on ${it.id}?`, `<p>The tmux window closes. You can pick the conversation up again with <b>claude --resume</b>.</p>`, "Stop session", () => sessionDo("stop", it), true) });
  if (shown !== key(it)) e.push("-", { icon: ic.jump, label: "Details and files", run: () => openItem(it) });
  e.unshift(`${it.id} · ${it.title}`.slice(0, 60));
  menu(btn, e.length > 1 ? e : [...e, { label: "No actions for this item", run: () => {} }]);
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

function retarget(it) {
  return onCard(it, `Moving PR #${it.pr}…`, async () => { const r = await api.retarget(it.repo, it.pr); toast(`PR #${it.pr} now targets ${r.base}: it can merge`); await refresh(true); });
}

async function acceptPlan(repo, plan, item) {
  try { await api.accept(repo, plan, item); toast(`${plan} accepted: the run builds it`); await refresh(true); } catch (err) { toast(err.message); }
}

function openPr(it) {
  return onCard(it, `Opening PR #${it.pr}…`, async () => { await api.pr(it.prrepo && it.prrepo !== "-" ? it.prrepo : it.repo, it.pr); toast(`Opened PR #${it.pr} in your browser`); });
}

const SESSION = { start: "Starting Claude…", jump: "Opening session…", stop: "Stopping…" };
// Opened through Tailscale (yayh board --web --phone): the sessions run on the Mac, so answer them in
// the Claude app when Remote Control is on.
const REMOTE = !/^(127\.0\.0\.1|localhost)$/.test(location.hostname);
function sessionDo(op, it, force, replace) {
  if (op === "next") {
    // Its old window closes: say so first unless that session finished its turn.
    const go = () => sessionDo("start", it, force, true);
    if (it.session === "idle") return go();
    return ask(`${step(it)}: ${it.id}`, `<p>${esc(it.id)} has a Claude session open. It closes, and <b>${esc(step(it))}</b> starts in a new one. You can pick the old conversation up again with <b>claude --resume</b>.</p>`, step(it), go);
  }
  if (op === "jump" && REMOTE) {
    if (data.remoteControl) { window.open("https://claude.ai/code", "_blank", "noopener"); return toast(`Open ${repo(it.repo).slug}/${it.id} in the Claude app's session list to answer it.`, null, 9000); }
    return toast("Its session runs in tmux on your Mac. To answer from your phone, start sessions with Remote Control on: export YAY_REMOTE_CONTROL=1, then restart the board.", null, 12000);
  }
  return onCard(it, replace ? `${step(it)}…` : SESSION[op], async () => {
    const r = await api.session(op, it.repo, it.id, { ...(force ? { force: true } : {}), ...(replace ? { replace: true } : {}) });
    if (op === "stop") toast(`Stopped Claude on ${it.id}`);
    else if (REMOTE) toast(`Started ${it.id} on your Mac${data.remoteControl ? ": it shows up in the Claude app" : ""}`);
    else if (r.shown) toast(`${op === "start" ? "Started" : "Opened"} ${it.id} in iTerm2`);
    else toast(r.attach ? `Claude runs in tmux. To see it, run in iTerm2: ${r.attach}` : `Claude is on ${it.id}`, null, 15000);
    return r;
  }, (r) => (op === "stop" ? "Stopped" : r && r.shown ? "Open in iTerm2" : op === "jump" ? "Session found" : "Started"), op === "jump");
}

function onClick(e) {
  const b = e.target.closest("button");
  if (!b) {
    // A click on an item (not on its buttons or links) opens its drawer.
    const row = !e.target.closest("a") && e.target.closest(".irow,.rrow,.card");
    const it = row && find(row.dataset.repo, row.dataset.id);
    return it && openItem(it);
  }
  if (b.dataset.do === "close") return closeItem();
  if (b.dataset.plug) { plug = plug === b.dataset.plug ? "" : b.dataset.plug; return render(); }
  if (b.dataset.tab) { tab = b.dataset.tab; return render(); }
  if (b.dataset.do === "quiet") { showQuiet = !showQuiet; return render(); }
  if (b.dataset.do === "fold") { folds.set(b.dataset.g, b.getAttribute("aria-expanded") !== "true"); return render(); }
  if (/^(fill|start|jump|next|pr|unqueue|retarget)$/.test(b.dataset.do) && performance.now() < calmUntil) return;
  if (b.dataset.do === "runmenu") return runMenu(b);
  if (b.dataset.do === "pull") return onButton(b, "Pulling…", async () => { try { await api.pull(b.dataset.repo); toast(`Pulled ${repo(b.dataset.repo).name}`); } catch (err) { toast(err.message, null, 9000); } await refresh(true); });
  if (b.dataset.do === "runstop") return ask("Stop the run?", "<p>Nothing new starts. The items' Claude sessions stay open.</p>", "Stop the run", () => runDo("stop"), true);
  if (b.dataset.do === "runcontinue") return runDo("continue");
  if (b.dataset.do === "runlog") return runLogView();
  if (b.dataset.do === "runaccept") return acceptPlan(b.closest("[data-repo]")?.dataset.repo, b.dataset.plan, b.closest("[data-id]")?.dataset.id);
  if (b.dataset.do === "runskip") return runDo("skip", b.closest("[data-id]")?.dataset.id);
  if (b.dataset.do === "fill") {
    const ready = railGroups().find((g) => g[0] === "ready")[2].slice(0, Number(b.dataset.n) || 1);
    return onButton(b, "Starting…", () => queueItems(ready));
  }
  const c = b.closest("[data-id]"); const it = c && find(c.dataset.repo, c.dataset.id); if (!it || busy.has(key(it))) return;
  const d = b.dataset.do;
  if (d === "menu") return itemMenu(b, it);
  if (d === "unqueue") return onCard(it, "Removing…", () => api.unqueue(it.repo, it.id));
  if (d === "pr") return openPr(it);
  if (d === "retarget") return retarget(it);
  if (d === "start" || d === "jump" || d === "next") return sessionDo(d, it);
}
$("lanes").addEventListener("click", onClick);
$("needs").addEventListener("click", onClick);
$("drawer").addEventListener("click", onClick);
$("opts").addEventListener("click", (e) => {
  const b = e.target.closest("button"); if (!b) return;
  if (b.dataset.layout) { layout = b.dataset.layout; keep("yay-layout", layout); }
  else if (b.dataset.scope) { scope = b.dataset.scope; keep("yay-scope", scope); }
  render();
});
addEventListener("resize", () => { clearTimeout(render.r); render.r = setTimeout(render, 150); });
$("pick").onclick = () => { picking = true; render(); };
$("lanes").addEventListener("submit", (e) => {
  if (e.target.id !== "picker") return;
  e.preventDefault();
  const v = [...e.target.querySelectorAll("input[name=plug]:checked")].map((x) => x.value);
  if (!v.length) return toast("Choose at least one plugin");
  chosen = v; keep("yay-plugins", JSON.stringify(v)); picking = false; plug = ""; narrow(); render();
});
$("lanes").addEventListener("click", (e) => {
  const k = e.target.closest("[data-pk]")?.dataset.pk; if (!k) return;
  if (k === "cancel") { picking = false; return render(); }
  document.querySelectorAll("#picker input[name=plug]").forEach((x) => { x.checked = k === "all"; });
});
$("q").addEventListener("input", (e) => { query = e.target.value.trim().toLowerCase(); render(); });
$("notify").onclick = () => { try { Notification.requestPermission().then(render); } catch (e) {} };

// The server answers at once with the last board it has; `fresh` waits for a new read (after an action).
async function refresh(fresh) {
  if (refresh.busy && !fresh) return;
  refresh.busy = true;
  try { const p = api.load(fresh); full = await (fresh ? track(p) : p); full.items.sort(byRank); narrow(); loadError = ""; } catch (err) { loadError = err.message; toast(err.message); }
  refresh.busy = false;
  render();
  if (data.stale && !refresh.again) refresh.again = setTimeout(() => { refresh.again = 0; refresh(); }, 1500);
}

function readToken() {
  try { const m = location.hash.match(/t=([\w-]+)/); if (m) { sessionStorage.setItem("yay-token", m[1]); history.replaceState(null, "", location.pathname); return true; } } catch (e) {}
  return false;
}
addEventListener("hashchange", () => { if (readToken()) refresh(true); });

(async () => {
  readToken();
  shown = hashItem();
  legend();
  $("lanes").innerHTML = skeleton();
  await track(refresh());
  setInterval(() => { if ($("modal").hidden && $("menu").hidden) refresh(); }, 10000);
})();
}
