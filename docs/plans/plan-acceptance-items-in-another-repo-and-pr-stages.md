---
id: P-12
title: Plan acceptance, items in another repo, and PR stages
status: in-progress
from: BS-8
roadmap:
design:
type: feat
branch: feat/p-12-plan-acceptance-items-in-another-repo-and-pr
pr:
editions: [free, pro]
created: 2026-12-04
---
# P-12 Plan acceptance, items in another repo, and PR stages

## Goal
Slice 1 of BS-8. It closes the three gaps the first real runs on Brandy showed (sprint 3 and 4, 2026-12-03/04), so the orchestrator in P-13 has facts to act on. Decided in BS-8:
- **A plan is accepted only by a person.** `/yay:plan` sets `status: ready` by itself (Brandy Blocks P-3), so `ready` means "checked", not "accepted". A new `accepted:` field, set by `yayh plan accept P-<n>` or a board button, is the gate. A run builds only accepted plans. `draft/ready` keep their meaning, and `/yay:implement` started by hand still builds any `draft` or `ready` plan: starting it is the acceptance.
- **An item's code can live in another repo.** A roadmap item gets an optional `repo: <peer plugin slug>` (R-13 of Brandy → `repo: brandy-blocks`). Its brainstorm stays in the item's own repo. Its plan, branch and PR live in the code repo, and the plan names the item as `roadmap: <home slug>:R-<n>`. The queue, `yayh next`, the run and the board follow the item there.
- **Work after the PR has a stage.** Today a `done` plan with an open PR has no next step, so `yayh next P-3` in Brandy Blocks fell back to unrelated work (`/yay:brainstorm --from=R-3`). A plan whose PR is open is now in stage `review`. `yayh status` shows its PR state (checks failing, changes requested, waiting for review, ready to merge), and `yayh next` points at the PR.

Done means:
- `yayh plan accept P-<n>` writes `accepted: <date> <login>`. `yayh session run build|items` starts a build only for an accepted plan; otherwise the item waits with "accept P-<n>: yayh plan accept P-<n>". The board's waiting strip has an **Accept plan** button.
- With `repo: brandy-blocks` on Brandy's R-13, `yayh roadmap queue R-13` (in Brandy) finds P-3 in Brandy Blocks and gives stage `review`. `yayh next R-13` prints `gh pr view 208 --repo <owner/name> --web`. The board shows PR #208 on R-13.
- `yayh next P-3` in Brandy Blocks no longer prints unrelated work.

## Non-goals
- Acting on PR stages (fixing checks, answering comments, rebasing) and the orchestrator loop: P-13.
- Moving brainstorms to the code repo: they stay with the item.
- `depends:` across repos already exists (`<plugin>:R-<n>`, `reference/roadmap-extras.md:59`) and is unchanged.

## Tasks
- [x] T1 **`yayh plan accept`** [size: S]
  - The plan template gets an empty `accepted:` line after `status:`.
  - New `yay_plan_accept <P-n>` next to `yay_plan_ready`:
    - It refuses a plan that isn't `draft` or `ready`, and a plan that `yay_plan_check` errors on (the same gate as `yay_plan_ready`).
    - It sets `status: ready` when the plan was `draft`, and `accepted: <today> <login>`, where the login comes from `_yay_board_me`, else `git config user.name`.
    - It prints `accepted<TAB><rel>`. It doesn't commit, like `yayh artifact decide`.
  - CLI `yayh plan accept <P-n>`, plus help.
  - New `yay_plan_accepted <file>`: exit 0 when the field is set.
  - Unit tests: accepting a draft, a ready plan, a done plan (refused), a plan with check errors (refused), and running it twice (keeps the first stamp).
  - Files: `plugins/yay/lib/artifact.sh`, `plugins/yay/templates/artifacts/plan.md`, `plugins/yay/bin/yayh`, `tests/unit/test_artifact.sh`

- [x] T2 **`repo:` on roadmap items** [size: M] [after: T1]
  - `yay_roadmap_check` accepts `- repo: <slug>` when `yay_roadmap_peers` lists that slug as harnessed (`yes`). Otherwise it warns: "R-<n> repo: <slug> is not a harnessed plugin checked out next to this repo" (not for shipped, done or dropped items). Changed in review from an error: a teammate without the peer checked out would get a permanent error.
  - The peer lookup moves out of `_yay_session_repo` (`lib/session.sh:14`) into `yay_peer_repo <slug|dir>` in `lib/roadmap.sh`. `_yay_session_repo` calls it.
  - New `yay_roadmap_code_repo <R-n>` prints the item's code repo path: its `repo:` peer, else this repo.
  - `yay_roadmap_queue`, for an item with `repo:`:
    - It reads that repo's plans with `YAY_REPO=<path> _yay_queue_artifacts` and matches `roadmap: <home slug>:R-<n>`.
    - Brainstorms are still read here.
    - The row's artifact is the plan id. The stage logic doesn't change.
  - A `roadmap:` value written `<this repo's slug>:R-<n>` counts as `R-<n>` everywhere a plan's roadmap is read, so a plan written either way matches.
  - Unit tests with two fixture repos side by side: queue stage, a split plan, an unknown slug, and the home slug written with and without the prefix.
  - Files: `plugins/yay/lib/roadmap.sh`, `plugins/yay/lib/session.sh`, `tests/unit/test_roadmap.sh`

- [x] T3 **Plans, PRs and done for repo: items** in `plugins/yay/lib/artifact.sh`, `plugins/yay/lib/flow.sh`, `plugins/yay/lib/board.sh` [size: M] [after: T2]
  - `yay_artifact_new plan … roadmap=<slug>:R-<n>` is allowed: it checks that the slug is a peer, instead of checking the local roadmap.
  - `yay_pr_open` tags `<!-- yay: <slug>:R-<n> P-<m> -->` when the plan's roadmap is qualified.
  - `_yay_board_prs` reads `R-<n>` ids, plus `<slug>:R-<n>` ids, from the tag. The qualified ones are kept in a new 8th column, so the item's home board can map them.
  - `yay_plan_done` sets the item's `built:` date in the home repo (`YAY_REPO=<home>`) when the roadmap is qualified.
  - `/yay:plan` step 3 gets one line: an item with `repo:` gets its plan written in that repo (`YAY_REPO=<path> yayh artifact new plan … roadmap=<home slug>:R-<n>`). `/yay:implement` builds from that repo.
  - Unit tests: the tag, the board column, built in the home repo.
  - Files: `plugins/yay/lib/artifact.sh`, `plugins/yay/lib/flow.sh`, `plugins/yay/lib/board.sh`, `plugins/yay/skills/plan/SKILL.md`, `plugins/yay/skills/implement/SKILL.md`, `tests/unit/test_flow.sh`, `tests/unit/test_board.sh`

- [x] T4 **The `review` stage and PR state** [size: M] [after: T3]
  - **Queue.** A plan that is `done` (or `in-progress`) with `pr:` set, whose PR is not merged, gives stage `review` (rank 4, the same as done for the run's goals, so P-11's runner doesn't change). Done or merged PRs stay `done`.
  - **PR state.** New `yay_pr_state <repo> <n>` prints `open fail|pending|pass changes|review|approved base-gone`, or `merged`, or `closed`.
    - It reads `gh pr view --json state,statusCheckRollup,reviewDecision,baseRefName`.
    - It caches like `_yay_run_fresh` (2 min).
    - With no `gh`, it prints `unknown`.
  - **Next step.** `_yay_next_for` for a plan in `review` prints `gh pr view <n> --web` (the repo's `--repo` when it isn't here). It never falls back to other work for that plan.
  - **Status.** `yay_status` shows `review` rows with the state in the title column, e.g. "PR #208 · checks failing".
  - Unit tests with a stubbed `gh`: each state, a merged PR (done), offline (unknown), and `yayh next P-3` with a done plan and an open PR.
  - Files: `plugins/yay/lib/roadmap.sh`, `plugins/yay/lib/status.sh`, `plugins/yay/lib/flow.sh`, `tests/unit/test_status.sh`, `tests/unit/test_roadmap.sh`

- [x] T5 **The run follows them** in `plugins/yay/lib/run.sh`, `plugins/yay/lib/session.sh` [size: M] [after: T4] [risk: 2]
  - **Session folder.** `_yay_session_dir` uses `yay_roadmap_code_repo` for plan and build steps: brainstorm in the home repo, plan and build in the code repo or its worktree.
  - **Launch.** `_yay_session_launch` resolves the next step with `YAY_REPO=<home>`. The tmux session name stays `<home slug>-R-<n>`.
  - **Tick.** An item at stage `implement` whose plan is not accepted waits with the reason "accept P-<m>: yayh plan accept P-<m>". The check is in `yay_run_tick` before `_yay_run_start` (`lib/run.sh:94,101`).
  - **Open PRs.** `_yay_run_open_pr` looks in the code repo's PRs.
  - Unit tests in `test_run.sh`: an unaccepted plan waits, then starts once accepted; a repo: item launches in the code repo; its build is done once the code repo has a PR.
  - Files: `plugins/yay/lib/run.sh`, `plugins/yay/lib/session.sh`, `tests/unit/test_run.sh`, `tests/unit/test_session.sh`

- [x] T6 **Board** in `plugins/yay/board/server.js`, `plugins/yay/board/app.js` [size: M] [after: T5]
  - `POST /api/plan/accept {repo, id}` runs `yayh plan accept <id>` with `YAY_REPO` set to the plan's repo. It takes fixed arguments only and checks `id` against `^P-[0-9]+$`, like `/api/run`.
  - The run strip shows an **Accept plan** button when the waiting reason starts with "accept P-".
  - An item with `repo:` gets its PR from the code repo (`_yay_board_other_prs`, number `<n>@<slug>` inside the board, a `prrepo` column out), so its badge and **Open PR** point at the code repo.
  - `review` rows use the existing review column and PR badge.
  - Changed while building: the drawer's "accepted <date>"/**Accept** and a "code in <plugin>" label were left out. The run strip's button is the gate the run needs; the drawer can follow in P-13 T7 with the gate cards.
  - Unit tests in `test_board_web.sh` for the endpoint: valid id, bad id, unknown repo.
  - Files: `plugins/yay/board/server.js`, `plugins/yay/board/app.js`, `plugins/yay/board/style.css`, `plugins/yay/lib/board.sh`, `tests/unit/test_board_web.sh`

- [x] T7 **Docs** in `plugins/yay/reference/board.md`, `plugins/yay/CHANGELOG.md` [size: S] [after: T6] [risk: 1]
  - `reference/board.md`: the run's accept gate, the Accept button, repo: items.
  - `reference/roadmap-extras.md`: the `repo:` field and when to use it.
  - `templates/docs/yay-workflow.md`: accepting a plan, the `review` stage.
  - `CHANGELOG.md` Unreleased.
  - Files: `plugins/yay/reference/board.md`, `plugins/yay/reference/roadmap-extras.md`, `plugins/yay/templates/docs/yay-workflow.md`, `plugins/yay/CHANGELOG.md`

## Verify
- ✅ `bash tests/run.sh unit` → exit 0
- ✅ Accepting a plan sets `accepted:` and refuses done or broken plans (unit) — proof: `./tests/run.sh` test_artifact.sh test_plan_accept_stamps_once_and_keeps_the_ready_gate → ok
- ✅ `repo:` items: the queue finds the plan in the peer repo; an unknown slug errors (unit) — proof: `./tests/run.sh` test_roadmap.sh test_queue_finds_the_plan_of_an_item_whose_code_is_in_another_repo → ok
- ✅ A qualified PR tag maps to the home item on the board (unit) — proof: `./tests/run.sh` test_flow.sh test_pr_open_and_plan_done_for_another_plugins_item, test_board.sh test_board_prs_keep_another_plugins_items_apart + test_board_shows_the_pr_an_item_has_in_the_plugin_its_code_lives_in → ok
- ✅ `review` stage and PR states, and `yayh next` on a done plan with an open PR (unit) — proof: `./tests/run.sh` test_status.sh test_a_finished_plan_with_an_open_pr_waits_on_review → ok
- ✅ The run waits on an unaccepted plan and starts it once accepted; a repo: item launches in the code repo (unit) — proof: `./tests/run.sh` test_run.sh test_run_items_takes_each_item_through_every_step + test_run_builds_an_item_whose_code_is_in_another_repo_there → ok
- ✅ `/api/plan/accept` validates its input (unit) — proof: `./tests/run.sh` test_board_web.sh test_board_web_accepts_a_plan_through_yayh → ok
- ✅ `plugins/yay/bin/yayh plan check docs/plans/plan-acceptance-items-in-another-repo-and-pr-stages.md` → exit 0
- Manual, on Brandy: add `- repo: brandy-blocks` to R-13 on a roadmap branch.
  - `yayh roadmap queue R-13` gives `review` with P-3.
  - `yayh next R-13` prints the `gh pr view 208` command.
  - The board shows PR #208 on R-13.
- Manual, on Brandy, sprint 4:
  - `yayh session run plan --sprint=4 --yes` writes plans for R-14…R-16.
  - `yayh session run build --sprint=4 --yes` waits at "accept P-<m>".
  - **Accept plan** on the board starts the build.

## Risks
- **Existing `ready` plans aren't accepted.** A run started after the upgrade waits on every plan written before it, until someone accepts it. That is intended; the waiting reason says how, and starting `/yay:implement` by hand still works. Rollback: revert the run check in T5.
- **`repo:` needs the peer checked out next to the home repo** (`yay_roadmap_peers`). On a machine without it, the queue falls back to the home repo and shows the item at `plan`. Warn once per run.
- **`gh pr view` calls cost time.** `yay_pr_state` is cached for 2 minutes, and the queue reads PR state only for plans with `pr:` set.
- **Hooks and board changes only reach sessions after a kit release** and `claude plugin update` (P-10 note; on 2026-12-04 the installed copy was 0.23.0). The manual checks need the updated plugin.
