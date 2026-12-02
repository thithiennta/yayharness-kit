{
const LIVE = !!window.YAY_API;
const COLS = [["todo", "To do"], ["brainstorm", "Brainstorm"], ["plan", "Plan"], ["build", "Build"], ["review", "Review"], ["done", "Done"]];
const STAGE = { todo: "todo", brainstorm: "todo", brainstorming: "brainstorm", decide: "brainstorm", plan: "plan", implement: "plan", continue: "build", "in-progress": "build", debug: "build", fix: "build", finished: "review", "in-review": "review", done: "done" };
const DAYS = { S: 1, M: 1.5, L: 2.5 };
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
const fmt = (d) => new Date(d + "T00:00:00").toLocaleDateString("en-GB", { day: "numeric", month: "short" });

let data = { today: "", home: "", repos: [], items: [] };
let shown = [];
let view = "current";
let pending = [];
let snapshot = null;

const api = LIVE ? {
  async load(repos) { const r = await call("GET", "/api/board?repos=" + encodeURIComponent(repos.join(","))); return r; },
  session: (op, repo, id) => call("POST", "/api/session/" + op, { repo, id }),
  roadmap: (repo, op, args) => call("POST", "/api/roadmap", { repo, op, ...args }),
  save: (repo) => call("POST", "/api/roadmap/save", { repo }),
} : {
  async load() { if (!data.repos.length) data = await (await fetch("fixtures.json")).json(); return data; },
  async session(op, repo, id) { const it = find(repo, id); if (it) it.session = op === "stop" ? "-" : it.session === "-" ? "running" : it.session; return { ok: true }; },
  async roadmap() { return { ok: true }; },
  async save(repo) { return { ok: true, pr: 200 + pending.filter((p) => p.repo === repo).length + 1 }; },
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

function sprintFor(r) {
  const cur = r.current;
  if (view === "current") return cur;
  if (view === "next") return String(Number(cur) + 1);
  if (view === "later") return "later";
  return null;
}

function inView(it) {
  if (it.dropped && !it.dirty) return false;
  const want = sprintFor(repo(it.repo));
  if (want === null) return true;
  if (it.sprint === "-") return view === "current";
  return it.sprint === want;
}

function action(it) {
  if (it.session === "waiting") return ["answer", "Answer Claude", "jump"];
  if (it.session === "running" || it.session === "idle") return ["jump", "Jump to Claude", "jump"];
  if (/^gh pr view/.test(it.next)) return ["", "Review PR #" + it.pr, "pr"];
  if (it.stage === "done" || it.dropped) return ["none", it.stage === "done" ? "Merged, not released" : "Dropped", ""];
  const skill = (it.next.match(/^\/yay:(\w+)/) || [, "brainstorm"])[1];
  return ["", "Start · " + skill, "start"];
}

function card(it) {
  const [cls, label] = action(it);
  const sess = it.session && it.session !== "-" ? `<span class="sess ${esc(it.session)}"><i class="dot"></i>${it.session === "waiting" ? "waiting for you" : esc(it.session)}</span>` : "";
  const ci = it.ci && it.ci !== "-" ? `<span class="ci ${esc(it.ci)}">${it.ci === "pass" ? "✓ checks pass" : it.ci === "fail" ? "✕ checks fail" : "◌ checks running"}</span>` : "";
  const pr = it.pr && it.pr !== "-" ? `<span class="pr">#${esc(it.pr)}</span>` : "";
  const owner = it.owner && it.owner !== "-" ? `<span>@${esc(it.owner)}</span>` : "";
  const tags = (it.tags || []).map((t) => `<span class="tag">${esc(t)}</span>`).join("");
  return `<article class="card${it.session === "waiting" ? " wait" : ""}${it.dirty ? " dirty" : ""}${it.dropped ? " dropped" : ""}" data-repo="${esc(it.repo)}" data-id="${esc(it.id)}">
    <div class="c-top"><span class="id">${esc(it.id)}</span>${it.size !== "-" ? `<span class="size">${esc(it.size)}</span>` : ""}${sess}</div>
    <div class="c-title">${esc(it.title)}</div>
    ${pr || ci || owner || tags ? `<div class="c-meta">${pr}${ci}${owner}${tags}</div>` : ""}
    <div class="c-foot"><button class="act ${cls}" data-do="main" ${cls === "none" ? "disabled" : ""}>${esc(label)}</button><button class="more" data-do="menu" aria-label="More for ${esc(it.id)}">···</button></div>
  </article>`;
}

function laneHead(r, items) {
  const want = sprintFor(r);
  const sp = r.sprints.find((s) => s.n === want);
  let when = want === "later" ? "Later" : want === null ? "Every sprint" : sp ? `Sprint ${sp.n} · ${fmt(sp.start)} – ${fmt(sp.end)}` : `Sprint ${want} (not planned yet)`;
  if (sp && view === "current") {
    const left = Math.round((new Date(sp.end) - new Date(data.today)) / 864e5) + 1;
    when += left > 0 ? ` · ${left} day${left === 1 ? "" : "s"} left` : " · ended";
  }
  let cap = "";
  if (sp) {
    const used = items.filter((i) => /^R-/.test(i.id) && !i.dropped).reduce((a, i) => a + (DAYS[i.size] || 0), 0);
    const over = used > r.capacity;
    cap = `<span class="cap${over ? " over" : ""}"><span class="cap-bar"><i style="width:${Math.min(100, (used / r.capacity) * 100)}%"></i></span>${used} of ${r.capacity} dev-days${over ? " · over capacity" : ""}</span>`;
  }
  return `<div class="lane-head"><h2>${esc(r.name)}</h2><div class="lane-meta"><span>${esc(when)}</span>${cap}</div></div>`;
}

function render() {
  const lanes = shown.map((slug) => {
    const r = repo(slug);
    const items = data.items.filter((i) => i.repo === slug && inView(i));
    const cols = COLS.map(([k, name]) => {
      const list = items.filter((i) => (i.dropped ? "todo" : STAGE[i.stage] || "todo") === k);
      return `<section class="col"><h3>${name}<span>${list.length}</span></h3>${list.map(card).join("") || `<div class="empty">Nothing here</div>`}</section>`;
    }).join("");
    return `<section class="lane">${laneHead(r, items)}<div class="cols">${cols}</div></section>`;
  }).join("");
  $("lanes").innerHTML = lanes;
  $("tabs").innerHTML = [["current", "Current sprint"], ["next", "Next sprint"], ["later", "Later"], ["all", "All"]]
    .map(([k, l]) => `<button class="tab" role="tab" aria-selected="${view === k}" data-view="${k}">${l}</button>`).join("");
  $("repos").innerHTML = shown.map((s) => `<button class="chip on" data-repo-chip="${esc(s)}">${esc(repo(s).name)}${s === data.home ? "" : " ✕"}</button>`).join("")
    + (data.repos.length > shown.length ? `<button class="chip add" id="addrepo">+ Plugins</button>` : "");
  const waiting = data.items.filter((i) => shown.includes(i.repo) && i.session === "waiting");
  $("waiting").hidden = !waiting.length;
  $("waiting").textContent = `${waiting.length} Claude session${waiting.length === 1 ? "" : "s"} waiting for you`;
  $("savebar").hidden = !pending.length;
  $("pending").textContent = pending.length ? `${pending.length} roadmap change${pending.length === 1 ? "" : "s"} not saved: ${pending.map((p) => p.label).join(" · ")}` : "";
  $("note").textContent = LIVE ? `Updated ${new Date().toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })} · refreshes every 10 s`
    : "Mockup: real roadmaps from 3 plugins; the sessions and PRs on YayReviews R-19 to R-24 and YayCheckout R-5 are samples. Buttons change this page only.";
}

function toast(msg) { const t = $("toast"); t.textContent = msg; t.hidden = false; clearTimeout(toast.t); toast.t = setTimeout(() => (t.hidden = true), 4200); }

function ask(title, body, ok, onOk) {
  $("m-title").textContent = title; $("m-body").innerHTML = body; $("m-ok").textContent = ok;
  $("modal").hidden = false;
  const f = $("sheet").querySelector("input,select,textarea"); if (f) f.focus();
  $("sheet").onsubmit = (e) => { e.preventDefault(); const v = Object.fromEntries(new FormData($("sheet"))); $("modal").hidden = true; onOk(v); };
}
$("m-cancel").onclick = () => ($("modal").hidden = true);

function menu(anchor, entries) {
  const m = $("menu");
  m.innerHTML = entries.map((e, n) => e === "-" ? "<hr>" : `<button data-n="${n}" class="${e.danger ? "danger" : ""}">${esc(e.label)}</button>`).join("");
  const b = anchor.getBoundingClientRect();
  m.hidden = false;
  m.style.left = Math.max(8, Math.min(b.right - m.offsetWidth, innerWidth - m.offsetWidth - 8)) + "px";
  m.style.top = (b.bottom + m.offsetHeight + 8 > innerHeight ? b.top - m.offsetHeight - 4 : b.bottom + 4) + "px";
  m.onclick = (e) => { const n = e.target.dataset.n; if (n === undefined) return; m.hidden = true; entries[n].run(); };
  m.querySelector("button")?.focus();
}
document.addEventListener("click", (e) => { if (!e.target.closest("#menu,[data-do=menu],#addrepo")) $("menu").hidden = true; });
document.addEventListener("keydown", (e) => { if (e.key === "Escape") { $("menu").hidden = true; $("modal").hidden = true; } });

function edit(it, op, args, label, apply) {
  if (!snapshot) snapshot = JSON.stringify(data.items);
  apply(); it.dirty = true;
  pending.push({ repo: it.repo, id: it.id, op, args, label });
  api.roadmap(it.repo, op, { id: it.id, ...args }).catch((err) => toast(err.message));
  render();
}

function itemMenu(btn, it) {
  const r = repo(it.repo);
  const isItem = /^R-/.test(it.id);
  const e = [];
  if (isItem) {
    const sprints = r.sprints.filter((s) => s.end >= data.today && s.n !== it.sprint);
    sprints.forEach((s) => e.push({ label: `Move to Sprint ${s.n} (${fmt(s.start)})`, run: () => edit(it, "move", { sprint: s.n }, `${it.id} → Sprint ${s.n}`, () => (it.sprint = s.n)) }));
    if (it.sprint !== "later") e.push({ label: "Move to Later", run: () => edit(it, "move", { sprint: "later" }, `${it.id} → Later`, () => (it.sprint = "later")) });
    e.push({ label: "Change target version…", run: () => ask(`Target version for ${it.id}`, `<label>Version<input name="target" placeholder="2.2.0" pattern="[0-9]+\\.[0-9]+(\\.[0-9]+)?" required></label><p>Which release ships it. The sprint stays the same.</p>`, "Set version", (v) => edit(it, "retarget", { target: v.target }, `${it.id} target ${v.target}`, () => (it.tags = [...(it.tags || []), "→ " + v.target]))) });
    e.push({ label: "Write a brief with Claude", run: () => sessionDo("brief", it) });
    e.push("-");
  }
  if (it.pr && it.pr !== "-") e.push({ label: `Open PR #${it.pr} on GitHub`, run: () => toast(LIVE ? "Opening the PR in your browser" : `Opens PR #${it.pr} on GitHub`) });
  if (it.session && it.session !== "-") e.push({ label: "Stop Claude session", run: () => ask(`Stop Claude on ${it.id}?`, `<p>This closes the tmux window. The conversation can be resumed later with claude --resume.</p>`, "Stop", () => sessionDo("stop", it)) });
  if (isItem && !it.dropped) e.push({ label: "Drop item…", danger: true, run: () => ask(`Drop ${it.id}?`, `<p>${esc(it.title)}</p><label>Why<input name="note" required placeholder="No longer needed after …"></label>`, "Drop", (v) => edit(it, "drop", { note: v.note }, `${it.id} dropped`, () => (it.dropped = true))) });
  if (!e.length) e.push({ label: "Nothing to change on this item", run: () => {} });
  menu(btn, e);
}

async function sessionDo(op, it) {
  try {
    const r = await api.session(op === "brief" ? "start" : op, it.repo, op === "brief" ? it.id + ":brief" : it.id);
    if (op === "stop") toast(`Stopped Claude on ${it.id}`);
    else toast(LIVE ? (r.attach ? `Opened. In iTerm2 run: ${r.attach}` : `Claude is on ${it.id} in tmux`) : `Opens tmux window ${repo(it.repo).name}/${it.id} running Claude`);
  } catch (err) { toast(err.message); }
  await refresh();
}

$("lanes").addEventListener("click", (e) => {
  const b = e.target.closest("button"); if (!b) return;
  const c = b.closest(".card"); const it = find(c.dataset.repo, c.dataset.id); if (!it) return;
  if (b.dataset.do === "menu") return itemMenu(b, it);
  const [, , kind] = action(it);
  if (kind === "pr") toast(LIVE ? "Opening the PR in your browser" : `Opens PR #${it.pr} on GitHub`);
  else if (kind === "start") sessionDo("start", it);
  else if (kind === "jump") sessionDo("jump", it);
});
$("tabs").addEventListener("click", (e) => { const v = e.target.dataset.view; if (v) { view = v; render(); } });
$("repos").addEventListener("click", (e) => {
  const s = e.target.dataset.repoChip;
  if (s && s !== data.home) { shown = shown.filter((x) => x !== s); refresh(); }
  if (e.target.id === "addrepo") menu(e.target, data.repos.filter((r) => !shown.includes(r.slug)).map((r) => ({ label: r.name, run: () => { shown.push(r.slug); refresh(); } })));
});
$("waiting").onclick = () => { const w = document.querySelector(".card.wait .act"); if (w) { w.scrollIntoView({ block: "center", behavior: "smooth" }); w.focus(); } };
$("discard").onclick = () => { data.items = JSON.parse(snapshot); snapshot = null; pending = []; render(); };
$("save").onclick = async () => {
  const repos = [...new Set(pending.map((p) => p.repo))];
  try {
    const out = [];
    for (const r of repos) { const res = await api.save(r); out.push(`${repo(r).name} #${res.pr}`); }
    data.items.forEach((i) => (i.dirty = false)); pending = []; snapshot = null;
    toast(`Docs PR opened (${out.join(", ")}). It waits for a dev's review.`);
    render();
  } catch (err) { toast(err.message); }
};
$("add").onclick = () => {
  const r = repo(shown[0]);
  const opts = r.sprints.filter((s) => s.end >= data.today).map((s) => `<option value="${esc(s.n)}">Sprint ${esc(s.n)} (${fmt(s.start)})</option>`).join("");
  ask(`Add to ${r.name}`, `<label>Title<input name="title" required placeholder="Gift message on the order email"></label>
    <div class="row"><label>Sprint<select name="sprint">${opts}<option value="later" selected>Later</option></select></label>
    <label>Size<select name="size"><option>S</option><option selected>M</option><option>L</option></select></label></div>
    <label>Why<input name="why" placeholder="Requested by support, 3 tickets this month"></label>
    <label>Done when<textarea name="acceptance" placeholder="What a merchant can see or do when it's done"></textarea></label>`, "Add item", (v) => {
    const it = { repo: r.slug, sprint: v.sprint, id: "new", stage: "todo", size: v.size, title: v.title, next: "-", pr: "-", ci: "-", owner: "-", session: "-", tags: ["new"] };
    data.items.push(it);
    edit(it, "add", v, `add “${v.title}”`, () => {});
  });
};

async function refresh() {
  try { const d = await api.load(shown); if (LIVE && !pending.length) data = d; } catch (err) { toast(err.message); }
  render();
}

(async () => {
  try { const m = location.hash.match(/t=([\w-]+)/); if (m) { sessionStorage.setItem("yay-token", m[1]); history.replaceState(null, "", location.pathname); } } catch (e) {}
  const first = await api.load([]); if (LIVE) data = first;
  shown = [data.home || (data.repos[0] || {}).slug].filter(Boolean);
  render();
  if (LIVE) setInterval(() => { if ($("modal").hidden && $("menu").hidden) refresh(); }, 10000);
})();
}
