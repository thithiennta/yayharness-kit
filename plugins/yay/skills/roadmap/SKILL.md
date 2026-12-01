---
name: roadmap
description: Plan, re-plan or report a Yay plugin roadmap (docs/roadmap/), schedule items into sprints, and pin items to the version they ship in. Use when the user says "roadmap", "plan the next sprints", "what should we build next", "sprint status", "where are we", "add to the roadmap", "what goes in 1.5.0", "next minor", "write a brief for R-5", "spec this item for the devs", or "describe what this feature is". Also writes item briefs (docs/briefs/) with --brief.
argument-hint: "[--status] [--brief[=R-<n>] \"<notes>\"] [--close[=<n>]] [--horizon=<YYYY-MM-DD|<n>sprints|eoq|eoy>] [--sprint-length=2w] [--start=YYYY-MM-DD] [--capacity=<dev-days/sprint>] [--freeze=YYYY-MM-DD..YYYY-MM-DD] [--focus=\"<theme>\"] [--web] [--add=\"<title>[; <title>…]\" [--sprint=<n|later>] [--size=S|M|L]] [--target=<x.y.z|patch|minor|major>] [--retarget=R-<n>:<x.y.z|none>] [--move=R-<n>:<n|later>] [--drop=R-<n>] [--multi-agent] [--plugins=<a,b|all>] [--rounds=1|2] [--publish] [--dry-run] [--no-pr] [--draft]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(gh *), Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion, WebSearch, WebFetch, Workflow, Skill, Artifact
---

# /yay:roadmap

Arguments: `$ARGUMENTS`

The roadmap is `docs/roadmap/`: `### R-<n> Title` items with `- key: value` bullets; `README.md` holds the front-matter (horizon, sprint length, capacity, velocity) and a generated index; `sprint-<n>.md` starts `## Sprint <n> (<start> → <end>)`, `later.md` starts `## Later`; `v<x.y.z>.md` lists are generated. An older repo has one `docs/roadmap.md`; every command reads it. Shape: `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Roadmap). Feature work flows **item → `/yay:brainstorm --from=R-<n>` → `/yay:plan` → `/yay:implement`**, and `/yay:release` marks items shipped.

Edit items only with `yayh roadmap add|set|move` (a hand edit of a sprint file, a goal line or note, is fine: run `yayh roadmap render` after it), and end every write with `yayh roadmap check` (no errors). Never renumber, reuse or delete an `R-<n>` (dropped items stay `status: dropped`); never edit `v<x.y.z>.md`, the README index, a `Closed:` line or the front-matter `velocity`; never rewrite past sprints' dates or move shipped items. The release brief `release-<v>.md` is the opposite: always hand-written.

| Option | Effect |
|---|---|
| `--status` | Read-only report (**Status**). |
| `--close[=<n>]` | Close a sprint (**Close**); default the last that ended. |
| `--horizon`, `--sprint-length`, `--start`, `--capacity`, `--freeze=a..b`, `--focus` | Calendar for **Plan**: default the front-matter, else 4 sprints of `2w` from the day after the current one, capacity from `yayh roadmap capacity` (sizes S = 1, M = 1.5, L = 2.5 dev-days). A freeze window takes hotfix-class work only. |
| `--web` | Also research wordpress.org (reviews, support threads) and 3–5 competitors. |
| `--add`, `--move`, `--drop`, `--retarget` | **Quick edits**. |
| `--target=<x.y.z\|patch\|minor\|major>` | The version items ship in: with `--add`, each new item; alone, **Version plan**; with `--status`, that version's report. |
| `--brief[=R-<n>] "<notes>"` | An **item brief** (`docs/briefs/`) for developers: `${CLAUDE_PLUGIN_ROOT}/reference/briefs.md`. No id: add the item first. |
| `--multi-agent`, `--plugins`, `--rounds`, `--publish` | Read `${CLAUDE_PLUGIN_ROOT}/reference/roadmap-extras.md` only when one is given. |
| `--dry-run`, `--no-pr`, `--draft` | Show and change nothing; commit locally and print the PR commands; draft PR. |

## Where the edit happens
`yayh roadmap branch` gives the branch and the checkout to work in (this branch, else today's docs worktree; it converts a single-file roadmap there, so say so). Commit by path, `git add -- docs/roadmap docs/roadmap.md <promoted backlog files> <docs/assets/R-<n>>` (drop `docs/roadmap.md` if it never existed), as `docs(roadmap): <summary>`. Then `yayh pr open - --title="docs(roadmap): <summary>" --body-file=<file>` unless `--no-pr` (it prints the commands when it can't push). `--status` and `--dry-run` never write.

## Status (`--status`)
`yayh roadmap status`, `yayh roadmap check` and `yayh roadmap sync --dry-run` (items whose status lags their brainstorm or plan, including `done`: merged, not released). Report: the current sprint, its goal and each item with status (marked as "Mark results" in `${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`); slipped items; the velocity or pace line; an ended sprint not closed (suggest `--close`); critical and high bugs with no item or fix branch; drift and check errors; the next commands from `yayh status`. Never write.

## Close (`--close[=<n>]`)
1. Branch as above, `yayh roadmap sync` first, then `yayh roadmap close <n> --dry-run`: items done/open/dropped, planned vs done dev-days, velocity, the sprint's lessons.
2. Decide where each open item goes: the next sprint when it still matters and fits, Later when it doesn't, `dropped` (with a `- note:` why) when its evidence is gone. Ask one AskUserQuestion only when the carry-over doesn't fit and planned work would have to move.
3. `yayh roadmap close <n>` **before** moving anything (it writes `Closed:` and the velocity), then add `#### Sprint review` at the end of the sprint with `Done:` (each item with its PR: `gh pr list --state merged --search "R-<n>"` or the plan's `pr:`), `Slipped:` (reason and where it went), and `Keep:`/`Change:` (at most 3 each; a repeated lesson marked "(repeat)" goes to `/yay:knowledge-update`).
4. Move or drop the open items, `yayh roadmap render`, `check`, commit `docs(roadmap): close sprint <n>` and PR. Report done vs planned, velocity and suggested capacity, what slipped and where, Keep and Change, and **Next**.

## Quick edits
On the branch, then `check`, **one** commit and the PR, however many items:
- `--add="<title>"`: `yayh roadmap add "<title>" sprint=<n|later> size=<S|M|L> [target=<v>] "why=<line>" "acceptance=<line>"` (default sprint `later`). Infer a missing why, size or acceptance from the title and evidence, and say what you used; the user naming an item is its evidence (why: `requested <date>`), so don't ask for one. Acceptance is what a user can see or do when it's done, not how it's built. Several items (`--add` repeated, `"A; B"`, a plain-words list) are one `add` each, in order; a hint in a title (`"Gift wrap [S]"`, `"Dark mode [L, sprint 2]"`) is honoured and stripped. A screenshot is evidence for its item: kept with `yayh asset add R-<n> <path> "<caption>"` and a `screenshots` bullet (`artifacts.md`, Screenshots). **Short or unclear titles** ("Reminders"): check your reading first, as **Unclear items** in `roadmap-extras.md` says. Warn when a sprint goes over capacity. Show the added items as one table (id, title, sprint, size, target, acceptance), and offer briefs after the commit (`briefs.md`, **Offer after planning**).
- `--move=R-<n>:<n|later>`: `yayh roadmap move` (warn about capacity or a freeze sprint; with `--target`, target it too). `--retarget=R-<n>:<v|none>`: `yayh roadmap set R-<n> target …`. `--drop=R-<n>`: `set … status dropped` and `set … note "<reason from the request, or dropped <date>>"`, without asking.
- Commit `docs(roadmap): add R-<n> <title>` (`add R-5..R-7 for 1.5.0`) / `move R-<n> to sprint <n>` / `target R-<n> to <v>` / `drop R-<n>`; mixed edits get one summing commit.

**Target version:** resolve `patch|minor|major` with `yayh git bump "$(yayh version current)" <part>` and say which it became; refuse a version not newer than the current one. The sprint says *when* an item is worked on, the target *which release* carries it.

## Plan (default)
1. **Where we are.** No roadmap (`yayh roadmap layout` prints `none`): suggest `/yay:harness-init` and stop. `yayh roadmap evidence` gives the status, check, drift, backlog ideas, open notes, plans, brainstorms and bugs in flight, readme versions, known issues and decisions, 90 days of git log, unmerged branches and GitHub issues. Keep every existing item and id. An ended sprint not closed: run **Close** first. Content without front-matter or `### R-<n>` items, or backlog files without `id:`: read **Legacy conversion** in `roadmap-extras.md`. `yayh roadmap capacity --write` gives the capacity (it changes it only when velocity or pace differs by 2+; put that under **Decided**). New sprint dates: `yayh roadmap sprints start=… length=… until=…|count=… first=<next n>`; past and current sprints keep theirs.
2. **Evidence.** Read what `evidence` points at; don't invent demand. A deferred note whose plan is done is a candidate; an open decision affecting a scheduled item belongs in its `note:`. A WordPress or WooCommerce release newer than "Tested up to" is a compat item. `--web`: one `Agent` with a fixed report format (pain points with links, competitor gaps), model and effort from `yayh model resolve web-research`. **A vision request** (a direction, not named items): read **Vision** in `roadmap-extras.md` now.
3. **Candidates:** title, why (customer value and its evidence: `B-<n>`, `BL-<n>`, `#issue`, a URL), size, editions, value high/medium/low, `from`. Prefer small, evidenced items; a bug is an item only when it's bigger than a `/yay:fix`.
4. **Schedule.** Slipped items move to the current or a new sprint, or Later: say which. Fill sprints in priority order (must-haves, value per day) up to capacity, dependencies first, overflow to Later; a sprint overlapping a freeze takes hotfix-class items only (say so in its `Goal:`). Each new sprint gets a one-line `Goal:`.
5. **Confirm.** A table per sprint (id or "new", title, size, why) with dev-days against capacity, plus Later and slipped. Don't ask for approval: it's a local branch. `--dry-run` stops here. Ask (one AskUserQuestion, at most 3, `asking.md`) only about cuts someone may consider a must, or a priority conflict the evidence can't settle; the calendar and where legacy sections go are yours, under **Decided**.
6. **Write.** Front-matter `horizon`, `sprint_length`, `updated` (keep other keys). New sprint headings from `yayh roadmap sprints … --md`, each with its `Goal:`. Existing items: `yayh roadmap move`, and `yayh roadmap sync` for drift. New items: `yayh roadmap add … "acceptance=…" ["editions=free, pro"] [from=…] ["depends=R-<a>, R-<b>"] [target=…]`; every scheduled item has an acceptance (one line plus the edge case that matters most; add missing ones with `set R-<n> acceptance`) and its `depends` (`yayh status` orders by it). Promoted backlog ideas: `yayh fm set <file> status promoted:R-<n>`; a deferred note that became an item: `yayh fm set <file> affects "[R-<n>]"`. `check` with no errors.
7. Commit `docs(roadmap): plan to <horizon>` and PR. **Report** the sprint table with the new ids, slipped and where, promoted, the PR, and **Next** (usually `/yay:brainstorm --from=R-<n>` for the current sprint's first item). Offer briefs for the items added or scheduled.

Don't schedule past capacity or put feature work in a freeze without the user agreeing. Every new item's `why` points at something real (the user naming it, or the recorded vision, counts).

## Version plan (`--target=<v>` without `--add`)
1. Resolve `<v>`; run Plan steps 1–2. Scope: `yayh roadmap list --target=<v>` plus the items the request names (**Unclear items** applies); asked for suggestions, propose evidenced candidates and say which you added.
2. **Fit:** sum the sizes against capacity from the current sprint on, schedule the version's items into the earliest sprints that fit (dependencies first, ahead of untargeted work), and say the sprint where the last lands: the earliest release. Past the horizon or in a freeze: name what to cut or retarget (a hard call for the question round). Always name 1–3 **cut candidates** (low value per day, nothing depends on them).
3. **Release brief:** `yayh roadmap brief <v>` creates `docs/roadmap/release-<v>.md` (or update the existing one), in plain words a leader or support can read: **Goal**; **Release criteria** (`- [ ]` lines from the items' acceptance, every edition and checkout they name, upgrades from the last release, any wordpress.org guideline; `/yay:release` checks them); **Out of scope** (plus "Cut first if late: R-<a>, R-<b>"); **Risks** (impact, what limits it); **Open questions** (each with the proposal the work follows).
4. Write and commit as Plan 6–7 (`docs(roadmap): plan <v>`, every item `target=<v>`, the brief in the same commit). Report the version table (id, title, size, sprint, status), the earliest release sprint, cut candidates, open questions, **Next**, and offer briefs.

`--status --target=<v>` is read-only: the version's items with status and sprint, what's left, the item holding the release back, and `yayh roadmap brief <v> --check` (unticked criteria and open questions, or that it has no brief yet).
