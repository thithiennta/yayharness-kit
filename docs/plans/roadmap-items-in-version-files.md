---
id: P-11
title: Roadmap items live in version files, sprints become a calendar
status: in-progress
from: conversation 2026-12-02 (YayRequestQuote PR #77: re-planning reused sprint files and moved shipped items)
roadmap:
design:
trello:
type: feat
branch: feat/p-11-roadmap-items-in-version-files
pr:
editions: [free, pro]
created: 2026-12-02
---
# P-11 Roadmap items live in version files, sprints become a calendar

## Goal
A sprint is a stretch of time and a version is a scope. Today the item's home is its sprint file (`docs/roadmap/sprint-<n>.md`), so a re-plan that needs the same weeks rewrites that file. YayRequestQuote PR #77 shows the damage: 1.0.0 was pre-planned over Sprints 1-5, all of it shipped in the Sprint 1 window, and planning 1.1.0 moved the shipped R-2..R-9 into `sprint-1.md` to free Sprints 2-3 for the new work. That rewrote history and broke links like `sprint-2.md#r-2-…` in plans and brainstorms.

After this change:
- An item's home is the file of its target version, `docs/roadmap/v<x.y.z>.md`. Items with no target go in `unversioned.md`. Each item gets one bullet, `- sprint: <n>|later`.
- The sprints are one calendar file, `docs/roadmap/sprints.md`. It holds every `## Sprint <n> (<start> → <end>)` heading with its `Goal:`, `Closed:` and notes, and no items.
- Re-planning never touches another version's file. A sprint can hold items of several versions. A sprint number is never reused: archive keeps the calendar, and `yayh roadmap sprints` starts at the next number by default.
- **Everything works as today.**
  - The same `yayh roadmap` commands, arguments and output.
  - The same skills.
  - The README index looks the same.
  - Older repos (sprint files, or the single `docs/roadmap.md`) are still read, and converted by `yayh roadmap migrate`. `yayh roadmap branch` also converts them, the same way it splits a single file today.

Done means:
- On a fixture repo, every read command gives byte-identical output before and after `migrate`, except the file paths it names: list, status, check, current, queue, velocity, pace, capacity, close --dry-run, links, sync --dry-run, evidence (roadmap parts).
- Every write command (add, set, move, close, sprints, brief, render, archive) works in the new layout, with unit tests.
- The PR #77 scenario (1.0.0 shipped early, then 1.1.0 is planned into the same weeks) leaves every 1.0.0 item and link where it was.
- `./tests/run.sh` is green.

## Non-goals
- **Folders per version, or sprint numbers per version.** Discussed 2026-12-02 and turned down: these break hotfixes that run alongside, portfolio planning (`workflows/roadmap-portfolio.js:178` puts plugins in the *same* sprints) and items with no target.
- **Changing the combined document or the parser.** Every command keeps reading the same `## Sprint` / `### R-` text. Only how it is stored on disk changes (see Approach).
- **Rolling out to the 13 plugin repos.** That comes after release, with a per-repo summary to OK first. Each repo converts on its next `/yay:roadmap` run.
- **Renaming the `single` layout.** `docs/roadmap.md` stays readable as it is.

## Findings
1. **Every command works on one combined document**, assembled from the files into a cache and saved back to them (`lib/roadmap.sh:12-14`, `_yay_roadmap_assemble` `:89-114`, `_yay_roadmap_save` `:1068-1095`, `_yay_roadmap_build` `:956-1057`). Only these three functions and `_yay_roadmap_sections` (`:66-78`) know about files, so changing the storage changes only them.
2. **A section's key is the sprint number or the heading's first word** (`yay_roadmap_parse` `:175-184`, `_yay_section_end` `:319-327`). `move` appends the item to the end of the target section (`:331-354`). An item's sprint is therefore a property that can be written on save and read back on assemble.
3. **The version lists are generated today** (`_yay_roadmap_build` `:1009-1033`), and the guard hook blocks editing them (`hooks/guard-edit.sh:27`). Once they hold the items, the hook has to let them be edited.
4. **Sprint numbers come from the person calling the command.** `yayh roadmap sprints` defaults to `first=1` (`:405`), and the skill only says `first=<next n>` (`skills/roadmap/SKILL.md:49`).
5. **Archive deletes past sprints left empty** (`lib/archive.sh:229-251`). This is what lets a number come back.
6. **Links already follow the item.** `_links_item` looks for the file that holds `### R-<n>` (`lib/links.sh:43-60`). Archive finds the item's file the same way (`lib/archive.sh:95-97`), and reads every roadmap file at a tag whatever its name (`:37-43`). Moving items into `v<x>.md` needs no change there.
7. **`check` rejects overlapping sprints** (`:451`). That is why PR #77 could not add Sprints 6-7 for the same weeks and moved the old items out instead. In the new layout the fix is to share the sprint, which `check` already allows.
8. **Docs that name the files:**
   - `reference/artifacts.md:18-29,60-70,106,204`
   - `skills/roadmap/SKILL.md:12,14`
   - `templates/docs/roadmap/README.md:8`
   - `templates/docs/yay-workflow.md:96`
   - `bin/yayh:175`
   - `lib/links.sh:6`

## Approach
- **Layout.** `yay_roadmap_layout` keeps printing `split` for any `docs/roadmap/`, so its callers don't change. A new `_yay_roadmap_store` says how `docs/roadmap/` is stored:
  - `versions` when `sprints.md` exists;
  - `sprints` (the old layout) otherwise.
- **Files (versions store):**
  ```
  docs/roadmap/
    README.md        front-matter, title, prose, generated index (as today)
    sprints.md       "# Sprints", then per sprint: ## Sprint n (a → b), Goal:, Closed:, notes. Hand-editable, no items.
    v1.1.0.md        generated summary block (markers) + "## Items" + ### R-n items, each with `- sprint: n|later|<section>`
    unversioned.md   same shape, for items with no target
    release-1.1.0.md hand-written, unchanged
  ```
- **Assemble.**
  - README without its index, as today.
  - Then each section of `sprints.md` in file order, with its preamble (heading, Goal, Closed, notes). After the preamble come the items whose `- sprint:` equals its key, ordered by version and then by place in their file.
  - Then the other sections (`later`, and any other `## <word>` key the items name), in the same order `_yay_roadmap_sections` uses today.
  - The `- sprint:` bullet is dropped from the combined document, so `get`, `set`, `parse`, `move` and `check` see exactly today's text.
- **Build and save.** The combined document is split back:
  - section preambles go to `sprints.md`;
  - each item goes to `v<target>.md` (or `unversioned.md`), in combined order, with `- sprint: <its section key>` written as its first bullet after `status`;
  - README gets its index.
  - A version file with no items left is removed, as generated lists are today.
  - `_yay_roadmap_owned` takes in `sprints.md`, `unversioned.md` and `v*.md`.
- **Retarget** (`set R-n target …`) moves the item to the other version file on the next save. Nothing else is needed, because save rebuilds every file from the combined document.
- **Index.** The same table. Sprint links become `sprints.md#sprint-6-…`, using the existing `anchor()`. Version rows link `v<x>.md` as today.
- **Numbers never come back.**
  - `yayh roadmap sprints` defaults `first=` to the largest sprint number in the roadmap, plus 1.
  - In the versions store, archive keeps past sprints in `sprints.md`: it removes items, not calendar rows.
  - `check` errors when a sprint number appears twice.
- **Migrate.** `yayh roadmap migrate`, from `sprints` or `single` to `versions`:
  1. assemble the old layout;
  2. save it in the new one;
  3. remove the old `sprint-<n>.md` and `later.md`;
  4. rewrite links to `docs/roadmap/sprint-<n>.md#r-…`, `../roadmap/sprint-<n>.md#r-…` and `later.md#r-…` in `docs/**/*.md` to the item's new file;
  5. print what it wrote.

  `yay_roadmap_branch` runs it in place of `split`. `check` warns in the old store: "run yayh roadmap migrate".

## Tasks
- [x] T1 Storage switch and assemble for the versions store [M]
  - Files: `plugins/yay/lib/roadmap.sh`
  - `_yay_roadmap_store`, `_yay_roadmap_sections` (versions: `sprints.md` sections, then other section keys), `_yay_roadmap_stamp` (hash `sprints.md`, `v*.md`, `unversioned.md`), `_yay_roadmap_assemble` (place items by `- sprint:`, drop the bullet), `_yay_roadmap_loc` (map an item's line to its version file).
  - Reuse: the awk item scanner in `_yay_roadmap_build`, the fence handling in `_yay_item_range`. [risk: 2]
- [x] T2 Build and save for the versions store [M] (after T1)
  - Files: `plugins/yay/lib/roadmap.sh`
  - `_yay_roadmap_build`:
    - when the store is `versions`, write `sprints.md`, one `v<x>.md` per target (generated summary block between `<!-- yay:roadmap-version:start/end -->` markers, then `## Items` and the items with `- sprint:`) and `unversioned.md`;
    - point the index's sprint links at `sprints.md#…`.
  - `_yay_roadmap_owned` and `_yay_roadmap_save` unchanged otherwise. [risk: 2]
- [x] T3 Sprint numbers never come back [S] (after T1)
  - Files: `plugins/yay/lib/roadmap.sh`, `plugins/yay/lib/archive.sh`
  - `yay_roadmap_sprints` defaults `first` to max + 1.
  - `check` errors on a repeated sprint number.
  - `_yay_archive_cut` keeps empty past sprints when the store is `versions`.
- [x] T4 `yayh roadmap migrate` and the branch hook [M] (after T2)
  - Files: `plugins/yay/lib/roadmap.sh`, `plugins/yay/bin/yayh` (command + help line), `plugins/yay/lib/archive.sh` (nothing expected: verify the tag reader)
  - Convert, remove the old files, rewrite the links in `docs/**/*.md`.
  - `yay_roadmap_branch` migrates instead of splitting.
  - `check` warns in the old store. [risk: 2]
- [x] T5 Guard hook and docs [S] (after T2)
  - Files:
    - `plugins/yay/hooks/guard-edit.sh`: allow `v*.md`, block only edits inside the generated block;
    - `plugins/yay/reference/artifacts.md`, `plugins/yay/skills/roadmap/SKILL.md` (lines 12, 14, 49: no `first=` to compute);
    - `plugins/yay/reference/roadmap-extras.md`, `plugins/yay/templates/docs/roadmap/README.md`, `plugins/yay/templates/docs/yay-workflow.md`, `plugins/yay/lib/links.sh:6`, `plugins/yay/CHANGELOG.md`.
  - Check `workflows/roadmap-portfolio.js` and the yay board (PR #103) for sprint-file paths.
- [x] T6 Tests [M] (alongside T1-T5)
  - Files: `tests/unit/test_roadmap.sh`, `tests/unit/test_sprint.sh`, `tests/unit/test_archive.sh`, `tests/unit/test_links.sh`, `tests/unit/test_hooks.sh`, `tests/fixtures/` (a sprints-store roadmap copied from YayRequestQuote's 1.0.0 shape)
  - The parity test runs every read command before and after migrate and diffs the output.
  - Round trip: assemble, then save, changes no file.
  - add, set (including retarget), move, close, brief, render and archive in the versions store.
  - Migrate rewrites links.
  - The PR #77 scenario.
  - `sprints` picks the next number.
  - A repeated number is an error.
  - The old sprints store still reads and writes as today.

## Verify
- [ ] `./tests/run.sh` is green, the existing roadmap tests included, unchanged except where they name file paths.
- [ ] Parity: on the fixture, the outputs of list, status, check, current, queue, velocity, pace, capacity, `close 1 --dry-run`, links and `sync --dry-run` are identical before and after `yayh roadmap migrate`, except the file paths.
- [ ] After migrate, `yayh roadmap render --check` reports nothing, and assemble then save leaves `git status` clean.
- [x] The PR #77 scenario: 1.0.0 shipped (R-1..R-9 in Sprints 1-5). Adding R-10..R-19 with `sprint=2|3 target=1.1.0`:
  - leaves `v1.0.0.md` byte-identical;
  - `list --sprint=2` shows R-2 and R-10..R-15.
- [ ] `yayh roadmap sprints start=… count=2` after Sprint 5 prints Sprints 6 and 7, and does so again after `/yay:archive` has emptied Sprints 1-5.
- [ ] `yayh roadmap set R-14 target=1.2.0` moves R-14's block into `v1.2.0.md`, and `yayh links` then points at it.
- [ ] Copies of YayRequestQuote and one more plugin repo migrate with `check` clean and every link in `docs/` resolving.

## Risks
| Risk | Impact | Mitigation |
|---|---|---|
| Item order inside a sprint that mixes versions becomes "by version, then file order" | `queue`/status order can differ from today in mixed sprints | Only mixed sprints are affected, and none exist today; the parity test pins every other case |
| Assemble/save is the core of every roadmap write | A bug loses or duplicates items | Round-trip and parity tests; save keeps refusing to touch files it doesn't own |
| Repos stay on the old store until their next `/yay:roadmap` | Two layouts in the field | Both read and write; `check` warns; rollout via harness update with the usual per-repo summary |
| The yay board (PR #103, open) may read sprint files | Board shows nothing after migrate | T5 checks it; if it reads files, it switches to `yayh roadmap list` |
