# The Yay board

One place to see a plugin's sprint and every item's state, and to act on it: start or reopen the Claude session for an item. Git stays the source of truth. The board reads `docs/roadmap/`, the plans, brainstorms and bugs, and GitHub's PRs and checks; it never changes the roadmap (use `/yay:roadmap` for that). The only thing it writes to a repo is the claim branch below.

## Setup (once per machine)

```bash
brew install tmux fzf      # yayh doctor checks both
gh auth login              # PR and CI columns; without it they stay empty
```

Each item's Claude runs in its own tmux session, `yay-<plugin>-<id>`, so iTerm2's tmux integration shows just that item: `tmux -CC attach -t yay-yaycheckout-R-5`. The board opens it for you.

## Where to run it

Anywhere. Inside a plugin repo the board opens that plugin; anywhere else it opens the last plugin it opened (remembered in `~/.yay/board.last`). `--repo=<slug|path>` picks one: a path, or a plugin next to this or the last repo, such as `yayh board --web --repo=yayreviews`. The first time on a machine, run it inside a plugin repo or with `--repo=<path>`.

## In the terminal: `yayh board`

Ideally in a tmux window. It lists that repo's items (fzf, with a preview of the item, its brief, PR and checks):

| Key | Does |
|---|---|
| Enter | Start Claude on the item's next step, or jump to its session when it already runs |
| ctrl-o | Open the item's PR in the browser |
| ctrl-r | Refresh now (it also reloads every 5 s) |
| ctrl-a / ctrl-t | All plugins next to this one / this plugin only |
| typing | Filter |

Without fzf it shows a numbered menu. The list refreshes through fzf's local listen port, which only accepts calls carrying a key made for that run.

## In the browser: `yayh board --web`

```bash
yayh board --web            # prints http://127.0.0.1:4387/#t=<token>; open that link
yayh board --web --port=4400
yayh board --web --install  # always on: starts at login, one link that keeps working
```

**Always on.** `--install` (once per machine) adds a launchd agent that starts the board at login on port 4387 (or `--port=`), for this plugin, and restarts it if it stops. Its token is kept in `~/.yay/board-token` (only you can read it), so the link it prints keeps working: bookmark it. From the plugin cache it runs the newest installed kit, so a plugin update reaches it at the next restart. `yayh board --web` on that port then just prints the link. The log is `~/.yay/board.log`; `--uninstall` removes the agent and the token.

It is one page for the plugins next to this repo, laid out like a desk. The first time, it asks which plugins to show; **Plugins** in the header changes that (kept in this browser). The header holds a one-line legend: each item is one dot, red when it needs you, amber when its PR waits for review, blue while it's worked on (or a teammate has it), a ring when it's ready to start in this sprint, dashed when it's not started, green when done. Under it, a red **Needs you** strip has a chip per plugin that needs you; a click shows only that plugin.

Each plugin is a card, the ones that need you first. The card heads with its **target version** (the lowest version still open in the current sprint) and how many of its items are done (shipped ones count), the current sprint with its capacity, then one line of what's happening: the question a session waits on, a session with no activity, failing checks, a session working, or the next item to start, with its button. Below it, each sprint is a chunk: "Sprint 1 · Done", "Sprint 2 · 5/7 done", Later with its count. The current sprint and any with a live session are open, the rest folded. Items keep the roadmap files' order (its priority), done or not, and each is one line (dot, id, title, what's already there while it's under way: Brainstormed, Planned, Building, In review, then the PR number); hover it for its id, size, version and state, and its actions are under `⋯`. A click on an item opens its drawer on the right: its size, version and sprint, what's happening with its button, and its stages (To do, Brainstorm, Plan, Build, Review, Done), each with its file on GitHub: the brief, the brainstorm (or bug), the plans and the PR. A file not on GitHub yet (its branch isn't pushed) shows its id without a link. The link (`#item=<slug>/<id>`) opens the same drawer, and Back or Escape closes it. Plugins with nothing open in their current sprint and no session fold into one line at the end.

The rail on the right has four tabs: **Needs you** (sessions that ask you something, with the question and how long they've waited; sessions running with no tool use for 20 minutes, `YAY_STALL_MIN`; sessions whose turn ended; PRs with failing checks), **Ready** (what can start in the current sprint), **Working** (live sessions and the queue) and **Waiting** (PRs in review and items a teammate has). The tab title counts what needs you, and **Notify me** turns on a browser notification when a session starts waiting or goes quiet. The page answers at once with the last board the server read (kept in `~/.yay/cache/board/`, so a restart opens at once too) and refreshes behind it.

**Run several at once.** **Start next N** on the Ready tab starts the top items into the free slots (the group takes one item from each plugin in turn, so every plugin moves), or queues them when every slot is busy; any item's menu has **Add to the queue**. At most 3 sessions work at once on this machine (`yayh session max 4` changes it, right away and for this machine only; `YAY_MAX_SESSIONS` overrides it): one waiting for your answer or done with its turn frees its slot, so the queue moves while Claude waits on you. The board starts the next queued item when a slot frees up (every 15 s; the terminal board does it too). Each runs in its own tmux window like any other session, and the skills' own questions are where it stops for a person. The queue lives in `~/.yay/queue.tsv` and takes explicit items only, never "everything".

**Behind GitHub.** The board reads the files in your checkouts, so a roadmap PR merged on GitHub shows only once you pull. Every 2 minutes it fetches each plugin's base branch; when your checkout of it lacks commits, the plugin card says "dev is N commits behind GitHub" with **Pull**, which fast-forwards it (`yayh board pull <plugin>`). It refuses when the checkout has uncommitted changes or is on another branch: pull those yourself.

**Run a sprint.** **Run** on a sprint chunk runs its items one at a time, each in its own session like **Start**, so you can open any of them:
- **Brainstorm, Plan or Build the sprint:** one step for every item standing at it, then you start the next step yourself, so you can read all the brainstorms (or plans) side by side first.
- **Finish each item** (the orchestrator): every item at once, each taken from where it stands until its PR is ready to merge. The run picks each step from the rule table in `reference/orchestration.md` and starts it in the item's own session, up to `yayh session max` at a time, the item closest to merge first. It stops an item only at a gate: picking a brainstorm's direction, accepting a plan, a person's review comments, a rebase with a conflict, retargeting a stacked PR, and the merge. Other items keep going while one waits. Failing checks and bot comments get a follow-up step (`/yay:implement P-<n> --pr`) by themselves, and so does a base that moved (merged in when that is clean, never rebased or force-pushed). An item whose `depends:` names one not built yet waits for it (or builds on its open PR), and two items whose plans name the same file never build at once. A step that stalls or whose window closes is tried once more in a fresh session; failing again makes it a gate, with the last lines of its session saved in `~/.yay/runs/`. A step that ends its turn without moving the item, or a state no rule covers, goes to the one-shot advisor (`models.steps.advise`, `deep` by default): an answer that is cheap to undo is applied, any other becomes the gate's "Recommended:" line. Each gate shows on the plugin card with the button that settles it (**Accept plan**, **Open PR**, **Retarget**, **Answer**) and **Skip**, and the item counts in Needs you. **Log** shows what the run decided and why (`yayh session run --log`). Merging, releasing and replying to a person are never done for you. While a run goes, the **Run** button of that plugin's other sprints stays and offers only the run's mode: **Add to the run** adds that sprint's items (`yayh session run add --sprint=<n> --yes`). One run per machine, one plugin per run.

The confirm lists the items in roadmap order (an item after the ones its `depends:` names), the ones left out (a teammate claimed it or has a PR on it, or its session is already open here) and the chains. Only one item works at a time, and nothing is decided for you: when an item asks something, asks for a permission or ends its turn without finishing, the plugin card turns red ("Waiting for you at R-7: …") with **Answer** (its session), **Skip** (leave it and go on) and **Stop** (nothing new starts; the sessions stay). Once you answer and the item finishes, the run goes on by itself. A brainstorm is never planned until you picked its direction, and a plan is never built until a person accepted it: the strip says "accept P-5" with **Accept plan** (`yayh plan accept P-5`, which stamps `accepted: <date> <login>` in the plan). `/yay:plan` marks a plan `ready` when its checks pass; that isn't acceptance. Starting `/yay:implement P-5` yourself still builds it. One run per machine, in tmux session `yay-run`, with its state in `~/.yay/run.tsv`; after a restart `yayh session run --continue` picks it up. It costs what starting each item by hand costs.

**Code in another plugin.** An item with `- repo: <plugin>` on the roadmap (R-13 of Brandy keeps its code in Brandy Blocks) is brainstormed and planned in its own repo, with the plan written in that plugin (`roadmap: <this plugin>:R-13`), and built there. The board shows that plugin's PR on the item. A finished plan whose PR is still open is in **Review**: `yayh next` and the board point at the PR (checks failing, changes requested, waiting for review, ready to merge).

From a terminal: `yayh session run <brainstorm|plan|build|items> --sprint=<n>|--target=<v>` lists what it would run, `--yes` starts it, and `--status`, `--log`, `--skip[=<id>]`, `--stop` and `--continue` follow it.

**Stacked PRs.** An item whose `depends:` names one with an open PR builds on that PR's branch (`yayh start --base=`), and its PR targets that branch, so it can be reviewed with the code it needs. Review and merge the first one first. After it merges, the stacked PR still targets the old branch, and merging it there would miss the base: the board shows "Base PR merged" on the item with **Retarget PR**, which moves it to the base (`yayh board retarget <plugin> <pr>`). Related items without `depends:` build from the base and don't see each other's code: set it with `/yay:roadmap`.

**Columns** (in the header, not on a phone) is the kanban instead: one column per stage (To do, Brainstorm, Plan, Build, Review, Done) for each plugin, the current sprint by default with Next, Later and All one click away. The board remembers the pick. Leads and POs run it on their own machine the same way.

- **Sessions:** Start, Open session, Answer Claude, Stop. The button on an item is its next step from `yayh next` for that item only (Brainstorm, Pick a direction, Write the plan, Start or Continue building, Find the cause, Fix it, Open the PR, Review or Open PR). While its session works or asks you something, it's Open session or Answer Claude; once the session finishes its turn (or its state isn't tracked), the next step shows again and starts in a new session, closing the old window (`yayh session start <id> --replace`; it asks first unless the turn finished, and `claude --resume` picks the old conversation up). An item whose PR merged but whose plan isn't marked done offers nothing to start. An item with a session always shows an Open session button (↗ on its line, in the rail and on the card; a button in its drawer), whatever its main button does. Start and Open session bring that item's session up in iTerm2, and only that one: the window already attached to it, or a new one running `tmux -CC attach -t yay-<plugin>-<id>` (macOS asks once to let the terminal control iTerm2; `YAY_OPEN_TERMINAL=0` turns this off and the board shows the command instead). A board window counts as an open session even before its Claude session is tracked. A session that asks you something (a question or a permission) turns its card red, shows the question on the card and counts in "N sessions need you"; you answer in its tmux tab. One that finished its turn shows "Your turn".

**Security.** The server listens on 127.0.0.1 only and makes a new token each start. Every API call needs that token, a local `Host` and, when sent, a local `Origin`, so another site in the browser can't drive it. It runs `yayh` with fixed arguments it has checked, never a shell. Stop it with ctrl-c. Without `--phone` it isn't reachable from a phone or another machine.

## Who took an item

Starting an item from the board (or `yayh session start`, or the queue) claims it: it pushes an empty branch `yay/claim/<id>/<your GitHub login>` to the plugin's origin. The branch holds one commit with no parent and no files, so nothing from your machine goes with it. Every teammate's board reads these branches (every 2 minutes) and shows **Taken by @login** on the card, puts the login on its avatar until a PR does, and leaves the item out of "Ready to start" and the queue. Starting a claimed item says who has it; **Start anyway** in its menu (`yayh session start <id> --force`) starts it all the same. Items you're on carry a blue **You** badge: ones you claimed, ones your open PR names, and ones with a session on this machine. Your claim lasts across brainstorm, plan and build, and goes when the item leaves the board (shipped or dropped) or with **Release my claim** (`yayh session unclaim <id>`). A repo with no origin, or `YAY_BOARD_CLAIM=0`, claims nothing. The board only knows sessions on your own machine: a claim is how it knows someone else is on an item.

A teammate's **open PR** counts too, even when they didn't use the board. `yayh pr open` (which `/yay:implement` and `/yay:fix` run) ends the PR body with a hidden line `<!-- yay: R-5 P-12 -->`, and the board puts an open PR on the item that line names. A PR without it (opened by hand, or before this) goes on an item only when its "What and why" names exactly one `R-<n>`; plan and bug ids never match, since each branch numbers its own. A teammate's open PR shows on the card and takes the item like a claim (**Start anyway** names the PR); more open PRs on one item show as **+n PR**. A pushed branch with no PR yet isn't seen: only a claim tells.

## On your phone: `yayh board --web --phone`

Once per person: install Tailscale (free for personal use) on the Mac (`brew install --cask tailscale` or the App Store) and on the phone, sign in to the same account on both, and in the Tailscale admin turn on MagicDNS and HTTPS certificates. Then:

```bash
yayh board --web --phone     # prints the local link and https://<this-mac>.<tailnet>.ts.net/#t=<token>
```

Open the phone link (with `brew install qrencode` it also prints a QR code to scan). It is the same board, live, with every action. It runs `tailscale serve`, so only devices signed in to your tailnet reach it, never the internet (no funnel); the server also checks that each call comes from the Tailscale user signed in on this Mac, and still needs the token. Stopping the board (ctrl-c) stops serving it. On the phone, Open session and Answer Claude can't open iTerm2: with Remote Control on (below) they take you to the Claude app to answer.

## Answer a session from your phone

Set `export YAY_REMOTE_CONTROL=1` (in `~/.zshrc`, then restart the board) and every session the board starts runs `claude --remote-control <slug>/<id>`: it shows up under that name at claude.ai/code and in the Claude app, where you can read it and answer its questions and permission prompts. Off unless set. It needs a claude.ai login on a Pro, Max, Team or Enterprise plan (on Team and Enterprise an Owner turns Remote Control on first), not an API key, and this machine and its tmux session must stay up. Sessions you start yourself aren't affected; `/remote-control` turns it on in any one of them.

## The commands behind it

| Command | Does |
|---|---|
| `yayh board data [--repos=all\|a,b] [--refresh]` | One TSV row per item: repo, sprint, id, stage, size, title, next, pr, ci, owner, session, target version, PR state (open, draft, merged, closed), what a waiting session asks, since, last activity, teammates who claimed it, yes when you did, a teammate's open PR, more open PRs, roadmap order, its files (`kind:id:url`, url `-` until it's on GitHub) |
| `yayh board repos` | This repo and its harnessed peers, with capacity, current sprint and sprint dates |
| `yayh session start\|jump\|stop <id> [--repo=<slug>] [--force]` | The tmux session `yay-<slug>-<id>` (window `<slug>/<id>`) running `claude "<yayh next id>"` in the item's checkout (its branch's worktree, else the repo). `start` claims the item, and refuses one a teammate claimed unless `--force`. `stop` needs `--yes` |
| `yayh session unclaim <id> [--repo=<slug>]` | Release your claim on the item |
| `yayh session list` | Tracked Claude sessions and their state |
| `yayh session queue [<id>…] [--repo=<slug>]` / `unqueue <id>` / `drain` / `slots` / `max [<n>]` | Queue items and start them while fewer than the limit work / take one out / start what fits now / working and allowed / show or set the limit |

## State on this machine

Everything lives in `~/.yay` (`YAY_HOME`), never in the repos:

- `sessions/<id>.tsv`: one line per Claude session in a yay repo (repo, branch, item, tmux pane, state, time, what it asks while waiting, and when it entered that state; the file's time is its last activity), written by the plugin's session hooks. States: `running` (working), `waiting` (asked you a question or for a permission), `idle` (finished its turn: your turn), `ended`. A session whose tmux pane is gone, or that has been silent for a day, counts as ended; files of sessions silent for a week are removed.
- `cache/board/`: items until a commit or a docs edit (at most 5 minutes), PRs and checks for 120 s, claims for 120 s.
- `gh-login`: your GitHub login, the name on your claims.
- `board-pr-<slug>.md`: the body of the last roadmap PR, for the printed commands when it couldn't be pushed.

Deleting `~/.yay` loses nothing that matters; the board rebuilds it.
