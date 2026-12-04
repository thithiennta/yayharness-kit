---
id: BS-8
title: An orchestrator that decides the next step and asks only at gates
status: decided
from: BS-7
decision: Rule table in yayh session run + advisor at forks; accepted: field, repo: field; two slices
created: 2026-12-04
---
# BS-8 An orchestrator that decides the next step and asks only at gates

## Problem
A lead wants the harness to keep work moving across a sprint by itself. It should pick the next action for each item, do the ones that are easy to undo, and stop only for decisions that are truly the person's. Today they have to drive each step. `/yay:go` runs one step and stops (`skills/go/SKILL.md:16`). `yayh session run` goes item after item in a fixed order and waits whenever anything asks (`lib/run.sh:69-103`). Discussed with the user on 2026-12-04.

Decided with the user (2026-12-04):
1. **The gate table is right.** The orchestrator does these itself:
   - picks the skill and its options
   - builds once a plan is accepted
   - fixes red CI and answers review comments
   - rebases
   - updates knowledge
   - cleans up when nothing is deleted
   - orders the items

   It always stops for these:
   - the brainstorm direction
   - accepting a plan
   - what customers see, Free/Pro, deleting data, money (`reference/asking.md:9`)
   - merge, release, tag, issue
   - retargeting a stacked PR (a button, the P-11 T5 decision)
2. **Items that don't depend on a waiting item may keep running.** How it schedules them is the orchestrator's call. This reverses BS-7's "wait for the person" for independent items only.
3. **Each step runs in its own fresh session, started by `yayh`.** It is not one long Claude session.

It must not become `/yay:autopilot` again, which was removed in #67. Autopilot batched the whole queue, asked everything in one decision sheet up front, then ran with `--no-ask` (`CHANGELOG.md:150-158`).

What exists (checked 2026-12-04):
- **Next step per item:** `_yay_st_stage_next` (`lib/status.sh:67-75`) maps stages to commands: brainstorm, decide/plan, implement, continue. The stage machine **ends at implement**: an open PR with red CI, requested changes or a merged base has no stage.
- **PR facts:** the board already reads `statusCheckRollup` (`lib/board.sh:110-117`). Review state (`reviewDecision`) and mergeability are not read.
- **Runner:** `run.tsv` state, a lock, `todo/running/waiting/done/skipped` per item, a `depends:` wait, a skip for claims, and stacked-PR bases (`lib/run.sh:1-103`). In `items` mode a finished plan goes straight to build (`lib/run.sh:101`), so **"accept the plan" is not a gate today.** The runner has not yet run with real sessions (P-11 note).
- **Slots and states:** `_yay_session_max` (default 3, `lib/session.sh:124`) and `yay_session_drain`. The Notification/Stop/SessionEnd hooks (`hooks/hooks.json:98-120`) set running/waiting/idle/stalled.
- **Asking rules:** one-way doors only. If it can wait, it waits, as a decision note (`reference/asking.md:9-23`).

Reference: acko agentkit (`~/Documents/acko/platform/.claude`):
- `ak-orchestrate` splits the work. The skill owns judgment. A CLI (`ak orchestrate prepare/advance/accept`) owns the job state, supervision and evidence.
- A **failure-class table with a bounded fallback ladder:** reattach, retry only transient failures, adapt, pause or block. It never reruns identical failing checks (`references/failure-modes.md`).
- **Concurrency sized from quota and host headroom,** not a fixed count (`concurrency-admission.md`).
- **Liveness, activity and accepted progress kept separate** (`observation.md`).
- A **fresh-session arbiter** checks every job against its expected output before the report (`arbiter-checklist.md`).
- `metrics.jsonl` records interventions and their reasons.
- `kongming`: a one-shot advisor on the strongest model. It never asks. It returns a recommendation plus **Assumptions with confidence**.
- Built for ad-hoc job graphs (a YAML spec per run), not for an item's life from roadmap to merge.

Expert input (2025-2026):
- **The code owns the control flow;** the model decides only inside a step. HumanLayer 12-factor agents, factor 8 "Own your control flow". Anthropic "Building effective agents" (2024, foundational).
- **A fresh session per step plus a progress file;** work on one feature at a time. Anthropic, "Effective harnesses for long-running agents", 2025-11-26.
- **Be in a position to intervene; don't approve every action.** Only about 0.8% of actions look irreversible. Anthropic, "Measuring AI agent autonomy in practice", 2026-02-18.
- **Ask goal questions in the first ~10% of a run.** A question asked after mid-run does worse than never asking, and models over-ask in 52% of sessions. "Ask Early, Ask Late, Ask Right", arXiv 2605.07937, 2026-05.
- **Keep writes single-threaded;** a reviewer works best with no shared context. Cognition, "Multi-Agents: What's Actually Working", 2026-04-22.
- **The human's review speed is the real limit on parallel work.** Simon Willison, 2025-10-05.
- **Long runs fail by declaring victory too early;** caps should end in a human check. Anthropic 2025-11. METR time horizons, about 2 h at 50% for GPT-5; messy tasks do worse.

## Direction
**A rule table in `yayh`, one tick at a time, with a one-shot advisor at forks** (size L).

1. **The engine is `yayh session run`, grown, not a new skill.** Each tick reads the state of every item in scope:
   - the roadmap stage (`yay_roadmap_queue`)
   - the session state from the hooks
   - the PR facts: checks, review decision, mergeable, base merged

   A **rule table** maps `(state) → action, auto|gate, reason`. The model never picks the next step. It only does the step.
2. **Stages after the PR** go into `_yay_st_stage_next` / `yayh next`, so `/yay:go` and the board see them too:
   - `ci-red` → a fix step in the item's branch
   - `changes-requested` → an answer-comments step
   - `behind` → rebase. Auto when it is clean; a conflict becomes a gate.
   - `base-merged` → a gate (the Retarget button)
   - `ready-to-merge` → a gate
3. **Gates are written down, not guessed.** The table lives in one file (`reference/orchestration.md`), one row per action. Each row says auto or gate, with its proof.
   - **Plan acceptance becomes a real gate:** build starts only once the person accepts the plan. How they accept it is open.
   - Mid-step questions keep following `asking.md`: they become decision notes. That matches the "ask early" study, since gates fall at the start of an item's life (direction, plan) or at its end (merge).
4. **Scheduling:**
   - Up to `session max` items work at once, each in its own worktree. Writes stay single-threaded per item.
   - A waiting item frees its slot, and the next independent item starts.
   - Items that `depends:` on a waiting item wait.
   - Items whose plans name the same files go one after another, so one doesn't have to be rebased onto the other's conflicts.
   - The order is roadmap rank, then finishing what is nearest merge before starting new work, because review speed is the limit.
5. **Failure ladder** (from acko, simplified). Each step has an attempts counter and a wall-time cap:
   - stalled, or the session is gone → retry once in a fresh session
   - the same failure twice → a gate with the evidence
   - a quota or usage limit → the run pauses
   - never rerun an identical failing step
6. **Advisor at forks** (from `kongming`): when the rule table returns `unknown`, `yayh` starts a one-shot fresh session that never asks. Examples: a failure it can't classify, or a plan that the build says is wrong.
   - It returns a recommended action plus its assumptions.
   - A two-way-door advice is applied and logged.
   - A one-way-door advice becomes the gate's recommended option.
7. **Visible and stoppable.** Every decision goes to `run.tsv` (one journal line: tick, item, state, action, auto/gate, reason). Gates show in the board's Needs you, with the proof and the recommended answer. `--stop`, `--skip` and per-item Pause stay.

**Why this one:**
- The control flow stays in tested shell.
- The gates are a table the user already approved.
- It reuses the runner, the slots, the hooks and the board instead of adding a second system.
- It is unlike autopilot: nothing is asked up front, there is no `--no-ask`, every gate is asked when it arises, and the run can be seen and stopped at every tick.

**What would change my mind:**
- The first real `yayh session run` shows the hook states are too unreliable to drive a loop. Then fix the hooks first.
- The advisor's picks turn out right less than about 80% of the time on real forks. Then forks go to a gate instead.
- The user wants the orchestrator to work across several plugins at once. Then the scheduler needs a cross-repo queue first.

## Discarded
- **A long-lived Claude coordinator session (`/yay:go --loop`) that reads state and chooses.** Its context grows over a sprint, it costs more, and its choices can't be replayed. It conflicts with decision 3 and with "own your control flow".
- **Adopting acko's job-graph model (YAML job spec per run, arbiter, cross-runtime routing).** It is built for splitting one task into parallel jobs, not for moving roadmap items through brainstorm, plan, build and merge. We take its failure ladder, admission and observation ideas, not its shape.
- **An upfront decision sheet for the whole sprint, then running.** That is the removed autopilot. The study also shows asks only help early in each item's own run, not all at once before any work.
- **Parallel writers inside one item (several agents on one branch).** Cognition (2026): writes should stay single-threaded. Worktrees defer conflicts; they don't solve them.
- **Full auto, including merge.** Merge is a gate in the approved table, and GitHub's own coding agent cannot merge.

## Risks and edge cases
- **Parallel sessions spend quota fast.** Anthropic's multi-agent runs use about 15x the tokens of a chat. Admission should look at the usage window, not only `session max`.
- **Independent items can still touch the same files.** Two PRs can each be green and still conflict at merge. The file-overlap rule only helps when plans name their files.
- **Hooks only work after a kit release** (P-10 note). The loop can't be tried end to end before merge, and `yayh session run` has never run with real sessions.
- **Claims and teammates.** A teammate may claim or push to an item mid-run. The orchestrator must re-read claims and PR authors every tick and never write to someone else's branch.
- **Answering review comments by itself** can argue with a reviewer. Replies to a human reviewer may need to be a gate, while bot comments are auto.
- **Stacked PRs** multiply rebases. A conflict mid-stack must stop the items above it.
- **Trust.** The user removed autopilot outright. If the first runs feel like it, the whole idea goes. Start with one plugin and a small sprint.

## Answers (2026-12-04)
- **Replies to review comments:** a human reviewer's comments are a gate; bot comments are auto.
- **The advisor at forks** runs on a stronger tier than the step. It becomes a model step `advise` with default `deep`, so it can be changed later in `.yay/config.json` `models.steps.advise` like every other step (`reference/models.md`).
- **One plugin per run.**
- **Try first:** run P-11's `yayh session run` on Brandy 2.2.0, sprint 3 (R-11, R-12, R-13) before building this, and fix what it shows.

### How a person accepts a plan (analysis)
A plan already has `status: draft` (`templates/artifacts/plan.md:4`), and `/yay:implement` takes `draft` or `ready` (`lib/status.sh:62`). Acceptance can reuse that field, so no new field is needed.

| Way | For | Against |
|---|---|---|
| **A. `yayh plan accept P-n` sets `status: ready`**, and the run builds only `ready` plans | One rule the loop can read. Works from the terminal, the board and `/yay:go`. Same shape as `yayh artifact decide` for brainstorms (`lib/artifact.sh:357`) | The plan file has to be committed where the run reads it |
| **B. An Accept button on the board's gate card**, linked to the plan on GitHub | Fits the Needs you flow: read, then click. Works from the phone over Tailscale | Only a front end. It needs A underneath, and the board writes nothing today besides sessions (roadmap edits were removed 2026-12-03) |
| **C. `/yay:plan` asks "accept?" at the end, in its session** | Nothing new to build | It brings back the preview loop removed in P-8 (#70). The session holds the question and a tmux window. A plan written by the run with nobody there stays stuck in a dialog |

Recommended: **A as the one mechanism, with B as its button.** C is dropped.

### What the first real run showed (Brandy 2.2.0, sprint 3, `items`, started 2026-12-03)
- **R-11 and R-12 went all the way.** The runner took them through to open PRs (#244, #245). Each ran in its own tmux session, and their merges are now the person's gate. So the loop itself works with real sessions.
- **R-13 stalled for good.** Its code lives in Brandy Blocks, so its plan (P-3) was written in that repo with an empty `roadmap:` field. In Brandy the item never leaves the `plan` stage, and the run says "it needs you" with no way forward. **An orchestrator needs items that span repos:** a link from a plan in another repo back to its roadmap item, or a `repo:` field on the item.
- **`status: ready` is not a human's acceptance.** `/yay:plan` wrote P-3 as `ready` by itself. Way A (above) needs a mark only the person sets: a new `accepted:` field, or plans written as `draft` until accepted.
- **Sprint 4 (`brainstorm`, 2026-12-04):** R-14, R-15 and R-16 all brainstormed in about an hour. The run waited only at R-14's direction gate, which the person answered in its own session, and stopped at its boundary.
- **Next steps in Brandy Blocks were wrong.** After P-3 was built there (PR #208), `yayh next P-3` printed `/yay:brainstorm --from=R-3`, which belongs to Brandy Blocks' own roadmap. This is the same cross-repo gap as above.
- Only one run can be live at a time (`lib/run.sh` "a run is already going"). Starting sprint 4 meant stopping sprint 3's loop.

### Decided before planning (2026-12-04)
- **Direction:** a rule table in `yayh session run` plus a one-shot advisor at forks, as above.
- **Plan acceptance:** a new `accepted:` field (date and who). It is set by `yayh plan accept P-n`, with a board button that calls it. The run builds only plans that have it. `draft/ready` keep their meaning.
- **Items whose code is in another repo:** a `repo:` field on the roadmap item. The run opens the session in that repo and looks for the plan and PR there. The item stays on its own roadmap.
- **Two slices, one PR each:**
  1. Fill the gaps: `accepted:`, `repo:`, and the after-PR stages in `yayh next`. Test it again on Brandy.
  2. The orchestrator loop: the rule table, parallel slots, the advisor and the journal.

## Open questions
- Where the plan file is committed (the item's branch or the main checkout), so `yayh plan accept` and the run read the same copy.
