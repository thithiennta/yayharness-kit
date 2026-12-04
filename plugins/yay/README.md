# yay: the YayCommerce harness

A Claude Code plugin that gives every Yay WordPress plugin the same harness and the same workflow. Once it's installed, each plugin repo gets a kit-managed CLAUDE.md block, rules, hooks and settings, plus knowledge docs written from its own code. Every developer then works through the same skills:

```
/yay:go: what's next, or plain words → the right skill below
/yay:roadmap ─► /yay:brainstorm ─► (/yay:design) ─► /yay:plan ─► /yay:implement ─┐
/yay:debug ─► /yay:fix ──────────────────────────────────────────┼─► /yay:release --bundle (QA) ─► (/yay:wporg) ─► /yay:release
/yay:harness-init · /yay:harness-update · /yay:knowledge-init · /yay:knowledge-update
/yay:issue: an urgent off-roadmap request, clarified and posted as a GitHub issue plus a backlog note
/yay:cleanup: remove local test sites (wp-env, branchpress, leftover Docker volumes) of merged or deleted work
/yay:whats-new: a release page for merchants: storefront results, where each setting is, Before/After shots of each fix
```

## What's inside

| Path | What |
|---|---|
| `skills/` | The `/yay:*` skills (built phase by phase, see `PLAN.md` at the repo root) |
| `workflows/` | `roadmap-portfolio.js`: the multi-agent roadmap run by `/yay:roadmap --multi-agent`. |
| `agents/` | `yay:knowledge-scout` (area explorer for the knowledge skills), `yay:hypothesis-checker` (bug hypotheses for `/yay:debug`), `yay:code-reviewer` (reuse and comments review before PRs), `yay:bug-reviewer` (correctness, security, compatibility, editions and data review before PRs). All read-only. |
| `bin/yayh` | Helper CLI the skills call: config, IDs, slugs, front-matter, manifest, git. On PATH while the plugin is enabled. |
| `lib/` | Bash 3.2-compatible library behind `yayh` |
| `reference/` | Contracts the skills follow: `config.md`, `artifacts.md`, `ownership.md`, `git-conventions.md`, `testing.md`, `e2e.md`, `board.md` |
| `templates/` | Files `harness-init` writes into a repo |
| `hooks/` | Guards (generated paths, commit and branch conventions, debug markers, tags), the code rules at session start, non-blocking reuse and comment hints after edits, and each Claude session's state for the board |
| `board/` | The web board (`yayh board --web`): kanban page and its 127.0.0.1 server. See `reference/board.md` |

## Install

```bash
claude plugin marketplace add thithiennta/yayharness-kit   # published kit: https://github.com/thithiennta/yayharness-kit
claude plugin install yay@yayharness
```

To work on the kit itself, add your clone instead (`claude plugin marketplace add ~/yayharness`): Claude Code then reads the plugin straight from it. The settings `/yay:harness-init` writes into a repo always name the published kit (or another GitHub/git source this machine uses), never a local folder.

Then open a plugin repo and run `/yay:harness-init`.

**Themes** (e.g. Brandy, WPShadcn) work too. Detection sees a `style.css` with a `Theme Name:` header and writes `plugin.kind: "theme"`, with `style.css` as the main file and the text domain as the slug. With that set, the e2e and test sites map the repo into `wp-content/themes/` and activate it with `wp theme activate`, the scaffolded tests check the theme header and the active theme, `yayh release ui` walks Appearance → Themes and the front end instead of the Plugins page, and `/yay:wporg-theme` replaces `/yay:wporg`. The workflow skills are the same; their wording still says "plugin".

## Requirements

git, bash, and one of `jq`, `node`, `php` or `python3` for reading JSON. macOS ships `jq` and every Yay dev has `php`.

The board (`yayh board`, `reference/board.md`) also wants `tmux` and `fzf` (`brew install tmux fzf`), and `node` for `--web`.

`/yay:wporg` (the WordPress.org pre-review) and `/yay:wporg-theme` (its Theme Directory counterpart, for theme repos) also need `python3` for their precheck; `yayh doctor` checks it in repos that set `plugin.wporgSlug`. Its site stage uses the same wp-env setup as the e2e tests (`/yay:e2e-init`).
