# shellcheck shell=bash
# `yayh session`: one tmux window per item in the `yay` tmux session, running Claude
# on the item's next command in the item's checkout. iTerm2 shows each window as a
# tab with `tmux -CC attach -t yay`.

YAY_TMUX_SESSION="${YAY_TMUX_SESSION:-yay}"
# A started tmux server keeps the starter's env for every window: a session must find
# its own repo, not the board's YAY_REPO, and never see the board's token.
YAY_SESSION_ENV="env -u YAY_REPO -u YAY_BOARD_TOKEN -u YAY_BOARD_YAYH"

_yay_session_need_tmux() { command -v tmux >/dev/null 2>&1 || yay_die "tmux is not installed (brew install tmux)"; }

# _yay_session_repo [slug|dir] -> the main checkout of this repo, or of the peer named.
_yay_session_repo() {
  local want="${1:-}" common d _n slug h path
  if [ -z "$want" ]; then
    common="$(git -C "$(yay_repo_root)" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || yay_die "not inside a git repo"
    case "$common" in */.git) (cd "${common%/.git}" && pwd -P) ;; *) (cd "$(yay_repo_root)" && pwd -P) ;; esac
    return
  fi
  while IFS="$YAY_TAB" read -r d _n slug h path; do
    [ "$h" = yes ] || continue
    if [ "$d" = "$want" ] || [ "$slug" = "$want" ]; then (cd "$path" && pwd -P); return; fi
  done <<EOT
$(yay_roadmap_peers)
EOT
  [ "$(_yay_board_slug "$(_yay_session_repo)")" = "$want" ] && { _yay_session_repo; return; }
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
    git -C "$repo" worktree list --porcelain | awk -v b="refs/heads/$br" '/^worktree /{ p = substr($0, 10) } $0 == "branch " b { print p; f = 1; exit } END { exit !f }' && return
  fi
  printf '%s\n' "$repo"
}

_yay_session_window() { tmux list-windows -t "$YAY_TMUX_SESSION" -F '#{window_name}' 2>/dev/null | grep -Fxq -- "$1"; }

_yay_session_select() {
  if [ -n "${TMUX:-}" ]; then tmux switch-client -t "$YAY_TMUX_SESSION:=$1" 2>/dev/null || tmux select-window -t "$YAY_TMUX_SESSION:=$1"
  else tmux select-window -t "$YAY_TMUX_SESSION:=$1"; printf 'attach\ttmux -CC attach -t %s\n' "$YAY_TMUX_SESSION"; fi
}

# yay_session start|jump|stop <id> [--repo=<slug>] [--yes] [--brief] | list
# --brief (start, R-<n> only): a separate window writing the item brief.
yay_session() {
  local sub="${1:-}" id="" repo_arg="" yes="" brief="" a repo slug name dir cmd
  shift || true
  if [ "$sub" = list ]; then yay_board_sessions; return; fi
  for a in "$@"; do
    case "$a" in --repo=*) repo_arg="${a#--repo=}" ;; --yes) yes=1 ;; --brief) brief=1 ;; -*) yay_die "unknown option $a" ;; *) id="$a" ;; esac
  done
  case "$sub" in start|jump|stop) ;; *) yay_die "usage: yayh session start|jump|stop <id> [--repo=<slug>] | list" ;; esac
  printf '%s' "$id" | grep -Eq '^(R|P|BS|B|UX)-[0-9]+$' || yay_die "expected R-<n>, P-<n>, BS-<n>, B-<n> or UX-<n>, got '$id'"
  _yay_session_need_tmux
  repo="$(_yay_session_repo "$repo_arg")"; slug="$(_yay_board_slug "$repo")"; name="$slug/$id"
  if [ -n "$brief" ]; then
    case "$id" in R-*) ;; *) yay_die "--brief needs a roadmap item (R-<n>)" ;; esac
    name="$name-brief"
  fi
  case "$sub" in
    start)
      if _yay_session_window "$name"; then _yay_session_select "$name"; printf 'jumped\t%s\n' "$name"; return; fi
      if [ -n "$brief" ]; then cmd="/yay:roadmap --brief=$id"; dir="$repo"
      else
        cmd="$(YAY_REPO="$repo" yay_next "$id")" || yay_die "nothing left to do for $id"
        dir="$(_yay_session_dir "$repo" "$id")"
      fi
      tmux has-session -t "$YAY_TMUX_SESSION" 2>/dev/null || $YAY_SESSION_ENV tmux new-session -d -s "$YAY_TMUX_SESSION" -n board -c "$repo"
      $YAY_SESSION_ENV tmux new-window -t "$YAY_TMUX_SESSION:" -n "$name" -c "$dir" -e "YAY_ITEM=$id" -e "YAY_REPO_SLUG=$slug" \
        "$YAY_SESSION_ENV claude $(printf '%q' "$cmd")"
      printf 'started\t%s\t%s\t%s\n' "$name" "$dir" "$cmd"
      [ -n "${TMUX:-}" ] || printf 'attach\ttmux -CC attach -t %s\n' "$YAY_TMUX_SESSION" ;;
    jump)
      _yay_session_window "$name" || yay_die "no session for $id (yayh session start $id)"
      _yay_session_select "$name"; printf 'jumped\t%s\n' "$name" ;;
    stop)
      _yay_session_window "$name" || yay_die "no session for $id"
      [ -n "$yes" ] || yay_die "stop closes Claude in $name: run it again with --yes"
      tmux kill-window -t "$YAY_TMUX_SESSION:=$name"; printf 'stopped\t%s\n' "$name" ;;
  esac
}
