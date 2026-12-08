---
name: roadmap
description: Plan, re-plan or report a Yay plugin roadmap (docs/roadmap/): its vision, the items of each version, and the missions that say what a version is for. Use when the user says "roadmap", "plan the roadmap", "what should we build next", "roadmap status", "where are we", "add a mission", "add to the roadmap", "what goes in 1.5.0", "next minor", "write a brief for R-5", "spec this item for the devs", or "describe what this feature is". Also writes item briefs (docs/briefs/) with --brief.
argument-hint: "[<what to do, in words>] [--status] [--target=<x.y.z|patch|minor|major>] [--brief[=R-<n>] \"<notes>\"] [--research] [--plugins=<a,b|all>]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(gh *), Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion, WebSearch, WebFetch, Workflow, Skill, Artifact
---

# /yay:roadmap

Arguments: `$ARGUMENTS`

The roadmap is `docs/roadmap/`. A developer opens it to learn where the plugin is going before they brainstorm or build: the **vision** in the README, then each version's file with its **missions** and items.
- `README.md`: front-matter (`horizon`, `updated`), the title, the `**Vision**` lines and a generated index of the versions.
- `v<x.y.z>.md`: `## Version <x.y.z>`, then `**Missions**` (one `- **<name>**: <what it gives customers>` line each), then a generated table of its items (written by `yayh roadmap`, never by hand), then the items that version ships. `later.md` (`## Later`) holds the items with no version yet, and has no missions.
- Items are `### R-<n> Title` with `- key: value` bullets. The file an item is in is its version; `- mission: <name>` points at one of that version's missions, and an item may have none.
- An older repo has one `docs/roadmap.md`; every command reads it.

**Missions are for people.** They are written here and read by developers in the roadmap. Don't copy them into item briefs, and no other skill plans or builds from them.

Shape: `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Roadmap). Feature work flows **item → `/yay:brainstorm R-<n>` → `/yay:plan` → `/yay:implement`**, and `/yay:release` marks items shipped.

Edit with `yayh roadmap add|set|move` and `yayh roadmap mission set|drop` (a hand edit of a version file, a mission line or a note, is fine: run `yayh roadmap render` after it), and end every write with `yayh roadmap check` (no errors). Never renumber, reuse or delete an `R-<n>` (dropped items stay `status: dropped`); never edit the README index. The release brief `release-<v>.md` is always hand-written.

| Option | Effect |
|---|---|
| `--status` | Read-only report (**Status**). |
| `--target=<x.y.z\|patch\|minor\|major>` | The version items ship in: with items to add, each new item; alone, **Version plan**; with `--status`, that version's report. |
| `--brief[=R-<n>] "<notes>"` | An **item brief** (`docs/briefs/`) for developers: `${CLAUDE_PLUGIN_ROOT}/reference/briefs.md`. No id: add the item first. |
| `--research` | Also research wordpress.org (reviews, support threads) and 3–5 competitors. |
| `--plugins=<a,b\|all>` | One roadmap across several plugins, an owner agent each: **Multi-agent** in `${CLAUDE_PLUGIN_ROOT}/reference/roadmap-extras.md`. |

Adding, retargeting and dropping items, and adding or rewording a version's missions, are asked in words (**Quick edits**). So is publishing the roadmap as a page: read **Publish** in `roadmap-extras.md` then.

There is no calendar to plan: versions are built oldest first, and **when** comes from `yayh roadmap eta` (each version's open sizes over the measured pace; sizes S = 1, M = 1.5, L = 2.5 dev-days). Sizes are inferred. Every change ends in a PR.

**A roadmap from before version files** (`roadmap check` warns about sprint sections or `- target:` lines): bring it over first, as **From sprints to version files** in `roadmap-extras.md` says, in the same PR as the change that was asked.

## Where the edit happens
`yayh roadmap branch` gives the branch and the checkout to work in (this branch, else today's docs worktree; it converts a single-file roadmap there, so say so). Commit by path, `git add -- docs/roadmap docs/roadmap.md <promoted backlog files> <docs/assets/R-<n>>` (drop `docs/roadmap.md` if it never existed), as `docs(roadmap): <summary>`. Then `yayh pr open - --title="docs(roadmap): <summary>" --body-file=<file>` (it prints the commands when it can't push). `--status` never writes.

## Status (`--status`)
`yayh roadmap status`, `yayh roadmap check` and `yayh roadmap sync --dry-run` (items whose status lags their brainstorm or plan, including `done`: merged, not released). Report: the vision in one line; each open version with its missions and its items with status (marked as "Mark results" in `${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`), what's left and its estimated release date (`eta` lines: say it's an estimate and which rate it used); critical and high bugs with no item or fix branch; drift and check errors; the next commands from `yayh status`. Never write.

## Quick edits
The request says what to change, in words: "add Gift wrap [S] to 1.6.0", "R-3 to 1.1.0", "move R-5 to later", "drop R-7, nobody asks for it", "1.6.0 is also about trust: shoppers see the final price early". On the branch, then `check`, **one** commit and the PR, however many edits:
- **Add** "<title>": `yayh roadmap add "<title>" [target=<v>] [mission=<name>] size=<S|M|L> "why=<line>" "acceptance=<line>"`. The version: `--target` or the one the request names, else Later; say which you chose. The mission: one that version lists (`yayh roadmap mission list <v>`) when the item plainly serves it, else none. Infer a missing why, size or acceptance from the title and evidence, and say what you used; the user naming an item is its evidence (why: `requested <date>`), so don't ask for one. Acceptance is what a user can see or do when it's done, not how it's built. Several items (`"A; B"`, a plain-words list) are one `add` each, in order; a size after a title (`"Gift wrap [S]"`) is read as the size. A screenshot is evidence for its item: kept with `yayh asset add R-<n> <path> "<caption>"` and a `screenshots` bullet (`artifacts.md`, Screenshots). **Short or unclear titles** ("Reminders"): check your reading first, as **Unclear items** in `roadmap-extras.md` says. Show the added items as one table (id, title, version, mission, size, acceptance), and offer briefs after the commit (`briefs.md`, **Offer after planning**).
- **Retarget** R-<n>: `yayh roadmap set R-<n> target <v>` moves it to that version's file (`target none`, or `yayh roadmap move R-<n> later`, to Later). Its mission line comes along when the new version doesn't list it. **Drop** R-<n>: `set … status dropped` and `set … note "<reason from the request, or dropped <date>>"`, without asking.
- **Missions:** `yayh roadmap mission set <v> "<name>" "<what it gives customers>"` adds one to a version or rewords it (a short name people will say, one sentence a customer could notice), then `yayh roadmap set R-<n> mission "<name>"` on the items that serve it. `yayh roadmap mission drop <v> "<name>"` removes one and lists the items still pointing at it: repoint them or clear the line.
- Commit `docs(roadmap): add R-<n> <title>` (`add R-5..R-7 for 1.5.0`) / `target R-<n> to <v>` / `drop R-<n>` / `missions for <v>`; mixed edits get one summing commit.

**Target version:** resolve `patch|minor|major` with `yayh git bump "$(yayh version current)" <part>` and say which it became; refuse a version not newer than the current one.

## Plan (default)
1. **Where we are.** No roadmap (`yayh roadmap layout` prints `none`): suggest `/yay:harness-init` and stop. `yayh roadmap evidence` gives the status, check, drift, backlog ideas, open notes, plans, brainstorms and bugs in flight, readme versions, known issues and decisions, 90 days of git log, unmerged branches and GitHub issues. Keep every existing item and id. Content without front-matter or `### R-<n>` items, or backlog files without `id:`: read **Legacy conversion** in `roadmap-extras.md`.
2. **Vision.** The roadmap opens with it. None recorded, or the request gives a new direction ("this quarter is about retention"): read **Vision** in `roadmap-extras.md` now; its question round comes before any item. A recorded vision the request doesn't change stays as it is. A roadmap may have no vision: when the user says they want none, go on without one and don't ask again in this run.
3. **Evidence.** Read what `evidence` points at; don't invent demand. A deferred note whose plan is done is a candidate; an open decision affecting a scheduled item belongs in its `note:`. A WordPress or WooCommerce release newer than "Tested up to" is an item for the next version. `--research`: one `Agent` with a fixed report format (pain points with links, competitor gaps), model and effort from `yayh model resolve web-research`.
4. **Candidates:** title, why (customer value and its evidence: `B-<n>`, `BL-<n>`, `#issue`, a URL, or `vision <date>: <the part it serves>`), size, editions, value high/medium/low, `from`, and the version that ships it (or Later). Prefer small, evidenced items; a bug is an item only when it's bigger than a `/yay:fix`. The vision's must-have goes in the next version; order the items inside a version the way they'd be built: dependencies first, then value per day.
5. **Missions.** For each version that has open items, propose its missions: what this release gives customers, in one to three lines, each a short name and one sentence a customer could notice, serving the vision. Point each item at the mission it serves; upkeep (compatibility, tech debt) usually points at none. Keep a version's existing missions unless its items or the vision changed. A mission that continues in the next version is written in both files. A version may have no missions: when the user wants none, or nothing ties its items together, write none. `roadmap check` says nothing about a missing vision or mission.
6. **Confirm.** Show the page as it will read: the vision, then per version its missions and a table of its items (id or "new", title, size, mission, why), then Later, and the `eta` per version. Don't ask for approval: it's a local branch. Ask (one AskUserQuestion round, `asking.md`) only about cuts someone may consider a must, or a priority conflict the evidence can't settle; the missions' wording and which item points at which are yours, under **Decided**, and the user edits the wording afterwards.
7. **Write.** Front-matter `updated` (and `horizon` when the user names a date the plan looks to). Existing items: `yayh roadmap set R-<n> target <v>`, and `yayh roadmap sync` for drift. New items: `yayh roadmap add … target=<v> "acceptance=…" ["editions=free, pro"] [from=…] ["depends=R-<a>, R-<b>"]`; every item in a version has an acceptance (one line plus the edge case that matters most; add missing ones with `set R-<n> acceptance`) and its `depends` (`yayh status` orders by it). Missions: `yayh roadmap mission set <v> "<name>" "<sentence>"`, then `yayh roadmap set R-<n> mission "<name>"`. Promoted backlog ideas: `yayh fm set <file> status promoted:R-<n>`; a deferred note that became an item: `yayh fm set <file> affects "[R-<n>]"`. `check` with no errors.
8. Commit `docs(roadmap): plan <the vision in a few words>` and PR. **Report** each version with its missions and the new ids, what went to Later, promoted, the release estimate per version (`yayh roadmap eta`), the PR, and **Next** (usually `/yay:brainstorm R-<n>` for the first open item of the next version). Offer briefs for the items added.

Every new item's `why` points at something real (the user naming it, or the recorded vision, counts).

## Version plan (`--target=<v>` with no items to add)
1. Resolve `<v>`; run Plan steps 1 and 3. Scope: `yayh roadmap list --target=<v>` plus the items the request names (**Unclear items** applies); asked for suggestions, propose evidenced candidates and say which you added.
2. **Fit:** target the items (`yayh roadmap set R-<n> target <v>`), propose the version's missions (Plan step 5), then `yayh roadmap eta` gives the estimated release date: say the date, the dev-days left and the rate it used (measured pace, or the default until 2 items are built). A date the user named that the estimate misses: name what to cut or retarget (a hard call for the question round). Always name 1–3 **cut candidates** (low value per day, nothing depends on them).
3. **Release brief:** `yayh roadmap brief <v>` creates `docs/roadmap/release-<v>.md` (or update the existing one), in plain words a leader or support can read: **Goal**; **Release criteria** (`- [ ]` lines from the items' acceptance, every edition and checkout they name, upgrades from the last release, any wordpress.org guideline; `/yay:release` checks them); **Out of scope** (plus "Cut first if late: R-<a>, R-<b>"); **Risks** (impact, what limits it); **Open questions** (each with the proposal the work follows).
4. Write and commit as Plan 7–8 (`docs(roadmap): plan <v>`, every item in `v<v>.md`, its missions, the brief in the same commit). Report the version table (id, title, size, mission, status), the estimated release date, cut candidates, open questions, **Next**, and offer briefs.

`--status --target=<v>` is read-only: the version's missions, its items with status, what's left, its estimated release date, the item holding the release back, and `yayh roadmap brief <v> --check` (unticked criteria and open questions, or that it has no brief yet).
