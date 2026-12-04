---
id: P-13
title: Orchestrator loop (rule table, parallel items, advisor, journal)
status: in-progress
from: BS-8
roadmap:
design:
type: feat
branch: feat/p-13-orchestrator-loop-rule-table-parallel-items-a
pr:
editions: [free, pro]
created: 2026-12-04
---
# P-13 Orchestrator loop (rule table, parallel items, advisor, journal)

## Goal
Slice 2 of BS-8, on top of P-12. `yayh session run items` becomes the orchestrator for one plugin's sprint or target:
- On each tick it reads every item's state and looks it up in a written **rule table**. The table says the next action and whether it is **auto** (a two-way door) or a **gate** (the person's call).
- It runs auto actions in fresh sessions, several items at once.
- It stops only at gates, and a gate shows on the board's Needs you with its proof and a recommended answer.
- At a fork the table doesn't cover, it asks a one-shot **advisor** on a stronger model instead of guessing.
- Every decision goes to a **journal** you can read back.

The gate table was approved by the user on 2026-12-04:

| Auto | Gate |
|---|---|
| Choosing the skill and its options | Brainstorm direction |
| Building an accepted plan | Accepting a plan |
| Fixing failing checks | What customers see, Free/Pro, deleting data, money |
| Answering bot review comments | Replying to a human reviewer |
| Rebasing when it's clean | A rebase with a conflict |
| Updating knowledge | Merge, release, tag, issue |
| Cleanup that deletes nothing | Retargeting a stacked PR |
| Ordering items | |

Done means:
- `yayh session run items --sprint=<n> --yes` takes each item from its current stage until its PR is ready to merge, and leaves the merge to the person.
- Up to `yayh session max` items work at once. An item waiting at a gate frees its slot, and the next independent item starts. Items whose `depends:` names a waiting item wait too.
- A PR with failing checks or bot comments gets a follow-up step without anyone starting it. A human reviewer's comments, a rebase conflict, a merged base and a ready-to-merge PR become gates.
- A step that stalls is retried once in a fresh session. The same failure twice becomes a gate with the evidence.
- When the table has no rule for a state, the advisor (`models.steps.advise`, default `deep`) answers in one shot:
  - a two-way-door answer is applied;
  - a one-way-door answer becomes the gate's recommended option.
- `yayh session run --log` prints the journal. The board shows the last decisions, and each gate with its reason.

## Non-goals
- Several plugins in one run. The user chose one plugin per run on 2026-12-04.
- Any "don't ask" mode, or questions batched up front. This is not `/yay:autopilot`, which was removed in #67.
- Merging, releasing, or retargeting by itself: these stay gates.
- Sizing concurrency from usage windows (acko's admission): `session max` stays the cap; see Risks.

## Tasks
- [x] T1 **The rule table** in `plugins/yay/reference/orchestration.md` (new), `plugins/yay/lib/orchestrate.sh` (new) [size: M] [tier: deep] [risk: 2]
  - `reference/orchestration.md` (new) holds the gate table above. Each row is a state, an action, auto or gate, and its proof (BS-8, `asking.md`, the P-11 Retarget decision). The table is what people read and change.
  - `lib/orchestrate.sh` (new) has `yay_orch_rule <stage> <pr state> <session state> <attempts>`, which prints `action<TAB>auto|gate<TAB>reason`.
  - The actions are:
    - `brainstorm`
    - `gate:pick-direction`
    - `plan`
    - `gate:accept-plan`
    - `build`
    - `follow-up` (failing checks or bot comments)
    - `rebase`
    - `gate:human-review`
    - `gate:conflict`
    - `gate:retarget`
    - `gate:merge`
    - `retry`
    - `gate:failed-twice`
    - `advise` (no rule)
    - `wait`
    - `done`
  - `yay_orch_rule` reads the table in `orchestration.md` itself (first matching row), so the two can't drift and changing a row changes the loop. A unit test checks every row is well formed and reachable, and the approved gates. (Changed while building: the plan had the table copied into shell code.)
  - Two more states than planned: stage `accept` (P-12's gate) and session `stuck`/`free`; action `gate:answer` for a session that asks something.
  - Files: `plugins/yay/reference/orchestration.md` (new), `plugins/yay/lib/orchestrate.sh` (new), `plugins/yay/bin/yayh`, `tests/unit/test_orchestrate.sh` (new)

- [x] T2 **PR follow-up step** in `plugins/yay/skills/implement/SKILL.md`, `plugins/yay/lib/flow.sh` [size: M] [after: T1] [risk: 2]
  - New `/yay:implement P-<n> --pr` handles the plan's open PR:
    - It reads the failing checks (`gh pr checks`) and the review comments (`gh pr view --comments`, and the review threads).
    - It fixes what is failing and answers **bot** comments, in commits with the Plan trailer, then pushes.
    - It rebases onto the base only when that is clean.
    - It never replies to a human reviewer and never merges. It lists those, then stops.
  - `yayh pr comments <n>` (new) prints `author kind(bot|human) path:line body`, using the author's `type == Bot` or a `[bot]` login.
  - An eval case covers `implement --pr`: it fixes a failing test and leaves a human comment untouched.
  - Files: `plugins/yay/skills/implement/SKILL.md`, `plugins/yay/lib/flow.sh`, `plugins/yay/bin/yayh`, `plugins/yay/evals/implement-pr-follow-up/` (new), `tests/unit/test_flow.sh`

- [x] T3 **Parallel tick** in `plugins/yay/lib/run.sh` [size: L] [after: T1] [tier: deep] [risk: 3]
  - `yay_run_tick` in items mode walks every item, not only the first unfinished one.
  - **Per item:**
    - It reads its stage (`yay_roadmap_queue`), its PR state (`yay_pr_state`, from P-12), its session state (`yay_board_sessions`) and its attempt count.
    - It calls `yay_orch_rule`.
    - It starts auto actions while `_yay_session_working < _yay_session_max`.
  - **What blocks what:**
    - A gate puts the item in `waiting` and frees its slot.
    - Items whose `after` names a waiting or unfinished item keep waiting, as today.
  - **Same files, one at a time.** Items whose plans name the same file (from the plan's `Files:` lines, `yay_plan_tasks`) don't build at the same time.
  - **Order.** The item closest to merge goes first (`review` before `implement` before `plan` before `brainstorm`), then roadmap order.
  - **State.** `run.tsv` rows get an `attempts` column. Old rows read it as 0.
  - Brainstorm, plan and build modes keep P-11's one-at-a-time behaviour. Only `items` changes.
  - Changed while building: an items run now selects items whose PR is open (stage `review`) too, so it can follow them up; `run.tsv` rows get `tries`, `step`, `stamp` (the item's stage and PR state when the step started: a step that ended without changing it made no progress) and the step's artifact; a blocked auto step stays `todo` with its reason ("needs R-1 first", "shares inc/a.php with R-5", "waiting for a free slot"); `--skip=<id>` takes any waiting item.
  - Unit tests with the tmux stub:
    - two independent items run together;
    - a waiting item frees its slot;
    - a dependent item waits;
    - two items sharing a file run one after the other;
    - the order;
    - an old `run.tsv` without the column.
  - Files: `plugins/yay/lib/run.sh`, `tests/unit/test_run.sh`

- [x] T4 **Failure ladder** in `plugins/yay/lib/run.sh`, `plugins/yay/lib/orchestrate.sh` [size: S] [after: T3] [risk: 2]
  - A session that stalls, or whose window is gone without progress, gets `retry`: its step is relaunched once in a fresh session, and `attempts` goes up by one.
  - A second failure of the same step becomes `gate:failed-twice`, with the last 20 lines of its pane (`tmux capture-pane`) saved to `~/.yay/runs/<slug>-<id>-<step>.txt`.
  - A step is never rerun with the same failing result more than once.
  - Unit tests: retry once, then the gate; attempts reset when the stage moves.
  - Files: `plugins/yay/lib/run.sh`, `plugins/yay/lib/orchestrate.sh`, `tests/unit/test_run.sh`

- [x] T5 **Advisor at forks** in `plugins/yay/lib/orchestrate.sh`, `plugins/yay/lib/model.sh` [size: M] [after: T4] [tier: deep] [risk: 2]
  - The rule `advise` fires on:
    - a step that ended idle with no progress and no question (today "it needs you: open its session and see");
    - a state the table doesn't know.
  - `yay_orch_advise <repo> <id>` writes a prompt to `~/.yay/runs/<slug>-<id>-advice.md`. The prompt holds the item, its stage, the last 40 lines of its pane, its plan or brainstorm path and the gate table.
  - It runs `claude -p` with the model from `yayh model resolve advise`, in a tmux window `advise-<id>`, so it can be watched. The model:
    - must not ask anything;
    - answers `action: <one of the rule actions>`, `door: one-way|two-way`, `why:`, and `assumptions:` (each with high, medium or low).
  - A `two-way` answer is applied and journaled. A `one-way` answer becomes the item's gate, with the advice as its recommended option.
  - The advisor runs at most once per item and step.
  - New model step `advise`, default `deep`, in `reference/models.md` and `config.schema.json`, so `models.steps.advise` can change it later.
  - Unit tests: a stubbed `claude -p` answering two-way (applied), one-way (gate), and garbage (gate "advisor gave no usable answer").
  - Files: `plugins/yay/lib/orchestrate.sh`, `plugins/yay/lib/model.sh`, `plugins/yay/reference/models.md`, `plugins/yay/reference/config.schema.json`, `tests/unit/test_orchestrate.sh`, `tests/unit/test_model.sh`

- [x] T6 **Journal** in `plugins/yay/lib/run.sh` [size: S] [after: T3]
  - Every decision the loop makes goes to `~/.yay/runs/<slug>.log`, one line each: `time`, `id`, `stage`, `pr state`, `session state`, `action`, `auto|gate|advice`, `reason`.
  - `yayh session run --log [--id=R-n]` prints it.
  - `--status` adds the last decision per item.
  - Unit test: one line per decision, and filtering by id.
  - Files: `plugins/yay/lib/run.sh`, `plugins/yay/lib/orchestrate.sh`, `tests/unit/test_run.sh`

- [x] T7 **Board** in `plugins/yay/board/server.js`, `plugins/yay/board/app.js` [size: M] [after: T6]
  - The run strip lists every working and waiting item, not only one.
  - Each gate goes to Needs you as a card: its reason, its proof link (brainstorm, plan, PR or saved pane) and its buttons:
    - direction → **Answer** (its session);
    - accept plan → **Accept plan** (P-12);
    - human review, conflict and merge → **Open PR**;
    - retarget → **Retarget**;
    - failed twice → **Answer**, **Skip**.
  - Advice shows as "Recommended: … (advisor)".
  - `GET /api/run/log` returns the last 50 journal lines for a drawer tab.
  - Unit tests for the endpoint.
  - Changed while building: the strip counts working items and gives each waiting item its own row (gate rows) rather than listing every working one; the journal opens from a **Log** button on the strip instead of a drawer tab; a run's gate also makes the item count as needing you in the rail, with the gate's reason as its why line.
  - Files: `plugins/yay/board/server.js`, `plugins/yay/board/app.js`, `plugins/yay/board/style.css`, `tests/unit/test_board_web.sh`

- [x] T8 **Docs** in `plugins/yay/reference/board.md`, `plugins/yay/CHANGELOG.md` [size: S] [after: T7] [risk: 1]
  - `reference/board.md`: the run section is rewritten for the orchestrator.
  - `templates/docs/yay-workflow.md`, `skills/go/SKILL.md`: one line saying `yayh session run items` keeps a sprint moving.
  - `CHANGELOG.md` Unreleased.
  - Files: `plugins/yay/reference/board.md`, `plugins/yay/templates/docs/yay-workflow.md`, `plugins/yay/skills/go/SKILL.md`, `plugins/yay/CHANGELOG.md`

## Verify
- ✅ `bash tests/run.sh unit` → exit 0
- ✅ The rule function matches every row of `reference/orchestration.md` (unit) — proof: `./tests/run.sh` test_orchestrate.sh test_every_rule_row_is_well_formed_and_the_first_match_wins + test_the_gate_table_bs8_approved → ok
- ✅ Two independent items run at once; a gate frees its slot; a dependent item waits; a shared file serializes (unit) — proof: `./tests/run.sh` test_run.sh test_run_items_run_side_by_side_within_the_slots → ok
- ✅ A stall is retried once, then gated with the saved pane (unit) — proof: `./tests/run.sh` test_run.sh test_run_retries_a_stalled_step_once_then_stops_with_its_pane → ok
- ✅ The advisor's two-way answer is applied, a one-way answer becomes a gate, and a bad answer becomes a gate (unit) — proof: `./tests/run.sh` test_orchestrate.sh test_the_advisor_is_asked_once_and_a_two_way_answer_is_applied + test_a_one_way_or_unusable_answer_becomes_a_gate → ok
- ✅ The journal has one line per decision (unit) — proof: `./tests/run.sh` test_run.sh test_run_journals_each_decision_once → ok
- ⏭️ `implement --pr` fixes a failing check and leaves a human comment untouched (eval) — not run: eval case `plugins/yay/evals/implement-pr-follow-up/` written, its scaffold checked (the test fails as intended); scoring it needs a `claude plugin eval` run
- ✅ `plugins/yay/bin/yayh plan check docs/plans/orchestrator-loop.md` → exit 0
- Manual, on Brandy, sprint 4, after P-12:
  - `yayh session run items --sprint=4 --yes` takes R-14 through to its PR.
  - It stops at R-15's accept-plan gate while R-14's follow-up keeps going.
  - It never merges.
  - `yayh session run --log` explains every step.

## Risks
- **Parallel sessions use up the usage window faster, not more tokens for the same work.** Each item's steps cost what they cost by hand (P-11). Running 3 at once spends them in a third of the time, so the 5-hour and 7-day limits are hit sooner. On 2026-12-04, after the Brandy runs, the 7-day window was at about 60%. The extra tokens come from the advisor (one call per fork) and from automatic PR follow-ups. `session max` caps how many run at once; pausing new starts from the usage window is the open option.
- **Two green PRs can still conflict at merge.** The shared-file rule only helps when plans name their files. The merge gate is where the person sees it.
- **The advisor can be wrong.** Its two-way answers are applied, so they are journaled and only touch two-way doors. If the journal shows bad picks, move `advise` to gate-only by changing the one row in `orchestration.md`.
- **Trust.** The user removed autopilot outright (#67). The loop must stay visible (strip, journal) and stoppable (`--stop`, Skip) at every tick. Try it on one small sprint first.
- **Rollback:** `yayh session run --stop` ends a run at any tick, and the item sessions stay. Reverting the PR brings back P-11's one-at-a-time `items` mode. `run.tsv` rows with the extra column are still read by the old code (it reads the first five columns).
- **Teammates.** Claims and PR authors are re-read every tick. A follow-up step never runs on someone else's branch.
