# yay preview: picture the outcome before building

A change customers or merchants will see is shown as a **picture of the finished result** and discussed until the user says it matches, once per item, before its direction is fixed. A wrong reading costs one reply here; in the PR it costs the whole build. `/yay:brainstorm`, `/yay:plan` and `/yay:implement` (from a requirement) run it; each names its own step. How to ask anything else is in `asking.md`.

## When it runs
**At the first skill that shapes the change**, and only once for the item:
- `/yay:brainstorm`, before its file is written;
- `/yay:plan`, when its source has no confirmed picture;
- `/yay:implement` from a requirement, in its plan lane (`implement-unplanned.md`).

**Already done, don't run it again:** the source (or its source) has `picture: confirmed …`, or a `ready` design `UX-<n>` covers the change: its screens are the picture.

**With a brief, picture only what it doesn't say.** The brief is the product owner's word on what customers get: its What the user sees, Rules, Out of scope and Done when are decided, and the developer isn't asked to confirm them again. The developer confirms how it's built. Read the brief's status (`yayh fm get "$(yayh brief path R-<n>)" status`):
- **`ready`:** don't redraw the brief. The picture opens with `Rests on: brief R-<n> (ready)`, then one line `As the brief says: <its steps by number, e.g. steps 1-6, rules, done when>`, and after that only lines for what this direction **adds or does differently**: where the setting lives when the brief doesn't say, the Data line, what Free and Pro do in this direction, the ⚠️ assumptions, the `→ product owner` lines, the Other directions. No mockup of a screen, label, message or flow the brief already words, and no Done when that repeats the brief's checks: a line that restates the brief is a line to delete. It's usually under 15 lines. **Nothing added** (one obvious way, and the brief covers everything a customer sees): no loop; say `Picture: the brief R-<n> covers it` in one line and record `picture: skipped brief R-<n> covers it`.
- **`draft`, or no brief:** the full picture. Nobody has signed off on what customers see, so the draft brief is evidence, not a decision: use its words and mark what it leaves open as ⚠️.
- **What the direction adds or changes in what customers see, beyond the brief** (a new screen or step, a different label or default, something Free loses, a rule the brief doesn't have) isn't the developer's to confirm. Show it in the picture marked `→ product owner`, with your leaning, and on writing the artifact make it a decision note: `yayh artifact new backlog "<question>" kind=decision from=<R-n> default="<the leaning the work follows>"`. The work goes on with the default; never edit the brief (`reference/briefs.md`). The developer saying "yes" confirms the rest, not these. Until the artifact is written the note doesn't exist: the picture says "will go to the product owner", never "logged".

**Skip it**, and record `picture: skipped <reason>` in the artifact you write:
- nothing customers or merchants see changes (a refactor, performance, tests, internal data with no screen) → `skipped nothing visible`;
- the tiny lane (no artifact, nothing to record);
- the user says so in words: "just write it", "no preview", "don't ask", "use your judgment" → `skipped user asked`;
- nobody to ask (`asking.md`, **Nobody to ask**) → `skipped nobody to ask`.

Skipped for the last two: build the picture anyway, in your head, and list each ⚠️ assumption it would have shown under **Decided**, with its proof.

**Don't decide from the environment.** A sandbox, a missing terminal or a tool that isn't allowed doesn't mean nobody will answer; only the list above skips the preview. Don't ask whether to preview.

## The picture
**Check it before you show it.** Every screen, tab, hook, setting, email and field the picture names either exists in the code (you opened it: keep the `file:line`) or is something this change adds. One you couldn't confirm stays in the picture as an ⚠️ assumption; never fix it silently and never invent a screen.

**Show the result, not the work.** About 15–30 lines in your reply, in the words a merchant or the team would use ("the Gift message setting", "the cart page"). No tasks, no file, class, function or test names; `file:line` only as proof on an ⚠️ line or in an answer. Leave out a line that doesn't apply.

```
Preview: <title> (proposed, nothing built)
Changed: <one line per change since the last picture>            (round 2 on; never in round 1)

Merchant: <menu path to the setting>
  <the controls as they'd read, with defaults: [x] Enable …   Max length [200]>

Shopper, <where: product page | cart | block checkout (classic the same, or how it differs) | My Account | email>:
  <the screen or the flow as a small text mockup: what they see, type, click, and what happens>

Free: <what Free shows or does>      Pro: <what Pro adds>
Data: <what is stored, where (option, order meta, table), and whether uninstall removes it>
Done when: <1-3 things someone can see or check to call it finished>
⚠️ Assumptions: <each guess the picture rests on, with what it follows for now>

Other directions (brainstorm only):
  B. <name>: <one line, and why not>
  C. …
```

- **Done when** is observable: a screen shows it, an email carries it, a number matches. "Works better" isn't one.
- **Data** is the one technical line: developers need to see where it lives before it's built. Exact keys, shapes and upgrades belong in the plan.
- A flow with several steps (a return, a refund, a subscription change) reads better as numbered steps than as one screen.
- An attached screenshot or an existing screen the change copies: say which, in one line under the mockup.

## The HTML mockup
The text picture is always shown. **Also** write an HTML mockup when layout or placement is the question: a new screen or tab, how several fields are arranged, where something sits on the product page, cart or checkout.

- One self-contained file, `.yay/designs/<id>-picture.html` (gitignored; `<id>` is the artifact's id, or a short slug before it has one, renamed on writing). Never `<slug>.html`: that name is `/yay:design`'s mockup.
- Inline CSS and JS only, no network. The wp-admin look for merchant screens, a plain storefront look for shopper screens, the plugin's real labels. One view per screen the picture shows, with a switch between them (and between Free and Pro, block and classic, when they differ). The ⚠️ assumptions are listed on the page.
- It shows what the text shows, nothing more. The text stays the source of truth: when they differ, fix the HTML.
- `open` it when the user is present, and give its path under the picture. Each change to the picture refreshes it.
- On writing the artifact: `yayh fm set <file> mockup .yay/designs/<id>-picture.html`.

## The loop
**Each round:** show the picture in your reply, end the turn with `→ Does this match what you picture? Say yes to write it, or ask or change anything.`, and wait. It's a plain turn, never an AskUserQuestion: the user talks freely. Until they say it matches, write no artifact and don't run `yayh artifact new`; the HTML mockup is the only file.

**Round 1 is always a picture, never questions first.** A thin request or a surprise in the code (a missing field, a bug in the way): draw the most likely version and put each open point under ⚠️ Assumptions with what the picture follows for now. The skill's hard questions go there too; they aren't asked apart. The one exception is `asking.md`'s first rule: two readings that would be built differently and no way to tell which. Then ask that one question first.

| The user… | You… | Show the picture again? |
|---|---|---|
| asks a question ("why not X?", "what about HPOS?") | answer it from the code, with `file:line`. Change the picture only when the answer shows a real problem, and say that it does. | Only if it changed. Otherwise end with `Picture unchanged. Does it match?` |
| asks for a change | apply it the way you'd have drawn it the first time: open any file it touches that you haven't read, redo every line it affects, refresh the HTML | Yes, with `Changed:` lines |
| answers an ⚠️ assumption | record the answer and take the ⚠️ off | Yes, when a line of the picture changed |
| picks another direction (brainstorm) | draw that direction; the old one moves to Other directions with why not | Yes |
| says it matches ("yes", "matches", "ok", "looks good", "write it") | leave the loop and write the artifact (**After it's confirmed**) | No |
| says "leave it open" (brainstorm) | write the brainstorm `open` with no `picture:` value; the next skill on it runs the loop | No |
| says "stop" or "cancel" | write nothing; list what was still open | No |
| asks for something unrelated | end the loop with nothing written, say so in one line, then handle the request | No |

- **Every change shows the picture again**, whatever caused it: a request, an answer that exposed a problem, an assumption settled, code read during the talk. Never change it silently.
- **A change that breaks a rule** (the brief's rules or out of scope, the source's decision, a hard rule of the repo): propose the closest change that doesn't, and give the reason on its `Changed:` line.
- **Long talks:** show the whole current picture every 3 rounds even when nothing changed, so the latest one is always on screen. There's no limit on rounds; accepting in round 1 costs one reply.
- **While the loop is open, "ok", "yes" and "go" mean "it matches"**, never "run the Next command".

## After it's confirmed
- **Save it.** The artifact gets the confirmed picture as its `## Picture` section (the text as last shown, without `Changed:` and Other directions, the ⚠️ lines that remain kept as assumptions) and `yayh fm set <file> picture "confirmed <YYYY-MM-DD>"`. Answers given in the loop are recorded once, in the section they settle (`asking.md`).
- **It's settled.** Later skills build on it and don't ask again. A plan made from it copies the section, headed `from <BS-n>`; its Goal states the picture's Done when and its Verify proves it.
- **Reopen it only on new evidence** that contradicts it (the code can't do what it shows, a brief changed): say which evidence, show the changed lines once as `Changed:`, and ask the same question.
- **A later skill that must change something it shows** (a plan that moves a setting, a design that changes a screen): show only those `Changed:` lines, ask once, then update `## Picture` and the date. What the picture doesn't show (tasks, file names, tests) never needs it.
- **Carry it to the PR.** `/yay:implement` puts the confirmed picture in the PR's **Picture** section, with the questions sent to the product owner, so the reviewer and the product owner check the build against what was promised.
- **Report it.** One line in the skill's report: `Picture: confirmed in <n> rounds` (or `reused from <id>`, or `skipped: <reason>`), with the mockup path if there is one and each `→ product owner` note (`BL-<n>`, its default).
