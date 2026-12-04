# shellcheck shell=bash
# `yayh session`: one tmux session per item, yay-<slug>-<id> with one window <slug>/<id>, running
# Claude on the item's next command in the item's checkout. `tmux -CC attach -t yay-<slug>-<id>`
# shows just that item in iTerm2. Windows left in the old shared `yay` session still count.

YAY_TMUX_SESSION=yay
# A started tmux server keeps the starter's env for every window: a session must find
# its own repo, not the board's YAY_REPO, and never see the board's token.
YAY_SESSION_ENV="env -u YAY_REPO -u YAY_BOARD_TOKEN -u YAY_BOARD_YAYH"

_yay_session_need_tmux() { command -v tmux >/dev/null 2>&1 || yay_die "tmux is not installed (brew install tmux)"; }

# _yay_session_repo [slug|dir] -> the main checkout of this repo, or of the peer named.
_yay_session_repo() {
  local want="${1:-}"
  if [ -z "$want" ]; then yay_main_checkout || yay_die "not inside a git repo"; return; fi
  case "$want" in /*) [ -f "$want/.yay/config.json" ] && { (cd "$want" && pwd -P); return; } ;; esac
  yay_peer_repo "$want" && return
  [ "$(yay_plugin_slug "$(_yay_session_repo)")" = "$want" ] && { _yay_session_repo; return; }
  yay_die "no harnessed plugin named '$want' next to this repo"
}

# _yay_session_dir <repo> <id> -> the worktree of the item's branch, else the repo. An item whose code lives
# in another plugin (- repo:) is brainstormed and planned here, and built in that repo.
_yay_session_dir() {
  local repo="$1" id="$2" br c q="$2"
  case "$id" in R-[0-9]*)
    c="$(YAY_REPO="$repo" yay_roadmap_code_repo "$id" 2>/dev/null || true)"
    if [ -n "$c" ] && [ "$c" != "$(cd "$repo" && pwd -P)" ]; then
      case "$(YAY_REPO="$repo" yay_roadmap_queue "$id" 2>/dev/null | sed -n 1p | cut -f2)" in implement|continue|review) q="$(yay_plugin_slug "$repo"):$id"; repo="$c" ;; *) printf '%s\n' "$repo"; return ;; esac
    fi ;;
  esac
  br="$(YAY_REPO="$repo" _yay_st_arts 2>/dev/null | awk -F '\t' -v i="$id" -v q="$q" '
    q == i && $2 == i && $6 != "-" { print $6; exit }
    (q == i ? ($4 == i || $5 == i) : $4 == q) && $1 == "plan" && $3 != "dropped" && $6 != "-" { p = $6 }
    END { if (p != "") print p }' | sed -n 1p)"
  if [ -n "$br" ]; then
    local wt; wt="$(yay_worktree_of "$br" "$repo")"
    [ -z "$wt" ] || { printf '%s\n' "$wt"; return; }
  fi
  printf '%s\n' "$repo"
}

# _yay_session_name <slug/id> -> the item's own tmux session (tmux names can't hold . or :).
_yay_session_name() { printf '%s-%s\n' "$YAY_TMUX_SESSION" "$1" | tr '/.:' '-__'; }

# yay_session_windows -> session window, one per item window in yay-* sessions and the old `yay` one.
yay_session_windows() {
  tmux list-windows -a -F '#{session_name}	#{window_name}' 2>/dev/null \
    | awk -F '\t' -v s="$YAY_TMUX_SESSION" '($1 == s || index($1, s "-") == 1) && $2 ~ /\// { print }' || true
}

# _yay_session_of <slug/id> -> the tmux session holding the item's window; fails when there's none.
_yay_session_of() { yay_session_windows | awk -F '\t' -v n="$1" '$2 == n { print $1; f = 1; exit } END { exit !f }'; }
_yay_session_window() { _yay_session_of "$1" >/dev/null; }

# _yay_session_move <slug/id>: a window still in the old shared `yay` session moves to its own session,
# Claude running on, so attaching to it shows only this item.
_yay_session_move() {
  local to; to="$(_yay_session_name "$1")"
  [ "$(_yay_session_of "$1")" = "$YAY_TMUX_SESSION" ] || return 0
  tmux new-session -d -s "$to" -n yay-move 2>/dev/null || return 0
  tmux move-window -s "$YAY_TMUX_SESSION:=$1" -t "$to:" 2>/dev/null && tmux kill-window -t "$to:=yay-move" 2>/dev/null || true
}

_yay_session_select() {
  local s; _yay_session_move "$1"; s="$(_yay_session_of "$1")" || return 1
  if [ -n "${TMUX:-}" ]; then tmux switch-client -t "$s:=$1" 2>/dev/null || tmux select-window -t "$s:=$1"
  else tmux select-window -t "$s:=$1"; _yay_session_show "$s"; fi
}

# _yay_session_show <tmux session>: outside tmux (the web board), bring the item's tmux session up in
# iTerm2: a new window running tmux -CC attach -d, in front (an attached one's old window closes). Prints "shown iterm2",
# or "attach <cmd>" when it can't (no iTerm2, or YAY_OPEN_TERMINAL=0).
_yay_session_show() {
  local attach="tmux -CC attach -t $1"
  if [ "${YAY_OPEN_TERMINAL:-1}" != 0 ] && command -v osascript >/dev/null 2>&1 && [ -d /Applications/iTerm.app ]; then
    # iTerm2 can only bring itself up, not one tmux session's window: -d closes the window an attached
    # one has (Claude keeps running) and opens it again in front. No shell or PATH there: tmux's full path.
    osascript -e 'tell application "iTerm2"' -e "create window with default profile command \"$(command -v tmux) -CC attach -d -t $1\"" -e 'activate' -e 'end tell' >/dev/null 2>&1 \
      && { printf 'shown\titerm2\n'; return; }
  fi
  printf 'attach\t%s\n' "$attach"
}

# _yay_session_launch <repo> <slug> <id> [--force] -> "started name dir cmd": a new tmux session (replacing the
# item's window if it has one) running Claude
# on the item's next command ($YAY_SESSION_CMD when set), in the background (nothing selected or shown).
# It claims the item on origin first, and refuses one a teammate claimed unless --force.
_yay_session_launch() {
  local repo="$1" slug="$2" id="$3" name="$2/$3" dir cmd="${YAY_SESSION_CMD:-}" me taken
  # This item's own next step only: `yayh next` falls back to other work when it has none.
  [ -n "$cmd" ] || cmd="$(YAY_REPO="$repo" _yay_next_for "$id" 2>/dev/null || true)"
  [ -n "$cmd" ] || cmd="$(YAY_REPO="$repo" yay_status 2>/dev/null | awk -F '\t' -v i="$id" '$2 == i && $4 != "" { print $4; exit }')"
  [ -n "$cmd" ] || yay_die "nothing left to do for $id"
  if [ "${4:-}" != --force ] && _yay_board_claiming "$repo"; then
    me="$(_yay_board_me)"
    taken="$(_yay_board_taken "$(_yay_board_claims "$repo")" "$id" "$me")"
    [ -z "$taken" ] || yay_die "$id is claimed by $taken: start it anyway with yayh session start $id --repo=$slug --force"
  fi
  _yay_board_claim "$repo" "$id"
  dir="$(_yay_session_dir "$repo" "$id")"
  # start --replace: the item's old window goes only now, once its next step is known and it may start.
  if _yay_session_window "$name"; then tmux kill-window -t "$(_yay_session_of "$name"):=$name"; printf 'stopped\t%s\n' "$name"; fi
  $YAY_SESSION_ENV tmux new-session -d -s "$(_yay_session_name "$name")" -n "$name" -c "$dir" -e "YAY_ITEM=$id" -e "YAY_REPO_SLUG=$slug" \
    "$YAY_SESSION_ENV claude $([ "${YAY_REMOTE_CONTROL:-}" != 1 ] || printf -- '--remote-control %q ' "$name")$(printf '%q' "$cmd")"
  _yay_session_titled "$(_yay_session_name "$name"):=$name" "$(_yay_session_title "$repo" "$id" "$cmd")"
  printf 'started\t%s\t%s\t%s\n' "$name" "$dir" "$cmd"
}

# _yay_session_title <repo> <id> <cmd> -> what its window says: "Brandy · R-13 Gradient text … · Plan".
_yay_session_title() {
  local name t step
  name="$(YAY_REPO="$1" yay_config_get plugin.name 2>/dev/null | sed 's/ [-—–] .*//')"; [ -n "$name" ] || name="$(basename "$1")"
  t="$(YAY_REPO="$1" yay_roadmap_parse 2>/dev/null | awk -F '\t' -v i="$2" '$1 == "I" && $2 == i { print $7; exit }')"
  [ -n "$t" ] || t="$(YAY_REPO="$1" yay_status 2>/dev/null | awk -F '\t' -v i="$2" '$2 == i { print $5; exit }')"
  case "$3" in
    /yay:brainstorm*) step=Brainstorm ;; /yay:plan*) step=Plan ;; /yay:implement*) step=Build ;;
    /yay:debug*) step=Debug ;; /yay:fix*) step=Fix ;; *) step="" ;;
  esac
  [ "${#t}" -le 48 ] || t="${t:0:47}…"
  printf '%s · %s%s%s\n' "$name" "$2" "${t:+ $t}" "${step:+ · $step}"
}

# _yay_session_titled <pane> <title>: the window keeps this title (Claude's own is turned off for it);
# the session-track hook puts the session's state in front of it.
_yay_session_titled() {
  tmux set-option -p -t "$1" allow-set-title off 2>/dev/null || true
  tmux set-option -p -t "$1" @yay_title "$2" 2>/dev/null || true
  tmux select-pane -t "$1" -T "$2" 2>/dev/null || true
}

# _yay_session_working -> how many board windows hold a session that is working: running, stalled or
# not tracked. One waiting for you or done with its turn doesn't count.
_yay_session_working() {
  local wins; wins="$(yay_session_windows | cut -f2)"
  [ -n "$wins" ] || { echo 0; return; }
  yay_board_sessions | YAY_WINS="$wins" awk -F '\t' '
    { if ($4 == "waiting" || $4 == "idle") rest[$10 "/" $3] = 1 }
    END { n = split(ENVIRON["YAY_WINS"], W, "\n"); c = 0; for (i = 1; i <= n; i++) if (W[i] != "" && !(W[i] in rest)) c++; print c }'
}

_yay_session_queue_file() { printf '%s/queue.tsv\n' "$(yay_home)"; }
_yay_session_unlock() { rmdir "$(yay_home)/queue.lock" 2>/dev/null || true; }
_yay_session_lock() { mkdir -p "$(yay_home)"; yay_mkdir_lock "$(yay_home)/queue.lock" 300 || yay_die "the session queue is busy"; trap _yay_session_unlock EXIT; }

# _yay_session_max -> how many sessions may work at once on this machine: $YAY_MAX_SESSIONS, else what
# `yayh session max <n>` saved in $YAY_HOME/max-sessions, else 3.
_yay_session_max() {
  local n="${YAY_MAX_SESSIONS:-}"
  [ -n "$n" ] || n="$(cat "$(yay_home)/max-sessions" 2>/dev/null || true)"
  case "$n" in ""|*[!0-9]*|0) n=3 ;; esac
  printf '%s\n' "$n"
}

# yay_session_drain -> starts queued items, oldest first, while fewer than _yay_session_max work.
# Items that already have a window or have nothing left to do leave the queue; items of the plugin a
# live `yayh run` works on stay in it.
yay_session_drain() {
  local f max line slug repo id out rest run held=""
  f="$(_yay_session_queue_file)"; [ -s "$f" ] || return 0
  _yay_session_need_tmux; _yay_session_lock
  max="$(_yay_session_max)"; run="$(_yay_run_slug)"
  while [ -s "$f" ] && [ "$(_yay_session_working)" -lt "$max" ]; do
    line="$(sed -n 1p "$f")"; rest="$(sed 1d "$f")"
    if [ -n "$rest" ]; then printf '%s\n' "$rest" > "$f"; else : > "$f"; fi
    slug="$(printf '%s' "$line" | cut -f1)"; repo="$(printf '%s' "$line" | cut -f2)"; id="$(printf '%s' "$line" | cut -f3)"
    if [ -n "$run" ] && [ "$slug" = "$run" ]; then held="$held$line
"; continue; fi
    if _yay_session_window "$slug/$id"; then continue; fi
    out="$( (_yay_session_launch "$repo" "$slug" "$id") 2>&1)" || { printf 'skipped\t%s/%s\t%s\n' "$slug" "$id" "$(printf '%s' "$out" | sed -n '$p')"; continue; }
    printf '%s\n' "$out"
  done
  if [ -n "$held" ]; then { printf '%s' "$held"; cat "$f"; } > "$f.$$" && mv "$f.$$" "$f"; fi
}

# yay_session start|jump|stop <id> [--repo=<slug>] [--yes] [--force] [--replace] (start --replace: close the
# item's window first and start its next step in a new session) | unclaim <id> [--repo=] | queue [<id>...] [--repo=] | unqueue <id> [--repo=]
#   | drain | slots | max [<n>] | list
yay_session() {
  local sub="${1:-}" id="" ids="" repo_arg="" yes="" force="" replace="" a repo slug name f
  shift || true
  case "$sub" in
    list) yay_board_sessions; return ;;
    run) yay_run_sprint "$@"; return ;;
    rule) [ $# -ge 3 ] || yay_die "usage: yayh session rule <stage> <pr> <session> [tries]"; yay_orch_rule "$@"; return ;;
    rules) yay_orch_rules; return ;;
    drain) yay_session_drain; return ;;
    slots) _yay_session_need_tmux; printf 'slots\t%s\t%s\n' "$(_yay_session_working)" "$(_yay_session_max)"; return ;;
    max)
      case "${1:-}" in
        "") _yay_session_max ;;
        *[!0-9]*|0) yay_die "usage: yayh session max [<n>]: n from 1 to 20" ;;
        *) [ "$1" -le 20 ] || yay_die "at most 20 sessions"
           mkdir -p "$(yay_home)" && printf '%s\n' "$1" > "$(yay_home)/max-sessions"
           printf 'max\t%s\n' "$1"
           [ -z "${YAY_MAX_SESSIONS:-}" ] || yay_warn "YAY_MAX_SESSIONS=$YAY_MAX_SESSIONS is set in this shell and wins over the saved value"
           # More room: start what the queue holds now.
           ! command -v tmux >/dev/null 2>&1 || yay_session_drain ;;
      esac
      return ;;
  esac
  for a in "$@"; do
    case "$a" in --repo=*) repo_arg="${a#--repo=}" ;; --yes) yes=1 ;; --force) force=--force ;; --replace) replace=1 ;; -*) yay_die "unknown option $a" ;; *) id="$a"; ids="$ids $a" ;; esac
  done
  case "$sub" in
    start|jump|stop|unqueue|unclaim) [ "$(printf '%s' "$ids" | wc -w | tr -d ' ')" -le 1 ] || yay_die "$sub takes one item" ;;
    queue) ;;
    *) yay_die "usage: yayh session start|jump|stop <id> [--repo=<slug>] [--force] | run <mode> --sprint=<n> | queue [<id>...] | unqueue <id> | unclaim <id> | drain | slots | max [<n>] | list" ;;
  esac
  for a in $ids; do printf '%s' "$a" | grep -Eq '^(R|P|BS|B|UX)-[0-9]+$' || yay_die "expected R-<n>, P-<n>, BS-<n>, B-<n> or UX-<n>, got '$a'"; done
  f="$(_yay_session_queue_file)"
  if [ "$sub" = queue ] && [ -z "$ids" ]; then [ -f "$f" ] && cat "$f"; return 0; fi
  [ "$sub" = unclaim ] || _yay_session_need_tmux
  repo="$(_yay_session_repo "$repo_arg")"; slug="$(yay_plugin_slug "$repo")"; name="$slug/$id"
  case "$sub" in
    queue)
      ( _yay_session_lock
        for a in $ids; do
          if [ -f "$f" ] && awk -F '\t' -v s="$slug" -v i="$a" '$1 == s && $3 == i { found = 1 } END { exit !found }' "$f"; then continue; fi
          _yay_session_window "$slug/$a" && continue
          printf '%s\t%s\t%s\t%s\n' "$slug" "$repo" "$a" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$f"
          printf 'queued\t%s/%s\n' "$slug" "$a"
        done )
      yay_session_drain ;;
    unqueue)
      ( _yay_session_lock
        [ -f "$f" ] && awk -F '\t' -v s="$slug" -v i="$id" '!($1 == s && $3 == i)' "$f" > "$f.$$" && mv "$f.$$" "$f"
        printf 'unqueued\t%s\n' "$name" ) ;;
    start)
      if [ -z "$replace" ] && _yay_session_window "$name"; then _yay_session_select "$name"; printf 'jumped\t%s\n' "$name"; return; fi
      _yay_session_launch "$repo" "$slug" "$id" $force
      [ -n "${TMUX:-}" ] || _yay_session_show "$(_yay_session_name "$name")" ;;
    unclaim)
      _yay_board_claim "$repo" "$id" --release; printf 'unclaimed\t%s\n' "$name" ;;
    jump)
      _yay_session_window "$name" || yay_die "no session for $id (yayh session start $id)"
      _yay_session_select "$name"; printf 'jumped\t%s\n' "$name" ;;
    stop)
      _yay_session_window "$name" || yay_die "no session for $id"
      [ -n "$yes" ] || yay_die "stop closes Claude in $name: run it again with --yes"
      tmux kill-window -t "$(_yay_session_of "$name"):=$name"; printf 'stopped\t%s\n' "$name" ;;
  esac
}
