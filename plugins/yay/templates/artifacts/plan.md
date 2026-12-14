---
id: {{id}}
title: {{title}}
status: draft
from: {{from}}
roadmap: {{roadmap}}
design:
picture:
mockup:
type: {{ptype}}
branch:
pr:
editions: [{{artifact_editions}}]
created: {{today}}
---
# {{id}} {{title}}

## Goal
<!-- What changes for the user, and "done means…". -->

## Decisions
<!-- Only what the builder can't read in the code: each choice, why, and who made it (the user, a brief R-<n>, a brainstorm BS-<n>, or "developer"). An open question: its BL-<n> note and the default the plan follows. Then, when they apply, **Keeps working:** (data, options, editions and behaviour that must not break) and **Not in this plan:**. Delete the section when there is nothing to record. -->

## Picture
<!-- The confirmed picture of the outcome (reference/preview.md): copied from the source, headed "from <id>", or the one this plan confirmed. Delete the section when the preview was skipped. -->

## Tasks
<!-- In build order, one working commit each. Each says what changes and where, not how: the files it touches (new ones "(new)") and the function, hook or option it changes. Tags: [size: S|M|L], and [after: T<n>] when it needs a task that isn't the one before. -->
- [ ] T1 <what> — `path/to/file.php` [size: S]

## Verify
<!-- The acceptance criteria. A command check: - `<command>` → exit 0 | <text the output contains> (yayh verify runs it). A check a test proves ends with its layer: (unit), (integration), (js) or (e2e). Otherwise the UI path and the result that means it passed. -->
-

## Risks
<!-- What could break, for whom, and how to roll back. -->
