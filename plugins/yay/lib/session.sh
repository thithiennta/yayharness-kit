# shellcheck shell=bash
# `yayh session`: one tmux window per item in the `yay` tmux session, running Claude
# on the item's next command in the item's checkout. iTerm2 shows each window as a
# tab with `tmux -CC attach -t yay`.

YAY_TMUX_SESSION=yay
# A started tmux server keeps the starter's env for every window: a session must find
# its own repo, not the board's YAY_REPO, and never see the board's token.
YAY_SESSION_ENV="env -u YAY_REPO -u YAY_BOARD_TOKEN -u YAY_BOARD_YAYH"

_yay_session_need_tmux() { command -v tmux >/dev/null 2>&1 || yay_die "tmux is not installed (brew install tmux)"; }

# _yay_session_repo [slug|dir] -> the main checkout of this repo, or of the peer named.
_yay_session_repo() {
  local want="${1:-}" d _n slug h path
  if [ -z "$want" ]; then yay_main_checkout || yay_die "not inside a git repo"; return; fi
  while IFS="$YAY_TAB" read -r d _n slug h path; do
    [ "$h" = yes ] || continue
    if [ "$d" = "$want" ] || [ "$slug" = "$want" ]; then (cd "$path" && pwd -P); return; fi
  done <<EOT
$(yay_roadmap_peers)
EOT
  [ "$(yay_plugin_slug "$(_yay_session_repo)")" = "$want" ] && { _yay_session_repo; return; }
  yay_die "no harnessed plugin named '$want' next to this repo"
}

# _yay_session_dir <repo> <id> -> the worktree of the item's branch, else the repo.
_yay_session_dir() {
  local repo="$1" id="$2" br
  br="$(YAY_REPO="$repo" _yay_st_arts 2>/dev/null | awk -F '\t' -v i="$id" '
    $2 == i && $6 != "-" { print $6; exit }
    ($4 == i || $5 == i) && $1 == "plan" && $3 != "dropped" && $6 != "-" { p = $6 }
    END { if (p != "") print p }' | sed -n 1p)"
  if [ -n "$br" ]; then
    local wt; wt="$(yay_worktree_of "$br" "$repo")"
    [ -z "$wt" ] || { printf '%s\n' "$wt"; return; }
  fi
  printf '%s\n' "$repo"
}

_yay_session_window() { yay_in_list "$1" "$(tmux list-windows -t "$YAY_TMUX_SESSION" -F '#{window_name}' 2>/dev/null || true)"; }

_yay_session_select() {
  if [ -n "${TMUX:-}" ]; then tmux switch-client -t "$YAY_TMUX_SESSION:=$1" 2>/dev/null || tmux select-window -t "$YAY_TMUX_SESSION:=$1"
  else tmux select-window -t "$YAY_TMUX_SESSION:=$1"; _yay_session_show; fi
}

# _yay_session_show: outside tmux (the web board), bring the `yay` tmux session up in iTerm2: its window
# when one is attached, else a new one running tmux -CC attach. Prints "shown iterm2", or "attach <cmd>"
# when it can't (no iTerm2, or YAY_OPEN_TERMINAL=0).
_yay_session_show() {
  local attach="tmux -CC attach -t $YAY_TMUX_SESSION"
  if [ "${YAY_OPEN_TERMINAL:-1}" != 0 ] && command -v osascript >/dev/null 2>&1 && [ -d /Applications/iTerm.app ]; then
    if [ -n "$(tmux list-clients -t "$YAY_TMUX_SESSION" 2>/dev/null)" ]; then
      osascript -e 'tell application "iTerm2" to activate' >/dev/null 2>&1 && { printf 'shown\titerm2\n'; return; }
    else
      # iTerm2 runs the command without a shell or PATH: give tmux by its full path.
      osascript -e 'tell application "iTerm2"' -e "create window with default profile command \"$(command -v tmux) -CC attach -t $YAY_TMUX_SESSION\"" -e 'activate' -e 'end tell' >/dev/null 2>&1 \
        && { printf 'shown\titerm2\n'; return; }
    fi
  fi
  printf 'attach\t%s\n' "$attach"
}

# yay_session start|jump|stop <id> [--repo=<slug>] [--yes] | list
yay_session() {
  local sub="${1:-}" id="" repo_arg="" yes="" a repo slug name dir cmd
  shift || true
  if [ "$sub" = list ]; then yay_board_sessions; return; fi
  for a in "$@"; do
    case "$a" in --repo=*) repo_arg="${a#--repo=}" ;; --yes) yes=1 ;; -*) yay_die "unknown option $a" ;; *) id="$a" ;; esac
  done
  case "$sub" in start|jump|stop) ;; *) yay_die "usage: yayh session start|jump|stop <id> [--repo=<slug>] | list" ;; esac
  printf '%s' "$id" | grep -Eq '^(R|P|BS|B|UX)-[0-9]+$' || yay_die "expected R-<n>, P-<n>, BS-<n>, B-<n> or UX-<n>, got '$id'"
  _yay_session_need_tmux
  repo="$(_yay_session_repo "$repo_arg")"; slug="$(yay_plugin_slug "$repo")"; name="$slug/$id"
  case "$sub" in
    start)
      if _yay_session_window "$name"; then _yay_session_select "$name"; printf 'jumped\t%s\n' "$name"; return; fi
      cmd="$(YAY_REPO="$repo" yay_next "$id")" || yay_die "nothing left to do for $id"
      dir="$(_yay_session_dir "$repo" "$id")"
      tmux has-session -t "$YAY_TMUX_SESSION" 2>/dev/null || $YAY_SESSION_ENV tmux new-session -d -s "$YAY_TMUX_SESSION" -n board -c "$repo"
      $YAY_SESSION_ENV tmux new-window -t "$YAY_TMUX_SESSION:" -n "$name" -c "$dir" -e "YAY_ITEM=$id" -e "YAY_REPO_SLUG=$slug" \
        "$YAY_SESSION_ENV claude $([ "${YAY_REMOTE_CONTROL:-}" != 1 ] || printf -- '--remote-control %q ' "$name")$(printf '%q' "$cmd")"
      printf 'started\t%s\t%s\t%s\n' "$name" "$dir" "$cmd"
      tmux select-window -t "$YAY_TMUX_SESSION:=$name" 2>/dev/null || true
      [ -n "${TMUX:-}" ] || _yay_session_show ;;
    jump)
      _yay_session_window "$name" || yay_die "no session for $id (yayh session start $id)"
      _yay_session_select "$name"; printf 'jumped\t%s\n' "$name" ;;
    stop)
      _yay_session_window "$name" || yay_die "no session for $id"
      [ -n "$yes" ] || yay_die "stop closes Claude in $name: run it again with --yes"
      tmux kill-window -t "$YAY_TMUX_SESSION:=$name"; printf 'stopped\t%s\n' "$name" ;;
  esac
}
