# /yay:implement: work with no plan yet

Read by `/yay:implement` when its argument is a requirement, or an `R-`/`BS-`/`B-<n>` with no plan made from it. Skip it when the argument is a plan (`P-<n>`, or text `yayh artifact resolve` finds under `docs/plans/`).

**Read the source first.** An item's acceptance is what done means; with a brief (`yayh brief path R-<n>`), its Out of scope and Done when are the product source of truth. Most items have no brief or design: infer what's missing from the title, the `why` and the code, follow how similar code is built, and list it under **Decided**. Never stop because an item is thin; a missing prerequisite becomes the plan's first task.

**Pick the lane** and say which under **Decided**. A `strict` repo (`yayh config get workflow.strictness standard`) has no tiny lane.
- **tiny:** one or two files, about 30 changed lines or fewer, no customer-visible decision, no data, storage or settings change. No plan file: see **Tiny lane**.
- **plan:** everything else.

## Plan lane
1. **An existing plan?** `yayh roadmap queue R-<n>` or `yayh artifact list plan` (match `from:` or the topic; ignore `done` and `dropped`). Found: go to the skill's step 1.
2. **Two really different ways to build it, or the user asks to explore:** `/yay:brainstorm --quick <id or topic>` first (skip its picture, pick and report), and carry "which option?" into the round below.
3. **Write the plan** as `/yay:plan` does (`${CLAUDE_PLUGIN_ROOT}/skills/plan/SKILL.md`), with `fix` as the type for a `B-<n>` and `roadmap=` for an item. The whole run asks **one round at most**: the preview loop when it runs (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`), with the open points and the options as its ⚠️ assumptions and Other directions; otherwise the skill's step 1 round. A change that needs a design and has none doesn't stop here as `/yay:plan` would: "design first or build without one?" joins that round (`preview.md`, Does it need a design?). Told nobody will answer (`asking.md`): take the recommended answers and list them under **Decided**.
4. More than about 8 tasks, or unrelated areas: `--split`, build the first slice now and list the others with `/yay:implement P-<n>`.
5. `yayh fm set <plan> status ready` when nothing is left open. The plan is carried into the branch at the skill's step 2; report it as "planned by /yay:implement".

## Tiny lane
No picture and no artifact.
1. Find the code and the helpers it should call (the skill's step 3.1).
2. `branch="$(yayh git branch-name <fix|chore|feat> "<summary>" [--id=R-<n>|B-<n>])"`, then `wt="$(yayh git worktree "$branch")"` and work there (no worktree possible or wanted: `git switch -c "$branch"`, and say so).
3. Make the change; `yayh check --quick` and the existing tests for those files. A test only for a real risk, at the cheapest layer.
4. Commit `<type>(<scope>): [R-<n>|B-<n>] <summary>` with `Roadmap: R-<n>` or `Fixes: B-<n>` when it came from one.
5. The skill's steps 4.1 and 4.4, then `yayh pr open - …` with a body saying "tiny lane, no plan", what changed, how it was checked, and **Decided**. The report is the skill's step 6.
6. Grown past the tiny limits: stop, write a plan whose ticked T1 is what's done, and continue from the skill's step 1.
