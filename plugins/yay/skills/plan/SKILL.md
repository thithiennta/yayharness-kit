---
name: plan
description: Write or review a Yay plugin implementation plan. Use when the user says "plan this", "write a plan", "break this down", "review the plan", before any non-trivial change, or when /yay:fix escalates. Turns a decided brainstorm, roadmap item, bug or request into docs/plans/ P-<n>: ordered tasks naming their files, sizes and dependencies, and Verify checks. --check reviews one.
argument-hint: "<topic|BS-<n>|R-<n>|B-<n>|UX-<n>|P-<n>> [--check] [--split]"
allowed-tools: Bash(yayh *), Bash(git *), Bash(open *), Read, Grep, Glob, Write, Edit, AskUserQuestion
---

# /yay:plan

Arguments: `$ARGUMENTS`

Converge: turn a chosen direction into work someone can build without deciding anything new: what, where, in what order, and how we know it's done. Writes only the plan file (new, or `P-<n>` not yet `in-progress`), no code. `--split`: a plan too big to review as one PR, or covering unrelated areas, becomes one plan per shippable slice. The branch type for `/yay:implement` is `feat`, `fix` for bugs, or `refactor`/`chore`/`perf` when the work plainly is one. Commit the plan only when the user asks, on a non-base branch.

1. **Context.** `yayh artifact context <id>`, then decide what you're building:
   - **Brainstorm** not `decided`: when the preview runs (`${CLAUDE_PLUGIN_ROOT}/reference/preview.md`, When it runs), run its loop on the brainstorm's Direction with the others as Other directions, then `yayh artifact decide <BS-n> "<name>"` and save the picture in the brainstorm. When it doesn't: one AskUserQuestion with its Direction first "(Recommended)" and the brainstorm's proof for it and against the others (`asking.md`), then decide. Told not to ask (`asking.md`): plan its Direction and say so.
   - **Picture.** A source with `picture: confirmed` (or a `ready` design) is settled: the Goal states its Done when, Verify proves it, and nothing it shows is decided again.
   - **Bug** not `root-caused`: suggest `/yay:debug` and stop. **Design** `UX-<n>`: plan from its source, set `design: UX-<n>`.
   - **Item or request** with two or more really different ways (hook, storage, UI place, edition split): suggest `/yay:brainstorm <id>` and stop.
   - An item's acceptance and brief are what done means: the Goal states it, every Done when check becomes a Verify check.
   - **Screenshots** are evidence: keep them as `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Screenshots) says.
   - **Open notes:** settle what the code answers (`yayh backlog settle BL-<n> decided "<answer>"`), take fitting deferred work as tasks (`settle BL-<n> planned P-<n>`), else plan the default and write `Open: BL-<n> …` under Risks.
2. **Read every file the tasks will name**, and the helpers the work should call (`yayh code find <verb> <noun>`, `docs/knowledge/helpers.md`); name them in the tasks.
3. **Picture, before writing** (`preview.md`). No confirmed picture and the preview runs: run its loop now, with the plan's open points as its ⚠️ assumptions (they aren't asked apart); its Data line gives every option, meta key, table or column added, changed or removed. A confirmed picture the plan must change (a setting moves, a screen differs, data is kept differently): show only those `Changed:` lines and ask once. Otherwise go on.
4. **Write it.** `yayh artifact new plan "<title>" from=<id> roadmap=<R-n or empty> type=<type>`, then fill Goal, Tasks, Verify and Risks as the template's comments say. Tasks in build order (data, server, UI, docs), one working commit each; a knowledge doc the change makes wrong gets a task. Verify proves the Goal across every edition touched, with the cheapest test layer per real risk (`${CLAUDE_PLUGIN_ROOT}/reference/testing.md`, "Verify checks"; `(e2e)` only when `commands.e2e` is set) and the checks `docs/knowledge/conventions.md` asks for. The picture goes in `## Picture` (copied from the source, headed "from <id>", or the one just confirmed) with `yayh fm set <plan> picture "<the source's value, or confirmed <today>>"` (and `mockup`); skipped: `picture "skipped <reason>"` and no section. Park what's open: a small decision becomes `yayh artifact new backlog "<question>" kind=decision from=P-<n> default="<what the plan does>"`, later work `kind=deferred`; write `Open: BL-<n> …` under Risks for each.
5. **Self-check, then ready.** Can it be built with no new decision? Think through uninstall, i18n, capabilities, nonces and escaping, HPOS, block checkout, Free without Pro, upgrades. Then `yayh plan ready <P-n>`: it sets `ready` unless it finds an error. Fix every error and warning; keep a warning only on purpose, and say why in the report.
6. **Report.** The file; the picture line (`preview.md`, After it's confirmed); the tasks with sizes; the data changes in plain words (each option, meta key, table or column added, changed or removed, its default, what happens to existing sites and on uninstall, or "Data changes: none"); the test-layer checks; open risks and notes; the **Next** line (`${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`), usually `/yay:implement P-<n>`.

**`--check P-<n>`:** run `yayh plan check`, then review against the code now: do the files exist, can each task be built without a new decision, does Verify prove the Goal? Report blockers and suggestions apart, and offer fixes.
