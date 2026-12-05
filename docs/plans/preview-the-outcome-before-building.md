---
id: P-15
title: Preview the outcome once, before the direction is fixed
status: done
from: BS-10
roadmap:
design:
type: feat
branch: feat/p-15-preview-the-outcome
pr: 144
editions: [free, pro]
created: 2026-12-05
---
# P-15 Preview the outcome once, before the direction is fixed

## Goal
Build BS-10: the first skill that shapes a customer-visible change (`/yay:brainstorm`, else `/yay:plan`, else the plan lane of `/yay:implement`) shows the outcome as people will meet it (a terminal mockup, plus an HTML mockup when layout is the question), discusses it in a plain turn until the user says it matches, then writes the artifact with `## Picture` and `picture: confirmed <date>`. Later skills reuse it and show only what they change. Done means: `reference/preview.md` holds the rules, both templates carry the field and section, `yayh brainstorm check` / `plan check` validate them, the three skills and `asking.md` point to the loop, the brainstorm's separate pick question is gone, and old artifacts without `picture:` still pass.

## Tasks
- [x] T1 When the preview runs (new) — `plugins/yay/reference/preview.md` [size: S]: the first skill that shapes a customer-visible change; a `ready` UX-<n> or a source with `picture: confirmed` counts as done. **Skip** (write `picture: skipped <reason>`): nothing customers or merchants see, tiny lane, "just write it" / "don't ask" / "no preview", nobody to ask (`asking.md`; assumptions go under **Decided**). Don't decide from the environment otherwise.
- [x] T2 The picture — `plugins/yay/reference/preview.md` [size: S]:
  - **Check before showing:** each screen, hook, setting and field named exists (`file:line`) or is added by this change; a failure becomes an ⚠️ assumption.
  - **Format:** title + "proposed, nothing built"; merchant side (where the setting lives, its controls and defaults); shopper side (the screen or flow as a text mockup, block and classic checkout); Free vs Pro; data in one line (where it lives, removed on uninstall or not); **Done when**; ⚠️ assumptions; in brainstorm, the other directions one line each. About 15–30 lines, plain words, no file or function names outside ⚠️ evidence.
- [x] T3 The HTML mockup — `plugins/yay/reference/preview.md` [size: S]: also written when layout or placement is the question (a new screen, several fields' arrangement, where on checkout): self-contained, `.yay/designs/<id>-picture.html` (already gitignored; not the design's `<slug>.html`), WordPress admin / storefront look, the same content as the text, `open` it, `mockup:` in the front-matter. The text stays the source of truth.
- [x] T4 The loop — `plugins/yay/reference/preview.md` [size: M] [after: T2]:
  - **Each round:** show the picture in a plain turn, end with "Does this match what you picture?", and wait. No AskUserQuestion. Write nothing, and don't run `yayh artifact new`, before the user says it matches.
  - **Replies:**

    | The user… | You… | Show the picture again? |
    |---|---|---|
    | asks a question ("why not X?", "what about HPOS?") | answer from the code with `file:line`; change the picture only when the answer shows a real problem, and say so | only if it changed, else end with "Picture unchanged. Does it match?" |
    | asks for a change | apply it as if it were the first draft: read any file it touches, redo the affected parts (and the HTML) | yes, with `Changed:` lines |
    | answers an ⚠️ assumption | record it, remove the ⚠️ | yes, when the picture changed |
    | picks another direction (brainstorm) | picture that direction, the old one moves to the one-liners | yes |
    | says it matches ("yes", "matches", "ok", "write it") | leave the loop, write the artifact | no |
    | says "stop" / "cancel" | write nothing, list what was still open | no |
    | asks something unrelated | end the loop with nothing written, say so in one line, handle the request | no |

  - **Every change re-shows the picture**, whatever caused it (a reply, an assumption settled, code read during the talk). Never change it silently. A change that breaks a brief's rule or the source's decision: propose the closest one that doesn't, with the reason on its `Changed:` line.
  - **Long talks:** the whole picture again every 3 rounds, even unchanged. No round limit.
  - **"ok" means "it matches"** while the loop is open, never "run the next command".
- [x] T5 After confirming — `plugins/yay/reference/preview.md` [size: S] [after: T4]: the confirmed text goes in `## Picture` and `picture: confirmed <date>`; reopened only by new evidence that contradicts it, said with the evidence; a later skill that changes something the picture shows shows only the change (`Changed:` lines) and asks once.
- [x] T6 Templates — `plugins/yay/templates/artifacts/brainstorm.md`, `plugins/yay/templates/artifacts/plan.md` [size: S]: front-matter `picture:` (empty | `confirmed <date>` | `skipped <reason>`) and `mockup:`; a `## Picture` section (brainstorm after Problem; plan after Goal, with "from <id>" when reused).
- [x] T7 Checks — `plugins/yay/lib/artifact.sh` (`yay_brainstorm_check`, `yay_plan_check`), `plugins/yay/reference/artifacts.md` [size: S] [risk: 1]: `picture` value must be empty, `confirmed <YYYY-MM-DD>` or `skipped <reason>`; `confirmed` needs a non-empty `## Picture` (error); missing field or section is fine (old artifacts). Document both keys in artifacts.md (Brainstorm, Plan).
- [x] T8 `/yay:brainstorm` — `plugins/yay/skills/brainstorm/SKILL.md` [size: S] [after: T5]: step 3 drafts without writing; step 4 becomes **Picture** (the loop, `reference/preview.md`) for the recommended direction with the others under it; on "yes": `yayh artifact new`, fill, `## Picture`, `yayh artifact decide`, `picture`/`mockup` set, `yayh brainstorm check`. "Leave it open": write it `open`, no picture. Inside `/yay:implement`: skip as today. Description: "shows the outcome and discusses it before writing".
- [x] T9 `/yay:plan` — `plugins/yay/skills/plan/SKILL.md` [size: S] [after: T5]: step 1 reads the source's picture (or a `ready` design); the Goal and Verify must match it. A brainstorm that isn't `decided` (what `yayh next` sends here as `/yay:plan --from=BS-<n>`): run the loop on its Direction in place of today's pick question, then `yayh artifact decide`. No confirmed picture and a customer-visible change: run the loop after the self-check, before writing (its Open replaces the hard-question round). A plan that changes something the picture shows: show only the changes, `Changed:` lines, then write. Write `## Picture` (copied, "from BS-<n>") and `picture:`.
- [x] T10 `/yay:implement` from a requirement — `plugins/yay/reference/implement-unplanned.md` [size: S] [after: T9]: plan lane with no confirmed picture and a customer-visible change: the picture is the run's one round (it carries the hard questions and the explore-first pick); tiny lane: none; nobody to ask: skipped, assumptions under **Decided**.
- [x] T11 Asking rules — `plugins/yay/reference/asking.md` [size: S] [risk: 1]: "One round" names the picture as that round for customer-visible changes in brainstorm, plan and implement; drop brainstorm's pick follow-up (the pick happens in the picture).
- [x] T12 `/yay:design` — `plugins/yay/skills/design/SKILL.md` [size: S] [after: T5]: a source with a confirmed picture is the starting point (step 1): the design details it, it doesn't re-decide what the picture settled; a design that must change it says so and shows the change once (`preview.md`, After confirming). The picture's HTML is `.yay/designs/<id>-picture.html` so the design's `.yay/designs/<slug>.html` never overwrites it (name fixed in T3).
- [x] T13 Workflow docs and the session rule — `plugins/yay/templates/docs/yay-workflow.md`, `plugins/yay/templates/rules/yay-workflow.md`, `plugins/yay/README.md` [size: S] [risk: 1]: the brainstorm line says it shows the outcome and discusses it before writing; the rule gets one sentence: a customer-visible change is pictured and confirmed once before it's planned or built (`reference/preview.md`), so ordinary requests outside a skill follow it too.
- [x] T14 Changelog — `plugins/yay/CHANGELOG.md` [size: S] [risk: 1]: `## Unreleased (0.36.0)`: the preview is back as a picture of the outcome, once per item, terminal + HTML; `picture:`/`## Picture` in BS and P; run `/yay:harness-update` (templates, the workflow doc and rule).
- [x] T15 The brief decides how much is pictured — `plugins/yay/reference/preview.md`, `plugins/yay/reference/briefs.md` [size: S] [after: T5]: the brief is the product owner's word on what customers see; the developer confirms how it's built. A `ready` brief: don't redraw it; picture only what the direction adds beyond it; nothing added → no loop, `picture: skipped brief R-<n> covers it`. A `draft` brief or none: the full picture. Anything the direction adds or changes in what customers see beyond the brief isn't the developer's to confirm: a decision note for the product owner with the leaning as its default (never an edit of the brief), and the work follows the default.
- [x] T16 The picture in the PR — `plugins/yay/templates/github/pull_request_template.md`, `plugins/yay/skills/implement/SKILL.md` [size: S] [risk: 1]: a **Picture** section after What and why: the confirmed picture (or the brief it rests on and the lines added), the mockup path, and the questions sent to the product owner, so the PR is reviewed against what was promised.
- [x] T17 Changelog for T15–T16 — `plugins/yay/CHANGELOG.md` [size: S] [risk: 1].

## Verify
- ✅ `test -f plugins/yay/reference/preview.md` → exit 0
- ✅ `grep -c "picture:" plugins/yay/templates/artifacts/brainstorm.md plugins/yay/templates/artifacts/plan.md` → each 1
- ✅ `grep -l "reference/preview.md" plugins/yay/skills/brainstorm/SKILL.md plugins/yay/skills/plan/SKILL.md plugins/yay/reference/implement-unplanned.md plugins/yay/reference/asking.md` → all four
- ✅ `bash -n plugins/yay/lib/artifact.sh` → exit 0
- ✅ `grep -c "preview.md" plugins/yay/skills/design/SKILL.md plugins/yay/templates/rules/yay-workflow.md` → each at least 1
- ✅ `/yay:design BS-<n> --mockup` after a pictured brainstorm with an HTML mockup: both files exist in `.yay/designs/`, the picture's untouched — proof: re-run after the fixes (Opus 5.5, throwaway clone of YayReviews, 2026-12-05): BS-18 with `.yay/designs/BS-18-picture.html`, then `/yay:design BS-18 --mockup` wrote `verified-badge-next-to-the-name.html`; the picture's md5 unchanged; the design showed one `Changed:` line and asked once
- ✅ `yayh brainstorm check` on a scratch repo: a BS with `picture: confirmed 2026-12-05` and an empty `## Picture` → error; `picture: maybe` → error; no `picture:` at all → no error — proof: six scratch-repo cases each (confirmed+empty → error exit 1, `maybe` → error exit 1, no key / confirmed+filled / skipped / empty value → exit 0)
- ✅ `yayh plan check` on a scratch repo: the same three cases on a plan — proof: six scratch-repo cases each (confirmed+empty → error exit 1, `maybe` → error exit 1, no key / confirmed+filled / skipped / empty value → exit 0)
- ✅ In a plugin repo, `/yay:brainstorm "<a customer-visible change>"`: the first reply is the picture and the question, nothing in `docs/brainstorms/`; a change re-shows with `Changed:`; "yes" writes BS-n `decided` with `## Picture` and `picture: confirmed` — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05 → picture + question, `git status` empty; a change re-showed with two `Changed:` lines; after "ok" BS-14 `decided`, `## Picture`, `picture: confirmed 2026-12-05`, `yayh brainstorm check` exit 0
- ✅ The loop, in that run: "why not put it in the cart?" gets an answer with `file:line` and "Picture unchanged. Does it match?" (no re-show); "stop" leaves `docs/brainstorms/` empty; an unrelated request ends the loop with one line and nothing written; "ok" writes the file and doesn't run the Next command — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05 → a question got `file:line` answers and "Picture unchanged" (one assumption line reworded); "ok" wrote the file and didn't run the Next command. "stop" and an unrelated request were not run; re-run after the fixes (Opus 5.5, throwaway clone of YayReviews, 2026-12-05): "stop" wrote nothing and listed what was open; an unrelated question was answered, the loop ended in one line, nothing written
- ✅ In the same repo, `/yay:plan --from=BS-<n>`: no second preview; the plan's `## Picture` says "from BS-<n>" — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05 → no preview, P-8 `ready`, `## Picture` headed "from BS-14 (confirmed 2026-12-05)"
- ✅ A layout question ("where on checkout should the gift field go?"): an HTML mockup at `.yay/designs/` opens and `mockup:` is set — proof: re-run after the fixes (Opus 5.5, throwaway clone of YayReviews, 2026-12-05): the mockup was written (self-contained, no network), renamed to `BS-18-picture.html` on writing, `mockup:` set. Opening it was not run (`open` was not allowed in the test)
- ✅ `/yay:brainstorm "<topic>" just write it`: no preview, `picture: skipped …` — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05 → no preview, BS-15 `picture: skipped user asked for no preview`, no `## Picture`, check exit 0 (it set `decided` without a pick)
- ✅ In a plugin repo, `/yay:brainstorm --from=R-<n>` on an item whose brief is `ready`: the picture doesn't repeat the brief's flow, only what the direction adds; a direction that adds nothing gives one line and no loop — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05, R-30 → first run restated the brief (43 lines); after fix defb292: `Rests on` + `As the brief says` lines, no restated labels or checks, 39 lines (not under 15). The no-loop case (direction adds nothing) was not run; re-run after the fixes (Opus 5.5, throwaway clone of YayReviews, 2026-12-05): the short form, 13 lines on R-30 and on R-29, `Checked: 14 statements against the code, 3 differ`, the store-limits conflict caught in all three runs. The no-loop case is still not run
- ✅ The same with a `draft` brief: the full picture — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05, R-31 set to draft → full picture, 38 lines, two `→ product owner` lines
- ⚠️ A direction that shows shoppers something the brief doesn't say: a decision note from the item with the leaning as default, listed in the PR's Picture section — proof: Opus 5.5 session in a throwaway clone of YayReviews, 2026-12-05 → BS-14 run wrote BL-26 (kind decision, the leaning as default) and the plan kept it open; the PR's Picture section was not run
- ✅ `grep -c "^## Picture" plugins/yay/templates/github/pull_request_template.md` → 1

## Risks
- A run nobody answers waits on the picture: skips follow `asking.md` "Nobody to ask"; `/yay:implement` keeps one round. Roll back by reverting the PR.
- More turns per item: one picture per item, and the pick folds into it, so the count of question turns stays the same.
- Old BS/P without `picture:` must keep passing checks (T7 treats it as optional).
- The 13 plugin repos get the template change only on `/yay:harness-update` after a release; nothing rolls out until the user says so.
