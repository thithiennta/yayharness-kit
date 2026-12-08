---
id: BS-13
title: Plans that hold decisions, not code facts
status: decided
from: 
decision: Decisions in, facts out
picture: skipped nothing visible
mockup:
created: 2026-12-08
---
# BS-13 Plans that hold decisions, not code facts

## Problem
A developer who reviews a plan, and the agent that builds it, both read the same file, and it serves neither well. Four weak points came out of comparing our plans with acko's on 2026-12-08:

1. **No place for decisions or scope.** The template has Goal, Picture, Tasks, Verify and Risks (`plugins/yay/templates/artifacts/plan.md:18-34`). Decisions, what is left out and what must keep working have no home. Agents write them anyway: two yay-reviews plans written after the sections were cut (1 Dec and 2 Dec) still have a `## Non-goals` the template doesn't ask for.
2. **Big plans are hard to read.** The cut to four sections (BS-5, 28 Nov) removed headings, not words. The yay-reviews light/dark plan (5 Dec, four sections only) is 2,047 words, 1,320 of them in Tasks, as edit steps under each task. The longest task line in each of the seven yay-reviews plans is 428-640 characters.
3. **No second reader.** `yayh plan check` proves a cited path exists and throws the line number away (`plugins/yay/lib/artifact.sh:219`). `--check` is the same agent reading its own plan.
4. **Open questions are scattered.** A question becomes a backlog note, the plan carries only `Open: BL-<n> …` under Risks (`plugins/yay/skills/plan/SKILL.md:24`), and the answer is recorded in the note, not in the plan.

What was checked:
- acko's `ak-plan` skill and its 60 plan folders. What makes its plans good is content, not machinery: a Decisions table with who decided, "Context (verified on main 8dafe5fd)", Backwards compatibility, Rollback, and open questions answered in the plan. No `plan.html` exists, and 6 of 60 plans mention a red-team.
- Anthropic's published guidance, fetched 2026-12-08:
  - Record what the reader can't find in the code. "Could it find this by reading the code? ... Would it actually go and look? If both are yes, leave it out." An example of what to record: "A decision your team made in a meeting" ([Claude Code best practices](https://code.claude.com/docs/en/best-practices)).
  - Scope belongs in the spec: the interview covers "what's out of scope" (same page).
  - Don't over-specify how: with a detailed spec "the errors in the spec would cascade into the downstream implementation" ([Harness design for long-running application development](https://www.anthropic.com/engineering/harness-design-long-running-apps)).
  - Check the plan with a script: "create a plan in a structured format, then validate that plan with a script before executing it" ([Skill authoring best practices](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices)).
  - A reviewer is for code, and it costs: "agents reliably skew positive when grading their own work" (harness design post), but "A reviewer that's asked to find problems will always find *something*" (best practices). No Anthropic page describes a reviewer for the plan text.
  - No Anthropic page prescribes a plan's sections, ids or task tags. That part is ours to decide.
- BS-12 and BS-11 (both dropped on 2026-12-08, no reason recorded). BS-12 added anchors to every task, which makes plans longer; this brainstorm keeps its fact-check and its two scope lines and turns its anchor rule around.

Asked on 2026-12-08, with three directions and their proof: "Decisions in, facts out". That is the pick.

## Direction
**Decisions in, facts out.** The plan stays one file. It gains what only the plan can say and loses what the builder reads in the code anyway.

1. **A `## Decisions` section, between Goal and Tasks.** One line each: `D1 <what was decided>, because <why> (<who>, <date or source>)`. Who is the user, the brief (`R-<n>`), the brainstorm (`BS-<n>`) or "developer" for a choice the planner made. Two fixed lines close it, left out when empty: **Keeps working:** (old data, options, editions, behaviour) and **Not in this plan:**.
   - `plugins/yay/templates/artifacts/plan.md`: the new section and its comment.
   - This is the **Decided** list `reference/asking.md` already asks for "in the PR or artifact", given one place in the plan.
2. **Open questions are decision rows too.** `D4 open (BL-7): <question>; the plan does <default>` replaces `Open: BL-<n> …` under Risks. The backlog note stays as the tracked record. When it is settled, its row is rewritten with the answer and who gave it, so the plan reads complete by itself.
   - `plugins/yay/skills/plan/SKILL.md` steps 1 and 4, and the Open notes step of `/yay:implement` (`plugins/yay/skills/implement/SKILL.md:20`), which already rewrites the tasks a settled note changes.
3. **Tasks say what and where, not how.** A task is its outcome, the files, the function, hook or option it changes by name, and the decision it builds (`D2`). No edit-by-edit steps, no restated code, no line-by-line instructions: `/yay:implement` reads the file before it edits. A sub-bullet is kept only for something the code can't tell the builder: a rule, an order, a trap.
   - The template's Tasks comment and step 4 of the plan skill say so.
   - `yay_plan_check` (`plugins/yay/lib/artifact.sh:185`) warns when a task with its sub-bullets runs past a word limit, on `draft` and `ready` plans only.
4. **A script checks what the plan cites.** In the path check (`plugins/yay/lib/artifact.sh:213-223`), a cited `path:line` past the end of its file is a `warn:`, and the check also reads the lines under a task. `yayh plan ready` stamps the commit the plan was checked against (`checked: <short sha>` in the front matter), acko's "verified on main 8dafe5fd". Starting a plan whose cited files changed since that commit prints which ones.

What the two parts look like after this (the task is shown without its checkbox and number):
```
## Decisions
- D1 The switch defaults to on, also for existing sites, because a missing default would silence emails (user, 2026-12-01)
- D2 The getter sits next to `should_show_edited_badge()`, because reply settings live there (developer)
- D3 open (BL-7): offer star links on products rated by criteria? The plan does: no links
**Keeps working:** stores that never saved the setting still send the email.
**Not in this plan:** store reviews (Pro) keep their per-reply checkbox.

A task:
`create_reply()` skips the email when the setting is off (D1, D2) — `src/Services/ReviewReplyService.php`, `src/Repositories/SettingsRepository.php` [size: S] [risk: 3]
  - `yayrev_store_reply_created` still fires; `yayrev_reply_notification_sent` doesn't
```

Size: M. One template section, a few sentences in two skills, the reference paragraph, two warnings and one front-matter stamp, with their tests.

Why this one: it is the only direction that makes plans shorter while adding what was missing. The words that make plans long today are edit steps the builder re-derives from the code; the words that are missing are decisions nobody can re-derive.

What would change my mind: builds that go wrong because a task was too thin (then the task cards of "Two depths" come back for M and L tasks), or a recorded case of a plan whose decisions were wrong but whose citations were right (then the reviewer on risky plans).

## Discarded
- Same, plus a fresh agent that reads every plan with a `[risk: 3]` task before `ready`: one more agent run per risky plan, Anthropic describes a reviewer for code only, and acko records its own 6 times in 60. `/yay:implement` already reviews a risk-3 task's diff before its commit. Kept as the next step if a wrong plan is recorded.
- Two depths in one file (a short top, one detail card per task below, `yayh` hands the builder one card): keeps every word and adds more, tick and check must parse cards, and wrong detail in a plan carries into the build.
- acko's folder with one file per phase: discarded in BS-11 and BS-12 for the same reason; tick, resume and check would have to work across files.
- Bring back Findings, Approach and Reuse/Callers (the plans before 28 Nov): they are code facts. In the one-click star rating plan they are 1,161 of 3,183 words, and BS-5 removed them on purpose.
- BS-12's anchors with `path:line` on every task: more words per task, and the lines go stale as earlier tasks move the file. The name of the function is kept; the line is optional.

## Risks and edge cases
- **Tasks too thin.** "What and where" can slide into "do the thing". The rule that a task must be buildable with no new decision stays (step 5 of the plan skill); every choice the builder would face has to be a D row.
- **Decisions restating the brainstorm.** A plan from a decided brainstorm copies only the decision in one row ("D1 Direction: …, BS-4"), not its reasons.
- **The word limit is a guess.** Measured so far: task lines of 428-640 characters, and 1,320 words across 8 tasks in one plan. The limit must be set from real plans in the plan for this, and stay a warning.
- **Old plans.** Plans with no Decisions section, with `Open: BL-<n>` under Risks, or with Findings and Approach must still pass `yayh plan check`. Nothing may warn about a missing section, and the new warnings never show on a plan being built or done.
- **Risk-3 tasks.** The pre-commit reviewer is briefed with "the task text and the plan's Goal" (`plugins/yay/skills/implement/SKILL.md:31`). With thinner tasks it also needs the decisions the task names.
- **Delegated tasks.** A task handed to a subagent gets the task text as its brief (`plugins/yay/reference/models.md:66-72`); the D rows it names must go with it.
- **`checked:` stamp.** The kit and the plugins work in worktrees; the commit must be one the base branch has, or the comparison at start finds nothing.
- **Evals.** The plan evals (plan-from-request, implement-roadmap-item) score plans written the current way and will need a new baseline.

## Open questions
- The word limit per task, and whether it differs for S, M and L. Leaning: one limit, set in the plan from the measured plans.
- Does the PR template's Decided section copy the plan's Decisions, or link to them? Leaning: copy the rows the user or product owner gave, link the rest.
