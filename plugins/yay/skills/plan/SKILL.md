---
name: plan
description: Write or review a Yay plugin implementation plan. Use when the user says "plan this", "write a plan", "break this down", "review the plan", before any non-trivial change, or when /yay:fix escalates. Turns a decided brainstorm, roadmap item, bug or request into docs/plans/ P-<n>: ordered tasks naming their files, sizes and dependencies, and Verify checks. --check reviews one.
argument-hint: "<topic|BS-<n>|R-<n>|B-<n>|UX-<n>|P-<n>> [--check] [--split]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(open *), Read, Grep, Glob, Write, Edit, AskUserQuestion, Artifact
---

# /yay:plan

Arguments: `$ARGUMENTS`

Turn a chosen direction into work someone can build without deciding anything new: what, where, in what order, and how we know it's done. Writes only the plan file (new, or `P-<n>` not yet `in-progress`), no code. `--split`: a plan too big for one PR, or covering unrelated areas, becomes one plan per shippable slice. Commit the plan only when the user asks, on a non-base branch.

1. **Context.** `yayh artifact context <id>`.
   - A brainstorm not `decided`: settle its direction first, through the preview loop when it runs (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`), else one question with its Direction recommended (`asking.md`); then `yayh artifact decide <BS-n> "<name>"`.
   - A bug not `root-caused`: suggest `/yay:debug` and stop. An item or request with two or more really different ways to build it: suggest `/yay:brainstorm <id>` and stop. A design `UX-<n>`: plan from its source and set `design: UX-<n>`. A change that needs a design and has none (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`, Does it need a design?): suggest `/yay:design <id>` and stop, unless the user said no design.
   - A confirmed picture, a `ready` design or a brief is settled: the Goal states its Done when, Verify proves each check, and nothing in it is decided again.
   - Open notes (`yayh backlog open --for=<id>`): settle what the code answers, take fitting deferred work as tasks (`yayh backlog settle BL-<n> decided "…" | planned P-<n>`), plan the default for the rest.
2. **Read the code the tasks will touch**, and the helpers the work should call (`yayh code find <verb> <noun>`, `docs/knowledge/helpers.md`). When `docs/knowledge/e2e.md` exists, its **Flows** table names the spec of each flow the change touches: a spec the change makes wrong gets a task, and Verify runs the flow's spec (`(e2e)`).
3. **Picture** (`preview.md`): no confirmed picture and the preview runs: run its loop now. A confirmed picture the plan must change: show only those `Changed:` lines and ask once.
4. **Write it.** `yayh artifact new plan "<title>" from=<id> roadmap=<R-n or empty> type=<feat|fix|refactor|chore|perf>`, then fill it as the template's comments say. Tasks in build order (data, server, UI, docs); a knowledge doc the change makes wrong gets a task. Verify proves the Goal for every edition touched, at the cheapest test layer per real risk (`${CLAUDE_PLUGIN_ROOT}/reference/testing.md`; `(e2e)` only when `commands.e2e` is set). The picture goes in `## Picture` with `yayh fm set <plan> picture "<confirmed <date> | skipped <reason>>"`, and its source's `mockup` (`yayh fm set <plan> mockup <url or path>`). A decision that can wait becomes a `kind=decision` note with the default the plan follows.
5. **Ready.** Check it against uninstall, i18n, capabilities, nonces and escaping, HPOS, block checkout, Free without Pro, and upgrades. `yayh plan ready <P-n>`: fix every error; keep a warning only on purpose, and say why.
6. **Report.** The file, the picture line, the decisions and who made each, the tasks with sizes, the data changes in plain words (each option, meta key, table or column added, changed or removed, its default, what happens on upgrade and uninstall, or "Data changes: none"), the test-layer checks, open notes, and the **Next** line (`${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`), usually `/yay:implement P-<n>`.

**`--check P-<n>`:** `yayh plan check`, then review it against the code now: do the files exist, can each task be built without a new decision, does Verify prove the Goal? Report blockers and suggestions apart, and offer fixes.
