# /yay:roadmap: vision, unclear items, sprints to missions, legacy conversion, multi-agent and publish

Read by `/yay:roadmap` only when the run needs one of these. The main flow is in `skills/roadmap/SKILL.md`.

## Vision

The vision is the first thing on the roadmap page, and the missions serve it. It names a direction or an outcome, not items ("make Giftly the go-to gift plugin for B2B stores", "this quarter is about retention"). This section runs when the request gives one, or when a Plan run finds none recorded: then propose one from the evidence (what the plugin is for, what customers ask, where the built and planned items already point) as the recommended answer. It shapes the whole plan, so its questions come before the missions and candidates, not in the confirm round.

1. **Ask first, once.** Before Plan step 3 (Evidence), one AskUserQuestion round (`asking.md`), each with your proposal first marked "(Recommended)" and its proof (asking.md). Skip any the request, the README's existing **Vision** paragraph or the evidence already answers. Ask nothing when all three are answered.
   - **Who and which edition:** the merchants it's for, and whether it's Free, Pro or both (`yayh config get editions`).
   - **Must-have and by when:** the one outcome that makes the vision true, and the target version or date it's due by.
   - **Out of scope:** what people might expect that this vision doesn't cover.
   Then stop and wait for the answers. The question message holds only where things stand (Plan step 1) and the questions: no missions, no candidate items and no **Decided** list yet, since all of those depend on the answers. Told there's nobody to ask (never guessed: `asking.md`), take your proposals, list them under **Decided**, and go on. This round replaces the confirm step's question round, unless grouping raises a new hard call.
2. **Record it** in `docs/roadmap/README.md` (`docs/roadmap.md` in a single-file roadmap), between the title and the generated index, as plain lines (no `##` heading, no `- key:` bullets, which `yayh roadmap` would read as a section or an item):
   ```markdown
   **Vision** (<YYYY-MM-DD>): <one sentence>.
   For: <merchants>, <editions>. Must-have: <outcome> by <x.y.z|date>. Out of scope: <list>.
   ```
   A new vision replaces the old paragraph; git keeps the history. Later runs read it as evidence, and `/yay:brainstorm R-<n>` can cite it.
3. **Vision as evidence.** The must-have becomes the first mission, and a mission that serves no part of the vision is questioned before it's kept. An item derived from the vision is evidenced by it: its why is `vision <date>: <the part it serves>`, plus any other evidence. Say which missions and items came from the vision under **Decided**, so they're easy to overrule. Size them like any other item, and add nothing marked out of scope.

## Unclear items

A named item is **unclear** when its title, read with the evidence (bugs, backlog, issues, `readme.txt`, the code), allows two readings that would be built differently: a different user (merchant or shopper), screen, edition, or size (S against L). "Reminders" in a gift plugin could be a shopper's reminder before a scheduled delivery, or a merchant's for unsent gifts. A title is **clear** when only one reasonable reading remains: "Character counter under the gift message field at checkout". When a reading is clear, don't ask; the acceptance column in the report is the check.

1. **Restate, then ask once.** For each unclear item, write the acceptance you would use (what a user can see or do when it's done). Ask about all of them in one AskUserQuestion round (`asking.md`), one question per item:
   - Question: "I read '<title>' as: <acceptance>. Is that it?"
   - Options: that reading, marked "(Recommended)"; 1–2 other readings that would be built differently, each one line; the user can always type their own.
   Pick the recommended reading from the evidence (a matching bug, issue or backlog idea wins), and say what it rests on.
2. **More than 3 unclear items:** ask about the 3 whose readings differ the most in size or user. Write the rest with your reading, and add `yayh roadmap set R-<n> note "reading unconfirmed: <the alternative>"` to each, so `/yay:brainstorm R-<n>` raises it again.
3. **Wait** for the answers before writing those items. Clear items in the same request don't wait: write them in the same commit once the answers are in, so there's still one commit. Told there's nobody to ask (never guessed: `asking.md`), use the recommended readings, list them under **Decided**, and add the `reading unconfirmed` note to each.
4. **Write the answer in.** The chosen reading becomes the item's `acceptance`. When the answer changes the scope, adjust the title (keep the user's words where you can) and the size.

## From sprints to missions

A roadmap written before missions has `## Sprint <n> (<dates>)` sections; `yayh roadmap check` warns about them. Sprints grouped items by date, missions group them by what they achieve, so this is a regrouping, not a rename. Do it once, in the same PR as the change that was asked:

1. **Read every sprint**: its `Goal:` line and its items with their `why`. The goals are the first guess for missions; a sprint that mixed unrelated work splits, and sprints that chased the same outcome merge.
2. **Vision first** when none is recorded (**Vision**, above): the missions hang from it.
3. **Propose the missions** in the confirm step, as the page will read: each mission with its outcome and the items it takes, upkeep items (compatibility, tech debt) under Keep it healthy, and items nobody is working toward under Later. Finished items (`done`, `shipped`, `dropped`) go to the mission they served; `/yay:archive` removes them later. The grouping is yours, listed under **Decided** with the sprint each mission came from.
4. **Write:** `yayh roadmap mission add "<name>" "outcome=<line>"` for each, `yayh roadmap move R-<n> <key|keep|later>` for every item in a sprint section, then `yayh roadmap mission drop sprint-<n>` for each sprint (it refuses while items remain; dropping the last one also removes `sprint_length`, `capacity` and `velocity` from the front-matter), and `yayh roadmap mission order <key>…`. A sprint's `Closed:` line and `#### Sprint review` go with its section; git keeps them.
5. **Repoint the links:** `yayh links --all` rewrites the links blocks that pointed at `sprint-<n>.md`; fix any other link to a sprint file that `grep -rn 'sprint-[0-9]' docs/` still finds. Then `yayh roadmap check` with no errors and no sprint warning.

## Legacy conversion

- **Legacy roadmap.** If the roadmap (`docs/roadmap.md` in a repo from the old harness) has content but no front-matter or no `### R-<n>` items (milestones, checklists, prose from the old harness), this run converts it:
  - Read it as evidence. Unfinished milestones and unticked "done when" boxes become candidates (Plan step 3); finished ones are history and are dropped.
  - Lasting content that isn't a plan (scope rules, business rules, settled decisions) belongs in knowledge, not the roadmap. List those sections. By default, append them to `docs/knowledge/decisions.md` under `## From the old roadmap` in the same commit; the confirm round can change that. Never silently lose them. Old text often links docs the harness wipe removed: run `yayh knowledge check docs/knowledge/decisions.md` and repoint each dead path at its `docs/knowledge/` successor (or drop the link) before committing.
  - The new file replaces the old one entirely (the old version stays in git history). Say so in the confirm step.
- **Legacy backlog files** (no `id:` front-matter) are still evidence. Read `docs/backlog/*.md` directly, not only `yayh artifact list backlog`. When one is promoted, give it front-matter first: `yayh fm set <file> id "$(yayh id next BL)"`, then `title`, `status promoted:R-<n>` and `created`.

## Multi-agent (`--plugins`)

One read-only owner agent per plugin researches its repo; the owners then read each other's briefs, answer each other's integration asks and propose joint work; one synthesis agent shapes the missions the plugins share and orders every plugin's work. The workflow script is `${CLAUDE_PLUGIN_ROOT}/workflows/roadmap-portfolio.js`.

1. **Plugins.** `yayh roadmap peers` lists the sibling plugin folders (dir, name, slug, harnessed, path). `--plugins=all` means every harnessed peer plus this repo; this repo always takes part. Otherwise match each name against the dir, slug or name, case-insensitively, and stop on anything unmatched. Plugins without a harness can join the research, but get no roadmap file written (say so).
2. **Direction.** Settle the portfolio's direction once, for everyone: the focus the user names, else each plugin's recorded vision. It goes in `focus`.
3. **Cost.** The run uses 2N + 1 agents (N + 1 when the user asks for one round). Only when N > 3, ask one question: start with this many agents?
4. **Run** the Workflow tool with the whole text of `${CLAUDE_PLUGIN_ROOT}/workflows/roadmap-portfolio.js` (read it first) as `script`. Don't pass the plugin path as `scriptPath`: the Workflow tool only accepts a `scriptPath` it returned itself or one inside the session's working directory, so a plugin path is refused. Pass these `args`:
   ```json
   { "today": "YYYY-MM-DD", "focus": "", "web": false, "rounds": 2, "models": { /* yayh model table --json */ },
     "plugins": [{ "name": "YayReturns", "slug": "yayreturns", "path": "/abs/path", "repo": "owner/name or empty", "version": "1.1.0", "harnessed": true }] }
   ```
   `web` is true with `--research`. Take `models` from `yayh model table --json` in this repo (`${CLAUDE_PLUGIN_ROOT}/reference/models.md`). Get `repo` from `gh repo view --json nameWithOwner -q .nameWithOwner` in each repo (empty if gh fails), and `version` from `YAY_REPO=<path> yayh version current`.
   The workflow runs in the background: don't end your turn until its completion notification arrives. In a non-interactive run, ending the turn kills it.
5. **Show, don't ask again.** Show the portfolio summary, the shared missions (owner, outcome, per-plugin work), the conventions, and each plugin's missions with their items. Then go on to write: every repo's change is its own branch and PR, easy to change or drop; when the user asks to keep them local, print the commands instead.
6. **Write each harnessed plugin's roadmap**, in its own repo (`YAY_REPO=<path>` for every `yayh` call, `git -C <path>`), following Plan steps 7–8: on its own branch, its missions added in the order returned (a shared mission keeps the same name in every plugin it touches), `existing_id` items moved, new items added, the plugin's vision recorded when it had none. A shared mission's item gets `- shared: <mission name> (owner <plugin>)` and `- depends: <plugin>:R-<n>` where the dependency is known. Skip `cut` items.
7. **Report** one line per plugin (missions, items, PR link) and the shared missions. When the user asked to publish, publish a hub (**Publish**, below).

## Publish (when the user asks to publish or share the roadmap as a page)

1. Load the `artifact-design` skill, then build one HTML page from the committed roadmap(s): the vision first, then each mission in order with its outcome and item cards (id, title, size, target version, status colour), Keep it healthy, Later, the versions with their estimated release dates (`yayh roadmap eta`, marked as estimates with the date they were worked out), open critical and high bugs, and for multi-agent runs the shared missions and one tab per plugin. Write it to the session scratchpad, not the repo.
2. If the roadmap's front-matter (`yayh roadmap file`) has `published: <url>` (or `hub:` for a portfolio), republish to that URL with the Artifact tool. Otherwise publish a new private page and save its URL with `yayh fm set "$(yayh roadmap file)" published <url>` (`hub` in every plugin of a portfolio), committed with the roadmap.
3. If the Artifact tool isn't available, say so and leave the HTML file's path.
