---
id: P-10
title: Yay board: see and run work across the plugins (tmux and web)
status: done
from: BS-6
roadmap:
design:
type: feat
branch: feat/p-10-yay-board-see-and-run-work-across-the-plugins
pr: 103
editions: [free, pro]
created: 2026-12-02
---
# P-10 Yay board: see and run work across the plugins (tmux and web)

## Goal
A dev, lead or PO sees a plugin's sprint and every item's state in one place, and acts on it there instead of in git and by hand-started sessions (BS-6, decided: one shared core with two interfaces, a tmux board and a local web board, built together).

Done means:
- `yayh board data` lists the current repo's items, one row each: plugin, sprint, id, stage, size, title, next command, PR, CI, owner (PR author), session state. `--repos=all` or `--repos=a,b` adds the sibling plugins `yayh roadmap peers` finds.
- `yayh session start <id>` opens a tmux window `<slug>/<id>` (tmux reads `:` as a target separator) in the item's checkout running `claude "<yayh next id>"`. It switches to the existing window instead of opening a second one. `jump`, `list` and `stop` work, and a session's state (running, waiting, idle, ended) is known from hooks.
- `yayh board` in tmux shows the board with fzf: Enter starts or jumps, ctrl-o opens the PR, ctrl-r refreshes, ctrl-a shows all plugins, and typing filters (plain letter keys would eat the filter). Without fzf it falls back to a numbered menu.
- `yayh board --web` serves a kanban on 127.0.0.1. Anyone on it can:
  - start, jump to and stop sessions;
  - add, move, retarget and drop roadmap items, and request a brief.
- Roadmap edits collect into one docs PR per repo that waits for a dev's review; nothing merges on its own. The layout was approved as a mockup before the server was wired.
- With no tmux, fzf or gh, each command says what's missing instead of failing. `yayh doctor` reports tmux and fzf.

## Non-goals
- **The queue** (headless `claude -p` runs, concurrency limit, gates, notifications): BL-2.
- **Opening the board on a phone** (Tailscale or a Cloudflare Quick Tunnel with a key): BL-3. Answering a waiting session from a phone already works through Remote Control in the Claude app.
- A phone layout. The web board only has to stay usable in a narrow laptop window.
- Editing plans, brainstorms or code from the board. Roadmap items are the only thing it writes.

## Findings
1. `yayh status` already gives one TSV row per item across every worktree (scope, id, stage, next, title; `plugins/yay/lib/status.sh:80`). `yayh next <id>` gives the one command for an item (`:197`). Both take about 0.8 s in YayExtra.
2. `yay_roadmap_peers` (`plugins/yay/lib/roadmap.sh:699`) lists the sibling plugin folders with a `harnessed` flag and a path. From YayExtra it finds 12 harnessed repos.
3. Roadmap writes already have commands: `yay_roadmap_add|move|set|check|render` (`roadmap.sh:263-428`). `yay_roadmap_branch` (`:1165`) picks the docs branch and worktree. `yay_pr_open` (`plugins/yay/lib/flow.sh:158`) opens the PR, or prints the commands when it can't push.
4. Hooks read their JSON input through `hook_get` (`plugins/yay/hooks/_hook.sh:13`). `hook_use_repo` exits 0 outside a yay repo, so a new hook costs nothing in other repos. `hooks.json` has no Notification, Stop, UserPromptSubmit or SessionEnd entries yet.
5. `yay_doctor` prints `status check detail fix` rows through `_yay_doc` (`plugins/yay/lib/doctor.sh:7`).
6. Node is already required for wp-env, and the JSON engine accepts it (`plugins/yay/lib/common.sh:94`). The kit ships no Node code yet, so the web server must use built-in modules only.
7. Tests are bash functions in `tests/unit/test_*.sh`, run by `tests/run.sh`. `tests/unit/test_hooks.sh` feeds hook JSON on stdin with jq.

## Approach
- **State lives outside the repos.** Everything is kept in `~/.yay/` (override with `YAY_HOME`):
  - `sessions/<session_id>.tsv` (one line: session repo slug branch cwd item pane state updated, so bash reads it without a JSON engine)
  - `cache/board/<repo>.tsv` (items, 30 s) and `cache/board/<repo>.gh.tsv` (PRs and CI, 120 s)
  - `board.token` (mode 0600)

  Nothing new is committed and nothing is stored on GitHub.
- **Which checkout a session runs in:**
  - the worktree of the item's branch, when it has one (plan or bug `branch:` found in `git worktree list`);
  - otherwise the repo root, where brainstorm, plan and implement start today. `/yay:implement` makes its own worktree as it does now.
- **Linking a session to an item.**
  - `session start` sets `YAY_ITEM=<id>` and `YAY_REPO_SLUG=<slug>` in the window's environment, and the hooks copy them into the session file. A session started by hand has no `YAY_ITEM`, so the hook falls back to the `here` row of `yayh status`.
  - States: SessionStart and UserPromptSubmit mean `running`, Notification means `waiting`, Stop means `idle`, SessionEnd means `ended`.
  - `list` treats a session whose `$TMUX_PANE` no longer exists as `ended`.
- **tmux layout.**
  - One tmux session named `yay`, one window per item, the board in a window named `board`.
  - Outside tmux, `start` and `jump` print `tmux -CC attach -t yay` for iTerm2.
- **Web server** (`plugins/yay/board/server.js`, Node built-ins only).
  - It listens on 127.0.0.1 at port 4387 (`--port=`).
  - It prints `http://127.0.0.1:4387/#t=<token>`. The page keeps the token in sessionStorage and sends it as `X-Yay-Token`. Every `/api` call also checks the Origin and Host headers.
  - It runs `yayh` with `execFile`, never through a shell. Each argument is checked: the repo must be in the peers list, ids must match `^(R|P|BS|B|UX)-[0-9]+$`, and sprints must match `^([0-9]+|later)$`.
- **One docs PR per repo.**
  - Before editing, the server looks for an open PR whose head starts with `docs/roadmap` (`gh pr list --json headRefName`). If there is one, it checks out that branch in the docs worktree; otherwise it uses `yayh roadmap branch`.
  - Edits run with `yayh roadmap add|move|set`, then `render` and `check`. Unsaved edits stay in that worktree.
  - Save commits `docs(roadmap): <summary>` with `git add -- docs/roadmap` and pushes. It reuses the open PR, or opens one with `yayh pr open -`.

## Tasks
- [x] T1 `yayh board data [--repos=all|a,b] [--refresh]`: [size: M]
  - runs `yayh status` and `yayh roadmap status` per repo in parallel, and adds the current sprint, PR and CI (`gh pr list --json number,headRefName,statusCheckRollup`) and the session state from `~/.yay/sessions`;
  - caches results as described in Approach;
  - prints TSV `repo sprint id stage size title next pr ci owner session`.

  Add it to `yayh` help.
  - Files: `plugins/yay/lib/board.sh` (new), `plugins/yay/bin/yayh`, `tests/unit/test_board.sh` (new)
  - Reuse: `yay_status`, `yay_roadmap_current`, `yay_roadmap_peers`, `yay_gh_logged_in`, `yay_json_get`, the fixture repos in `tests/fixtures/build.sh`
- [x] T2 Session tracking hooks. `hooks/session-track.sh` (new) handles SessionStart, UserPromptSubmit, Notification, Stop and SessionEnd. It writes `~/.yay/sessions/<session_id>.tsv` (session, repo, slug, branch, cwd, item, pane, state, updated) through a temp file and `mv`, and finishes in under 100 ms. It never blocks: it always exits 0. Register it in `hooks.json` next to the existing SessionStart hook. [size: M] [after: T1]
  - Files: `plugins/yay/hooks/session-track.sh` (new), `plugins/yay/hooks/hooks.json`, `tests/unit/test_hooks.sh`
  - Reuse: `hook_get`, `hook_use_repo` (`plugins/yay/hooks/_hook.sh`), `yay_mktemp`
- [x] T3 `yayh session start|jump|list|stop`: [size: M] [after: T2]
  - `start <id> [--repo=<slug>]` resolves the checkout (Approach), creates the `yay` tmux session if it's missing, and opens or reuses the `<slug>/<id>` window with `YAY_ITEM` and `claude "<yayh next id>"`;
  - `jump` selects the window;
  - `list` prints TSV `session repo item state pane updated`, after the dead-pane check;
  - `stop` kills the window, but only with `--yes`;
  - with no tmux it prints what's missing and exits 1.

  The test puts a stub `tmux` in PATH.
  - Files: `plugins/yay/lib/session.sh` (new), `plugins/yay/bin/yayh`, `tests/unit/test_session.sh` (new)
  - Reuse: `yay_next`, `yay_status`, `yay_roadmap_peers`
- [x] T4 `yayh doctor` checks: [size: S] [tier: veryfast]
  - `tmux` and `fzf`: warn with `brew install tmux` / `brew install fzf`;
  - `node`: already covered by the json row, so only the board's `--web` hint needs it.
  - Files: `plugins/yay/lib/doctor.sh`, `tests/unit/test_doctor.sh`
  - Reuse: `_yay_doc`
- [x] T5 `yayh board` (tmux interface): [size: M] [after: T3]
  - an fzf list grouped repo → sprint → stage, with a session badge;
  - the preview shows `yayh artifact context <id>`, the PR and CI;
  - keys: Enter = `session start` (which jumps when the window exists), ctrl-o = `gh pr view --web`, ctrl-r = `--refresh`, ctrl-a = all repos, ctrl-t = this repo; typing filters;
  - it reloads every 5 s from `board data`;
  - without fzf, a numbered `select` menu.
  - Files: `plugins/yay/lib/board.sh`, `tests/unit/test_board.sh`
  - Reuse: T1's `board data`, T3's `session start`
- [x] T6 Kanban mockup in `plugins/yay/board/`, reviewed by the user before T7. [size: M] [after: T1]
  - Static `index.html`, `app.js` and `style.css` that render a `fixtures.json` taken from a real `board data` run.
  - Layout:
    - one column per stage;
    - cards showing the id, title, size, owner, PR and CI, and a session badge;
    - a sprint header with dates and capacity used;
    - slipped items marked;
    - a repo picker (default: the current repo).
  - Actions on each card: Start, Jump, Stop, Move, Retarget, Drop, Brief. Add sits at the top of the board. Save → PR is shown with a count of unsaved edits.
  - It must stay usable at 900 px wide and support light and dark themes.
  - Publish it as a private Artifact for the review. Stop here until the user approves it.
  - Files: `plugins/yay/board/index.html` (new), `plugins/yay/board/app.js` (new), `plugins/yay/board/style.css` (new), `plugins/yay/board/fixtures.json` (new; removed after approval, since it holds real roadmaps and the kit is published)
- [x] T7 `yayh board --web [--port=4387]`. Start `server.js`: [size: L] [after: T6] [risk: 3]
  - read routes: `GET /api/board?repos=` returns `board data` as JSON, `GET /api/sessions`;
  - session routes: `POST /api/session/start|jump|stop`;
  - static files from `board/`;
  - the token, Origin and Host checks and the argument checks from Approach.

  `app.js` switches from the fixture to the API. The test starts the server on a random port and uses curl to check:
  - no token → 401;
  - a wrong Origin → 403;
  - a bad id → 400;
  - board JSON → 200.
  - Files: `plugins/yay/board/server.js` (new), `plugins/yay/board/app.js`, `plugins/yay/lib/board.sh`, `tests/unit/test_board_web.sh` (new)
  - Reuse: T1 and T3 commands, called with `execFile`
- [x] T8 Roadmap actions on the web (`plugins/yay/board/server.js`, `plugins/yay/board/app.js`): [size: L] [after: T7] [risk: 3]
  - `POST /api/roadmap` with `{repo, op: add|move|retarget|drop, …}` runs the matching `yayh roadmap` command in the docs worktree (one open docs PR per repo, as in Approach), then `render` and `check`. On a check error it rolls back with `git checkout -- docs/roadmap` and returns the error;
  - `POST /api/roadmap/save` commits, pushes and reuses or opens the PR (no auto-merge);
  - Brief = `session start` with `/yay:roadmap --brief=R-<n>`;
  - the page shows unsaved edits and the PR link.
  - Files: `plugins/yay/board/server.js`, `plugins/yay/board/app.js`, `tests/unit/test_board_web.sh`
  - Reuse: `yay_roadmap_branch`, `yay_roadmap_add|move|set|render|check`, `yay_pr_open`
- [x] T9 Docs (`plugins/yay/reference/board.md`, README, CHANGELOG, `/yay:go`): [size: S] [risk: 1] [after: T8]
  - `reference/board.md` (new): setup (`brew install tmux fzf`, iTerm2 `tmux -CC`), the commands, the web board and its security, the state in `~/.yay`;
  - a README section;
  - a CHANGELOG entry;
  - the `/yay:go` and `/yay:roadmap --status` reports mention `yayh board`.
  - Files: `plugins/yay/reference/board.md` (new), `plugins/yay/README.md`, `plugins/yay/CHANGELOG.md`, `plugins/yay/skills/go/SKILL.md`

**Decided (2026-12-03):** roadmap editing from the board (move, retarget, drop, add, Save → PR) was built, then removed at the user's request: the board only reads the roadmap, and `/yay:roadmap` stays the one way to change it. Its tasks and Verify items below are kept as history.

**Decided (2026-12-03):** the Now and Roadmap tabs became one Desk-like page at the user's request: a card per plugin headed by its target version with its sprints as chunks, and a rail (Needs you, Ready, Working, Waiting). `board data` now returns shipped items (stage `shipped`) for the counts, and the server answers from the last board it read.

**Decided (2026-12-03):** each item runs in its own tmux session `yay-<slug>-<id>` instead of a window in the shared `yay` session, at the user's request: iTerm2's `tmux -CC attach` shows every window of a session, so opening one item opened them all. Windows left in the `yay` session still count.

**Decided (2026-12-03):** the queue (BL-2) is followed by P-11 (BS-7): `yayh session run` runs a sprint's items one at a time, waiting for the user on every question, by step or by item, with stacked PRs for items that depend on an open one.

## Verify
- ✅ `./tests/run.sh board session hooks doctor` → exit 0
- ✅ `bash -n plugins/yay/lib/board.sh plugins/yay/lib/session.sh plugins/yay/hooks/session-track.sh` → exit 0
- ✅ `node --check plugins/yay/board/server.js` → exit 0
- ✅ `jq -e '.hooks.Notification and .hooks.Stop and .hooks.SessionEnd and .hooks.UserPromptSubmit' plugins/yay/hooks/hooks.json` → exit 0
- ✅ `board data` lists only the current repo by default; `--repos=all` adds every harnessed peer; a second call within 30 s uses the cache (unit)
- ✅ With gh logged out, `board data` still prints rows with empty PR and CI columns and a warning (unit)
- ✅ `session start R-2` twice opens one window, and the second call selects it (stub tmux); a session whose pane is gone lists as `ended` (unit)
- ✅ Session hook: a Notification sets `waiting` and Stop sets `idle`. Outside a yay repo it writes nothing, and it exits 0 on bad input (unit)
- ✅ Web: no token → 401; a foreign Origin → 403; `id=R-1;rm` → 400; with the token → 200 JSON (unit, curl)
- ✅ Web roadmap: a move that breaks `roadmap check` rolls back and returns the error; two edits then Save make one commit and one PR; a second Save adds to the same PR (unit, stub gh)
- ⬜ In iTerm2 with `tmux -CC attach -t yay`, `yayh board` → Enter on an item opens a tab running Claude on its next command, and Enter again jumps back to it
- ✅ The mockup (T6) is approved by the user before T7 starts
- ⬜ In the browser, a lead moves R-3 to Later and saves. A docs PR opens and is not merged, and the board shows it on the card.

## Risks
- **The web server can run commands on the dev's machine.** It's limited to 127.0.0.1, the token, the Origin and Host checks, `execFile` with checked arguments and a fixed set of actions. Rollback: `--web` is opt-in, so stop the server.
- **Two sessions on one checkout.** `session start` reuses the window, but a `claude` started by hand in the same folder still gets around it. The card shows both sessions so it's visible.
- **Hooks run in every yay repo session.** `session-track.sh` must stay fast and silent, and always exit 0. If it misbehaves, rollback is removing its entries from `hooks.json` in a patch release.
- **Docs PR conflicts.** A lead and a dev editing at once share the one open docs PR. A conflict with base still needs a dev to resolve it in git.
- **gh rate limits** are covered by the 120 s cache and a refresh only on request.
- **Stale session state** after a killed terminal is caught by the dead-pane check. An idle session left open shows `idle` until it's closed.
- **The kit repo has no `.yay/config.json`**, so `yayh artifact new` can't run here. BL-2 and BL-3 were written by hand.
- Open: BL-2 the queue, BL-3 opening the board on a phone.
