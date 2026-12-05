---
name: kit-release
description: Release a version of the yay kit itself (this repo, not a plugin repo) - bump plugin.json and the marketplace, date the CHANGELOG, PR and merge to main, without stopping. Use when the user says "release the kit", "kit-release", "ship 0.7.0", "cut a kit version", "bump the kit".
argument-hint: "[x.y.z|major|minor|patch] [--no-merge] [--dry-run]"
---

# /kit-release

Arguments: `$ARGUMENTS`

A kit release is one commit, `chore(release): yay kit <v>`, on its own branch and PR, merged into `main`. There are no tags: plugin repos get it through `claude plugin marketplace update yayharness`. Plugin releases use `/yay:release`; this skill is only for `~/yayharness`.

Run every command from the repo root.

## 1. Preflight

- A clean tree and an up-to-date base: `git fetch origin`, then release from `origin/main`. On `main`: `git pull --ff-only`. In a worktree (where `main` may be checked out elsewhere): the branch in step 3 starts from `origin/main`. A dirty tree: stop and suggest `/kit-ship` for those changes first.
- `cur` is `"version"` in `plugins/yay/.claude-plugin/plugin.json`. It must equal the `yay` entry's `"version"` in `.claude-plugin/marketplace.json` (not `metadata.version`). If they differ, stop and say which.
- `plugins/yay/CHANGELOG.md` must start its entries with `## Unreleased (<next>)` and at least one bullet. Without it, nothing is waiting to ship: stop.
- **Version** `v`: the argument (`x.y.z`, or a bump of `cur`), otherwise `<next>` from the heading. It must be newer than `cur`. An argument that disagrees with the heading wins, and the heading is renamed to it. A major bump (`1.0.0` or `x.0.0`) is the only thing you ask about, once, since every plugin repo is affected.
- `--dry-run`: report the version and the files step 3 would change, then stop.

## 2. Branch

`git switch -c chore/release-<x-y-z> origin/main` (dots become dashes).

## 3. Edit the release

1. `plugins/yay/.claude-plugin/plugin.json` and the `yay` entry in `.claude-plugin/marketplace.json`: `"version": "<v>"`. Nothing else in either file.
2. `plugins/yay/CHANGELOG.md`: `## Unreleased (<next>)` becomes `## <v> (<today, YYYY-MM-DD>)`.
3. `ROADMAP.md`: an item whose `- status:` is `planned` or `in-progress` and whose `target:` is `<v>`, and whose work is in the CHANGELOG entry: set `- status: shipped in <v>`. An item that targets `<v>` but didn't ship stays, and the report names it.
4. `claude plugin validate .` and `claude plugin validate plugins/yay` must pass.

## 4. Commit, PR, merge

1. Stage exactly the files from step 3. Commit `chore(release): yay kit <v>` with a body of 2-4 bullets: the versions and the dated heading. End it with your session's attribution trailer, if any.
2. `git push -u origin <branch>`, then `gh pr create --base main --assignee @me --title "chore(release): yay kit <v>"` with these sections, as in #7:
   - `## Summary`: "Release yay kit <v>."
   - `## What ships`: the CHANGELOG entry's bold lines, each with its PR number (`git log --merges --oneline <last release commit>..main`).
   - `## Changes in this PR`: the edited files.
   - `## Not verified`: what no check proved (the kit has no automated tests or evals; only `claude plugin validate` ran).
   - `## How to test`: `claude plugin marketplace update yayharness`, check that `yay` reports `<v>`, then one command per headline.
3. Unless `--no-merge`: `gh pr merge <n> --merge`, then update `main` where it's checked out, as `/kit-ship` step 6.4 says. A failed merge stops with the PR URL and the reason.

## 5. Report

The version, the PR URL and whether it merged, the validate results, the roadmap items marked shipped and any that target `<v>` but didn't ship. **Next:** tell plugin repos to run `claude plugin marketplace update yayharness`; the session notice then offers `/yay:harness-update` there.

## Don'ts

- Never release when `claude plugin validate` fails.
- Never change anything in the release commit beyond step 3's files. A fix goes through `/kit-ship` first.
- Never tag, force-push, or edit a released CHANGELOG section.
