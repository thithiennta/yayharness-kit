---
name: implement
description: Build a Yay plugin plan task by task in its own worktree and branch, or plan a requirement first and then build it. Use when the user says "implement P-4", "build this plan", "start on the plan", "continue the implementation", or "implement <a requirement>" / "implement R-12" when no plan exists yet. Implements, verifies and ticks each task, commits with a Plan trailer, runs the full checks, refreshes knowledge it made stale, and opens a PR assigned to its owner.
argument-hint: "<P-<n>|plan-slug|\"<requirement>\"|R-<n>|BS-<n>|B-<n>> [--type=feat|fix|chore|refactor|perf] [--task=T<n>] [--continue] [--explore] [--lane=tiny|plan] [--no-worktree] [--base=<branch>] [--no-pr|--no-push] [--draft] [--no-review] [--pr]"
allowed-tools: Bash, Read, Grep, Glob, Write, Edit, Agent, AskUserQuestion
---

# /yay:implement

Arguments: `$ARGUMENTS`

Build a plan exactly, in its own worktree, one commit per task, and open the PR. Git rules: `${CLAUDE_PLUGIN_ROOT}/reference/git-conventions.md`. Options: `--task=T<n>` does one task; `--continue` resumes an `in-progress` plan at its first unticked task; `--explore` compares two approaches first when there's no brainstorm; `--lane`, `--type` apply to step 0; `--no-worktree`, `--base` go to `yayh start`; `--no-pr`/`--no-push` stop after the last commit and print the push and PR commands; `--draft`; `--no-review` skips reviews (throwaway branches only); `--pr` follows up the plan's open PR (below) and builds nothing new.

## 0. No plan yet
A requirement, or an `R-`/`BS-`/`B-<n>` with no plan from it: follow `${CLAUDE_PLUGIN_ROOT}/reference/implement-unplanned.md`. It picks the **tiny** lane (no plan file) or the **plan** lane (writes the plan, then step 1).

## 1. Load and gate
- `yayh artifact context <P-n>` and read the plan in full. `yayh plan check` must show no errors (else suggest `/yay:plan --check` and stop). `draft` is buildable (say so); `in-progress` means `--continue`; `done`/`dropped`: stop.
- Read the project block, the knowledge docs it touches, every file the tasks name, and its `design: UX-<n>` if any: UI tasks build the design's screens, states and copy exactly.
- **Open notes** (the context lists them): handle each as `/yay:plan` does (**Open notes**): settle what the code or this round now answers and rewrite the tasks and Verify items it changes; apply `Settles: BL-<n>` lines. Edits and settles happen in the branch. What can't be decided stays open and the plan follows its default; it never stops the run.
- **Hard questions only, once, now** (`${CLAUDE_PLUGIN_ROOT}/reference/asking.md`), with any carried from step 0: only a decision that's expensive to undo or only the user can make, at most 3 in one AskUserQuestion. Decide the rest in the plan's spirit and list it under **Decided** in the PR.

## 2. Branch (skip with `--continue`)
A plan whose `roadmap:` is `<slug>:R-<n>` lives in this repo and builds here; the item's roadmap is in that plugin.
`yayh start <P-n> [--no-worktree] [--base=<b>]` makes the branch and worktree, carries the plan, its source and its notes in, sets the statuses and commits `docs(plan): P-<n> start …`. Work **only** in the printed worktree from here on. A `conflict` line means an id clashes with the base: renumber this branch's artifact (`yayh id next`, its `id:` and every reference) and rename the branch to match. Settle the notes from step 1 here (`yayh backlog settle …`, with the plan edits), and run `yayh run install` once if the worktree needs it.

## 3. Task loop
For each unticked task (or only `--task`):
1. **Route it:** `yayh model resolve task --plan=P-<n> --task=T<n>`. `{}` means do it yourself; otherwise delegate it to one `general-purpose` agent with that model and effort, briefed as `${CLAUDE_PLUGIN_ROOT}/reference/models.md` (Per-task delegation) says (on failure: `opus`, `medium`), then review its diff and carry on from step 2.
2. **Do exactly the task, reusing what exists:** call the helpers it names; before any new function, `yayh code find <verb> <noun>` and `docs/knowledge/helpers.md`. Follow the code rules loaded at session start: small diffs, and no new, grown or reworded comments beyond what WPCS needs. When the plan turns out wrong (in a `strict` repo, `yayh config get workflow.strictness standard`, every change is the second case):
   - **Same goal, scope and customer-visible behaviour** (a file moved, a hook renamed, an equivalent approach): adapt, edit the task and its Verify items in the same commit, list it under **Decided**.
   - **Scope or what customers see would change:** stop and tell the user what you found and propose. With nobody to ask, commit what works and report it blocked.
   - **A decision you can't responsibly make** (wording, product behaviour): build the default that fits, write `yayh artifact new backlog "<question>" kind=decision from=P-<n> default="<what you built>"`, go on.
   - **The design doesn't fit the code:** build the closest thing in its spirit, update the design file in the same commit, list it under **Decided**.
   - **Work the plan doesn't list:** don't build it; write a `kind=deferred` note (`from=P-<n>`).
3. **Verify it:** `yayh check --quick` (lint, typecheck, debug markers, unused symbols: delete a symbol nothing calls unless a later task wires it up; a test isn't a caller). Write the tests for this task's Verify items ending in `(unit)`, `(integration)` or `(js)` as `/yay:test` steps 3–4 say: tagged `P-<n>`, at that layer, failing without the change; run `yayh test run <layer> --id=P-<n>` (integration needs `yayh e2e env start`; without Docker, mark them **not run**). A failure is pre-existing only when the same command also fails on the base (run it there and quote the failing line): report it, don't fix it.
4. **Risk-3 task** (`yayh plan risk P-<n> T<n>` prints `3`, not with `--no-review`): one `yay:bug-reviewer` (model and effort from `yayh model resolve review --plan=P-<n>`) on the uncommitted diff, briefed with the worktree, the task text and the plan's Goal, none of your reasoning. Fix or answer each finding; it goes under Review in the PR, marked `T<n>`.
5. **Tick and commit:** `yayh plan tick <plan> T<n>`, then stage by path (never `-A`, never `--no-verify`) the changed files, the plan and the notes it wrote: `git commit -m "<type>(<scope>): P-<n> <task summary>" -m "<why, if not obvious>" -m "Plan: P-<n>"`. Add `Roadmap: R-<n>` on the commit that completes the item.

## 4. Finish
1. `yayh check --plan=P-<n>`: every configured check, each edition the plan touches. Fix what this branch broke; report pre-existing failures apart, each with its failing line on the base.
2. **E2E** (Verify items ending in `(e2e)`, and `commands.e2e` set): `/yay:e2e P-<n>` steps 1–5 in this worktree, specs tagged `@P-<n>`, `yayh e2e run --grep "@P-<n>|@smoke"`, a product bug fixed now, committed as `test(e2e): P-<n> <flow>` with the trailer, `yayh e2e env stop` after. Without Docker: commit the specs, list them **not run**.
3. **Verify:** `yayh verify P-<n> --run --mark`; a `fail` is this branch's bug (or a wrong check you correct, under **Decided**). Do the other checks you can by hand: ✅ in the plan only with `— proof: <command or screenshot> → <what it showed>` on the line, else ⬜ or ⏭️ not run ("Results come from a run", `reporting.md`); browser-only ones go in the PR's How to test.
4. **Reviews** (not with `--no-review`): `yayh review diff <base> --plan=P-<n>`, then two read-only agents in one message, model and effort from `yayh model resolve review --plan=P-<n>`, none of your reasoning: `yay:bug-reviewer` (worktree, base, the plan's Goal as written, the risk-3 tasks as "the hard-to-undo parts", "review this branch for correctness") and `yay:code-reviewer` (worktree, base, `P-<n>`, "review this branch"). Fix each finding (`fix(<scope>): P-<n> …` or `refactor(<scope>): P-<n> reuse …`, with the trailer, re-running the checks it touches) or answer it with a reason. A **blocker** (security hole, lost or corrupted data) is fixed before the PR; if you can't, open it as a draft with the blocker first. Check the reviewers' questions you can; list the rest.
5. **Knowledge:** `yayh knowledge stale --since=<base>`; update each doc this branch made wrong (`/yay:knowledge-update`'s rules), `yayh knowledge check`, `yayh knowledge stamp <doc>`, commit `docs(knowledge): P-<n> …`.
6. `yayh plan done P-<n>`: status done, the item's built date when it's its last plan, committed.

## 5. PR
Fill a body file from `.github/pull_request_template.md` (its comments say what goes where): link `R-`, `BS-`, `UX-<n>` next to `P-<n>` (and the design's mockup path), the `yayh verify` result and e2e specs in Verified, the plan's manual Verify items in How to test, **Decided** and Review. Then `yayh pr open P-<n> --title="<type>(<scope>): P-<n> <summary>" --body-file=<file> [--draft]`; it pushes, opens it and records `pr:`. With `--no-pr`/`--no-push`, or when it prints `skipped`, give the commands it printed instead.

## 6. Report
The plan (and, from step 0, that you wrote it), notes settled and written or still open (`BL-<n>`, kind, default), branch, worktree, commits (one line each), the `yayh check` results, pre-existing failures, knowledge updated, the PR URL, and the manual checks left. Mark results as `reporting.md` says. **Decided** gets its own section before the reviews, even for the tiny lane: one line per choice the plan or request left open (the lane, each `public-name` from `yayh review diff`, a default, where it hooks in, what's out of scope), each with its proof (`reference/asking.md`). The reviews get their own section, one line per reviewer even when clean, never merged:
```
**Decided**
- <the choice> because <file:line, an id, or judgment: why>

**Reviews**
- ✅ Correctness (`yay:bug-reviewer`, with the risk-3 task reviews): clean, or each finding: ✅ fixed, ⚠️ answered with the reason, or ⏭️ parked as BL-<n>
- ✅ Reuse and comments (`yay:code-reviewer`): clean, or each finding, the same way
```
End with the **Next** line (`reporting.md`): `yayh next P-<n>`.

## PR follow-up (`--pr`)
For a `done` plan whose PR is open (`pr:`), in its worktree (`git worktree list`; else `gh pr checkout <n>`):
1. **Read it:** `gh pr checks <n>` (the failing ones' logs: `gh run view <id> --log-failed`) and `yayh pr comments <n>`: a person's comment with no later reply from the PR's author is open; a bot's counts when it is newer than the last commit. Without gh, run the configured checks (`yayh check --quick`, the test commands) and read the comments the request quotes.
2. **Fix** each failing check, and what each **bot** comment asks when it is right (else answer it with the reason). Run the checks again; commit each fix as `fix(<scope>): P-<n> …` with the trailer; push.
3. **Behind the base:** `git merge origin/<base>` only when it merges without a conflict (else `git merge --abort`), then push. Never rebase or force-push a PR branch.
4. **Never** reply to or act on a **human** comment, resolve their threads, merge, or retarget: list them for the person, and stop. A conflict too.
5. Report: what failed and how it is fixed, each bot comment and what you did, the human comments and the conflict left for the person, and the **Next** line.

Don't add tests beyond the plan's test-layer Verify items without adding the item first, or move a test to a costlier layer. Don't commit on the base branch or work in the main checkout once the worktree exists.
