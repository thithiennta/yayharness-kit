---
id: BS-10
title: Preview the outcome once, before the direction is fixed
status: decided
from:
decision: One picture per item (the outcome as people see it), confirmed in a plain turn, saved in the artifact and reused downstream; terminal mockup always, HTML mockup when layout is the question
created: 2026-12-05
---
# BS-10 Preview the outcome once, before the direction is fixed

## Problem
The user compared yay with AgentKit (`/Users/shrief/Documents/acko/platform/.claude/skills`, read 2026-12-05) and asked to bring back a preview loop, designed from scratch rather than restored.

What we had: the P-6 loop (#58–#66, removed by P-8 #70) previewed a summary of the **draft document** (tasks, tests, data), in both `/yay:brainstorm` and `/yay:plan`, every time.

What AgentKit does (`ak-advise/SKILL.md` steps 3–4, `ak-brainstorm/references/interview-mode.md`, `ak-plan/references/validate-workflow.md`):
- looks first and never asks what the code or earlier answers settle; a claim that fails the check becomes a question with the fix recommended;
- asks what the user expects to see, and what would make them say "that's not what I meant";
- shows the **finished outcome** (diagram, walkthrough, before/after), labelled as proposed, assumptions visible;
- one confirmation, "does this match what you picture?", loops on "no";
- once confirmed it is settled and reused; reopened only by contradicting evidence;
- nobody to ask: reversible choices take defaults as assumptions, destructive ones stop.

The user's answers on 2026-12-05:
1. A **plain turn** where they can talk freely, not an AskUserQuestion.
2. The confirmed picture is kept **both** as a `## Picture` section and as `picture:` in the front-matter.
3. **Both** media in the first version: a terminal mockup and an HTML mockup.

Constraints that bind: P-9's split (brainstorm diverges, plan = Goal/Tasks/Verify/Risks only), lean options (no `--yes`; skipping is said in words), at most one question round per run (`reference/asking.md`), automatic fallbacks kept (#141 lesson: a run must not stall when nobody answers).

## Direction
**One picture per item, early, carried forward.** (M)

- **Where:** the first skill that shapes the change: `/yay:brainstorm`, else `/yay:plan`, else the plan lane inside `/yay:implement`. A `ready` design (`UX-<n>`) already is a confirmed picture.
- **What:** the change as merchants, shoppers and devs will meet it: the screens or flow (text mockup), what Free shows, block and classic checkout, the data in one line, **Done when**, and ⚠️ assumptions. Not tasks.
- **Medium:** the terminal mockup always; an HTML mockup too (self-contained, `.yay/designs/<slug>.html`, opened) when layout or placement is the question.
- **Check before showing:** every screen, hook, setting and field in the picture exists in the code or is something this change adds; what fails becomes an ⚠️ assumption, never a silent fix.
- **The loop:** a plain turn ending with "Does this match what you picture?". Questions get answers (with `file:line`); changes re-show the picture with `Changed:` lines; "yes" writes the artifact with `## Picture` and `picture: confirmed <date>`. Nothing is written before that. In `/yay:brainstorm` the other directions sit under the picture, one line each, so the pick happens inside the loop and the separate pick question goes.
- **Reuse:** later skills read the confirmed picture from the source and don't preview again, unless they change something it shows: then they show only the change.
- **Skip:** nothing customer-visible (refactor, perf, tiny lane), "just write it" / "don't ask", an already confirmed picture, nobody to ask (`asking.md`): assumptions go under **Decided**, `picture: skipped <reason>`.

Why: catching a wrong reading is cheapest before the direction is fixed, and a picture is faster to correct than questions are to answer. One preview per item, not two, keeps the extra turns low.

What would change my mind: if items routinely need the picture re-confirmed at plan time (the brainstorm picture too vague to plan from), move the preview to plan only.

## Discarded
- Restore the P-6 loop as it was: it previews the document, twice per item; the user asked for a fresh design.
- AgentKit's unbounded one-question-at-a-time interview: too many turns; the picture replaces most of those questions.
- AskUserQuestion with the mockup in its preview pane: the user wants to talk freely (answer 1).
- A separate `/yay:advise` skill: the picture belongs where the direction is shaped.
- Terminal only first, HTML later: the user wants both now (answer 3).

## Risks and edge cases
- An unattended run waits forever on a preview: the skip rules must follow `asking.md` "Nobody to ask", and `/yay:implement` keeps its one-round limit.
- Old BS/P files have no `picture:`; checks must treat it as optional.
- A picture that is too vague to plan from defeats reuse; the format must name screens, Free/Pro, checkout types and Done when.
- HTML mockups are gitignored and local; the `## Picture` text stays the source of truth.

## Open questions
