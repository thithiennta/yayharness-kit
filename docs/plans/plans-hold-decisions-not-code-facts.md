---
id: P-18
title: Plans hold decisions, not code facts
status: done
from: BS-13
roadmap: 
design:
picture: skipped nothing visible
mockup:
type: feat
branch: feat/p-18-plans-hold-decisions-not-code-facts
pr: 155
editions: []
created: 2026-12-08
---
# P-18 Plans hold decisions, not code facts

<!-- yay:links -->
[BS-13](../brainstorms/2026-12-08-plans-that-hold-decisions-not-code-facts.md)
<!-- /yay:links -->

## Goal
A plan written by `/yay:plan` says what was decided and by whom, and leaves out what the builder reads in the code. It builds BS-13, "Decisions in, facts out". The plan stays one file.

Done means:
- The plan template has a `## Decisions` section between Goal and Tasks, and its Tasks comment asks for the outcome and the named function, not the edit steps.
- An open question is a row in Decisions with its default, and its answer is written back into that row when its note is settled.
- `yayh plan check` warns about a cited line past the end of its file, a task over 120 words, a task that names a decision the plan doesn't have, and an open row whose note is already settled.
- `yayh plan ready` records the commit the plan was checked against, and `yayh start` lists the cited files that changed since.

## Decisions
- D1 Decisions is its own `## ` section, one line per row: `- D<n> <what>, because <why> (<who>, <date or source>)`. Who is the user, a brief (`R-<n>`), a brainstorm (`BS-<n>`) or "developer" (user, 2026-12-08, picking BS-13's direction)
- D2 An open row is written `- D<n> open (BL-<n>): <question>; the plan does <default>`. The backlog note stays the tracked record (BS-13)
- D3 The task limit is 120 words, counted over the task line and the indented lines under it, one limit for every size, because 116 tasks in 19 plans measure median 75, 75th percentile 111, 90th 156, largest 337: the limit flags the quarter of tasks that carry edit steps (developer)
- D4 The PR template is not changed: a PR links its plan, and its Decided section stays for choices made while building, because copied rows would drift from the plan (developer; BS-13 left it open and leaned towards copying)
- D5 The checked commit is a front-matter key, `checked: <short sha>`, because every other fact a script reads from a plan is front-matter (developer)
- D6 No check asks for a Decisions section, because a small plan may have nothing to record and plans written before this must pass unchanged (BS-13)
- D7 This plan stands on BS-13 alone and takes nothing from BS-11 or BS-12 (user, 2026-12-08)

**Keeps working:** plans with no Decisions section, with `Open: BL-<n>` lines under Risks, or with the older Findings and Approach sections pass `yayh plan check` as before. `yayh plan tick`, `yayh plan risk`, `yayh verify` and resuming an `in-progress` plan are untouched. No new warning shows on a plan that is `done` or `dropped`.
**Not in this plan:** a reviewer agent on plans; task cards or several files per plan; rewriting existing plans; rolling the kit out to the plugin repos.

## Tasks
- [x] T1 `yay_plan_check` reads the Decisions rows (D2, D6) — `plugins/yay/lib/artifact.sh` [size: S]
  - an open row counts as naming its note, as an `Open: BL-<n>` line does today
  - warns when a row is still `open (BL-<n>)` and that note's status is no longer `open`; on `draft`, `ready` and `in-progress` plans
  - warns when a task names `D<n>` and no row has it; on `draft` and `ready` plans
- [x] T2 `yay_plan_check` checks cited lines and task length (D3) — `plugins/yay/lib/artifact.sh` [size: S]
  - the cited paths of a plan come from one new helper, used here and by T3; it reads the task line and the indented lines under it, and keeps the line number
  - warns on a `path:line` past the end of its file, and on a task over 120 words; both on `draft` and `ready` plans only
  - the "(new)" rule and the "doesn't exist" warning stay as they are
- [x] T3 The checked commit (D5) — `plugins/yay/lib/artifact.sh`, `plugins/yay/lib/flow.sh` [size: M] [after: T2]
  - `yay_plan_ready` sets `checked` to the short sha of HEAD
  - `yay_start` prints one `changed<TAB><path>` line for each cited path that differs between `checked` and the commit it branches from
  - no `checked` key, a sha git doesn't know, or a bug (`B-<n>`): it prints nothing and never fails
- [x] T4 The template (D1, D2, D5) — `plugins/yay/templates/artifacts/plan.md` [size: S] [risk: 1]
  - the `checked:` key, the Decisions section with a comment giving the two row forms and the Keeps working and Not in this plan lines (left out when empty)
  - the Tasks comment: the outcome, the files, the function, hook or option it changes by name, and the decision it builds; a line under a task only for what the code can't tell the builder (a rule, an order, a trap); no edit steps
  - the Risks comment no longer carries open notes
- [x] T5 `/yay:plan` writes decisions and thin tasks (D1, D2) — `plugins/yay/skills/plan/SKILL.md` [size: S]
  - steps 1 and 4: an open note is an open row in Decisions, not a line under Risks
  - step 4: fill Decisions; a plan from a decided brainstorm gives the direction one row, without its reasons
  - step 5: every choice the builder would face is a row; step 6: the report lists the rows
  - the skill is 790 words now and stays under 880
- [x] T6 `/yay:implement` keeps the rows true (D2, D5) — `plugins/yay/skills/implement/SKILL.md`, `plugins/yay/reference/models.md` [size: S]
  - Open notes step: a settled note's row is rewritten with the answer and who gave it
  - a `changed` line from `yayh start`: re-read that file and correct the tasks that cite it before building
  - the risk-3 reviewer and a delegated task get the Decisions rows the task names, next to the task text
- [x] T7 Reference and changelog — `plugins/yay/reference/artifacts.md`, `plugins/yay/reference/asking.md`, `plugins/yay/CHANGELOG.md` [size: S] [risk: 1]
  - `artifacts.md`, Plan: the `checked` key, the Decisions section and its row forms, the four new warnings, and that `Open: BL-<n>` under Risks still reads
  - `asking.md`: a plan's Decisions is where its Decided list lives
  - the changelog entry under Unreleased, raised to a minor version; nothing for a repo to run

## Verify
- ✅ `bash -n plugins/yay/lib/artifact.sh` → exit 0
- ✅ `bash -n plugins/yay/lib/flow.sh` → exit 0
- ✅ `grep -c "^## Decisions" plugins/yay/templates/artifacts/plan.md` → 1
- ✅ `grep -c "^checked:" plugins/yay/templates/artifacts/plan.md` → 1
- ✅ `claude plugin validate plugins/yay` → exit 0
- ✅ Scratch repo, a `draft` plan with `- D1 open (BL-1): …` and an open note BL-1 made from it: `yayh plan check` prints no "open decision BL-1" warning. After `yayh backlog settle BL-1 decided "yes"`: it warns that D1 is still open. — proof: scratch repo run → with BL-1 open no "open decision BL-1" line; after `yayh backlog settle BL-1 decided "yes"` → `warn: D1 is still open but BL-1 is settled (decided): write its answer into the row`
- ✅ Scratch repo, a task ending `(D9)` in a plan whose rows stop at D2: `yayh plan check` warns that D9 isn't a decision. — proof: scratch repo run → `warn: task T1 names D9, which isn't a row in ## Decisions`
- ✅ Scratch repo, a task citing `` `a/b.php:500` `` on a line under it, where the file has 20 lines: the warning names the path, the task and 20. The same plan set to `in-progress`: no warning. — proof: scratch repo run → `warn: `a/b.php:500` (T1) is past the end of the file (20 lines): look it up again`; set to `in-progress` → the line is gone
- ✅ Scratch repo, a task of 121 words with its sub-lines warns; the same task at 120 words doesn't. — proof: scratch repo run → 121 words: `warn: task T2 is 121 words (limit 120): …`; 120 words: no line
- ✅ Scratch repo, `yayh plan ready` sets `checked` to `git rev-parse --short HEAD`. A commit then changes a cited file: `yayh start` prints `changed` and that path. With `checked` removed, or set to `0000000`: no `changed` line, exit 0. — proof: scratch repo run → `checked: 8fef9a1` = HEAD; after a commit to `a/d.php`, `yayh start` printed `changed	a/d.php`; `checked: 0000000` and no key → no `changed` line, exit 0
- ✅ Scratch repo, a `draft` plan in the old shape (no Decisions, `Open: BL-1` under Risks, Findings and Approach sections): `yayh plan check` prints what it prints on `main`. — proof: scratch repo run → `diff` of the output from `main`'s yayh and this branch's: identical; the same on all 13 plans in `docs/plans/`
- ✅ `/yay:plan` on a small request in a throwaway clone of a plugin repo: the plan has a Decisions section, every task is under 120 words and names a function, hook or option, and `yayh plan ready` prints no warning. — proof: headless session (`claude -p`, this branch as `--plugin-dir`) in a throwaway clone of YayReviews, 2026-12-08, a request for a `yayrev_send_reply_notification` filter → P-8 with four Decisions rows, Keeps working and Not in this plan lines, one task of 75 words naming `ReviewReplyService::create_reply()`, `ready` with no warning, `checked: b8778ce9`
- ✅ `/yay:implement` on that plan: it builds without asking a question the plan should have answered. — proof: headless `/yay:implement P-8 --no-pr` in the same clone, 2026-12-08 → no question asked, 6 commits on `feat/p-8-…`, plan `done`, both reviewers run (one comment finding, fixed)
- ✅ `wc -w plugins/yay/skills/plan/SKILL.md` prints a number under 880. — proof: `wc -w` → 856

## Risks
- **Tasks too thin to build.** A task that says only what and where can hide a choice. The self-check in T5 is the guard, and the last two Verify items test it on a real plugin. If builds stall, raise the limit or allow more lines under M and L tasks.
- **The 120-word warning is noisy.** It is a warning, and step 5 of the plan skill already lets one stay on purpose with the reason in the report.
- **Plan evals.** The plan and implement evals score plans written the current way and need a new baseline after this merges.
- **The `checked` commit in a worktree.** A plan made ready on an unpushed commit gives a sha the base branch doesn't have; `git diff` still knows it locally, and on another machine T3's "prints nothing" rule applies.
- **Roll back:** revert the PR. Plans written with a Decisions section still pass the old check, which ignores the section; an open row then shows the old "open decision" warning, which blocks nothing.
