# /yay:implement: work with no plan yet

Read by `/yay:implement` when its argument is a requirement, or an `R-`/`BS-`/`B-<n>` with no plan made from it. The other steps are in `skills/implement/SKILL.md`.

## Pick the lane, then plan it
Skip this when the argument is a plan: a `P-<n>`, or text that `yayh artifact resolve` finds under `docs/plans/`.

**Read the source first.** For an `R-`, `BS-` or `B-<n>`, read it: the item's acceptance is what done means, and with a brief (`yayh brief path R-<n>`) its In one line, Out of scope and Done when checks are the product source of truth. Most items have no brief, no design and no definition of done: that's normal, never a reason to stop. Infer what's missing from the item's title, `why` and the code, and list it under **Decided**. Find the existing code that already does the same kind of thing and follow its structure. A request with two plausible readings makes the reading the step 1 question, with your reading as the recommended answer.

**Pick the lane** from the requirement and the code it touches (or the one the user names), and say which one under **Decided**. Check the repo's mode with `yayh config get workflow.strictness standard`. In a `strict` repo there is no tiny lane: every change gets a plan.
- **tiny:** one or two files, about 30 changed lines or fewer, no customer-visible decision, and no data, storage or settings change. A label, a typo, a guard clause, a small compat fix. **No plan file.** Go to **Tiny lane** below.
- **plan:** everything else. Follow steps 1–3 below.
1. **Find an existing plan.** For `R-<n>`, `BS-<n>` or `B-<n>`, look for a plan made from it: `yayh roadmap queue R-<n>` (its artifact column is a `P-<n>` once one exists), or `yayh artifact list plan` and match the plan's `from:`. For text, check `yayh artifact list plan` for a plan on the same topic. Ignore `done` and `dropped` plans. Found one: use it and go to the skill's step 1.
2. **Write the plan.** Follow `/yay:plan` (`${CLAUDE_PLUGIN_ROOT}/skills/plan/SKILL.md`) with the requirement or the source id as its argument, the branch type (`fix` for a `B-<n>`), and `roadmap=` when the source is a roadmap item. Ground it in the code as usual: open every file the tasks name, and get `yayh plan check` to no errors.
   - **The picture is this run's one round.** When the preview runs (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`, When it runs: a customer-visible change, no confirmed picture, not told to skip it), run its loop here, at `/yay:plan`'s step 3, before the plan is written: the plan's hard questions and its pick are the picture's ⚠️ assumptions and Other directions, and the skill's step 1 then asks nothing more. When it doesn't run, don't ask `/yay:plan`'s pick question (step 1): carry it into the skill's step 1 round. Either way the whole run asks **at most one round**. Told that nobody will answer, or "don't ask": the preview is skipped, and what it would have shown as assumptions goes under **Decided**. When `/yay:plan` would send the work back to `/yay:brainstorm` (two really different ways), explore first (below).
   - A requirement too vague to plan responsibly (no clear user-visible outcome) is itself the hard question: ask it in the round, with your reading as the recommended answer and the code or item it rests on. Told there's nobody to ask (never guessed: `asking.md`), plan the most likely reading and record it under **Decided**. Never end the run without building just because the item is thin or a prerequisite is missing: a missing prerequisite the change needs (a field that isn't hooked up yet) becomes the plan's first task.
   - More than about 8 tasks, or unrelated areas: plan with `--split`. Build the first slice now, and list the others in the report, each with `/yay:implement P-<n>` to build it.
   - When the skill's step 1 round leaves nothing open, mark it ready: `yayh fm set <plan> status ready`.
3. The plan is a new, untracked file in the main checkout, like any plan. It's carried into the branch in the skill's step 2, so it's committed with the code. Report it as "planned by /yay:implement".

## Explore first (the user asks, or an unclear approach)

For the **plan** lane, when the source has no brainstorm and either the user asked to explore or there are two or more really different ways to build it (a different hook, storage or UI place, a different edition split), brainstorm before step 2:
1. Follow `/yay:brainstorm` (`${CLAUDE_PLUGIN_ROOT}/skills/brainstorm/SKILL.md`) with `--quick` and the source id (or the requirement as the topic): two options, grounded in the code, and a recommendation. Skip its picture and pick (step 3) and its report.
2. Carry "which option?" into the run's one round: the picture's Other directions when the preview runs (above), else the skill's step 1 round (recommended first, each option with its proof from the brainstorm), with the plan's own hard questions. It's still one round at most. Told there's nobody to ask (never guessed: `asking.md`), build the recommended option, set the brainstorm `decided`, and say so under **Decided**.
3. Plan from it (`BS-<n>` as the argument) in step 2 below. The brainstorm is carried into the branch with the plan.

An obvious approach (one sensible way to do it) skips this, even with a roadmap item.

## Tiny lane (no plan)
No picture: the tiny lane has no customer-visible decision (`preview.md`).
1. Find the code and the existing helpers it should call, as for any task (the skill's step 3.2 reuse rules).
2. Branch: `branch="$(yayh git branch-name <type> "<summary>" [--id=R-<n>|B-<n>])"` with a type that fits the change (`fix`, `chore`, `feat`) and the id when the change came from one, then `wt="$(yayh git worktree "$branch")"` and work there (when the user asks for no worktree, or none can be made here: `git switch -c "$branch"`, and say so in the report). There's nothing to carry or set.
3. Make the change. Verify with `yayh check --quick`, plus the existing tests that cover those files. Add a test only for a real risk, at the cheapest layer.
4. Commit: `<type>(<scope>): <summary>`, with `Roadmap: R-<n>` or `Fixes: B-<n>` when the change came from one. Then the summary leads with that id too (`feat(admin): R-12 <summary>`), and so does the PR title.
5. Finish with the skill's step 4.1 (`yayh check`) and 4.4 (reviews), then the PR as step 5 with `yayh pr open - …` (no artifact to record it on). The PR body says "tiny lane, no plan", what changed, how it was checked, with the result, and **Decided** with its proof. The report is the skill's step 6.
6. If the change grows past the tiny limits while you work, stop and write a plan whose ticked T1 is what's done. Then continue from the skill's step 1.
