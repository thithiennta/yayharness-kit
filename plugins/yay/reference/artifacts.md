# Workflow artifacts

Every step of the workflow leaves a markdown file in the repo. Its front-matter is how the next step finds it. Skills must write front-matter exactly in this shape, because the kit's bash tools parse it.

## Front-matter rules (the parser depends on them)

- The file starts with a line `---` and the front-matter ends at the next `---`.
- One `key: value` per line, flat with no nesting. Keys are lowercase `snake_case`.
- Lists are inline: `tags: [checkout, blocks]`. Empty values are written `key:`, never `null` or `~`.
- No multi-line values. Prose goes in the body.
- Dates are `YYYY-MM-DD`. Refs are full or short git SHAs or tags.

## Links (generated)

GitHub shows front-matter as plain text, so `pr: 136` or `from: BS-3` can't be clicked. Under the `# <id> <title>` line of every brainstorm, plan, bug, backlog note, design and brief, `yayh` keeps a block it writes from the front-matter (`pr`, `branch` until there's a PR, `from`, `roadmap` and its brief, `design`, `item`, `affects`; ids that resolve, and `#<n>` issues):
```
<!-- yay:links -->
[PR #136](https://github.com/<owner>/<repo>/pull/136) · [R-12](../roadmap/v1.5.0.md#r-12-express-checkout-buttons) · [R-12 brief](../briefs/R-12-express-checkout.md) · [BS-3](../brainstorms/2026-11-20-express-checkout.md)
<!-- /yay:links -->
```
- Never edit it: `yayh artifact new`, `yayh brief new` and `yayh fm set` of one of those keys rewrite it; `yayh links <file|ID>` or `yayh links --all` refreshes by hand (`--all --check` exits 1 when one is stale). Brief and report checks and renders skip it.
- In the body, name another artifact with a relative link, `[P-4](../plans/express-checkout.md)`, not a path in backticks. `yayh plan check`, `design check` and `brief check` warn about a backticked `docs/<artifact folder>/….md` path outside `## Tasks` (where paths are files to edit).

## IDs

| Prefix | Artifact | Where |
|---|---|---|
| `R-<n>` | Roadmap item | `docs/roadmap/v<x.y.z>.md` (the version that ships it) or `later.md` (older repos: `docs/roadmap.md`), one `### R-<n> Title` heading per item |
| `BS-<n>` | Brainstorm | `docs/brainstorms/YYYY-MM-DD-<slug>.md` |
| `P-<n>` | Plan | `docs/plans/<slug>.md` |
| `B-<n>` | Bug report | `docs/bugs/YYYY-MM-DD-<slug>.md` |
| `UX-<n>` | UI/UX design | `docs/designs/<slug>.md` |
| `BL-<n>` | Backlog idea, or a note: a pending decision or work left for later | `docs/backlog/<slug>.md` |

Get the next free ID with `yayh id next <PREFIX>`. It scans `docs/` and returns one more than the highest ID found. IDs never get reused, so when deleting an artifact, set its `status` to `dropped` instead. Shipped work leaves `docs/` only through `/yay:archive`, which keeps its id in `docs/archive.md` (see Archive below). Two branches can claim the same ID. `/yay:implement` and `/yay:fix` check this before opening a PR, and the later branch renumbers.

Slugs are lowercase words joined by `-`, at most 50 characters (`yayh slug "<text>"`).

## Where artifacts live before they have a branch

`/yay:brainstorm`, `/yay:plan` and `/yay:debug` run before any branch exists, so they only **create new files** (`yayh artifact new …`) in the current checkout, uncommitted. They never edit tracked files there. `/yay:implement` and `/yay:fix` create the worktree, then move those files into it (`yayh artifact carry <worktree> <files>`). Status changes to existing tracked files (the roadmap item, an older brainstorm) happen inside the branch. That way every artifact is committed with the work it describes.

When you're already on a non-base branch, a skill may commit its new artifact there, if asked ("commit it").

## Screenshots

Users often attach a screenshot when they ask for a roadmap item, a plan, a brainstorm, a design or a bug report: a UI to copy, a bug as it shows on screen, or a layout that's wrong. Every skill that writes one of those artifacts handles it the same way.

1. **Read it first.** Open the image (a pasted image is already in the conversation; for a path, `Read` it) and treat it as evidence, like a log line.
2. **Write down what it shows, in text.** The artifact must make sense without the image, because later steps and agents may never open it. Add one `**Seen in screenshot:**` line to the body (in Symptoms for a bug): the screen and where it is (wp-admin › WooCommerce › Settings › Gift, the checkout on mobile), what's wrong or wanted, and the exact text visible on screen (error messages, labels, prices). Fold what matters into the fields that drive the work: a bug's Symptoms and Environment, a roadmap item's `acceptance`, a design's Where and States, a plan's Goal and Verify.
3. **Keep the file when there is one,** even when it looks blank, cropped or unreadable: the user chose it as evidence. Say what you couldn't make out. Once the artifact exists, run `yayh asset add <ID> <path> "<what it shows, a few words>"` for each image. It copies the file to `docs/assets/<ID>/<n>-<slug>.<ext>` (png, jpg, gif, webp) and prints the markdown link, which works from any `docs/<folder>/` file. Put the link under a `**Screenshots:**` line in the body, next to the Seen-in-screenshot line. For a roadmap item, use a bullet instead: `yayh roadmap set R-<n> screenshots "<link> <link>"`.
4. **A pasted image has no file.** An image pasted straight into the chat reaches you as image data, with no path, so it can't be saved. Do steps 1 and 2, and say in the report: "The screenshot isn't saved in the repo. To keep it, drag the file into the terminal (that pastes its path) and ask again." Never make up a path.

Screenshots follow their artifact. `yayh artifact carry` takes an artifact's untracked `docs/assets/<ID>/` into the worktree with it (pass `docs/assets/R-<n>` yourself for a roadmap item's screenshots). Stage them by path with the artifact (`git add -- <artifact> docs/assets/<ID>`). `yayh artifact archive` removes them with the artifact, and keeps the artifact while one of its screenshots has uncommitted changes. When an id is renumbered, `yayh asset move <old> <new>` moves the folder, and you fix the links. A later artifact may link to its source's screenshots (a plan to its `R-<n>`'s) instead of copying them.

## Shapes

### Roadmap: `docs/roadmap/`
One file per version, read and written by `yayh roadmap` as one document:
```
docs/roadmap/
  README.md      front-matter, title, the vision, then a generated index of the versions
  v1.5.0.md      "## Version 1.5.0", its missions, and the items 1.5.0 ships
  v1.6.0.md
  later.md       "## Later": the items with no version yet
  release-1.5.0.md  hand-written release brief (yayh roadmap brief 1.5.0): goal, release criteria, out of scope, risks, open questions
```
Put together (README first, versions oldest first, Later last), the document reads:
```markdown
---
horizon: 2026-12-31             # optional: the date the plan looks to
updated: 2026-11-10
published:                      # page URL, set when /yay:roadmap publishes it (hub: for a portfolio)
---
# Roadmap: YayCheckout

**Vision** (2026-11-10): the fastest checkout for WooCommerce stores that sell gifts.
For: small gift stores, Free and Pro. Must-have: one-click pay by 1.5.0. Out of scope: subscriptions.

## Version 1.5.0

**Missions**
- **one-click pay**: a shopper pays from the product page without filling a form, so fewer carts are abandoned.

<!-- yay:roadmap-items:start: generated by `yayh roadmap` from the items below; edit those, not this table -->
| Item | Status | Size | Mission |
|---|---|---|---|
| [R-12 Express checkout buttons](#r-12-express-checkout-buttons) | ⬜ todo | M | one-click pay |
| [R-16 WooCommerce 10.4 compatibility](#r-16-woocommerce-104-compatibility) | ⬜ todo | S | - |
<!-- yay:roadmap-items:end -->

### R-12 Express checkout buttons
- status: todo
- size: M
- mission: one-click pay
- why: one line on the customer value, with its evidence (B-3, #241, a review URL)
- acceptance: one click on the product page pays with Apple Pay or Google Pay; hidden when the gateway is off
- editions: free, pro
- from: BL-9

### R-16 WooCommerce 10.4 compatibility
- status: todo
- size: S

## Later

### R-15 Import layouts from a URL
- status: todo
- size: L
```
- **The roadmap is where a developer learns the direction** before brainstorming or building: the vision (where the plugin is going; `/yay:roadmap` records it), then each version with its missions and items. There are no dates and no calendar: versions are built oldest first.
- **The file an item is in is the version that ships it.** `yayh roadmap set R-<n> target <x.y.z>` (or `move`) moves it to that version's file, `target none` to Later. A version left with no items goes; `/yay:archive` removes a released version's file once its last item is archived.
- **Missions** say what a version gives customers: `- **<name>**: <one sentence>` lines under `**Missions**`, at the top of the version's section, written by `/yay:roadmap` (`yayh roadmap mission set <x.y.z> "<name>" "<sentence>"`) or by hand. An item points at one with `- mission: <name>`; it may have none, and Later has no missions. A mission that continues in the next version is written in both files. The vision and the missions are optional: a roadmap may have neither, and `roadmap check` doesn't look at them. Missions are for the people reading the roadmap: item briefs don't repeat them, and no skill but `/yay:roadmap` reads them.
- **When** comes from the version: `yayh roadmap eta` estimates each version's release date from the sizes still open and the pace so far (`yayh roadmap pace`: sizes over working days taken, once 2 items are built; 0.8 dev-days a working day until then). Versions add up, oldest first. The files hold no such date, so they change only when the roadmap does.
- Items are `### R-<n> Title` with `- key: value` bullets (no front-matter, because many items share one file). `status` and `size` are required. Optional: `mission`, `why`, `acceptance` (what a user can see or do when it's done: the plan's Goal and Verify start from it, and `roadmap check` warns about an item in a version that is still `todo` or `brainstorming` without one), `editions`, `from`, `started` and `built` (dates: set when the item goes `in-progress`, and by `/yay:implement` when its plan is done; `yayh roadmap pace` compares them with the size), `note` (e.g. why it was dropped), and `shared` and `depends` (cross-plugin work).
- `status` is one of `todo` (on the roadmap, not started), `brainstorming[:BS-<n>]`, `planned-in:P-<n>`, `in-progress`, `done`, `shipped:<version>`, `dropped`. `/yay:roadmap` syncs it from brainstorms and plans (`yayh roadmap sync`), `/yay:implement` sets `in-progress`, and `/yay:release` sets `shipped:<version>`. `done` means merged but not released yet: every plan for the item reads `status: done` on the base branch. It no longer counts as open work, and setting it adds `- merged: <date>`, which ends the item's `pace` record in place of `built`.
- `size`: S (1 dev-day), M (1.5), L (2.5): an AI-assisted build of 0.5, 1 or 2 days, plus 0.5 for review, QA and release. Split anything bigger than an L.
- **Each version file and `later.md` opens with a generated table of its items**, between the `yay:roadmap-items` markers and before the first item: a link to the item, its status after an icon (⬜ todo, 💭 brainstorming, 📝 planned-in, 🚧 in-progress, ✅ done, 🚀 shipped, ⏭️ dropped), its size and its mission. Every roadmap write rewrites it and every read drops it, so it is never content: edit the items, not the table. Sections from before version files get none.
- Edit with `yayh roadmap add|set|move`, and validate with `yayh roadmap check`. Each write regenerates the README index (version, missions, item counts, dev-days left) and the item tables; after a hand edit of a version file, run `yayh roadmap render` (`yayh roadmap check` warns until then).
- **Roadmaps from before version files** have `## Sprint <n> (<dates>)` sections, a `- target:` line per item and generated `v<x.y.z>.md` lists. Every command still reads them, and `roadmap check` warns until `yayh roadmap migrate` (run by `/yay:roadmap`) moves the items into version files.
- Older repos keep the whole document in `docs/roadmap.md`. Every command reads it; `yayh roadmap split` (run by `/yay:roadmap` on its first write) converts it. `yayh roadmap layout` says which, and `yayh roadmap file` names the file with the front-matter.

### Item brief: `docs/briefs/R-<n>-<slug>.md`
```
item: R-12                      # the roadmap item it describes (never id:, so R-12 still resolves to the roadmap)
title: Express checkout buttons
status: draft | ready
lang: en                        # en | vi (config language, or --lang)
author: Lan
created: 2026-11-10
```
Body: In one line, Problem, What the user sees (numbered), Rules and edge cases, Out of scope, Done when (3-7 `- [ ]` checks), Open questions, and an optional, last For developers (known constraints only). Vietnamese briefs use Tóm tắt, Vấn đề, Người dùng thấy gì, Quy tắc và trường hợp đặc biệt, Ngoài phạm vi, Xong khi, Câu hỏi mở, Dành cho lập trình viên.

What one roadmap item **is**, in plain words, for the developers. How to write one (`/yay:roadmap --brief`) and how skills use it: `reference/briefs.md`. `yayh brief new R-<n>` creates it and sets the item's `- brief:` bullet, `yayh brief check` validates it, `yayh brief path R-<n>` finds it, `yayh brief render` shares it as a page (`.yay/briefs/`, gitignored), and `/yay:archive` removes it with its item.

### Brainstorm: `docs/brainstorms/YYYY-MM-DD-<slug>.md`
```
id: BS-3
title: Express checkout buttons
status: open | decided | dropped
from: R-12                      # roadmap item, bug id or empty
decision:                       # chosen direction once status is decided
picture:                        # confirmed <YYYY-MM-DD> | skipped <reason> | empty (reference/preview.md)
mockup:                         # .yay/designs/<id>-picture.html, when the picture has an HTML mockup
created: 2026-11-10
```
Body: Problem (with the assumptions checked), Picture (the confirmed picture of the outcome, when the preview ran), Direction (the one to build, its size and why), Discarded (one line each), Risks and edge cases, Open questions. Older brainstorms with Constraints, Options and Recommendation still read: their decision is the direction.

### Plan: `docs/plans/<slug>.md`
```
id: P-4
title: Express checkout buttons
status: draft | ready | in-progress | done | dropped
from: BS-3                      # brainstorm, roadmap item or bug id
roadmap: R-12
design: UX-2                    # the UI it builds, when it has one
picture:                        # confirmed <YYYY-MM-DD> | skipped <reason> | empty (reference/preview.md)
mockup:                         # .yay/designs/<id>-picture.html, when the picture has an HTML mockup
type: feat                      # branch type for /yay:implement (feat fix chore refactor perf docs test)
branch: feat/express-checkout   # set by /yay:implement
pr:                             # PR number, set by /yay:implement
checked:                        # short commit `yayh plan ready` checked the plan against; `yayh start` prints a `changed` line for each cited file that differs since
editions: [free, pro]
created: 2026-11-10
```
Body: Goal (what changes for the user and what done means), `## Decisions` (what the builder can't read in the code, one row each: `- D1 <what>, because <why> (<who>, <date or source>)`, where who is the user, a brief, a brainstorm or "developer"; an open question is `- D2 open (BL-<n>): <question>; the plan does <default>`, rewritten with the answer once its note is settled; then **Keeps working:** and **Not in this plan:** lines; the section is optional, and an older plan's `Open: BL-<n>` line under Risks still reads), `## Picture` (the confirmed picture, copied from the source as "from <id>" or confirmed by this plan; `yayh plan check` and `yayh brainstorm check` fail a `picture: confirmed` with an empty section, and artifacts without the key still pass), `## Tasks` as `- [ ] T1 …` checkboxes in build order, `## Verify` (the acceptance criteria) and Risks (what could break and how to roll back). Each task says what changes and where, not the edit steps: it names the files it touches, the function, hook or option it changes and the decision it builds (`D1`), and may end with tags: `[size: S|M|L]`, the estimate; `[after: T<n>]`, a task it needs that isn't the one before; `[risk: 1|2|3]`, how hard it is to undo (untagged is 2, and `yayh plan risk` lists them), which makes `/yay:implement` review a risk-3 task before its commit; and `[tier: veryfast]`, which makes `/yay:implement` delegate it to a subagent on that tier (`reference/models.md`). `yayh plan check` warns on an unknown size or an `after:` that isn't an earlier task. On a `draft` or `ready` plan it also warns on a cited `path:line` past the end of its file (on a task line or the lines under it), a task over 120 words with the lines under it, and a task that names a `D<n>` no row has; an open row whose note is already settled warns until the plan is done. A Verify check written as ``- `<command>` → <expected>`` (`exit N`, or text the output contains) is a command check that `yayh verify P-<n> --run` runs. A check that ends with a test layer, `(unit)`, `(integration)`, `(js)` or `(e2e)`, is proven by a test of that layer, which `/yay:implement` (or `/yay:test`, `/yay:e2e`) writes, tagged with the plan id. Every other item is a manual check. A risk-3 task needs a command check or a test-layer check. A Verify item may start with a result icon (`✅`, `❌`, `⚠️`, `⏭️` or `⬜`, `reference/reporting.md`, "Mark results"), which the parser skips: `yayh verify P-<n> --run --mark` writes ✅ or ❌ on each command check, and `yayh verify --backfill` puts ⏭️ (not run) on the unmarked items of every `done` plan, once. `/yay:implement` ticks the boxes as it goes. Older plans may still have Findings, Approach and non-goal sections, Reuse and Callers lines, a Tests or E2E line or a `lane:` key: they still pass `plan check`, and those parts are read as notes. A tiny change has no plan file at all (`/yay:implement`'s tiny lane).

### Design: `docs/designs/<slug>.md`
```
id: UX-2
title: Express checkout buttons
status: draft | ready | dropped
from: BS-3                      # brainstorm, roadmap item, bug or plan
surfaces: [admin, checkout]     # where it shows: admin, product, cart, checkout, my-account, block, email
editions: [free, pro]
mockup: .yay/designs/express-checkout-buttons.html   # optional clickable local prototype (gitignored), or a Design canvas URL (--canvas)
created: 2026-11-10
```
Body: Job, Where it lives, Flow, Screens (one `###` per screen, each with an ASCII wireframe in a code block and the existing components it reuses), States (empty, saving, success, error, no permission, Pro in Free), Copy, Accessibility, Decisions, Acceptance. `/yay:design` writes it and `yayh design check` validates it. A plan that builds it sets `design: UX-<n>`. Its UI tasks name the screen they build, and its Verify includes the Acceptance checks.

### Bug report: `docs/bugs/YYYY-MM-DD-<slug>.md`
```
id: B-7
title: Coupon field disappears after shipping change
status: open | root-caused | fixed | wontfix | duplicate
severity: critical | high | medium | low
editions: [pro]
found_in: 1.3.2                 # version, tag or ref
fixed_in:                       # version, set on release
branch:
pr:
created: 2026-11-10
```
Body: Symptoms, Environment (PHP/WP/WC/edition/theme), Repro steps, Root cause (`file:line` evidence and confidence high/medium/low), Fix options (1 to 3, with a recommendation), Regression test proposal.

### Backlog: `docs/backlog/<slug>.md`
```
id: BL-9
title: Refund email wording
kind: idea | decision | deferred   # missing means idea
status: open                       # see below
from: P-4                          # where it came up: plan, bug, roadmap item, brainstorm
affects: [P-5, R-12]               # other plans or items it changes once settled
default: reuse the order email copy   # decision: what the work does until it's decided
decision:                          # decision: the answer (or why it was dropped)
settled:                           # date, set by yayh backlog settle
created: 2026-11-10
```
Three kinds share the folder and the `BL` ids:
- **idea**: something to maybe build. `status: idea | promoted:R-15 | dropped`; `/yay:roadmap` promotes it.
- **decision**: a call that couldn't be made when it came up (it needs product input, or waits on how other work turns out). The work goes on with `default:` and never stops for it. `status: open | decided | dropped`.
- **deferred**: work left for later: out of the plan's scope, a follow-up, a nice-to-have found while building. `status: open | planned:P-6 | dropped`.

Body: the question and its options (decision), or what's left and where it would go (deferred), and why it waited.

**Notes are picked up again.** Before working on a plan, `/yay:plan`, `/yay:implement` and `/yay:fix` run `yayh backlog open --for=<id>`. It lists the open notes whose `from:` or `affects:` is that plan, its roadmap item or its source, from this checkout and every worktree. Each one is either settled into the plan (`yayh backlog settle BL-n decided "<answer>"`, or `planned P-n` when the plan takes the work as a task) or left open, on purpose, for later. Deferred work that lands without a plan, through `/yay:fix` or a tiny change, is closed with `yayh backlog settle BL-n done "<commit or PR>"`. `yayh plan check` warns about every open note that touches the plan. Settling a note edits its file, so it's committed on the branch that settles it, like any tracked artifact.

### Archive: `docs/archive.md`
```markdown
| ID | Title | Status | Archived | File | Commit |
|---|---|---|---|---|---|
| P-4 | Express checkout buttons | done | 2026-11-12 | docs/plans/express-checkout-buttons.md | 1a2b3c4d5e6f |
| R-12 | Express checkout buttons | shipped:1.5.0 | 2026-11-12 | docs/roadmap/v1.5.0.md | 1a2b3c4d5e6f |
```
`yayh artifact archive --yes` (run by `/yay:archive`) deletes finished work a release has shipped, and appends one row per artifact. **Commit** is the last commit that had the file, so `git show <commit>:<file>` prints it.
- **What goes:** artifacts whose status was final in the release tag's tree and still is. That means a plan `done` or `dropped`, a brainstorm `decided` or `dropped`, a bug `fixed`, `wontfix` or `duplicate`, a settled backlog note, a roadmap item `shipped:<v>` or `dropped`, a dropped design, or a ready one whose plans go. Each must have no uncommitted changes and no id link to anything that stays. A mission whose last item this run archives goes too, and so does a released version's brief once none of its items remain.
- **IDs stay taken:** `yayh id next` counts the rows. `yayh artifact resolve <id>` of an archived id says so and gives its `git show` command.
- **Pace history goes too:** archived roadmap items take their `started`/`built` dates with them, so `yayh roadmap pace` only counts what's still in the roadmap.
- Rows are never edited or removed.

### Release notes: `docs/releases/<version>.md`
```
version: 1.4.0
date: 2026-11-24
editions: [free, pro]
tag: v1.4.0
published:
```
Body: customer-facing notes (headline, New, Improved, Fixed). No commit hashes or internal IDs in the text: each New/Improved/Fixed bullet ends with a hidden comment naming its artifacts, `<!-- P-4 -->` or `<!-- B-7 R-12 -->`, which `yayh whats-new items` reads. `published:` holds the `/yay:whats-new` page URL once it's published.

### Knowledge docs: `docs/knowledge/*.md`
```
area: architecture | conventions | integrations | known-issues | decisions | <custom>
updated: 2026-11-10
updated_ref: 062f792            # HEAD when last verified (yayh knowledge stamp)
covers: [includes/, yaycheckout.php]   # git pathspecs this doc describes
```
`yayh knowledge stale` lists files under `covers` that changed since `updated_ref`. The CLAUDE.md project block keeps the same two values on its start marker: `<!-- yay:project:start ref=062f792 updated=2026-11-10 -->`. What to write is in knowledge.md.

## Commit trailers

- `Plan: P-4`: added by `/yay:implement` on every commit in a plan's branch.
- `Fixes: B-7`: added by `/yay:fix`. `/yay:changelog` turns it into a customer-facing "Fixed" line, and `/yay:release` sets the bug's `fixed_in`.
- `Roadmap: R-12`: optional. `/yay:release` marks the item `shipped:<version>`.
