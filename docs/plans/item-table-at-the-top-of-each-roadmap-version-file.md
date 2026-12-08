---
id: P-19
title: Item table at the top of each roadmap version file
status: in-progress
from: BS-14
roadmap: 
design:
picture: skipped nothing visible
mockup:
type: feat
branch: feat/p-19-item-table-at-the-top-of-each-roadmap-version
pr:
checked: 5c79e95
editions: []
created: 2026-12-08
---
# P-19 Item table at the top of each roadmap version file

<!-- yay:links -->
[BS-14](../brainstorms/2026-12-08-a-summary-table-of-the-items-at-the-top-of-each-ve.md)
<!-- /yay:links -->

## Goal
A developer who opens a version file in `docs/roadmap/` sees its items at a glance: a generated table between the missions and the first item block, one row per item with a link, a status icon and word, the size and the mission. `later.md` has one too. It builds BS-14.

Done means:
- every `yayh roadmap` write puts the table in each version file and in `later.md`, and keeps it in step with the items;
- no `yayh roadmap` command reads the table as content: the items, counts and dev-days are the same with and without it;
- after a hand edit to an item, `yayh roadmap check` says the tables are out of date and `yayh roadmap render` rewrites them.

## Decisions
- D1 The table goes in each version file, not in the README (user, 2026-12-08, picking BS-14's direction)
- D2 Columns are Item, Status, Size, Mission; no `why` column (user, 2026-12-08)
- D3 The Status cell is an icon, then the status as the item writes it (`🚧 in-progress`, `📝 planned-in:P-4`): ⬜ todo, 💭 brainstorming, 📝 planned-in, 🚧 in-progress, ✅ done, 🚀 shipped, ⏭️ dropped; a status outside that list gets no icon (user asked for an icon, 2026-12-08; the set was proposed the same day and not changed)
- D4 Only version files and `later.md` get the table. Sprint sections and other sections from before version files get none, and so does a single-file `docs/roadmap.md`. A roadmap that still has sprint sections gets no table anywhere, its Later included, so it is written as before (user, 2026-12-08)
- D5 The block sits right before the first `### R-<n>` heading with one blank line on each side, between two marker comments named `yay:roadmap-items`, and a file with no items gets no block, because the README index is marked the same way (developer)
- D6 An item's link uses GitHub's heading anchor by the rule `_links_anchor` already has, and a `|` in a title is escaped as the index's `cell()` does, because both already ship (developer)
- D7 A missing size or mission shows `-` (developer)

**Keeps working:** roadmaps that were not migrated (sprint files) and single-file roadmaps are written byte for byte as before. Hand-written text in a version file outside the block is kept. `yayh roadmap list`, `status`, `eta`, `pace`, `set`, `move`, `add`, `migrate` and the README index give the same results. Links to an item's heading still work.
**Not in this plan:** item tables in the README; migrating any plugin repo's roadmap; changing the published roadmap page.

## Tasks
- [x] T1 The item table is written and dropped on read (D1–D7) — `plugins/yay/lib/roadmap.sh` [size: M]
  - written by `_yay_roadmap_build`, dropped by `_yay_roadmap_assemble`; both in this one commit, or the table would be read back as part of the section
  - the two markers are constants next to `YAY_ROADMAP_IDX_START`
  - the out-of-date warning in the roadmap check says "generated tables", not "index"
- [x] T2 The words catch up — `plugins/yay/bin/yayh`, `plugins/yay/skills/roadmap/SKILL.md`, `plugins/yay/reference/artifacts.md`, `plugins/yay/CHANGELOG.md` [size: S] [risk: 1]
  - `yayh` help for `roadmap render`; the version-file line of the roadmap skill; the Roadmap section of `artifacts.md` with the block in its example and the icon list
  - changelog: a repo's version files change once, on its next roadmap write or `yayh roadmap render`

## Verify
- ✅ `bash -n plugins/yay/lib/roadmap.sh` → exit 0
- ✅ `claude plugin validate plugins/yay` → exit 0
- ✅ Scratch repo with a split roadmap, three items added with `yayh roadmap add` (two in 1.5.0, one with no version): `v1.5.0.md` and `later.md` each have one block before the first item, with the right rows, icons and `-` for a missing mission. — proof: scratch repo run → `v1.5.0.md` block with `⬜ todo | M | one-click pay` and `⬜ todo | S | -`, `later.md` block with one row, each right before the first item
- ✅ Same repo: `yayh roadmap list` prints the same lines as `main`'s `yayh` on the same files, and the README index counts are unchanged. — proof: scratch repo run → the two outputs are equal, before and after a move; index rows unchanged
- ✅ Same repo: `yayh roadmap render` a second time prints `unchanged`. — proof: scratch repo run → `unchanged	docs/roadmap/`
- ✅ Same repo: `yayh roadmap set R-1 status in-progress` changes that row to `🚧 in-progress`; `yayh roadmap move R-1 1.6.0` moves the row to `v1.6.0.md`. — proof: scratch repo run → row reads `🚧 in-progress`; after the move `v1.5.0.md` has 0 R-1 rows and `v1.6.0.md` has it
- ✅ Same repo: change an item's status by hand in the file → `yayh roadmap check` warns that the generated tables are out of date; `yayh roadmap render` fixes the row. Text typed inside the block is gone after the render; a paragraph typed above the block stays. — proof: scratch repo run → `warn: docs/roadmap/ generated tables are out of date: run yayh roadmap render`; after render the row reads `✅ done`, the typed line inside the block is gone, the note above it is kept
- ✅ Same repo: an item titled `Fix a|b (v2.0) & "quotes"` gives a row whose link opens its heading on GitHub's anchor rule and whose cell escapes the pipe. — proof: scratch repo run → `[R-3 Fix a\|b (v2.0) & "quotes"](#r-3-fix-ab-v20--quotes)`
- ✅ Same repo: a version file left with no items has no block (or is removed, as now). — proof: scratch repo run → after moving its last item away `v1.5.0.md` is removed, as on `main`
- ✅ Throwaway clone of YayReviews (sprint files, not migrated): `yayh roadmap render` with this branch writes exactly the files `main`'s `yayh` writes, and no file gets a block. — proof: two clones, `yayh roadmap render` with `main`'s yayh and this branch's → `diff -r docs/roadmap` empty, no `roadmap-items` marker in any file
- ✅ Same clone after `yayh roadmap migrate`: every version file and `later.md` has a block, and `yayh roadmap list` prints the same items as right after migrating with `main`'s `yayh`. — proof: two clones migrated with each yayh → `yayh roadmap list` identical (17 items); `v1.5.0.md` 4 rows for 4 items, `v1.5.1.md` 13 rows for 13 items; a second render prints `unchanged`
- ✅ A block that lost its end marker, or whose end marker has a trailing space or CRLF, never costs an item: every item block is still listed and still in the file after a write. — proof: scratch repo run → end marker deleted: list 3 of 3, file back to the good copy after a write; a paragraph typed in place of the end marker: both items and the paragraph kept; trailing space and CRLF: 2 of 2 items, one block
- ✅ A fenced example of the block inside an item is not read as the block. — proof: scratch repo run → the fence and "More notes after the fence." kept, `later.md` not removed, a second render prints `unchanged`
- ✅ A roadmap with sprint sections and a Later section is written exactly as `main` writes it. — proof: `roadmap split` then `set` with both versions → `diff -r docs` empty
- ✅ The tables are the same under `LC_ALL=C` and `LC_ALL=en_US.UTF-8`. — proof: `yayh roadmap render` under each on the migrated YayReviews copy → `unchanged`

## Risks
- **A table read back as content** would corrupt counts or duplicate rows. T1 keeps write and read in one commit, and the list comparison in Verify proves it.
- **Stale after a hand edit.** A reader on GitHub sees the old row until the next write or render; the check's warning is the only guard. Accepted in BS-14.
- **One-time diff in every migrated repo.** Each version file changes once. No plugin repo is migrated today, so it shows up when a repo migrates.
- **A title with an uppercase letter outside ASCII** (É) keeps it in the link's anchor, where GitHub lowercases it, so that one link misses its heading. Lowercasing is ASCII-only so the table is the same on every machine.
- **Icons in a terminal or an old font** may render as boxes; the word follows each icon, so the cell still reads.
- **Roll back:** revert the PR, then `yayh roadmap render` in a repo that already has tables: without the drop-on-read the old code would keep the block as plain text in the section, so remove the blocks by hand (they sit between two marker lines) before or after reverting.
