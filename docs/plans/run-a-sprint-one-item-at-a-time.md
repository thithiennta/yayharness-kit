---
id: P-11
title: Run a sprint one item at a time (yayh run)
status: done
from: BS-7
roadmap:
design:
type: feat
branch: feat/p-11-run-a-sprint-one-item-at-a-time-yayh-run
pr: 113
editions: [free, pro]
created: 2026-12-03
---
# P-11 Run a sprint one item at a time (yayh run)

## Goal
A lead picks a sprint or target on the board and runs it, without starting each item by hand. Decided in BS-7 ("One at a time, wait for the person"):
- **By step:** `yayh session run brainstorm|plan|build`: one step for every item standing at that step.
- **By item:** `yayh session run items`: each item goes through every step it has left until its PR is open, then the next item starts.
- **Strict order.** One item works at a time. A question, or an item that stops without finishing, makes the run **wait** for the user: the board turns the strip red with the reason and **Answer**, **Skip** and **Stop** buttons. Once the item finishes, the run goes on by itself. Nothing is decided for the user, and no skill changes.
- **Teammates' items are skipped.** An item a teammate claimed or has an open PR on is left out.
- **Related items stack.** An item whose roadmap `depends:` names an item with an open, unmerged PR builds on that PR's branch, and its PR targets that branch.

Done means:
- `yayh session run <mode> --sprint=<n>|--target=<v>` prints the items it would run, in `depends` order, with the skipped ones and the chains. `--yes` starts the loop in tmux session `yay-run`. One run per machine.
- The loop launches each item's next step with the board's launcher. It waits on `waiting`, `stalled` and ended-without-finishing sessions, and moves on when the item reaches the step's goal. `yayh session run --status`, `--stop` and `--skip` work.
- The web board has a **Run** menu on each sprint chunk, with a confirm, and a run strip on the plugin card.
- `yayh pr open` targets the base that `yayh start --base=` used.
- An open PR whose base branch was already merged shows a warning on the board with **Retarget to <base>**, which moves the PR onto the repo's base branch.

## Non-goals
- Several plugins in one run; parallel runs; a "don't ask" mode (all rejected in BS-7).
- Changing a PR's base by itself: the board warns and the user presses the button (decided 2026-12-03).
- Bugs (`B-<n>`) and plans with no roadmap item: a run takes roadmap items only.

## Tasks
- [x] T1 **Stacked base.** `yay_start` writes `base: <branch>` to the plan when `--base=` is given. `yay_pr_open` uses the plan's `base:` when no `--base=` is passed, else `yay_base_branch` as today. Tests in `tests/unit/test_flow.sh`. Files: `plugins/yay/lib/flow.sh` [size: S]

- [x] T2 **`yayh session run` core**, in `plugins/yay/lib/run.sh` (new), with tests in `tests/unit/test_run.sh` (new), reusing the tmux stub from `tests/unit/test_session.sh` [size: L] [tier: deep] [risk: 3]
  - **Selection.**
    - `yay_roadmap_list --sprint=|--target=` gives the ids; `yay_roadmap_queue <ids>` (`lib/roadmap.sh:825`) gives the order, stage, `after` and `waits`.
    - The mode keeps these stages:
      - brainstorm: `brainstorm`;
      - plan: `decide`, `plan`;
      - build: `implement`, `continue`;
      - items: every stage but `done`/`dropped`.
    - Skipped, with the reason:
      - a teammate's claim (`_yay_board_claims`, `lib/board.sh:145`);
      - a teammate's open PR on the item (`_yay_board_prs`, `lib/board.sh:109`, author ≠ `_yay_board_me`);
      - a session window already open here (`_yay_session_window`).
  - **State.** `~/.yay/run.tsv`:
    - the first line is `run slug repo mode scope started`;
    - then one row per item: `item id state reason`, where state is todo, running, waiting, done or skipped.
    - A run whose `yay-run` session is gone is treated as finished, so a new one can start; `--continue` restarts its loop.
  - **Goal per step**, by queue stage rank (brainstorm 0, decide 1, plan 2, implement and continue 3, done 4):
    - brainstorm: reach rank 2 or more;
    - plan: reach 3;
    - build and items: reach 4.
  - **Tick** (`yay_run_tick`, every `YAY_RUN_TICK` s, default 15), on the current item:
    - **reached the goal:** done, next item;
    - **items mode, below the goal and idle with a next step:** launch the item's next step;
    - **waiting:** wait for the user, with the session's question;
    - **idle with no progress, stalled, or the window gone:** wait for the user, with the reason;
    - **a launch that fails:** wait for the user, with the error;
    - **a dependency in `waits` (outside the run, not shipped):** wait for the user, "needs R-<n> first";
    - **running:** wait.
    - It launches only when `_yay_session_working` is 0.
    - Decided in review: an item is done only once its session stopped (idle or gone), and a build only once a PR names it; a dependency outside the run makes only build and items wait; a session the run didn't start is followed, never replaced; Skip takes only the waiting item; a stopped run shows **Continue** on the board.
  - **Launch** through `_yay_session_launch` (`lib/session.sh:91`), with a new optional `YAY_SESSION_CMD` override so the run can extend the command:
    - an item whose `after` names an item with an open, unmerged PR (from `_yay_board_prs`) gets `/yay:implement P-<n> --base=<that PR's branch>`;
    - brainstorm and plan commands get the note ` (builds on R-<m>, PR #<k>: read its diff)`.
    - Without `YAY_SESSION_CMD`, the launcher behaves as today.
  - **Queue.** `yay_session_drain` leaves queued items of a plugin that has a live run in the queue.
  - **CLI** under `yayh session run` (`yayh run <name>` already runs configured commands), in `plugins/yay/lib/session.sh` and the help in `plugins/yay/bin/yayh`:
    - `run <brainstorm|plan|build|items> --sprint=<n>|--target=<v> [--repo=<slug>] [--yes]`; without `--yes` it prints the list (`item`, `skip`, `chain` lines);
    - `run --status`, `run --stop` (kills `yay-run`, keeps the item sessions), `run --skip` (skips the waiting item), `run --continue`;
    - `run --loop` is internal: the loop itself.
  - Files: `plugins/yay/lib/run.sh` (new), `plugins/yay/lib/session.sh`, `plugins/yay/bin/yayh`, `tests/unit/test_run.sh` (new)

- [x] T3 **Board server.** Tests in `tests/unit/test_board_web.sh`. Files: `plugins/yay/board/server.js` [size: S]
  - `GET /api/board` adds `run` (parsed `yayh session run --status`).
  - `POST /api/run` takes `{repo, mode, sprint|target, yes}` and checks:
    - mode is one of brainstorm, plan, build, items;
    - sprint is a number or `later`;
    - target matches `x.y[.z]`.
  - `POST /api/run/stop` and `POST /api/run/skip`.
  - Fixed arguments only, the same way as `session()`.

- [x] T4 **Board page.** Files: `plugins/yay/board/app.js`, `plugins/yay/board/style.css` [size: M]
  - **Run menu** on each sprint chunk header: the modes that have items ("Brainstorm the sprint · 5", "Plan…", "Build…", "Finish each item · 7"). It calls `/api/run` without `yes`, shows the list, the skipped items and the chains in a confirm, then calls again with `yes`.
  - **Strip** on the plugin card:
    - running: "Planning Sprint 3 · 2/5 · R-7 running";
    - waiting: red "Waiting for you at R-7: <reason>", with **Answer** (the item's session), **Skip** and **Stop**;
    - at the end: done and skipped counts.
  - The rail's Working tab shows the run.

- [x] T5 **Retarget a stacked PR.** Files: `plugins/yay/lib/board.sh`, `plugins/yay/bin/yayh`, `plugins/yay/board/server.js`, `plugins/yay/board/app.js`, `tests/unit/test_board.sh`, `tests/unit/test_board_web.sh` [size: S] [after: T3]
  - `_yay_board_prs` (`lib/board.sh:109`) also prints `baseRefName`. `yay_board_data` gets a new last column, `base`: `merged` when the item's open PR targets a branch that isn't the repo's base (`yay_base_branch`) and whose own PR is merged, else `-`. The fingerprint and the server's column list gain it.
  - `yayh board retarget <slug> <pr>` runs `gh pr edit <pr> --base <the repo's base branch>`, only when that check still holds (else it says why and changes nothing).
  - `POST /api/pr/retarget` with `{repo, pr}`, same checks as `/api/pr`.
  - The page shows on that item (line, drawer, card) an amber "Base PR merged: this PR still targets <branch>" with **Retarget to <base>**, and lists it in the rail's Needs you.
- [x] T6 **Docs.** Files: `plugins/yay/reference/board.md`, `plugins/yay/CHANGELOG.md`, `docs/plans/yay-board.md` [size: S] [risk: 1]
  - `plugins/yay/reference/board.md`: a "Run a sprint" section (both modes, waiting, skipped, stacked PRs and the Retarget warning, `depends:` as the source).
  - `plugins/yay/CHANGELOG.md`: an Unreleased entry.
  - `docs/plans/yay-board.md`: a Decided line pointing to P-11.

## Verify
- ✅ `./tests/run.sh tests/unit/test_flow.sh tests/unit/test_run.sh tests/unit/test_session.sh tests/unit/test_board_web.sh --engines=jq` → exit 0
- ✅ `yayh start --base=<b>` records `base:` and `yayh pr open` targets it (unit) — proof: `./tests/run.sh` → test_flow.sh (test_start_base_is_kept_for_pr_open) passed
- ✅ Selection: each mode picks the right stages, in `depends` order; claimed, teammate-PR and open-window items are skipped with a reason (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_lists_each_modes_items_in_depends_order_with_skips) passed
- ✅ Tick: running waits; a waiting session sets the run to waiting with its question; idle without progress and a gone window wait with a reason; reaching the goal marks done and launches the next item only when nothing works (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_tick_waits_on_the_session_and_moves_on_when_nothing_works) passed
- ✅ Items mode launches the same item's next step after brainstorm and plan, and moves on after build (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_items_takes_each_item_through_every_step) passed
- ✅ An item that depends on one with an open PR gets `--base=<branch>` in its implement command and the note in its plan command (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_stacks_an_item_on_its_dependencys_open_pr) passed
- ✅ A second `yayh session run --yes` while `yay-run` lives is refused; `--stop` keeps the item sessions; `--skip` moves on (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_is_one_per_machine_and_stop_skip_continue_work) passed
- ✅ The queue doesn't start items of a plugin with a live run (unit) — proof: `./tests/run.sh` → test_run.sh (test_run_keeps_its_plugins_queued_items_in_the_queue) passed
- ✅ `board data` marks `base merged` only for an open PR whose base branch's PR merged; `board retarget` refuses otherwise (unit) — proof: `./tests/run.sh` → test_board.sh (test_board_flags_and_retargets_a_pr_whose_base_merged) passed
- ✅ `POST /api/run` rejects a bad mode, sprint or target, and runs `yayh session run` with fixed arguments (unit) — proof: `./tests/run.sh` → test_board_web.sh (test_board_web_runs_a_sprint_through_yayh) passed
- ✅ `./tests/run.sh` → exit 0
- ⏭️ On a test plugin with two sprint items, R-b `depends: R-a`, by item: R-a's brainstorm waits on its pick, the strip turns red with Answer; after picking, R-a goes through plan and build to a PR, then R-b starts, and its PR targets R-a's branch; after R-a's PR merges, R-b shows the Retarget warning and the button moves its PR to the base — not run: needs real Claude sessions; the board's Run menu, confirm, waiting strip and Continue were checked on a test board with a fake run
- ⏭️ By step (brainstorm) on three items: they run one after another, each waits on its pick, Skip moves on, Stop leaves the sessions open — not run: needs real Claude sessions; the board's Run menu, confirm, waiting strip and Continue were checked on a test board with a fake run

## Risks
- **A run that waits while the user is away** holds the rest. Accepted by the user; the strip and the board's Notify me (sessions that wait already notify) keep it short.
- **Cost.** A run costs the same as starting each item by hand: the same session and the same skill per item (accepted by the user). The confirm shows the count; a run takes one sprint or target only.
- **"Done" means the stage moved,** not that the work is good: the strip links the items' files and PRs.
- **Stacked PRs.** Until it is retargeted, merging the second PR would land in the first's old branch, not the base. The board warns about it and Retarget fixes it in one click (T5).
- **Missing `depends:`**: related items build from the base. The run follows the roadmap only.
- **The machine sleeps or restarts:** `yay-run` dies; `run.tsv` keeps the state and `yayh session run --continue` restarts the loop.
- Rollback: revert the PR. `run.tsv` is a new file nothing else reads, and the `base:` key in plans is ignored by older kits.
