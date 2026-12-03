---
id: BS-7
title: Run one step across a sprint, one item at a time
status: decided
from: BS-6
decision: One at a time, wait for the person
created: 2026-12-03
---
# BS-7 Run one step across a sprint, one item at a time

## Problem
A lead with a sprint of eight items wants to say "brainstorm all of them" (or plan, or build) and come back later, instead of starting each item from the board and waiting on it. Discussed with the user on 2026-12-03, after P-10 (BS-6) shipped in kit 0.31.0.

What the user asked for:
- Pick one step (Brainstorm, Plan or Build) for a whole sprint or a whole target version.
- Run the items **one after another**, never in parallel. Slower is fine.
- Answers on 2026-12-03: what blocks gets **noted and the run goes on** with what can run; the user deals with it at the end. Brainstorms and plans need care, so the run never decides for the user. An item a teammate claims during the run is skipped.

What already exists (checked 2026-12-03):
- **The queue** (`lib/session.sh:121-152`): `~/.yay/queue.tsv`; `yay_session_drain` starts queued items while fewer than `_yay_session_max` work (default 3). The web server calls `session drain` every 15 s (`board/server.js:206`), the terminal board too (`lib/board.sh:497`). **Start next N** fills it (`board/app.js:233`). It never looks at how an item ended.
- **One item's step:** `_yay_next_for <id>` (`lib/status.sh:212`) gives the command; `_yay_st_stage_next` (`lib/status.sh:68`) maps a stage to it: brainstorm → `/yay:brainstorm --from=R-n`, decide/plan → `/yay:plan --from=…`, implement/continue → `/yay:implement P-n [--continue]`.
- **Session state** from the hooks (`hooks/hooks.json` Notification and Stop): `running`, `waiting` (a question or a permission, with the question as its note), `idle` (turn ended), `stalled` (no tool use for 20 min), read by `yay_board_sessions` (`lib/board.sh:172-193`).
- **Answering without a person** is already a rule: `reference/asking.md:27` "Nobody to ask: take the recommended answers, list them under Decided". An open question that doesn't block becomes a **decision note** (`yayh artifact new backlog … kind=decision default=…`, `asking.md:23`), and the next skill on the item settles it (`plan/SKILL.md:20`, `implement/SKILL.md:20`). Exception today: `/yay:brainstorm` leaves its brainstorm `open` when nobody answers (`brainstorm/SKILL.md:17`).
- **Claims:** `_yay_session_launch` refuses an item a teammate claimed (`lib/session.sh:96-100`).

Assumptions:
- The run uses the board's interactive tmux sessions (`yay-<plugin>-<id>`), never headless `claude -p` (P-10's decision): the user can open any item's session during or after the run.
- A run covers one plugin's sprint or target. Several plugins at once can come later.

## Direction
**`yayh run`: strictly one item after another. Each runs until it's done; when it needs a person, the run waits (and tells you) until you've answered and the item finished, then starts the next.** Size S-M, no skill changes.

The user's answers on 2026-12-03: brainstorms and plans need care, so nothing is decided by default; a brainstorm's direction stays `open` until the user picks it. Later the same day: the run waits on a question instead of going on, so the next item never starts while one is unfinished (a Build item may need the one before it).

1. **Two ways to run** (decided 2026-12-03, the user wants both):
   - **By step:** `yayh run brainstorm|plan|build --sprint=<n>|--target=<v> [--repo=<slug>]`. One step for every item, then you start the next step yourself: all brainstorms, read them side by side, then all plans, then decide to build. Each run takes only the items standing at that step.
   - **By item:** `yayh run items --sprint=<n>|--target=<v>`. Each item goes through every step it has left (brainstorm, plan, build) until its PR is open, then the next item starts. The loop is the same; after each done step it launches the item's new next step (`_yay_next_for`) instead of moving on, and the item is finished when it has nothing left to start (its PR is open, `yayh pr open` records `pr:`).
   - Where an item can't go on alone (a brainstorm waiting to be picked), it's the same wait as any question.
   - **Related items build on each other's PR** (the user, 2026-12-03). The roadmap already says which item needs which: `- depends: R-<n>` (`yayh roadmap add … depends=`, `skills/roadmap/SKILL.md:54`), and `yay_roadmap_queue` already orders by it (`lib/roadmap.sh:815-823`, its `after` column). By item runs in that order. When an item depends on one whose PR is open but not merged:
     - its brainstorm and plan are told to read that PR's diff too (the command names the PR: `/yay:plan --from=R-6 (builds on R-5, PR #12)`);
     - its build starts from that PR's branch, not the base: `yayh start P-n --base=<R-5's branch>` (`lib/flow.sh:8`), and its PR targets that branch (`yayh pr open --base=`, `lib/flow.sh:154`). Today `start --base` doesn't remember the base, so `pr open` would target the base branch: the plan records the base so `pr open` uses it.
     - The confirm before the run shows each chain ("R-6 builds on R-5"). Items with no `depends` start from the base as today.
     - An item that depends on one the run skipped or that has no PR yet waits like any block (Answer = open the run's reason, Skip).
2. **Start:**
   - It picks the items whose next step is that step (the stage the board shows; by item: every item not yet in review), in roadmap order (the board's rank), and leaves out items a teammate claimed or has an open PR on, and items with a session already open here (listed as skipped).
   - It shows the list and the count, asks once (on the board: a confirm), writes `~/.yay/run.tsv` (plugin, step, and per item: state, reason) and starts the loop in tmux session `yay-run`. One run per machine.
3. **Each item runs as if started from the board** (`_yay_session_launch`, the item's own command, unchanged skills). The skills do their slow part alone (read the code, write the brainstorm or plan, build the tasks) and stop where they always stop for a person: the brainstorm's pick (`brainstorm/SKILL.md:17`), a plan whose brainstorm isn't decided (`plan/SKILL.md:15`), implement's hard questions (`implement/SKILL.md:21`), a permission prompt.
4. **The loop**, every 15 s:
   - It starts the next item only when the current one is **done** and no other session is working on this machine (`_yay_session_working` is 0, `lib/session.sh:113-119`).
   - `running`: wait.
   - `idle` and the item's next step moved past this step: **done**, next item.
   - `waiting`: the run **waits for you**: the strip turns red with the item and its question, a notification goes out (the board's Notify me, else `osascript`), and **Answer** opens that session. Once you answer and the item finishes, the run goes on by itself.
   - `idle` but the step didn't move: **waits for you** ("ended its turn without finishing: open it and see"). Same when `stalled`, the window is gone or the launch fails, with the reason. You fix it in the session, or press **Skip** (`yayh run --skip`) to leave the item and go on, or **Stop**.
   - A teammate's claim seen at launch: **skipped**, next item (decided 2026-12-03).
5. **The strip and the report** (`yayh run status`, and a strip on the plugin card): "Brainstorm Sprint 3 · 2/5 done · R-7 running", or red "Waiting for you at R-7: Claude asks which direction · Answer · Skip · Stop". At the end: each item done or skipped, with the files it wrote (the drawer's links).
6. **Board:** a **Run** button on each sprint chunk with a small menu: the steps that have items ("Brainstorm the sprint · 5") and **Finish each item · 7**, with the count in its confirm. While a run is on, the queue doesn't start items of that plugin, and **Stop** (`yayh run --stop`) ends the loop and keeps the sessions.

Why this one:
- Careful work stays careful: every choice a skill asks about is made by the user, in the item's own session with its research in front of them, before the next item starts. The run only saves starting each item by hand.
- Strict order is safe for Build, where an item can need the one before it; one session at a time also keeps test sites and memory low.
- No skill changes and no new rules: it is the board's Start, done in order by a loop, plus a report. It reuses `_yay_session_launch`, `_yay_next_for`, `_yay_session_working` and the session states.
- A loop process works without the board open and in the terminal.

What would change my mind:
- If the run waits on you so often that it's no faster than starting items by hand, go on past a waiting item for Brainstorm runs only (they only write files), and keep waiting for Plan and Build.

## Discarded
- **Leave a waiting item and go on with the next one.** Faster while you're away, but a Build item could start before the one it needs is finished, and several sessions pile up waiting (the user chose strict order, 2026-12-03).
- **"Don't ask" mode for every step** (take the recommended answers, write decision notes, confirm at the end). The user: brainstorms and plans need care, so they won't be decided by default.
- **Stop the whole run on the first question.** Every brainstorm asks to pick, so a Brainstorm run would stop at its first item.
- **Run mode inside the existing queue** (max 1 and a stop flag, driven by the board's 15 s drain). Only moves while a board server runs, and every drain has to know about runs.
- **Headless `claude -p` for each item.** Can't be opened to answer a question; P-10 chose interactive sessions.
- **One Claude session that runs every item in turn** (a `/yay:go --sprint` loop). One context grows with each item, costs more, and no item has its own session to open.

## Risks and edge cases
- **Stacked PRs.** R-6's PR targets R-5's branch until R-5 merges. After that it must point at the base: GitHub moves it by itself only when the merged branch is deleted, else `gh pr edit <n> --base <base>`. R-5 changed in review: merge R-5's branch into R-6's (merge, never rebase). Review R-5 first.
- **Missing `depends`.** Related items without the field build from the base and don't see each other's code. The run only follows what the roadmap says; `/yay:roadmap` is where it's set.
- **By item: no look at the whole sprint before building.** Each item builds right after its own pick. That's the user's choice when they pick this way; by step stays the way to review first.
- **The run waits while you're away.** Strict order means a question at 10:12 holds the rest until you answer; the notification and the red strip are what keep that short.
- **Cost.** A Build run spends a lot with nobody watching (about $3 an item in the evals). The run takes one sprint or target, never "everything", shows the count and asks before starting.
- **Test sites.** Build items start wp-env or branchpress sites; one at a time keeps that safe, but they stay after the run (`/yay:cleanup`).
- **"Done" means the step's file moved on, not that the work is good.** The report links each item's files and PR for review.
- **The machine sleeps or restarts.** The tmux sessions die; `run.tsv` keeps the state, and `yayh run --continue` starts the items that weren't done again.
- **Permission prompts** look like questions (`waiting`). They are noted the same way; a repo whose settings ask often makes the run slow.
- **Hooks missing** (an old plugin): the loop can't tell running from done, so `yayh run` refuses.

## Open questions
- Decided 2026-12-03: a brainstorm's direction stays `open` until the user picks it; nothing is decided by default in Brainstorm or Plan runs.
