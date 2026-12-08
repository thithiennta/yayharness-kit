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
checked:
editions: [{{artifact_editions}}]
created: {{today}}
---
# {{id}} {{title}}

## Goal
<!-- What changes for the user, and "done means…". -->

## Decisions
<!-- What the builder can't read in the code, one line each: - D1 <what was decided>, because <why> (<who>, <date or source>). Who is the user, a brief (R-<n>), a brainstorm (BS-<n>) or "developer" for a choice made while planning. A brainstorm's direction is one row, without its reasons. An open question: - D2 open (BL-<n>): <question>; the plan does <default>. Then, each left out when empty: **Keeps working:** (old data, options, editions and behaviour the change must not break) and **Not in this plan:** (what a reader might expect and won't get). Delete the section when there is nothing to record. -->

## Picture
<!-- The confirmed picture of the outcome (reference/preview.md): copied from the source, headed "from <id>", or the one this plan confirmed. Delete the section when the preview was skipped. -->

## Tasks
<!-- In build order. Each says what changes and where, not how: the outcome, the files it touches (new ones "(new)"), the function, hook or option it changes by name, and the decision it builds (D1). No edit steps and no restated code: the builder reads the file. A line under a task only for what the code can't tell the builder (a rule, an order, a trap). Tags: [size: S|M|L], [after: T<n>] when it needs a task that isn't the one before, [risk: 3] when it's hard to undo (stores or deletes data, runs in the background, emails customers, touches money, personal data or permissions) or [risk: 1] for copy or docs, and [tier: veryfast] or [tier: deep] when clearly mechanical or hard. -->
- [ ] T1 <what> — `path/to/file.php` [size: S]

## Verify
<!-- The acceptance criteria. A command check: - `<command>` → exit 0 | <text the output contains> (yayh verify runs it). A check a test proves ends with its layer: (unit), (integration), (js) or (e2e). Otherwise the UI path and the result that means it passed. -->
-

## Risks
<!-- What could break, for whom, and how to roll back. -->
