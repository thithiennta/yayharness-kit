---
name: implement
description: Build a Yay plugin plan task by task in its own worktree and branch, or plan a requirement first and then build it. Use when the user says "implement P-4", "build this plan", "start on the plan", "continue the implementation", or "implement <a requirement>" / "implement R-12" when no plan exists yet. Implements, verifies and ticks each task, commits with a Plan trailer, runs the full checks, refreshes knowledge it made stale, and opens a PR assigned to its owner.
argument-hint: "<P-<n>|plan-slug|\"<requirement>\"|R-<n>|BS-<n>|B-<n>> [--task=T<n>] [--no-pr] [--no-review]"
allowed-tools: Bash, Read, Grep, Glob, Write, Edit, Agent, Skill, AskUserQuestion, Artifact
---

# /yay:implement

Arguments: `$ARGUMENTS`

Build a plan in its own worktree, one commit per task, and open the PR. Git rules: `${CLAUDE_PLUGIN_ROOT}/reference/git-conventions.md`. `--task=T<n>` does one task; `--no-pr` stops after the last commit and prints the push and PR commands; `--no-review` skips the review (throwaway branches only). A draft PR, another base or no worktree only when the user asks.

## 0. No plan yet
A requirement, or an `R-`/`BS-`/`B-<n>` with no plan from it: follow `${CLAUDE_PLUGIN_ROOT}/reference/implement-unplanned.md` (the **tiny** lane, no plan file, or the **plan** lane, then step 1).

## 1. Load
`yayh artifact context <P-n>` and read the plan, the knowledge docs it touches and its `design: UX-<n>` if any (UI tasks build the design's screens, states and copy with the plugin's own components; the canvas's look isn't to be matched, `reference/design-look.md`). No design and the change needs one (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`, Does it need a design?): that question joins the round below. `yayh plan check` must show no errors, else suggest `/yay:plan --check` and stop. `in-progress` resumes at its first unticked task in the worktree that has its `branch:` (`git worktree list`); `done` or `dropped`: stop. Ask only what is expensive to undo or only the user can decide, in one round (`${CLAUDE_PLUGIN_ROOT}/reference/asking.md`); decide the rest in the plan's spirit and list it under **Decided**.

## 2. Branch (not for an `in-progress` plan)
`yayh start <P-n>` (`--no-worktree` or `--base=<b>` only when the user asks: it still makes the branch) makes the branch and worktree, carries the plan, its source and its notes in, and commits `docs(plan): P-<n> start …`. Work only in the printed worktree. A `fallback` line: no worktree could be made, so work in this checkout and say so. A `conflict` line: renumber this branch's artifact (`yayh id next`) and rename the branch. Settle the open notes the work answers (`yayh backlog settle …`) with the plan edits. Run `yayh run install` once if the worktree needs it.

## 3. Each task (or only `--task`)
1. **Build it**, reusing what exists: `yayh code find <verb> <noun>` and `docs/knowledge/helpers.md` before any new function; small diffs, no new or reworded comments beyond what WPCS needs. When the plan is wrong but the goal, scope and customer-visible behaviour hold, adapt the task and its Verify items in the same commit; when they wouldn't hold, stop and propose (in a `strict` repo, `yayh config get workflow.strictness standard`, every change stops). Work the plan doesn't list becomes a note (`from=P-<n>`), not code.
2. **Check it:** `yayh check --quick`. Write the tests for this task's Verify items ending in `(unit)`, `(integration)` or `(js)` as `/yay:test` steps 3–4 say, tagged `P-<n>` and failing without the change; run `yayh test run <layer> --id=P-<n>` (integration needs `yayh e2e env start`; without Docker, mark them **not run**).
3. **Commit:** `yayh plan tick <plan> T<n>`, stage by path (never `-A` or `--no-verify`), `git commit -m "<type>(<scope>): P-<n> <summary>" -m "<why, if not obvious>" -m "Plan: P-<n>"`; `Roadmap: R-<n>` on the commit that completes the item.

## 4. Finish
The full check comes after the review, so what was checked is what goes in the PR.
1. **E2E** (Verify items ending in `(e2e)`, and `commands.e2e` set): `/yay:e2e P-<n>` steps 1–5 here, specs tagged `@P-<n>`, `yayh e2e run --grep "@P-<n>|@smoke"`, committed as `test(e2e): P-<n> <flow>`. Leave the site up for step 3. Without Docker: commit the specs, list them **not run**.
2. **Review** (not with `--no-review`), from the worktree: the Skill tool with `code-review`, args `medium origin/<base>...HEAD` (`high` for a size L item; `<base>` from `yayh config get git.baseBranch`). Only a commit range makes it read `REVIEW.md`. Then the Skill tool with `simplify`. Fix each finding in a follow-up commit with the trailer, or answer it. A **blocker** (security hole, lost or corrupted data) is fixed before the PR, or the PR opens as a draft with it first.
3. **Full check, once, on the reviewed code:** `yayh check --plan=P-<n>`: every configured check, for each edition the plan touches (both builds when it touches Free and Pro). Fix what this branch broke, commit with the trailer and run it again; report pre-existing failures apart. Run the `@P-<n>` specs again only when a commit after step 1 changed code they cover.
4. **Verify:** `yayh verify P-<n> --run --mark`; a `fail` is this branch's bug: fix it, commit, and step 3 again. A manual check gets ✅ only with `— proof: <command or screenshot> → <what it showed>`, else ⬜ or ⏭️ (`reporting.md`); browser-only checks go in the PR's How to test. Then `yayh e2e env stop` if the site is up.
5. **Knowledge:** `yayh knowledge stale --since=<base>`; update each doc this branch made wrong, `yayh knowledge check`, `yayh knowledge stamp <doc>`, commit `docs(knowledge): P-<n> …`.
6. `yayh plan done P-<n>`.

## 5. PR
Fill a body from `.github/pull_request_template.md` (its comments say what goes where): the `R-`, `BS-`, `UX-<n>` links, the plan's `## Picture` and its product-owner notes, the canvas link (the design's `mockup`, else the plan's, when it's a URL), the `yayh verify` result, How to test, **Decided** and Review. `yayh pr open P-<n> --title="<type>(<scope>): P-<n> <summary>" --body-file=<file> [--draft]`. With `--no-pr`, or when it prints `skipped`, give the printed commands.

## 6. Report
The plan, the notes settled or still open (`BL-<n>`, default), branch, worktree, commits, the check results, pre-existing failures, knowledge updated, the PR URL and the manual checks left, marked as `reporting.md` says. Then:
```
**Decided**
- <each choice the plan or request left open: the lane, a new public name (hook, option, meta key, REST route, shortcode), a default, the scope> because <file:line, an id, or judgment: why>

**Review**
- ✅ `/code-review`: clean, or each finding: ✅ fixed, ⚠️ answered with the reason, or ⏭️ parked as BL-<n>
- ✅ `/simplify`: clean, or each change it made or proposed
```
End with the **Next** line: `yayh next P-<n>`.
