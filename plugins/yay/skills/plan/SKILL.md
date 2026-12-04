---
name: plan
description: Write or review a Yay plugin implementation plan. Use when the user says "plan this", "write a plan", "break this down", "review the plan", before any non-trivial change, or when /yay:fix escalates. Turns a decided brainstorm, roadmap item, bug or request into docs/plans/ P-<n>: ordered tasks naming their files, sizes and dependencies, and Verify checks. --check reviews one.
argument-hint: "<topic|BS-<n>|R-<n>|B-<n>|UX-<n>|P-<n>> [--from=<id>] [--check] [--split] [--type=feat|fix|chore|refactor|perf] [--commit]"
allowed-tools: Bash(yayh *), Bash(git *), Read, Grep, Glob, Write, Edit, AskUserQuestion
---

# /yay:plan

Arguments: `$ARGUMENTS`

Converge: turn a chosen direction into work someone can build without deciding anything new: what, where, in what order, and how we know it's done. Writes only the plan file (new, or `P-<n>` not yet `in-progress`), no code. `--split`: over about 8 tasks or unrelated areas, one plan per shippable slice. `--type`: branch type for `/yay:implement` (default `feat`, `fix` for bugs). `--commit`: commit the plan on a non-base branch.

1. **Context.** `yayh artifact context <id>`, then decide what you're building:
   - **Brainstorm** not `decided`: one AskUserQuestion with its Direction first "(Recommended)" and the brainstorm's proof for it and against the others (`asking.md`), then `yayh artifact decide <BS-n> "<name>"`. "Don't ask": plan its Direction and say so.
   - **Bug** not `root-caused`: suggest `/yay:debug` and stop. **Design** `UX-<n>`: plan from its source, set `design: UX-<n>`.
   - **Item or request** with two or more really different ways (hook, storage, UI place, edition split): suggest `/yay:brainstorm --from=<id>` and stop.
   - An item's acceptance and brief are what done means: the Goal states it, every Done when check becomes a Verify check.
   - **Screenshots** are evidence: keep them as `${CLAUDE_PLUGIN_ROOT}/reference/artifacts.md` (Screenshots) says.
   - **Open notes:** settle what the code answers (`yayh backlog settle BL-<n> decided "<answer>"`), take fitting deferred work as tasks (`settle BL-<n> planned P-<n>`), else plan the default and write `Open: BL-<n> …` under Risks.
2. **Read every file the tasks will name**, and the helpers the work should call (`yayh code find <verb> <noun>`, `docs/knowledge/helpers.md`); name them in the tasks.
3. **Write it.** `yayh artifact new plan "<title>" from=<id> roadmap=<R-n or empty> type=<type>`, then fill Goal, Tasks, Verify and Risks as the template's comments say. Tasks in build order (data, server, UI, docs), one working commit each; a knowledge doc the change makes wrong gets a task. Verify proves the Goal across every edition touched, with the cheapest test layer per real risk (`${CLAUDE_PLUGIN_ROOT}/reference/testing.md`, "Verify checks"; `(e2e)` only when `commands.e2e` is set) and the checks `docs/knowledge/conventions.md` asks for. Park what's open: a small decision becomes `yayh artifact new backlog "<question>" kind=decision from=P-<n> default="<what the plan does>"`, later work `kind=deferred`; write `Open: BL-<n> …` under Risks for each.
   An item with `- repo: <slug>` (`yayh roadmap get R-<n> repo`) keeps its code in that plugin: write the plan there, `YAY_REPO=<its path> yayh artifact new plan … roadmap=<this plugin's slug>:R-<n>`, and run `yayh plan check`/`ready` with the same `YAY_REPO`.
4. **Self-check, then ready.** Can it be built with no new decision? Think through uninstall, i18n, capabilities, nonces and escaping, HPOS, block checkout, Free without Pro, upgrades. Then `yayh plan ready <P-n>`: it sets `ready` unless it finds an error. Fix every error and warning; keep a warning only on purpose, and say why in the report.
5. **Report.** The file and the `yayh plan ready` result (name the command); the tasks with sizes; the data changes in plain words (each option, meta key, table or column added, changed or removed, its default, what happens to existing sites and on uninstall, or "Data changes: none"); the Verify checks, test-layer and manual (each in a few words); open risks and notes; the **Next** line (`${CLAUDE_PLUGIN_ROOT}/reference/reporting.md`), usually `/yay:implement P-<n>`.

**`--check P-<n>`:** run `yayh plan check`, then review against the code now: do the files exist, can each task be built without a new decision, does Verify prove the Goal? Report blockers and suggestions apart, and offer fixes.
