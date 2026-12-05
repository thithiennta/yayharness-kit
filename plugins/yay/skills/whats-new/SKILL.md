---
name: whats-new
description: Make a Yay plugin release's "What's new" page for merchants and the boss - each feature with its storefront result and where its setting is, each fix with what was wrong and Before/After shots from the previous release and this one - and publish it as a private page. Use when the user says "what's new page", "release page", "feature page for 1.5.0", "show what's in 1.5.0", "trang giới thiệu bản mới", "report tính năng bản mới", or after /yay:release --tag-only.
argument-hint: "[<version>] [--dry-run]"
allowed-tools: Bash(yayh *), Bash(git *), Read, Edit, AskUserQuestion, Artifact
---

# /yay:whats-new

Scripts do the work; you only decide what a script can't know. Never open a plan, bug or spec unless a row's `note` isn't enough, never take a shot outside `run`, never read the images one by one, never edit `index.html`. Version: the argument, else the newest `docs/releases/*.md`. Work in `release/whats-new/<v>/` (call it `$D`).

1. `yayh whats-new prepare <v>`, adding `--lang=vi` when the request asks for the page in Vietnamese (it's English otherwise). Exit 3: run `/yay:changelog <v>` first, then again.
2. **One AskUserQuestion** with the printed table (kind, id, tier, title). For each `TODO` id, offer the plan or bug ids it could be (`git log` trailers since `yayh whats-new prev <v>`), then fix the id in `shots.tsv` and `page.md`. `--dry-run` stops here.
3. **Fill `$D/shots.tsv`** (Edit, every `TODO` cell; `-` for none), from each row's `note`:
   - `as`: admin, customer or guest. `path`: the URL path. `crop`: the CSS of the part that changed. `mark`: the setting's field (setting rows). `steps`: `click=<css>;fill=<css>:<text>;wait=<css>;goto=<path>;press=<key>` (a `fill` CSS can't contain `:`).
   - **after** = the result the shopper or merchant sees (storefront, My Account, the email preview); the admin screen only when the feature lives in admin. **setting** = the settings screen with `mark` on the field; delete the row and the page's `setting:` line when the feature has no setting. **before/after** of a fix = the same steps on both versions.
   - **State** the shots need (reviews, orders, settings) goes in `$D/setup.sh` as `wp …` lines; it runs after the seed on both versions. Try it with `yayh whats-new site <zip> --setup=$D/setup.sh` before `run` when unsure.
   - A note that doesn't say how to reach the state: ask the user; don't guess.
4. `yayh whats-new run <v>` (add `--no-before` only when the user wants no Before shots, `--keep-site` only when they want to look around the site). It prints only FAIL/WARN lines and the summary; exit 3 means no site (Docker, e2e setup): say so and stop.
5. **Read `$D/sheet.jpg` once.** Fix each FAIL row and each shot that shows the wrong screen, an error or no visible change, then `run <v> --only=<id,…>`. A fix that still can't be shown: change its `before:`/`after:` to `before-text:`/`after-text:` and note why.
6. **Edit every `TODO` in `$D/page.md`** in the page's language and merchant words, no ids: headings, `how:` (the steps a merchant would take), alt texts (what the shot shows), and `setting:` paths as the admin menu reads. Keep the `## Fixed` heading and the `key:` names as they are.
7. `yayh whats-new render <v>`; fix every FAIL it prints.
8. **Publish** `$D/index.html` and `$D/img/` with the Artifact tool (`publish_files`, `icon: "note"`, private). If `docs/releases/<v>.md` has `published:`, republish to that artifact; else save the URL with `yayh fm set docs/releases/<v>.md published <url>`.
9. **Report**: the link, counts (features, fixes with shots, fixes as text), and each fix shown as text with its reason. **Next:** share the page; `/yay:archive` after the release.

Don't: use a real store or customer data; invent an item the notes don't have.
