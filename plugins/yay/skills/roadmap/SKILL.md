---
name: roadmap
description: Plan, re-plan or report a Yay plugin roadmap (docs/roadmap/): its vision, the missions that group its items, and the version each item ships in. Use when the user says "roadmap", "plan the roadmap", "what should we build next", "roadmap status", "where are we", "add a mission", "regroup the roadmap", "add to the roadmap", "what goes in 1.5.0", "next minor", "write a brief for R-5", "spec this item for the devs", or "describe what this feature is". Also writes item briefs (docs/briefs/) with --brief.
argument-hint: "[<what to do, in words>] [--status] [--target=<x.y.z|patch|minor|major>] [--brief[=R-<n>] \"<notes>\"] [--research] [--plugins=<a,b|all>]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(gh *), Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion, WebSearch, WebFetch, Workflow, Skill, Artifact
---

# /yay:roadmap

Arguments: `$ARGUMENTS`

The roadmap is `docs/roadmap/`, read top to bottom as: the **vision**, then **missions** (most important first), then **Keep it healthy** (upkeep that serves no mission: compatibility, fixes too big for `/yay:fix`, tech debt), then **Later**.
- `README.md`: front-matter (`missions:` is the order, `horizon`, `updated`), the title, the `**Vision**` lines and a generated index.
- `mission-<key>.md`: `## Mission: <name>`, an `Outcome:` line (what is true for customers when it's done), then its items. `keep.md` starts `## Keep it healthy`, `later.md` starts `## Later`.
- Items are `### R-<n> Title` with `- key: value` bullets. An item sits in one mission; its `target` is the version that ships it, and a mission can span versions.
- `v<x.y.z>.md` lists are generated. An older repo has one `docs/roadmap.md`; every command reads it.

Shape: `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Roadmap). Feature work flows **item → `/yay:brainstorm R-<n>` → `/yay:plan` → `/yay:implement`**, and `/yay:release` marks items shipped.

Edit with `yayh roadmap add|set|move` and `yayh roadmap mission add|order|rename|drop` (a hand edit of a section file, an outcome line or a note, is fine: run `yayh roadmap render` after it), and end every write with `yayh roadmap check` (no errors). Never renumber, reuse or delete an `R-<n>` (dropped items stay `status: dropped`); never edit `v<x.y.z>.md` or the README index. The release brief `release-<v>.md` is the opposite: always hand-written.

| Option | Effect |
|---|---|
| `--status` | Read-only report (**Status**). |
| `--target=<x.y.z\|patch\|minor\|major>` | The version items ship in: with items to add, each new item; alone, **Version plan**; with `--status`, that version's report. |
| `--brief[=R-<n>] "<notes>"` | An **item brief** (`docs/briefs/`) for developers: `${CLAUDE_PLUGIN_ROOT}/reference/briefs.md`. No id: add the item first. |
| `--research` | Also research wordpress.org (reviews, support threads) and 3–5 competitors. |
| `--plugins=<a,b\|all>` | One roadmap across several plugins, an owner agent each: **Multi-agent** in `${CLAUDE_PLUGIN_ROOT}/reference/roadmap-extras.md`. |

Adding, moving, retargeting and dropping items, and adding, renaming or reordering missions, are asked in words (**Quick edits**). So is publishing the roadmap as a page: read **Publish** in `roadmap-extras.md` then.

There is no calendar to plan: the order is the priority, and **when** comes from `yayh roadmap eta` (each version's open sizes over the measured pace; sizes S = 1, M = 1.5, L = 2.5 dev-days). Sizes are inferred. Every change ends in a PR.

**A roadmap that still has sprints** (`roadmap check` warns about sprint sections): regroup it first, as **From sprints to missions** in `roadmap-extras.md` says, in the same PR as the change that was asked.

## Where the edit happens
`yayh roadmap branch` gives the branch and the checkout to work in (this branch, else today's docs worktree; it converts a single-file roadmap there, so say so). Commit by path, `git add -- docs/roadmap docs/roadmap.md <promoted backlog files> <docs/assets/R-<n>>` (drop `docs/roadmap.md` if it never existed), as `docs(roadmap): <summary>`. Then `yayh pr open - --title="docs(roadmap): <summary>" --body-file=<file>` (it prints the commands when it can't push). `--status` never writes.

## Status (`--status`)
`yayh roadmap status`, `yayh roadmap check` and `yayh roadmap sync --dry-run` (items whose status lags their brainstorm or plan, including `done`: merged, not released). Report: the vision in one line; each mission with its outcome and items with status (marked as "Mark results" in `${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`); each open version with what's left and its estimated release date (`eta` lines: say it's an estimate and which rate it used); critical and high bugs with no item or fix branch; drift and check errors; the next commands from `yayh status`. Never write.

## Quick edits
The request says what to change, in words: "add Gift wrap [S] to the gifts mission", "move R-5 to later", "R-3 to 1.1.0", "drop R-7, nobody asks for it", "add a mission for B2B stores", "put the gifts mission first". On the branch, then `check`, **one** commit and the PR, however many edits:
- **Add** "<title>": `yayh roadmap add "<title>" mission=<key|keep|later> size=<S|M|L> [target=<v>] "why=<line>" "acceptance=<line>"`. The mission: the one the request names, else the one whose outcome the item serves (`yayh roadmap mission list`), `keep` for upkeep, `later` when it serves none and isn't wanted now; say which you chose. `target` from `--target` or a version the request names. Infer a missing why, size or acceptance from the title and evidence, and say what you used; the user naming an item is its evidence (why: `requested <date>`), so don't ask for one. Acceptance is what a user can see or do when it's done, not how it's built. Several items (`"A; B"`, a plain-words list) are one `add` each, in order; a hint in a title (`"Gift wrap [S]"`) is honoured and stripped. A screenshot is evidence for its item: kept with `yayh asset add R-<n> <path> "<caption>"` and a `screenshots` bullet (`artifacts.md`, Screenshots). **Short or unclear titles** ("Reminders"): check your reading first, as **Unclear items** in `roadmap-extras.md` says. Show the added items as one table (id, title, mission, size, target, acceptance), and offer briefs after the commit (`briefs.md`, **Offer after planning**).
- **Move** R-<n> to a mission, Keep it healthy or Later: `yayh roadmap move R-<n> <key|keep|later>` (with a version too, target it). **Retarget** R-<n> to a version or none: `yayh roadmap set R-<n> target …`. **Drop** R-<n>: `set … status dropped` and `set … note "<reason from the request, or dropped <date>>"`, without asking.
- **Missions:** `yayh roadmap mission add "<name>" "outcome=<line>"` (a short name people will say, an outcome a customer could notice), `mission order <key>…` (those first), `mission rename <key> "<name>"`, `mission drop <key>` (only once it has no items). A new mission with no outcome given: write one from the request and say so.
- Commit `docs(roadmap): add R-<n> <title>` (`add R-5..R-7 for 1.5.0`) / `move R-<n> to <mission>` / `target R-<n> to <v>` / `drop R-<n>` / `add mission <name>`; mixed edits get one summing commit.

**Target version:** resolve `patch|minor|major` with `yayh git bump "$(yayh version current)" <part>` and say which it became; refuse a version not newer than the current one. The mission says *why* an item is built, the target *which release* carries it.

## Plan (default)
1. **Where we are.** No roadmap (`yayh roadmap layout` prints `none`): suggest `/yay:harness-init` and stop. `yayh roadmap evidence` gives the status, check, drift, backlog ideas, open notes, plans, brainstorms and bugs in flight, readme versions, known issues and decisions, 90 days of git log, unmerged branches and GitHub issues. Keep every existing item and id. Content without front-matter or `### R-<n>` items, or backlog files without `id:`: read **Legacy conversion** in `roadmap-extras.md`.
2. **Vision.** The roadmap opens with it. None recorded (`roadmap check` warns), or the request gives a new direction ("this quarter is about retention"): read **Vision** in `roadmap-extras.md` now; its question round comes before any mission or item. A recorded vision the request doesn't change stays as it is.
3. **Evidence.** Read what `evidence` points at; don't invent demand. A deferred note whose plan is done is a candidate; an open decision affecting an item in a mission belongs in its `note:`. A WordPress or WooCommerce release newer than "Tested up to" is a Keep it healthy item. `--research`: one `Agent` with a fixed report format (pain points with links, competitor gaps), model and effort from `yayh model resolve web-research`.
4. **Missions.** Group the work by what it achieves for customers, not by when it's built or which code it touches. Each mission has a short name and one outcome line a customer could notice; it serves the vision, and the vision's must-have is the first mission. Keep existing missions unless the vision changed; a mission with nothing left open stays until `/yay:archive` removes it. Few missions that each mean something beat many thin ones.
5. **Candidates:** title, why (customer value and its evidence: `B-<n>`, `BL-<n>`, `#issue`, a URL, or `vision <date>: <the part it serves>`), size, editions, value high/medium/low, `from`, and its mission (or Keep it healthy, or Later). Prefer small, evidenced items; a bug is an item only when it's bigger than a `/yay:fix`. Order the items inside a mission the way they'd be built: dependencies first, then value per day.
6. **Confirm.** Show the page as it will read: the vision, then a table per mission (id or "new", title, size, target, why) under its outcome, Keep it healthy, Later, and the `eta` per version. Don't ask for approval: it's a local branch. Ask (one AskUserQuestion, at most 3, `asking.md`) only about cuts someone may consider a must, or a priority conflict the evidence can't settle; how the items are grouped and where legacy sections go are yours, under **Decided**.
7. **Write.** Front-matter `updated` (and `horizon` when the user names a date the plan looks to). Missions: `yayh roadmap mission add`, then `mission order` with the whole order. Existing items: `yayh roadmap move`, and `yayh roadmap sync` for drift. New items: `yayh roadmap add … mission=<key> "acceptance=…" ["editions=free, pro"] [from=…] ["depends=R-<a>, R-<b>"] [target=…]`; every item in a mission or in Keep it healthy has an acceptance (one line plus the edge case that matters most; add missing ones with `set R-<n> acceptance`) and its `depends` (`yayh status` orders by it). Promoted backlog ideas: `yayh fm set <file> status promoted:R-<n>`; a deferred note that became an item: `yayh fm set <file> affects "[R-<n>]"`. `check` with no errors.
8. Commit `docs(roadmap): plan <the vision in a few words>` and PR. **Report** the missions with the new ids, what moved to Later, promoted, the release estimate per version (`yayh roadmap eta`), the PR, and **Next** (usually `/yay:brainstorm R-<n>` for the first open item of the first mission). Offer briefs for the items added.

Every new item's `why` points at something real (the user naming it, or the recorded vision, counts).

## Version plan (`--target=<v>` with no items to add)
1. Resolve `<v>`; run Plan steps 1 and 3. Scope: `yayh roadmap list --target=<v>` plus the items the request names (**Unclear items** applies); asked for suggestions, propose evidenced candidates and say which you added.
2. **Fit:** target the items (`yayh roadmap set R-<n> target <v>`), then `yayh roadmap eta` gives the estimated release date: say the date, the dev-days left and the rate it used (measured pace, or the default until 2 items are built). A date the user named that the estimate misses: name what to cut or retarget (a hard call for the question round). Always name 1–3 **cut candidates** (low value per day, nothing depends on them).
3. **Release brief:** `yayh roadmap brief <v>` creates `docs/roadmap/release-<v>.md` (or update the existing one), in plain words a leader or support can read: **Goal**; **Release criteria** (`- [ ]` lines from the items' acceptance, every edition and checkout they name, upgrades from the last release, any wordpress.org guideline; `/yay:release` checks them); **Out of scope** (plus "Cut first if late: R-<a>, R-<b>"); **Risks** (impact, what limits it); **Open questions** (each with the proposal the work follows).
4. Write and commit as Plan 7–8 (`docs(roadmap): plan <v>`, every item `target=<v>`, the brief in the same commit). Report the version table (id, title, size, mission, status), the estimated release date, cut candidates, open questions, **Next**, and offer briefs.

`--status --target=<v>` is read-only: the version's items with status and mission, what's left, its estimated release date, the item holding the release back, and `yayh roadmap brief <v> --check` (unticked criteria and open questions, or that it has no brief yet).
