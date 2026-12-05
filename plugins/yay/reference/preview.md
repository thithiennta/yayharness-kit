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
