---
name: cleanup
description: Free disk space by removing the local WordPress test sites finished work left behind - wp-env sites (e2e, release and QA sites), branchpress sites, and Docker containers and volumes of sites whose folder is gone. Use when the user says "clean up test sites", "dọn dẹp test site", "xoá wp-env", "disk is full", "Docker takes too much space", "remove old sites", "I'm done with this worktree", or after a PR merges. Machine-wide, previews first, never removes a running site whose checkout still exists.
argument-hint: "[--here] [--worktrees] [--stale] [--days=N] [--docker] [--yes]"
allowed-tools: Bash(yayh *), Bash(docker system df*), Bash(du *), Bash(git worktree list*), Read
---

# /yay:cleanup

Arguments: `$ARGUMENTS`

Every checkout that ran e2e, a release check or QA has its own WordPress site in Docker, and nothing deletes them when the work is done. `yayh cleanup` finds them all on this machine (not only this repo's) and sorts each one:

| Verdict | When | Removed by |
|---|---|---|
| `remove` | its checkout is gone, or its branch is pushed and merged into the base branch, or (`docker` rows) its wp-env folder is gone but containers and volumes are left | `--yes`, and the session-start hook (`--auto`, every 12 h) |
| `stale` | unused for `--days` (default 3) | `--yes --stale`, only after the user agrees |
| `keep` | running, or used recently | never |

A running site is kept unless its checkout is gone. Branchpress **snapshots** are never touched: they hold real site data (`branchpress du`, `snapshot rm` are the user's call).

## Options

| Option | Effect |
|---|---|
| `--here` | Only this checkout: remove its own sites whatever their age (use when done with a worktree). |
| `--worktrees` | Also this repo's `.claude/worktrees/*` whose branch is pushed and merged and that have nothing uncommitted or untracked (`git worktree remove`, then `git branch -d`). They go first, so their sites go in the same run. Never automatic: `/yay:archive` runs it after a release. |
| `--stale` | Also remove `stale` sites. Ask first unless `--yes` was given too. |
| `--days=N` | The stale threshold. Default 3 (`YAY_CLEANUP_DAYS`). |
| `--docker` | Also `docker image prune` and `docker builder prune` (dangling images, build cache). |
| `--yes` | Don't ask; remove what the other options select. |

## Steps

1. **Preview.** `yayh cleanup [--days=N] [--worktrees]` (with `--here`: `yayh cleanup --here`). In a yay repo, add `--worktrees` unless the user asked only about sites. If Docker is stopped, say so: the preview can't see running sites or leftover volumes and nothing can be removed. Ask the user to start Docker and stop.
2. **Show.** One table: the sites that will go (`remove`, plus `stale` when asked), each with kind, name, size, days unused, the branch or checkout and the reason; then a one-line count of what stays. Add `docker system df` totals when `--docker` was given.
3. **Confirm.** Removing is final for that site's database and test data (the site is rebuilt from scratch by `yayh e2e env start` or `branchpress up`). Without `--yes`, ask once, with the options: remove the `remove` rows; also the `stale` rows; or nothing. Skip the question when there are no `stale` or `worktree` rows and only `remove` rows of gone checkouts.
4. **Remove.** `yayh cleanup --yes [--worktrees] [--stale] [--days=N] [--here] [--docker]`. Each `removed` line is one worktree or site gone; a `skipped` line says why (exit 1).
5. **Report.** What was removed with sizes, what stays and why, and `docker system df` after when it ran before. Docker Desktop gives the freed space back to macOS on its own after a while. **Next:** `/yay:archive` when this is a yay repo and `yayh artifact archive` lists `archive` lines (shipped docs to clean too); else `/yay:cleanup --stale` when stale sites remain; else nothing.

The automatic run needs nothing from the user: it removes only `remove` rows, only when Docker is running, and the next session starts with one line saying how many it removed. Turn it off with `YAY_CLEANUP_AUTO=0`.
