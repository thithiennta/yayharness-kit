# yay preview: picture the outcome before building

A change customers or merchants will see is shown as a **picture of the finished result** and discussed until the user says it matches, once per item, before its direction is fixed. A wrong reading costs one reply here; in the PR it costs the whole build. How to ask anything else is in `asking.md`.

## When it runs
At the first skill that shapes the change, once per item: `/yay:brainstorm` before its file is written, `/yay:plan` when its source has no confirmed picture, `/yay:implement` from a requirement in its plan lane. Not again when the source (or its source) has `picture: confirmed …` or a `ready` design covers the change.

**With a brief, picture only what it doesn't say** (`yayh fm get "$(yayh brief path R-<n>)" status`). A `ready` brief is the product owner's word: use the short form below, and when nothing differs say `Picture: the brief R-<n> covers it` and record `picture: skipped brief R-<n> covers it`. A `draft` brief, or none: the full picture, with what the draft leaves open as ⚠️. Anything this direction adds or changes beyond the brief is marked `→ product owner` with your leaning, and becomes a decision note (`kind=decision from=<R-n> default="<the leaning>"`) when the artifact is written; the developer's "yes" doesn't confirm it, and the brief is never edited.

**Skip it**, recording `picture: skipped <reason>`: nothing customers or merchants see changes (`nothing visible`); the tiny lane; the user says so (`user asked`; "no preview" skips only the picture, and its questions go to the one round in `asking.md`); you were told nobody will answer (`nobody to ask`). Skipped for the last two: list the assumptions it would have shown under **Decided**. A scripted run or a missing question tool doesn't skip it; don't ask whether to preview.

## The picture
Before showing it, check what it rests on against the code: each statement that names a screen, setting, label, limit, message or where a value comes from is **as said** (keep the `file:line`), **differs**, or **new**. A **differs** customers see is a `→ product owner` line with a brief, an ⚠️ without one; never fix it silently or invent a screen.

About 15–30 lines, in the words a merchant would use; no tasks or code names (`file:line` only as proof on an ⚠️ line).
```
Preview: <title> (proposed, nothing built)
Changed: <one line per change since the last picture>            (round 2 on)
Checked: <n> statements against the code, <m> differ

Merchant: <menu path to the setting>
  <the controls as they'd read, with defaults>

Shopper, <product page | cart | block checkout (classic the same, or how it differs) | My Account | email>:
  <a small text mockup: what they see, type, click, and what happens>

Free: <what Free shows or does>      Pro: <what Pro adds>
Data: <what is stored, where, and whether uninstall removes it>
Done when: <1-3 things someone can see or check>
⚠️ Assumptions: <each guess, with what it follows for now>

Other directions (brainstorm only):
  B. <name>: <one line, and why not>
```

**The short form, for a `ready` brief**, at most 15 lines, each one something the brief doesn't say:
```
Preview: <title> (proposed, nothing built)
Changed: <since the last picture>                                  (round 2 on)
Rests on: brief R-<n> (ready). As the brief says: <its steps, rules, done when>.
Checked: <n> statements against the code, <m> differ
Adds: <what a customer or merchant meets that the brief doesn't word>   (at most 4)
Data: <what is stored and where, or "nothing stored">
→ product owner: <where the code or this direction differs from the brief>. Leaning: <…>
⚠️ <a guess the picture rests on>                                        (at most 3)
Other directions: B. <name>: <why not>                                   (brainstorm only)
```

**A mockup too** when layout or placement is the question (a new screen or tab, how fields are arranged, where something sits on the storefront), in the look of `design-look.md`. The text stays the source of truth.
- **A canvas by default:** one canvas per item, from the Design artifact type (the artifacts `guide` with intent `design` names it), titled with the item's title. Its artboards go on a page named `Picture`: one per screen (and Free/Pro, block/classic when they differ), the ⚠️ assumptions as a sticky. Each round edits only the artboards that changed; comments left on it are read as replies in the loop. Give its link each round.
- **The HTML file** when there's no artifacts tool or Design type, or the user wants a local file: `.yay/designs/<id>-picture.html` (gitignored; never `<slug>.html`, which is `/yay:design`'s), self-contained, inline CSS and JS, a switch per screen, the ⚠️ assumptions on the page; `open` it when the user is present.
- On writing the artifact, `yayh fm set <file> mockup <canvas url or path>`. Later skills keep the same canvas: `/yay:design` adds its own page to it.

## Does it need a design?
The picture settles what changes and where; a design (`/yay:design`, `UX-<n>`) adds the screens' states, copy, accessibility and acceptance. A change **needs a design** when people will see something new to lay out: a new admin page, tab, modal, list table or settings section; a new element on the product page, cart, checkout, My Account, a block or an email; or a stored status with 3 or more states. It **doesn't** for backend work, a string, or one field or option in an obvious existing place. It **has one** when the source, or its source, has a `UX-<n>` (`design:`, or `yayh artifact list design` with that `from:`) or a `ready` design covers the change.
- `/yay:brainstorm`: needs one and has none → the **Next** line is `/yay:design BS-<n>`.
- `/yay:plan`: needs one and has none → suggest `/yay:design <id>` and stop, unless the user said no design (record it under `## Decisions`).
- `/yay:implement`: needs one and has none → "design first (`/yay:design <id>`) or build without one?" joins its one question round, recommending design first; nobody to ask → build, and list `no design` under **Decided**.

## The loop
Each round shows the picture in a plain turn (never an AskUserQuestion) ending with `→ Does this match what you picture? Say yes to write it, or ask or change anything.`, and waits. Until it matches, write no artifact. Round 1 is always a picture: open points go under ⚠️, not into questions first (unless two readings would be built differently: then ask that first, `asking.md`). A question is answered from the code and leaves the picture unchanged; every change shows the whole picture again with its `Changed:` lines. While the loop is open, "ok", "yes" and "go" mean it matches. "Leave it open" (brainstorm) writes it `open` with no `picture:`; "stop" writes nothing.

## After it's confirmed
The artifact gets it as `## Picture` (as last shown, without `Changed:` and Other directions) and `yayh fm set <file> picture "confirmed <YYYY-MM-DD>"`. Later skills build on it and don't ask again; a plan copies it headed `from <id>`, its Goal states the Done when and Verify proves it. Reopen it only on new evidence, or when a later skill must change something it shows: show those `Changed:` lines, ask once, update the section and date (and the canvas's `Picture` page, or the HTML file). A plan copies its source's `mockup` too. `/yay:implement` puts it in the PR's **Picture** section with the product-owner notes and the canvas link (a local HTML path means nothing to a reviewer: leave it out). The skill's report says `Picture: confirmed in <n> rounds` (or `reused from <id>`, `skipped: <reason>`), the canvas link or mockup path and each `→ product owner` note.
