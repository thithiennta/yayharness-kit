# Working on a Yay plugin with Claude: onboarding

Every Yay plugin repo runs the same Claude Code harness, the **`yay`** plugin. It gives each repo the same rules, hooks and settings, project knowledge written from that repo's own code, and 26 `/yay:*` skills that take work from idea to tagged release in the same way for everyone.

This page is what a new developer needs. The kit internals are in [`plugins/yay/README.md`](plugins/yay/README.md).

## 1. Install once (5 minutes)

You need `git`, `bash`, `gh` (logged in) and one of `jq`, `node`, `php` or `python3`.

```bash
claude plugin marketplace add thithiennta/yayharness-kit   # or a clone you work on: claude plugin marketplace add ~/yayharness
claude plugin install yay@yayharness
```

To check it worked, open any harnessed plugin repo and run `claude`. Typing `/yay:` lists the skills, and `yayh version` prints the kit version. `yayh doctor` checks the rest: gh, the JSON reader, PHP against the plugin's floor, Node against `.nvmrc`, Composer and npm dependencies, Docker, and the harness itself, each with its fix.

A repo's `.claude/settings.json` enables the plugin, but that alone does **not** install it. Every teammate runs the install command once.

## 2. Your first session in a plugin repo

| The repo… | Do this |
|---|---|
| has `.yay/config.json` | `/yay:setup` once: it runs `yayh doctor`, installs dependencies, and offers knowledge, tests and e2e when they're missing. Then start working. If the session starts with "harness is outdated", run `/yay:harness-update`. |
| has no `.yay/config.json` | One person runs `/yay:harness-init`, then `/yay:knowledge-init`, and merges the PR. Don't do it on several machines at once. |
| has knowledge older than the code | `/yay:knowledge-update`. Other skills suggest it when they notice drift. |

**Your personal settings** stay out of git:
- `.yay/local.json`: your own values, which override the shared config. Mostly `site.wpPath` and `site.url` for your local WordPress. When the repo sits in `wp-content/plugins/`, `site.wpPath` is worked out for you.
- `.claude/settings.local.json`: your own permissions.
- `CLAUDE.local.md`: your own notes for Claude.

## 3. The workflow

**A worked example, roadmap to release tag: [`plugins/yay/templates/docs/yay-workflow.md`](plugins/yay/templates/docs/yay-workflow.md).** Every plugin repo gets it as `docs/yay-workflow.md`, kept current by `/yay:harness-update`.

**Don't remember the skills? Use `/yay:go`.**
```text
/yay:go                                    # what's in flight, then the next step
/yay:go fix the coupon field that disappears after changing shipping   # → /yay:debug "…"
/yay:go build R-12                         # → /yay:implement R-12
/yay:go ship it, dry run                   # → /yay:release --dry-run
```
It shows the work in flight, or sends your request to the right skill with the right options. Everything below is what it routes to.

```
Feature   /yay:roadmap ─► /yay:brainstorm ─► (/yay:design) ─► /yay:plan ─► /yay:implement ─┐
Bug       /yay:debug ─► /yay:fix ─────────────────────────────────────────┼─► /yay:release ─► (merge) ─► /yay:release --tag-only
Hotfix    /yay:fix B-<n> --hotfix ─► /yay:release --hotfix ───────────────┘
```

**Where am I? What's next?**
```text
yayh status                                # everything in flight, most urgent first, with the command that moves each on
yayh next                                  # just the next command: this branch's work, or the most urgent item
yayh next R-12                             # the next step for one item (R-, P-, BS-, B- or UX-<n>)
```

**A feature, start to finish**
```text
/yay:roadmap --status                      # each version: its missions, what's left, when it can ship
/yay:brainstorm R-12                       # 2-4 options, a recommendation → BS-3
/yay:design BS-3                           # only when people will see something new: wireframes, states, copy, a canvas → UX-2
/yay:plan BS-3                             # tasks, tests, verify checks → P-4 (uses UX-2; suggests /yay:design when new UI has none)
/yay:implement P-4                         # its own worktree + branch, a commit per task, PR assigned to you
```

**A bug**
```text
/yay:debug "Coupon field disappears after changing shipping"   # root cause with file:line evidence → B-7
/yay:fix B-7                                                   # minimal fix + regression test, PR
```

**A release**
```text
/yay:release --bundle           # a test bundle for QA (1.5.0-rc.1): zips, checks, plugins-page screenshots
/yay:release --dry-run          # preview the version, changelog, release checks and build plan
/yay:release                    # Stable tag, versions, changelog, zips, size vs last release, plugin links → you confirm each link → release PR
/yay:release --tag-only         # after the PR merges: tag it and rebuild the final bundle from the tag
```
Every mode ends in `release/bundles/<slug>-<version>/`: the zips, `MANIFEST.txt` (sha256), a `README.md` for the tester, and `ui/` screenshots. Send that folder.

Each step leaves a markdown artifact in `docs/`, so the next step (or the next person) picks up where it stopped:

| ID | What | Where |
|---|---|---|
| `R-<n>` | Roadmap item | `docs/roadmap/v<x.y.z>.md` (the version that ships it), or `later.md` |
| `BS-<n>` | Brainstorm | `docs/brainstorms/` |
| `UX-<n>` | UI/UX design | `docs/designs/` |
| `P-<n>` | Plan | `docs/plans/` |
| `B-<n>` | Bug report | `docs/bugs/` |
| `BL-<n>` | Backlog idea, pending decision or work left for later | `docs/backlog/` |

Brainstorms, plans and bug reports start as untracked files in your checkout. `/yay:implement` and `/yay:fix` carry them into the work's branch, so they're committed with the code they describe.

The gates are soft, and each change gets as much planning as it needs:

| Lane | When | What you get |
|---|---|---|
| **tiny** | one or two files, about 30 lines, no customer-visible decision | `/yay:implement "rename the Gift note label"`: a branch, a commit and a PR. No plan file. |
| **plan** | everything else | a plan first (Goal, Decisions, Tasks, Verify, Risks), then the build |

Claude picks the lane and says which one it chose. To change it, say so.

How strict a repo is can be set in `.yay/config.json` (or for yourself in `.yay/local.json`): `"workflow": { "strictness": "standard" | "strict" }`. A **strict** repo has no tiny lane, asks before any plan change, and blocks on commit style. The safety blocks are the same in both.

**Done means checked.** A plan's Verify items written as ``- `<command>` → <expected>`` are run by `yayh verify P-<n> --run` before the PR, so "it works" is checked by the machine, not just claimed.

**Lessons.** When something gets in the way (a hook, a missing tool, a blocked item), Claude logs one line with `yayh lessons add`. `/yay:knowledge-update` turns the ones that keep coming back into knowledge, and lists the ones about the kit for this repo. You can still skip a brainstorm for an obvious change, or fix a tiny bug without `/yay:debug`.

### Tests: which layer for each task
```text
/yay:test-init                             # once per repo: PHPUnit + Brain Monkey, WP/Woo integration in wp-env, JS runner, baseline tests
/yay:test "tier discount rounding"         # tests for one behaviour, at the layer that proves it
yayh test run all --id=P-4                 # unit, integration (when Docker runs) and js tests tagged P-4
```
You don't choose the layer; the agent does, for each risk, going down a ladder (`reference/testing.md`):
- **unit:** logic, with WordPress stubbed
- **integration:** hooks, storage, REST, HPOS, real WooCommerce objects, in wp-env's separate tests site
- **js:** front-end logic and components
- **e2e:** only what a browser alone can show
- **manual:** a written check, when nothing else fits

`/yay:plan` ends each Verify check a test proves with its layer (`(unit)`, `(integration)`, `(js)` or `(e2e)`), `/yay:implement` writes and runs them, and `/yay:fix` tests at the layer of the root cause. Two layers only when there are two different risks.

### Browser tests (e2e)
```text
/yay:e2e-init                              # once per repo: scout the flows, Playwright + wp-env in tests/e2e, seed, baseline specs, CI
/yay:e2e "customer redeems points at checkout"   # a spec for one flow, run against this checkout's own site
/yay:e2e --run=@P-4                        # run the specs that prove P-4 (and triage failures)
```
It's targeted. `/yay:plan` marks `(e2e)` only the Verify checks a browser alone can prove, usually 0–2, and reads the Flows table in `docs/knowledge/e2e.md` for the specs a change touches. `/yay:implement` writes and runs those specs, tagged `@P-<n>`. `/yay:fix` adds an `@B-<n>` regression spec only when the bug is a click path a unit test can't catch. `/yay:release` runs the full suite. Every checkout and worktree gets its own wp-env site and port (`yayh e2e status`), and specs never touch your real local site. Docker must be running; without it, specs are written and marked *not run*.

## 4. Code rules (loaded into every session)

The plugin loads [`plugins/yay/reference/code-rules.md`](plugins/yay/reference/code-rules.md) into every session in a yay repo:
- **Reuse before you write.** `yayh code find <verb> <noun>` and `docs/knowledge/helpers.md` show what already exists.
- **Keep diffs small.**
- **Comments:** WPCS docblocks yes. No new, grown or reworded comments unless the code they describe changed, and nothing explaining other files.

Two things check this, and neither blocks:
- after each edit, a hint when a new function looks like an existing one, or an edit only touches comments
- the review before every PR (below)

Each new public name (a hook, option, meta key, REST route or shortcode) goes under **Decided** in the PR with the reason for it, since other code will depend on it.

### Review before every PR

Before each PR, `/yay:implement` and `/yay:fix` run Claude Code's built-in `/code-review`, which reads the repo's `REVIEW.md` (kit-owned, synced by `/yay:harness-update`), then `/simplify` for reuse and dead code. `REVIEW.md` asks for:
- logic bugs
- security gaps: nonces, capabilities, escaping, sanitizing, `$wpdb->prepare`
- WooCommerce compatibility: HPOS, block checkout, the PHP floor
- Pro code that reaches Free
- data that upgrades or uninstall would lose
- duplicated helpers, unused code, and comment churn

Each finding cites `file:line` and the input that breaks. A **blocker** (a security hole, or data lost or corrupted) is fixed before the PR, or the PR opens as a draft with the blocker first. Other findings are fixed or answered in the PR's "Review" section, and open questions go to the human reviewer. You can run it yourself at any time from the repo: `/code-review medium origin/<base>...HEAD`. Give it a commit range: with a path or uncommitted changes it skips `REVIEW.md`.

### Asking less, blocking less

Skills ask at most **one round of 1–3 questions**, and only the hardest ones: decisions that are expensive to undo (one-way doors), or that only you can make. Before asking, Claude reads the code and docs and checks what's still unclear (the reading of the request, what customers see, Free or Pro, data, money, scope). Every option comes with its proof (`file:line`, an item id, a doc) or says plainly that it's a judgment call. Claude decides the rest and lists it under **Decided** in the report or PR, each with why, so you can overrule anything afterwards. Skills never stop to confirm a default, a version, a draft or the next step. Finished work is pushed and its PR opened without asking (say so, or pass `/yay:implement --no-pr`, to keep it local and get the commands instead). Deleting, overwriting and pushing tags are the only things that always wait for a yes. The rules are in [`plugins/yay/reference/asking.md`](plugins/yay/reference/asking.md); how work ends (push, PR, `Next:`, result icons) is in [`plugins/yay/reference/reporting.md`](plugins/yay/reference/reporting.md).

### Parked decisions and later work

Planning and building never stop for a call nobody can make yet. Claude builds a sensible default and writes a **decision note**, `BL-<n>` in `docs/backlog/` with `kind: decision` and the `default:` it built. Work found along the way that the plan doesn't cover becomes a **deferred note** (`kind: deferred`). Before `/yay:plan`, `/yay:implement` or `/yay:fix` works on a plan, it runs `yayh backlog open --for=<id>` and settles the notes it now can into the plan: a decided answer replaces the default, and deferred work that fits becomes tasks. The rest stays open for the next plan that touches the same work. To answer one yourself, run `yayh backlog settle BL-<n> decided "<answer>"`, and the next plan on that item builds your answer. The PR lists every note under "Open decisions and later work".

## 5. Git rules (hooks enforce these)

- **Branches:** `<type>/<slug>`, e.g. `feat/express-checkout` or `fix/coupon-field-vanishes`. There's no owner prefix; the PR is assigned to you instead (`gh pr create --assignee @me`). Release branches are `chore/release-1-4-0`.
- **Commits:** [Conventional Commits](https://www.conventionalcommits.org), `type(scope): summary`, at most 72 characters, no final period. Trailers link the work: `Plan: P-4`, `Fixes: B-7`, `Roadmap: R-12`.
- **Blocked by the hooks:** commits on the base branch, `--no-verify`, leftover `yay:debug` markers in staged code, tags made outside `/yay:release`, hand edits to kit-owned or generated files, and a commit header that isn't `type(scope): summary` (the changelog is built from it).
- **Hinted, not blocked:** a header over 72 characters or ending in a period, a scope outside `git.scopes`, and a branch name that isn't `<type>/<slug>`. The commit stands; Claude amends it while it's still local.
- **Worktrees:** each task gets one under `.claude/worktrees/<slug>`. `/yay:release --tag-only` offers to remove the merged ones.
- **Pushing:** skills that finish work on a branch push it and open the PR, assigned to you, without asking. Say so (or pass `/yay:implement --no-pr`) to keep it local; the report then prints the push and PR commands. Tags stay local: `/yay:release` prints the command that pushes them. With no `origin` remote or no `gh` login, the work still finishes locally.

When a hook blocks something, its message says why and what to do instead. Claude reads it and corrects course. Don't work around it.

## 6. What you can and can't edit

| Owner | Files | How to change them |
|---|---|---|
| kit | The `yay:managed` block of `CLAUDE.md`, `.claude/rules/yay-*.md`, `.claude/settings.json`, `.github/pull_request_template.md` | Not by hand. Extra settings go in `.yay/settings.extra.json`; then run `/yay:harness-update`. Changes for every repo go into this kit. |
| kit, editable | `REVIEW.md`, `docs/yay-workflow.md` | Nothing blocks a hand edit, but `/yay:harness-update` then skips the file (`skipped-modified`), so it stops getting kit updates. |
| team | `.yay/config.json`: commands, editions, version files, package checks | Edit it in a PR, then run `/yay:harness-update`. |
| knowledge | The `yay:project` block of `CLAUDE.md`, `docs/knowledge/` | `/yay:knowledge-update`, or by hand. Keep the facts verifiable. |
| workflow | `docs/roadmap/`, briefs, brainstorms, designs, plans, bugs, backlog, releases | Through the skills. |

## 7. All 26 skills

| Skill | Most-used options |
|---|---|
| `/yay:go` | nothing (what's next), an id, or what you want in plain words |
| `/yay:ask` | a question, in any words: answered with proof, nothing changed |
| `/yay:issue` | an urgent request that isn't on the roadmap: drafted, then posted as a GitHub issue plus a backlog note |
| `/yay:setup` | `--check` |
| `/yay:harness-init` | `--dry-run`, `--keep=<path>`, `--reinit` |
| `/yay:harness-update` | `--check`, `--force` |
| `/yay:knowledge-init` | `--area=<path>`, `--force` |
| `/yay:knowledge-update` | `--all`, `--check` |
| `/yay:roadmap` | what to do, in words; `--status`, `--target=1.5.0`, `--brief=R-<n> "<notes>"`, `--research`, `--plugins=a,b` |
| `/yay:brainstorm` | `R-<n>\|BL-<n>\|B-<n>` or a topic, `--quick`, `--research` |
| `/yay:design` | `BS-<n>\|R-<n>\|P-<n>\|B-<n>`, `--quick`, `--check` |
| `/yay:plan` | `BS-<n>\|R-<n>\|B-<n>\|UX-<n>`, `--check`, `--split` |
| `/yay:implement` | `P-<n>`, `"<requirement>"` or `R-<n>` (plans it first), `--task=T3`, `--no-pr`, `--no-review` |
| `/yay:debug` | the symptom, a log path or `B-<n>`; `--bisect=<good-ref>`, `--repro`, `--quick` |
| `/yay:fix` | `B-<n>`, `--hotfix` |
| `/yay:test-init` | `--no-integration`, `--no-run` |
| `/yay:test` | `P-<n>`, `B-<n>`, `Class::method`, `"<behaviour>"`, `--run=<layer>`, `--triage` |
| `/yay:e2e-init` | `--no-run` |
| `/yay:e2e` | `P-<n>`, `B-<n>`, `"<flow>"`, `--run=@P-4`, `--run=all`, `--triage` |
| `/yay:changelog` | `<version>`, `--dry-run` |
| `/yay:release` | `--bundle`, `minor`, `--dry-run`, `--wp-tested=X.Y`, `--wc-tested=X.Y`, `--tag-only`, `--hotfix`, `--wporg` |
| `/yay:whats-new` | `<version>`, `--dry-run`: a release page for merchants |
| `/yay:wporg` | `--email`, `--zip=<path>`, `--report-only`: the WordPress.org pre-review of a plugin |
| `/yay:wporg-theme` | `--ticket`, `--zip=<path>`, `--report-only`: the same for a theme |
| `/yay:archive` | `--dry-run` |
| `/yay:cleanup` | `--here`: removes local test sites of finished work |

Every skill shows its full option list as you type it, and explains each option at the top of its `SKILL.md`.

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| Something's missing (a tool, Docker, dependencies) | `yayh doctor` lists every check with its fix; `/yay:setup` does the safe ones. |
| `/yay:` shows nothing | The plugin isn't installed: `claude plugin install yay@yayharness`, then restart `claude`. |
| "harness is outdated" at session start | `/yay:harness-update`. It only touches kit-owned files. |
| A commit is rejected | Read the hook's message. Usually you're on the base branch, the header isn't `type(scope): summary`, or a `yay:debug` marker is left in the code. A long header or an unknown scope only gets a hint. |
| Two branches created the same ID | `/yay:implement` and `/yay:fix` check this before the PR (`yayh id conflicts`), and the later branch renumbers. |
| "version files disagree" | Run `yayh version list`, then fix them through `/yay:release`, or correct `versionFiles` in `.yay/config.json`. |
| The build fails a check | `/yay:release` says which file and why. Fix the package script or `package.forbidden`, never the zip. |
| The release asks about the size | The zip moved more than 25% or 1 MB against the last release, or has a file over 2 MB. The report lists the largest files. Tune it with `release.sizeChangePct` / `sizeChangeKb` / `largeFileKb`. |
| The UI check is skipped | It needs `/yay:e2e-init` (wp-env and Playwright installed) and Docker running. Without them, the release lists the plugin's links from the code and asks you to click each one on a test site. |
| Wrong Node version for builds | Add `.nvmrc`. `yayh run` uses it through nvm. |
| JSON errors from `yayh` | Install `jq`, or force an engine with `YAY_JSON_ENGINE=php`. |

## 9. Updating the kit

Kit changes go through a PR on this repo, checked with `claude plugin validate plugins/yay`. Bump the version in `plugins/yay/.claude-plugin/plugin.json` and add a `plugins/yay/CHANGELOG.md` entry. After that, `/yay:harness-update` in each repo shows what changed. Teammates update with `claude plugin marketplace update yayharness && claude plugin update yay@yayharness`.
