# yay preview: picture the outcome before building

A change customers or merchants will see is shown as a **picture of the finished result** and discussed until the user says it matches, once per item, before its direction is fixed. A wrong reading costs one reply here; in the PR it costs the whole build. `/yay:brainstorm`, `/yay:plan` and `/yay:implement` (from a requirement) run it; each names its own step. How to ask anything else is in `asking.md`.

## When it runs
**At the first skill that shapes the change**, and only once for the item:
- `/yay:brainstorm`, before its file is written;
- `/yay:plan`, when its source has no confirmed picture;
- `/yay:implement` from a requirement, in its plan lane (`implement-unplanned.md`).

**Already done, don't run it again:** the source (or its source) has `picture: confirmed …`, or a `ready` design `UX-<n>` covers the change: its screens are the picture.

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
Changed: <one line per change since the last picture>            (round 2 on)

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
