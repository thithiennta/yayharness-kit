---
id: BS-6
title: Yay board: see and run work across the plugins (tmux and web)
status: decided
from:
decision: Shared core + tmux board and web board together
created: 2026-12-02
---
# BS-6 Yay board: see and run work across the plugins (tmux and web)

## Problem
A dev who works on a plugin's roadmap has to:
- open git or the `docs/roadmap/` files to see which items are in the sprint and what state they're in;
- then start every Claude session by hand: `cd` into the right repo and worktree, and type the right skill (`/yay:brainstorm --from=R-2`, `/yay:implement P-4`…).

Nothing shows all 13 plugins at once, nothing shows which sessions are running or waiting for an answer, and none of this can be automated.

What already exists (checked 2026-12-02):
- **Status per repo.** `yayh status` prints, across every worktree, one TSV row per item: scope, id, stage, next command, title. In YayExtra it takes 0.8 s, e.g. `sprint R-2 brainstorm /yay:brainstorm --from=R-2 Honest Free/Pro labels…`.
- **Next step.** `yayh next <id>` gives the one command that moves an item forward, the same pick `/yay:go` makes.
- **Sprint summary.** `yayh roadmap status` prints the current sprint, counts by status and pace.
- **Finding the other plugins.** `yayh roadmap peers` (`lib/roadmap.sh:698`) lists the sibling plugin folders. From YayExtra it finds 12 harnessed repos in `Local-Sites/yaydevs/app/public/wp-content/plugins/`.
- **Worktrees.** `yay_worktree_create` (`lib/git.sh:183`) puts each branch at `.claude/worktrees/<slug>`.
- **Hooks.** The plugin's `hooks/hooks.json` has only SessionStart, PreToolUse and PostToolUse. No hook records which sessions exist.

Assumptions:
- The team uses iTerm2 and tmux (the user said so).
- Git stays the source of truth. The board only reads it and starts sessions; it never edits roadmap files.
- tmux isn't installed on this machine, so `yayh doctor` should check for it.

## Direction
**One shared core with two interfaces built at the same time: a tmux board for devs and a local web board that leads and POs can also read (decided 2026-12-02).** Size L overall, plus the queue.

1. **Data: `yayh board data`.** It runs `yayh status` and `yayh roadmap status` in every repo from `roadmap peers`, in parallel. It adds the open PR and its CI result from `gh pr list --json`. It prints one TSV row per item: plugin, sprint, id, stage, next command, title, PR, CI, session. Results are cached for a short time, because 12 repos × 0.8 s is too slow to recompute on every keypress.

2. **Sessions: `yayh session start|jump|list|stop`.**
   - `start <repo> <id>` resolves the worktree the item's skill would use, then opens a tmux window named `<plugin>:<id>` in that folder with `claude "<yayh next id>"`. If a window for that id already exists, it switches to it instead of opening a second one.
   - New plugin hooks (SessionStart, Notification, Stop, SessionEnd) each write `~/.yay/sessions/<session_id>.json`: repo, branch, item id (from `yayh status` "here"), `$TMUX_PANE`, a state (`running`, `waiting` when the Notification hook fires, `idle`, `ended`) and the time of the last event.
   - `list` drops sessions whose tmux pane no longer exists, so a crashed session doesn't stay "running".
   - With iTerm2's `tmux -CC`, each window shows up as a native tab, and `jump` just selects that window.

3. **Board: `yayh board`.**
   - Run inside a tmux window named `board`. It shows items grouped by plugin → sprint → stage, each with its session state.
   - It uses `fzf` for the list and a preview pane (the item's acceptance and brief from `yayh artifact context`, plus PR and CI). Without fzf it falls back to a numbered menu.
   - Keys: Enter starts the session or jumps to it, `p` opens the PR, `r` refreshes, `/` filters by plugin or stage. It refreshes every few seconds from the session files.

4. **Web: `yayh board --web`, the main interface for everyone.**
   - A small Node server on localhost (node is already needed for wp-env), with no npm dependencies. Leads and POs install it on their own machines like devs do (`/yay:setup`).
   - By default it shows only the current repo. A plugin picker adds the others.
   - The kanban has to be easy to read at a glance, so the web view gets a `/yay:design --mockup` (UX-n) before it's built:
     - one column per stage;
     - cards that show the id, title, size, owner, PR and CI, and a session badge;
     - sprint and capacity across the top;
     - slipped items marked.
   - Everyone can act on it:
     - **Roadmap actions (lead, PO, dev):** add an item, move it to another sprint or Later, retarget, drop, and request a brief. Each one calls `yayh roadmap add|move|set` on the docs branch from `yayh roadmap branch`. The changes collect into one "Save → PR". Git stays the source of truth, and nothing is written outside it.
     - **Session actions (anyone with tmux and Claude):** Start, Jump, Stop, calling `yayh session`.
   - It's safe because it listens on 127.0.0.1 only, needs a token printed at startup, and checks the Origin header.
   - Its layout stays usable on a narrow window (laptop split screen); a phone layout is not a goal yet.
   - **Not in this version: the board on a phone (decided 2026-12-02).** The board is reachable only on the machine it runs on.
     - A later version can add phone access without changes to the board, because it already listens on 127.0.0.1 behind a token. The candidates are Tailscale (`tailscale serve`, private, free, needs the app on the phone) or a Cloudflare Quick Tunnel with a key in the URL fragment (nothing to install on the phone, but public and its URL changes).
     - Answering a waiting session from a phone already works today through Claude Code Remote Control in the Claude app, with no work here.

5. **Later, the queue: `yayh board run <ids…>`.**
   - It starts each item headless (`claude -p "<next command>"`), still inside its own tmux window so a dev can watch or take over.
   - At most N sessions run at once.
   - It stops at a gate: after a brainstorm or plan, until a human decides.
   - It notifies (terminal bell or `osascript`) when a session is waiting or a PR is open.

Why this one:
- Devs live in tmux and iTerm2. The tmux board is one more tab, and starting or jumping to a session is one key.
- Leads and POs need to see the board and act on it from their own machines (the user's answers), so the web view is part of the first version and carries the roadmap actions.
- Both interfaces sit on the same bash core (`board data`, `session`), which reuses `yayh status`, `next` and `peers` without change. Neither interface holds its own logic, so they can't disagree.

What would change my mind:
- If the team doesn't use the tmux board after trying it, put the effort into the web view instead.

## Discarded
- **B. The web board only, with no tmux board.** Devs would leave the terminal to start a session that then opens in tmux anyway.
- **Tmux board first, web board later.** It doesn't work for leads and POs, who need to see the board now.
- **C. A static HTML page or Artifact snapshot.** Good for a lead to read, but it can't start or jump to sessions on the dev's machine. Better as a `/yay:report` add-on than as the board.
- **D. Sync to GitHub Projects or Trello and start sessions from there (`@claude` Actions or the cloud).** That makes two sources of truth that drift. Cloud sessions also lose the local worktrees, wp-env and branchpress sites.
- **Phone access in this version (Cloudflare Tunnel, Tailscale, or a Quick Tunnel with a key).** Dropped to keep the first version small. A named Cloudflare Tunnel also needs a domain the team doesn't have.
- **E. A full-screen TUI app in Go or Rust.** Nicer than fzf, but it's a binary to build and ship for every machine, and the kit is bash.

## Risks and edge cases
- **Two sessions on one worktree.** Both edit the same branch. `session start` must jump to the existing session and refuse a second one; a plain `claude` started by hand still gets around this.
- **Test-site ports.** Several implement sessions at once each want a wp-env or branchpress site. The queue's limit on concurrent sessions should respect the ports and RAM branchpress can give.
- **Stale state.** A killed terminal never fires SessionEnd. Checking that the pane is alive, plus a timeout on the last event, keeps the board honest.
- **Speed.** `gh` calls across 12 repos hit rate limits and feel slow. Cache them, and fetch PR and CI only on refresh, not on every keypress.
- **Repo layout.** `roadmap peers` only finds sibling folders. A dev whose repos live elsewhere needs a list in config, e.g. `~/.yay/board.json` with repo paths.
- **Machines without tmux or fzf.** `yayh doctor` checks for both. The board says what's missing instead of failing.
- **Cost of the queue.** Headless runs spend tokens without anyone watching. The queue needs explicit ids (never "all"), a limit, and the gates.
- **Web security.** The endpoint runs commands: it needs the token and the Origin check.
- **Roadmap edits from several people.** A lead and a dev moving items at the same time each open a docs PR, and those PRs can conflict on the same sprint file. Keep one open docs PR per repo (add to it, don't open a second), and run `yayh roadmap check` before saving.
- **GitHub free plan.** The board stores nothing on GitHub and uses no Actions minutes; everything runs locally. It only reads PRs and CI (cached, one `gh` call per repo on refresh, well under the 5,000 calls an hour limit) and opens docs PRs the way `/yay:roadmap` already does.
- **Hooks in every repo.** Session hooks ship in the plugin's `hooks.json`, so every yay repo gets them with no harness update. They must stay fast (under 100 ms) and never block a session.

## Open questions
- Decided 2026-12-02: the board shows the current repo by default, with a picker to add the others. Leads and POs install it locally.
- Decided 2026-12-02: a lead's or PO's roadmap PR waits for a dev to review it. It doesn't merge on its own.
- Decided 2026-12-02: each person runs the board on their own machine. There's no phone access in this version.
