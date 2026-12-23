---
name: harness-update
description: Re-sync a repo's kit-owned yay files to the installed plugin version. Use when the session notice says the harness is outdated, after updating the plugin or editing .yay/config.json or .yay/settings.extra.json, or when the user says "update the harness", "resync", "harness drift". Touches only the managed CLAUDE.md block, yay rules, settings, PR template, REVIEW.md, docs skeleton and the kit's .gitignore lines.
argument-hint: "[--check] [--force]"
allowed-tools: Bash(yayh *), Bash(git *), Read, AskUserQuestion
---

# /yay:harness-update

Arguments: `$ARGUMENTS`

Bring this repo's **kit-owned** files in line with the installed yay plugin and the repo's `.yay/config.json`. This skill never writes project knowledge (`/yay:knowledge-update` does that) or workflow docs. Ownership rules: `${CLAUDE_PLUGIN_ROOT}/reference/ownership.md`.

## Options

| Option | Effect |
|---|---|
| `--check` | Report only. Exits non-zero when something would change. Good for CI. |
| `--force` | Overwrite hand-edited kit files (`skipped-modified`, `conflict`) without asking. Without it, they're kept unless the single question round says to overwrite them. |

Every group (`claude-md`, `rules`, `settings`, `github`, `review`, `docs`, `git`) is synced unless the user names some; pass those as `--only=<groups>` to `yayh harness sync`. When the user asks to see the changes, show the diff from the preview.

## Steps

1. **Preflight.**
   - `yayh harness status`. If it says `not-initialized`, stop and suggest `/yay:harness-init`.
   - `yayh config validate`. Fix config errors first. When a fix isn't obvious, it goes into the one question round of step 3, together with any overwrite question (at most 3 questions; `${CLAUDE_PLUGIN_ROOT}/reference/asking.md`).
   - `git status --porcelain` must show no changes to kit-owned files. Other changes are fine.
2. **Config migration.** Compare `.yay/config.json` with `${CLAUDE_PLUGIN_ROOT}/reference/config.schema.json`. If the kit added keys this repo lacks, add them with their defaults and list them under **Decided** (they're easy to edit later). Never change an existing value.
3. **Preview.** Run `yayh harness sync --check --diff [--only=<groups>]` and summarize the actions:
   - `created` / `updated`: will be written
   - `seeded`: a missing skeleton file will be created
   - `up-to-date`: nothing to do
   - `skipped-modified`: someone hand-edited a kit file. Show the diff and explain that the change belongs in a repo rule (a `.claude/rules/` file without the `yay-` prefix), in `.yay/settings.extra.json`, or upstream in the kit.
   - `conflict`: a file exists where a kit file goes, and the kit never wrote it.
   - `orphaned` / `removed`: the kit no longer ships this file.

   With `--check`, stop here and report. Otherwise, if there are `skipped-modified` or `conflict` lines (and no `--force`), or a config fix from step 1 isn't obvious, ask **one** AskUserQuestion with at most 3 questions: overwrite the hand-edited files (one question for all of them; "Keep them" first), and the config fix. Nothing to ask means no question.
4. **Apply.** Run `yayh harness sync [--only=<groups>]`, adding `--force` only if the user approved overwriting. Run `yayh harness sync --check` again to confirm it's clean.
   - **Generated links.** Unless `--check`: `yayh links --all` (the links block under each artifact's and brief's title), and `yayh roadmap render` when `yayh roadmap layout` says `split` (the version lists). Both rewrite only generated parts; note the files they report `updated`.
5. **Commit.** Unless the user asked not to commit, and only if kit files or generated links changed:
   - Branch: if you're on the base branch, `git switch -c "$(yayh git branch-name chore "yay harness $(yayh version)")"`. Otherwise stay where you are.
   - Stage precisely: `git add -- $(yayh harness files)` plus the files step 4 reported `updated` (and `docs/roadmap` after a render), never `git add -A`.
   - Commit: `chore(harness): update yay harness to v<version>`. The `harness` scope is always allowed.
   - Mention the PR it needs.
6. **Report.** Give the version change (`<old> -> <new>`), what changed, and what was skipped and why. The repo counts as current only when `yayh harness status` says `current`. That happens once nothing was skipped. Read `${CLAUDE_PLUGIN_ROOT}/CHANGELOG.md` for the versions between old and new, and name any new skills, config keys or behavior changes in one line each.

## Don'ts
- Never edit kit files by hand to "fix" a diff. Change `.yay/config.json` or `.yay/settings.extra.json`, then sync.
- Never touch the `yay:project` block of `CLAUDE.md`, `docs/knowledge/`, or workflow docs (roadmap, plans, bugs…), except their generated parts in step 4.
