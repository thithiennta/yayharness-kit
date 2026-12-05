export const meta = {
  name: 'yay-roadmap-portfolio',
  description: 'One owner agent per Yay plugin researches its repo, the owners co-plan cross-plugin work, and one agent shapes the shared missions and orders every plugin\'s work',
  whenToUse: 'Called by /yay:roadmap --plugins with args built by the skill; not for direct use',
  phases: [
    { title: 'Research', detail: 'one read-only owner agent per plugin' },
    { title: 'Co-work', detail: 'each owner answers asks and proposes joint work (skipped with rounds=1)' },
    { title: 'Synthesis', detail: 'one agent reconciles the plugins and shapes their missions' },
  ],
}

// args (built by /yay:roadmap):
// { today, focus, web, rounds, models,
//   plugins: [{ name, slug, path, repo, version, harnessed }] }
const A = args || {}
const PLUGINS = A.plugins || []
if (PLUGINS.length < 2) throw new Error('need at least two plugins')

// Model routing (reference/models.md): A.models is `yayh model table --json`.
// route(step, size) -> { model, effort } options for agent(), or {} to inherit.
// Anything it can't determine (no table, an unknown step) runs on Opus medium.
function route(step, size) {
  const M = A.models
  const s = M && M.steps && M.steps[step]
  if (!s) return (M && M.tiers && M.tiers[M.fallback]) || { model: 'opus', effort: 'medium' }
  if (s.tier === 'inherit') return {}
  let tier = s.tier
  if (size && (M.sized || []).includes(step) && (M.order || []).includes(tier)) {
    const i = Math.min(M.order.length - 1, Math.max(0, M.order.indexOf(tier) + Number((M.sizeBump || {})[size] || 0)))
    tier = M.order[i]
  }
  const f = tier === s.tier ? s : (M.tiers || {})[tier] || s
  const out = {}
  if (f.model) out.model = f.model
  if (f.effort) out.effort = f.effort
  return out
}

const CAL = `Today is ${A.today}.${A.focus ? ` Team focus: ${A.focus}.` : ''}
A roadmap reads: the plugin's vision (one sentence on where it is going), then missions, most important first. A mission is a named group of items with one outcome a customer could notice ("Pay in one click": a shopper pays from the product page without filling a form). It has no dates. Items that serve no mission go to "keep" (upkeep: compatibility, fixes, tech debt) or "later" (not wanted now).
Sizes for an AI-assisted build, in dev-days with review and QA: S = 1, M = 1.5, L = 2.5. Split anything bigger than an L.
Prefer small, evidenced, shippable items over rewrites, and a few missions that each mean something over many thin ones.`

const READONLY = `STRICTLY READ-ONLY: do not create, edit or delete files, switch branches, commit, install dependencies, run builds or comment on GitHub. Use read commands only (cat, ls, grep, git log/branch/show, gh issue/pr list/view, yayh roadmap list|status|links, yayh artifact list).`

const ITEM = {
  type: 'object',
  properties: {
    existing_id: { type: 'string', description: 'R-<n> when this is an item already in the plugin\'s roadmap (docs/roadmap/ or docs/roadmap.md), else empty' },
    title: { type: 'string' },
    why: { type: 'string', description: 'one line on the customer value, with the evidence' },
    kind: { type: 'string', enum: ['feature', 'improvement', 'fix', 'compat', 'tech-debt', 'growth', 'integration'] },
    value: { type: 'string', enum: ['high', 'medium', 'low'] },
    size: { type: 'string', enum: ['S', 'M', 'L'] },
    editions: { type: 'string', description: 'e.g. "free, pro" or "pro"' },
    mission: { type: 'string', description: 'the name of the mission it serves, "keep" for upkeep, or "later"' },
    priority: { type: 'string', enum: ['must', 'should', 'could', 'cut'] },
    from: { type: 'string', description: 'BL-<n>, B-<n>, #issue or empty' },
    evidence: { type: 'array', items: { type: 'string' }, description: 'file paths, #issues, URLs' },
    depends: { type: 'array', items: { type: 'string' }, description: '"<plugin>:<item title or R-n>"' },
  },
  required: ['existing_id', 'title', 'why', 'kind', 'value', 'size', 'mission', 'priority', 'evidence'],
}

const BRIEF = {
  type: 'object',
  properties: {
    plugin: { type: 'string' },
    state_summary: { type: 'string', description: '4-6 sentences: maturity, recent work, open work, health' },
    vision: { type: 'string', description: 'one sentence: the recorded **Vision** in docs/roadmap/README.md, or the one you propose' },
    missions: { type: 'array', items: { type: 'object', properties: { name: { type: 'string' }, outcome: { type: 'string' } }, required: ['name', 'outcome'] }, description: 'existing missions (keep their names) plus the ones you propose, most important first' },
    pain_points: { type: 'array', items: { type: 'object', properties: { text: { type: 'string' }, source: { type: 'string' } }, required: ['text', 'source'] } },
    items: { type: 'array', items: ITEM, description: 'existing unfinished roadmap items (keep their R ids) plus 5-12 new candidates' },
    integration_offers: { type: 'array', items: { type: 'object', properties: { what: { type: 'string' }, useful_for: { type: 'array', items: { type: 'string' } } }, required: ['what'] } },
    integration_asks: { type: 'array', items: { type: 'object', properties: { to_plugin: { type: 'string' }, ask: { type: 'string' }, why: { type: 'string' } }, required: ['to_plugin', 'ask', 'why'] } },
    sources: { type: 'array', items: { type: 'string' } },
  },
  required: ['plugin', 'state_summary', 'vision', 'missions', 'pain_points', 'items', 'integration_offers', 'integration_asks', 'sources'],
}

const COWORK = {
  type: 'object',
  properties: {
    plugin: { type: 'string' },
    answers: { type: 'array', items: { type: 'object', properties: { from_plugin: { type: 'string' }, ask: { type: 'string' }, decision: { type: 'string', enum: ['accept', 'defer', 'decline'] }, mission: { type: 'string' }, note: { type: 'string' } }, required: ['from_plugin', 'ask', 'decision'] } },
    joint_initiatives: { type: 'array', items: { type: 'object', properties: { title: { type: 'string' }, plugins: { type: 'array', items: { type: 'string' } }, value_to_customer: { type: 'string' }, my_part: { type: 'string' } }, required: ['title', 'plugins', 'my_part'] } },
    conflicts: { type: 'array', items: { type: 'object', properties: { with_plugin: { type: 'string' }, issue: { type: 'string' }, recommendation: { type: 'string' } }, required: ['with_plugin', 'issue', 'recommendation'] } },
    items: { type: 'array', items: ITEM, description: 'FULL revised list for this plugin, including accepted integration items' },
  },
  required: ['plugin', 'answers', 'joint_initiatives', 'conflicts', 'items'],
}

const ROADMAP = {
  type: 'object',
  properties: {
    summary: { type: 'string', description: '3-5 sentences: where the portfolio is going' },
    shared_missions: { type: 'array', description: 'missions that two or more plugins build together', items: { type: 'object', properties: {
      name: { type: 'string' }, outcome: { type: 'string' }, owner: { type: 'string' }, plugins: { type: 'array', items: { type: 'string' } },
      per_plugin_work: { type: 'array', items: { type: 'object', properties: { plugin: { type: 'string' }, work: { type: 'string' } }, required: ['plugin', 'work'] } },
    }, required: ['name', 'outcome', 'owner', 'plugins', 'per_plugin_work'] } },
    conventions: { type: 'array', items: { type: 'string' }, description: 'cross-plugin decisions (from conflicts)' },
    plugins: { type: 'array', items: { type: 'object', properties: {
      plugin: { type: 'string' },
      vision: { type: 'string', description: 'one sentence' },
      missions: { type: 'array', description: 'most important first; a shared mission keeps its shared name', items: { type: 'object', properties: { name: { type: 'string' }, outcome: { type: 'string' } }, required: ['name', 'outcome'] } },
      items: { type: 'array', items: ITEM },
      risks: { type: 'array', items: { type: 'string' } },
    }, required: ['plugin', 'vision', 'missions', 'items', 'risks'] } },
  },
  required: ['summary', 'shared_missions', 'conventions', 'plugins'],
}

const roster = PLUGINS.map(p => `- ${p.name} (${p.path}${p.repo ? `, GitHub ${p.repo}` : ''}, version ${p.version || '?'})`).join('\n')

phase('Research')
const briefs = (await parallel(PLUGINS.map(p => () => agent(
`You are the product owner and tech lead for the WordPress/WooCommerce plugin **${p.name}** by YayCommerce. Research it and return a roadmap brief. Later you'll co-plan with the owners of the other plugins:
${roster}

Repo: ${p.path}
${READONLY}

${CAL}

Research in this order:
1. The repo: CLAUDE.md, docs/knowledge/ (known-issues, decisions), docs/roadmap/ (README.md with the vision, one file per mission, keep.md, later.md; older repos: sprint files or one docs/roadmap.md) (existing missions: keep their names; existing items: keep every unfinished one with its R id in existing_id; skip shipped and dropped), docs/backlog/, open docs/bugs/ (by severity), docs/plans/ that are ready or in progress, readme.txt (features, Requires/Tested up to, recent changelog), \`git log --since=90.days --oneline\`, unmerged branches.${p.harnessed ? ' `yayh roadmap status` and `yayh roadmap links` summarize the docs (run them from the repo root).' : ''}
2. GitHub, if \`gh\` works${p.repo ? ` (-R ${p.repo})` : ''}: open issues and PRs.
${A.web ? `3. The web: the wordpress.org page (installs, rating, recent support threads, 1–3★ reviews), and 3–5 competitors (what they have that this plugin lacks).` : '3. Skip web research.'}

Return the plugin's vision, its missions (most important first), and the unfinished existing items plus 5–12 new candidates with honest sizes, evidence and the mission each serves. Also list integration offers (hooks, data or UI this plugin could give the others) and concrete asks of specific plugins in the roster.`,
  { label: `research:${p.name}`, phase: 'Research', schema: BRIEF, ...route('portfolio-research') }
)))).filter(Boolean)
log(`Research: ${briefs.length}/${PLUGINS.length} briefs`)
if (briefs.length < PLUGINS.length) log(`Missing briefs: ${PLUGINS.map(p => p.name).filter(n => !briefs.some(b => b.plugin === n)).join(', ')}`)

let rounds = []
if ((A.rounds || 2) >= 2) {
  phase('Co-work')
  const briefsJson = JSON.stringify(briefs)
  rounds = (await parallel(PLUGINS.map(p => () => agent(
`You are the owner of **${p.name}** (${p.path}). Every owner has written a research brief. Now co-plan.

${READONLY} You may re-open your repo to check whether an integration is feasible, and peek at the other repos to verify hooks they claim to offer.

${CAL}

ALL BRIEFS (JSON):
${briefsJson}

For ${p.name}:
1. Answer every integration ask addressed to ${p.name}: accept (with the mission it joins), defer or decline, with a reason.
2. Propose joint initiatives with real customer value: work two or more plugins build toward one outcome.
3. Flag conflicts or overlaps with other plugins (duplicate features, competing discounts or widgets, inconsistent UX), with a recommendation.
4. Return the FULL revised item list for ${p.name}: own items plus accepted integration items, with mission and priority. Keep existing_id on items that came from the roadmap.`,
    { label: `cowork:${p.name}`, phase: 'Co-work', schema: COWORK, ...route('cowork') }
  )))).filter(Boolean)
  log(`Co-work: ${rounds.length}/${PLUGINS.length} responses`)
} else {
  log('Co-work skipped (rounds=1)')
}

phase('Synthesis')
const roadmap = await agent(
`You are the portfolio product lead for the Yay plugins. Produce the final, consistent roadmap for every plugin.

${CAL}

RESEARCH BRIEFS:
${JSON.stringify(briefs)}

${rounds.length ? `CO-WORK OUTPUTS (answers, joint initiatives, conflicts, revised item lists):\n${JSON.stringify(rounds)}` : 'There was no co-work round: find the integrations yourself from the offers and asks.'}

Rules:
- Merge duplicate joint initiatives into one shared mission with one name, one outcome, one owner and per-plugin work. Keep it only if every involved owner accepted or proposed it; otherwise its items go to "later", and say so.
- Each plugin's missions are in priority order and each has an outcome. A shared mission has the same name in every plugin it touches, and each plugin's items for it name it in "mission"; a plugin that another one waits on lists the dependency in "depends".
- Every item names its mission, "keep" or "later". Work nobody would build now goes to "later" or is marked cut.
- Turn conflicts into explicit conventions or plugin risks.
- Keep every existing_id, why and evidence. Include every plugin: ${PLUGINS.map(p => p.name).join(', ')}.`,
  { label: 'synthesis', phase: 'Synthesis', schema: ROADMAP, ...route('synthesis') }
)

return { briefs, rounds, roadmap }
