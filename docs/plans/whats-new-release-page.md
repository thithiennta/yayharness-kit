---
id: P-14
title: Release page with storefront, setting and before/after shots (/yay:whats-new)
status: done
from: BS-9
roadmap:
design:
type: feat
branch: feat/p-14-release-page-with-storefront-setting-and-befo
pr: 128
editions: [free, pro]
created: 2026-12-04
---
# P-14 Release page with storefront, setting and before/after shots (/yay:whats-new)

## Goal
After a release, `/yay:whats-new [<version>] [--lang=en|vi]` makes a private artifact page for merchants. It uses the same layout as the accepted YayReviews 1.5.0 and YayPersonalize 1.0.0 pages, and it covers the boss's three points (BS-9):
- **Every feature leads with its result**: what the shopper or merchant sees. The admin screen is the result only when the feature lives in admin.
- **Admin shots only show where the setting is**: a small shot with a red box, plus the path line.
- **Every fix says what was wrong**, with **Before (<previous>)** and **After (<version>)** shots side by side. The before shot comes from the previous release. A bug with nothing to see gets before/after as text.

**Few tokens (the user, 2026-12-04):** scripts do everything that can be a script (bash in `lib/whatsnew.sh`, Node `.mjs` in `templates/whats-new/`). The agent only decides. A run is about 8 turns:
1. `prepare`
2. one question to the user
3. fill the `TODO` rows
4. `run`
5. read one contact sheet
6. fix the `TODO` text
7. `render`
8. publish

Done means:
- `release/whats-new/<v>/` holds `page.md`, `img/` and `index.html`. The page is published privately, and the link is reported.
- Shots come from the `yayh release ui` throwaway site, with a seeded store and the showcase theme. The previous release goes in first, then the new zip as an in-place update.

## Tasks
- [x] T1 **Release notes keep their ids, hidden**, in `plugins/yay/skills/changelog/SKILL.md` (step 6, Don'ts) and `plugins/yay/reference/artifacts.md` (Release notes) [size: S] [risk: 1]
  - Each New/Improved/Fixed line ends with an HTML comment naming the artifacts it came from: `<!-- P-4 -->`, `<!-- B-7 -->`. Rendered markdown doesn't show it. The readme entry gets none. Never drop or edit an existing id comment.
  - `artifacts.md` Release notes: the id comments and an optional `published:` front-matter key.
- [x] T2 **Items, zips, site**, in `plugins/yay/lib/whatsnew.sh` (new), `plugins/yay/templates/whats-new/seed.sh` (new), and the `whats-new)` dispatch + help in `plugins/yay/bin/yayh` [size: M] [risk: 1]
  - `yayh whats-new items <v>`: TSV `kind id tier title`, one row per New/Improved/Fixed line of `docs/releases/<v>.md`.
    - The id comes from the line's id comment. A line without one gets `TODO`.
    - The tier is `Pro` when the line has "(Pro)" (changelog step 2 marks it, `skills/changelog/SKILL.md:35`), else `Free & Pro`.
    - With no notes, it exits 3 with "run /yay:changelog <v> first".
  - `yayh whats-new zip <v>`:
    - It uses the bundle zip in `$(_yay_bundle_root)/<slug>-<v>/` when there is one, else `yay_zip_path version=<v>` (`lib/release.sh:259`).
    - With neither, it builds from tag `v<v>` in a temporary `git worktree` (`yayh run install`, `build`, `package`), caches the zip in `release/whats-new/zips/` and removes the worktree.
    - When the build fails, it exits 1 and names the step.
    - The edition is the first one that isn't free/lite, so Pro features show.
  - `yayh whats-new site <zip> [--fresh]`:
    - It runs `_yay_ui_site_up "$zip" <out> whats-new --playwright` (`lib/bundle.sh:259`, which swaps the plugin folder in place). `--fresh` then runs `wp-env clean development` (as `lib/wporg.sh:73` does).
    - Then it activates the plugin and the theme (`release.showcaseTheme`, default `brandy`; on failure a WARN and `twentytwentyfive`) and runs `seed.sh` through `_yay_ui_cli`.
    - It prints the url.
    - `yayh whats-new stop` = `yay_release_ui_stop`.
  - `seed.sh`, safe to repeat:
    - pretty permalinks;
    - a `customer` user (password `password`);
    - with WooCommerce: the Woo setup lines from `templates/e2e/bin/setup-env.sh`, the Woo sample products (`wp import …/woocommerce/sample-data/sample_products.xml`, only when there are fewer than 5 products) and one completed order for `customer`.
- [x] T3 **Prepare**, `yayh whats-new prepare <v> [--lang=en|vi]` in `plugins/yay/lib/whatsnew.sh` (new, from T2) [size: S] [after: T2]
  - It writes `release/whats-new/<v>/shots.tsv` with the columns `id phase as path crop mark steps note`.
    - A fix gets a `before` and an `after` row. A feature gets an `after` row and a `setting` row. The script can't tell whether a feature has a setting, so the agent deletes the row (and the page's `setting:` line) when it has none.
    - The `path`, `crop`, `mark` and `steps` cells are `TODO`. `note` holds the plan's Verify lines or the bug's repro steps, cut to 300 characters, so the agent doesn't open those files.
  - It writes the draft `page.md`:
    - front-matter: `title` (`plugin.name` + version), `version`, `previous` (`git describe --tags --abbrev=0 v<v>^`, or `yay_last_tag` when untagged), `lang`, `theme`;
    - a section per item, using the notes line as its text;
    - `result:` / `setting:` / `before:` / `after:` lines pointing to `img/<id>-<phase>.jpg`;
    - each fix's `bug:` is the notes line, and its `how:` is `TODO`.
    - headings and alt texts are `TODO` too (`## TODO {#p-4} [Pro]`): they need merchant words.
  - It prints the item table: kind, id, tier, title, number of shots.
- [x] T4 **Run: every shot in one call**, `yayh whats-new run <v> [--only=<id,…>] [--no-before] [--keep-site]` in `plugins/yay/lib/whatsnew.sh` (new, from T2), plus `plugins/yay/templates/whats-new/shoot.mjs` (new) [size: M] [after: T3] [tier: deep]
  - Order:
    1. refuse while `shots.tsv` has a `TODO`;
    2. the `previous` zip, `site --fresh`, then shoot the `before` rows (skipped with `--no-before` or when there are none);
    3. the new zip, `site`, then shoot the `after` and `setting` rows;
    4. `_yay_ui_log_scan`;
    5. the contact sheet;
    6. stop the site unless `--keep-site`.
  - `shoot.mjs`, one browser per phase:
    - It logs in once per role and goes to `path`.
    - It runs `steps`, a short inline list: `click=<css>;fill=<css>:<text>;wait=<css>;goto=<path>;press=<key>` (`fill` splits at the first `:`, so its CSS can't contain one).
    - It draws a red 3 px overlay box around `mark`, then saves a JPEG cropped to `crop` (plus 24 px padding), or the viewport when there's no `crop`.
    - FAIL when a selector matches nothing, when the page shows error text (the regex at `templates/release/themes-page.spec.ts:8`), or on HTTP ≥ 400.
  - The contact sheet: in the same browser, a thumbnail grid (id and phase under each, before/after next to each other) saved as `sheet.jpg`.
  - Output: only the FAIL and WARN lines, plus one summary line.
- [x] T5 **Check and render**, `yayh whats-new check|render <v>` in `plugins/yay/lib/whatsnew.sh` (new, from T2), `plugins/yay/templates/whats-new/render.mjs` (new) and `plugins/yay/templates/whats-new/page.html` (new), with tests in `tests/unit/test_whatsnew.sh` (new) and `tests/fixtures/whats-new/` (new) [size: M] [after: T3]
  - `page.md` format:
    - a feature is `## <heading> [Pro|Free & Pro]`, its text, `result: img/<f> | <alt>`, and an optional `setting: <path> | img/<f> | <alt>`;
    - `## Fixed` holds `### <title>` blocks with `bug:`, `how:`, `before:` or `before-text:`, and `after:` or `after-text:`;
    - `## Also in <v>` is a bullet list.
  - check fails on: a `TODO` left; a feature without `result:`; a `setting:` without a path or an image; a fix without `bug:`, or without both a before and an after; a missing image; an empty alt.
  - render:
    - check first, then `index.html` from `page.html`;
    - the page has jump chips, tier pills, "Where to turn it on" (path + small shot), Before/After cards that stack under 600 px, a click-to-enlarge lightbox, the theme footer, and light/dark;
    - labels in `en` and `vi`;
    - every value escaped;
    - it prints only the path.
  - Tests: `items` reads the id comments, and a line without one is TODO. Every check FAIL. The render output has the chips, the Before/After captions, escaped text and `vi` labels.
- [x] T6 **The skill**, `plugins/yay/skills/whats-new/SKILL.md` (new), at most about 30 lines [size: S] [after: T5]
  - Triggers: "what's new page", "release page", "show what's in 1.5.0", "trang giới thiệu bản mới". Args: `[<version>] [--lang=en|vi] [--no-before] [--keep-site] [--dry-run]`.
  - Steps:
    1. `prepare`.
    2. One AskUserQuestion with the table, the user picking the id for each `TODO` row. `--dry-run` stops here.
    3. Fill the `TODO` cells of `shots.tsv` from their `note`. When the note doesn't say how to reach the state, ask; don't guess.
    4. `run`.
    5. Read `sheet.jpg` once. Fix the FAIL rows and anything wrong, then `run --only=`.
    6. Write `how:` and any `TODO` text in merchant words.
    7. `render`.
    8. `publish_files` (`index.html` + `img/`, `icon: "note"`). Reuse the notes' `published:` slug, else save the new one with `yayh fm set`.
    9. Report the link and each fix that's shown as text, with its reason.
  - Don'ts: no real store data; never edit `index.html`; never shoot outside `run`.
- [x] T7 **Wire in and config**, in `plugins/yay/reference/config.schema.json`, `plugins/yay/reference/config.md`, `plugins/yay/skills/go/SKILL.md`, `plugins/yay/reference/release-modes.md` (where `--tag-only`'s report lives), `plugins/yay/README.md` and `plugins/yay/CHANGELOG.md` [size: S] [risk: 1]
  - `release.showcaseTheme` (default `brandy`) in the schema and `config.md`.
  - A go row → `/yay:whats-new`.
  - Release `--tag-only`: the Next line offers `/yay:whats-new <version>`.
  - README skill list, and CHANGELOG Unreleased.
- [x] T8 **Eval**, `plugins/yay/evals/whats-new-dry-run/` (new), modelled on `plugins/yay/evals/changelog-next-release/` [size: S] [after: T6]
  - A fixture repo with notes carrying id comments, one plan and one bug.
  - Prompt: "make the what's new page for 1.5.0 --dry-run".
  - Graders: it called `prepare`, the table maps the feature to P-n and the fix to B-n, it read no plan or bug file, and it wrote no `index.html`.

## Verify
- ✅ `bash tests/run.sh whatsnew` → exit 0 (unit: items from id comments, a line without one is TODO, every check FAIL, render chips/captions/escaping/`vi`)
- ✅ `plugins/yay/bin/yayh whats-new check tests/fixtures/whats-new/bad` → no before shot or before-text
- ⏭️ The eval `whats-new-dry-run` scores 1.00 on both runs (eval) — not run (the scaffold was run by hand: `prepare` maps P-4 and B-7)
- ⏭️ Manual, on YayReviews with e2e set up (last two tags) — not run, needs Docker: `/yay:whats-new <latest>` publishes a private page where:
  - every feature leads with the storefront or the merchant's screen;
  - every setting has a red box and a path;
  - every fix shows Before/After;
  - the lightbox and the chips work.
- ⏭️ Manual: `--lang=vi` gives Vietnamese labels (the unit test renders `vi` labels). At 390 px the before/after cards stack — not run
- ⏭️ Manual: with Docker stopped, `run` prints SKIP and the skill stops before rendering — not run (the unit test covers the SKIP without an e2e setup)

## Risks
- **Old notes have no id comments** (written before T1). Those rows are `TODO`, and the user picks the id in the step 2 question. From T1 onward, every id is exact.
- **States that are hard to reach** (complex carts, emails): the skill asks for the steps. A fix it can't show becomes text, and the report says why.
- **An old tag that won't build**: `zip` names the step, and `--no-before` turns the fixes into text.
- **Network** for the theme and the sample images: the fallback theme and a WARN.
- **One release site per repo** (`lib/bundle.sh:239`), shared with `release ui` and `wporg site`. Don't run them at the same time.
- **Publishing:** `publish_files` needs Claude to have seen the files. The images come from the skill's own `run`, and `sheet.jpg` shows them all in one read.
- **Rollback:** all new files, plus one go row, one release Next line and a changelog step line. Reverting the merge removes it all; no plugin data changes.
- Open: in the kit repo `yayh artifact new plan` stops because `.yay/config.json` has no `editions` (`lib/artifact.sh:117`). This plan was written from the template by hand; a separate fix.
