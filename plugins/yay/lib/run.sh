# shellcheck shell=bash
# `yayh session run`: one step (brainstorm, plan, build) or every step left (items) for each item of a sprint or
# target, one item at a time, in the tmux session yay-run. Each step runs in the item's own board session;
# when one asks you something or stops short, the run waits for you. State: $YAY_HOME/run.tsv, a line
# `run slug repo mode scope started`, then `item id state reason from` per item (state todo, running,
# waiting, done or skipped; from: the item's stage rank when its step started).

YAY_RUN_SESSION=yay-run

_yay_run_file() { printf '%s/run.tsv\n' "$(yay_home)"; }
# The loop and the CLI both rewrite run.tsv: one at a time.
_yay_run_lock() { mkdir -p "$(yay_home)"; yay_mkdir_lock "$(yay_home)/run.lock" 300 || yay_die "the run is busy: try again"; trap _yay_run_unlock EXIT; }
_yay_run_unlock() { rmdir "$(yay_home)/run.lock" 2>/dev/null || true; }
_yay_run_live() { command -v tmux >/dev/null 2>&1 && tmux has-session -t "=$YAY_RUN_SESSION" 2>/dev/null; }

# _yay_run_slug -> the plugin a live run works on, or nothing.
_yay_run_slug() { ! _yay_run_live || awk -F '\t' 'NR == 1 && $1 == "run" { print $2 }' "$(_yay_run_file)" 2>/dev/null || true; }

# _yay_run_goal <mode> -> the stage rank a step has to reach (brainstorm 0, decide 1, plan 2, build 3, done 4).
_yay_run_goal() { case "$1" in brainstorm) echo 2 ;; plan) echo 3 ;; *) echo 4 ;; esac; }

# _yay_run_rank <repo> <id> -> "rank waits": the item's lowest stage rank over its plans (-1 dropped), and its
# dependencies outside it that aren't shipped (or -).
_yay_run_rank() {
  YAY_REPO="$1" yay_roadmap_queue "$2" 2>/dev/null | awk -F '\t' '
    BEGIN { r = 9; w = "-" }
    { s = $2 == "dropped" ? -1 : $2 == "brainstorm" ? 0 : $2 == "decide" ? 1 : $2 == "plan" ? 2 : ($2 == "implement" || $2 == "continue") ? 3 : 4
      if (s < r) r = s
      if ($5 != "-") w = $5 }
    END { if (r == 9) exit 1; print r "\t" w }'
}

# _yay_run_open_pr <prs> <id> -> "branch number" of an open or draft PR naming the item, or nothing.
_yay_run_open_pr() {
  printf '%s\n' "$1" | awk -F '\t' -v OFS='\t' -v i="$2" '($5 == "open" || $5 == "draft") && (index("," $6 ",", "," i ",") || index("," $8 ",", "," i ",")) && $1 ~ /^[A-Za-z0-9._\/-]+$/ { print $1, $2; exit }'
}

# _yay_run_item_pr <repo> <id> -> "branch number" of the item's open PR, in the repo its code lives in
# (- repo:, where the PR names it <slug>:R-<n>), or nothing.
_yay_run_item_pr() {
  local c; c="$(YAY_REPO="$1" yay_roadmap_code_repo "$2" 2>/dev/null || echo "$1")"
  if [ "$c" = "$(cd "$1" && pwd -P)" ]; then _yay_run_open_pr "$(_yay_board_prs "$1" || true)" "$2"
  else _yay_run_open_pr "$(_yay_board_prs "$c" || true)" "$(yay_plugin_slug "$1"):$2"; fi
}

# _yay_run_unaccepted <repo> <id> -> the plan a build would start from when no person accepted it yet, else
# nothing. Only a person accepts a plan (yayh plan accept): the run never builds one on its own say-so.
_yay_run_unaccepted() {
  local row c f
  # The first plan still to build (a split item lists its finished plans first).
  row="$(YAY_REPO="$1" yay_roadmap_queue "$2" 2>/dev/null | awk -F '\t' '$2 != "done" && $2 != "review" && $2 != "dropped" { print; exit }')"
  [ "$(printf '%s' "$row" | cut -f2)" = implement ] || return 0
  c="$(YAY_REPO="$1" yay_roadmap_code_repo "$2" 2>/dev/null || echo "$1")"
  # Not found, or found twice: the run can't tell, so it waits.
  f="$(YAY_REPO="$c" yay_plan_file "$(printf '%s' "$row" | cut -f3)")" && yay_plan_accepted "$f" || printf '%s' "$row" | cut -f3
}

# _yay_run_fresh <repo> <cache ext> <fn> -> what the board read in the last 2 minutes, else <fn> <repo>.
_yay_run_fresh() {
  local c; c="$(yay_home)/cache/board/$(_yay_board_key "$1").$2"
  if [ -f "$c" ] && [ "$(yay_file_age "$c")" -lt 120 ]; then cat "$c"; else "$3" "$1" || true; fi
}

# _yay_run_select <repo> <mode> <--sprint=n|--target=v> -> "item id stage title", "skip id reason" and
# "chain id dep" lines, in depends order.
_yay_run_select() {
  local repo="$1" mode="$2" slug ids q me prs claims=""
  slug="$(yay_plugin_slug "$repo")"
  ids="$(YAY_REPO="$repo" yay_roadmap_list "$3" | cut -f1 | tr '\n' ' ')"
  [ -n "${ids// /}" ] || return 0
  # shellcheck disable=SC2086
  q="$(YAY_REPO="$repo" yay_roadmap_queue $ids)"
  prs="$(_yay_run_fresh "$repo" gh.tsv _yay_board_prs)"
  claims="$(_yay_run_fresh "$repo" claims _yay_board_claims)"
  me=""; [ -z "$prs$claims" ] || me="$(_yay_board_me)"
  printf '%s\n' "$q" | awk -F '\t' -v OFS='\t' -v mode="$mode" '
    { id = $1; sub(/\/.*/, "", id) }
    $2 == "done" || $2 == "review" || $2 == "dropped" || (id in seen) { next }
    { seen[id] = 1 }
    mode == "brainstorm" && $2 != "brainstorm" { next }
    mode == "plan" && $2 != "decide" && $2 != "plan" { next }
    mode == "build" && $2 != "implement" && $2 != "continue" { next }
    { print id, $2, $4, $5, $6 }' \
  | while IFS="$YAY_TAB" read -r id stage after waits title; do
      local who pr d
      who="$(_yay_board_taken "$claims" "$id" "$me")"
      pr="$(printf '%s\n' "$prs" | awk -F '\t' -v i="$id" -v me="$me" '($5 == "open" || $5 == "draft") && $4 != me && index("," $6 ",", "," i ",") { print "@" $4 " has PR #" $2 " open on it"; exit }')"
      if [ -n "$who" ]; then printf 'skip\t%s\tclaimed by %s\n' "$id" "$who"
      elif [ -n "$pr" ]; then printf 'skip\t%s\t%s\n' "$id" "$pr"
      elif _yay_session_window "$slug/$id"; then printf 'skip\t%s\tits session is open here\n' "$id"
      else printf 'item\t%s\t%s\t%s\n' "$id" "$stage" "$title"; fi
      # Chains: dependencies not built yet, and ones with an open PR to build on.
      { printf '%s,%s\n' "$after" "$waits" | tr ',' '\n' | sed 's|/.*||'
        for d in $(YAY_REPO="$repo" yay_roadmap_get "$id" depends 2>/dev/null | tr ',' ' '); do [ -z "$(_yay_run_open_pr "$prs" "$d")" ] || echo "$d"; done
      } | awk -v i="$id" '$0 != "-" && $0 != "" && !s[$0]++ { print "chain\t" i "\t" $0 }'
    done
}

# _yay_run_set <id> <state> <reason> [from]: one item's row in run.tsv. A skipped item stays skipped.
_yay_run_set() {
  local f; f="$(_yay_run_file)"
  awk -F '\t' -v OFS='\t' -v i="$1" -v s="$2" -v r="${3:--}" -v fr="${4:-}" '
    $1 == "item" && $2 == i && ($3 != "skipped" || s == "skipped") { $3 = s; $4 = r; if (fr != "") $5 = fr }
    { print }' "$f" > "$f.$$" && mv "$f.$$" "$f"
}

# _yay_run_cmd <repo> <id> <prs> -> the item's next command; on an item that depends on one with an open
# PR, implement starts from that PR's branch and brainstorm and plan are told to read it.
_yay_run_cmd() {
  local cmd d pr
  cmd="$(YAY_REPO="$1" _yay_next_for "$2" 2>/dev/null || true)"
  for d in $(YAY_REPO="$1" yay_roadmap_get "$2" depends 2>/dev/null | tr ',' ' '); do
    pr="$(_yay_run_open_pr "$3" "$d")"; [ -n "$pr" ] || continue
    case "$cmd" in
      "/yay:implement "*--continue) ;;
      "/yay:implement "*) git -C "$1" ls-remote --exit-code -q origin "refs/heads/${pr%%	*}" >/dev/null 2>&1 && cmd="$cmd --base=${pr%%	*}" ;;
      /yay:brainstorm*|/yay:plan*) cmd="$cmd (builds on $d, PR #${pr#*	}: read its diff)" ;;
    esac
    break
  done
  printf '%s\n' "$cmd"
}

# _yay_run_start <repo> <slug> <id> <rank> <waits> <from> <mode>: starts the item's next step when no session works,
# unless it needs an item outside the run that has no open PR yet.
_yay_run_start() {
  local repo="$1" slug="$2" id="$3" prs="" d need="" cmd out
  [ -z "$(YAY_REPO="$repo" yay_roadmap_get "$id" depends 2>/dev/null)" ] || prs="$(_yay_board_prs "$repo" || true)"
  # Only building needs a dependency's code: brainstorm and plan don't wait for it.
  case "${7:-}" in brainstorm|plan) set -- "$1" "$2" "$3" "$4" - "$6" ;; esac
  for d in $(printf '%s' "$5" | tr ',' ' '); do
    [ "$d" != - ] || continue
    awk -F '\t' -v i="$d" '$1 == "item" && $2 == i && $3 != "skipped" { f = 1 } END { exit !f }' "$(_yay_run_file)" && continue
    [ -n "$(_yay_run_open_pr "$prs" "$d")" ] || { need="$d"; break; }
  done
  if [ -n "$need" ]; then _yay_run_set "$id" waiting "needs $need first"; return 0; fi
  need="$(_yay_run_unaccepted "$repo" "$id")"
  if [ -n "$need" ]; then _yay_run_set "$id" waiting "accept $need: yayh plan accept $need"; return 0; fi
  # A session the run didn't start (opened from the board): follow it rather than replace it.
  if [ "$6" = - ] && _yay_session_window "$slug/$id"; then _yay_run_set "$id" running - "$4"; return 0; fi
  cmd="$(_yay_run_cmd "$repo" "$id" "$prs")"
  if out="$( (YAY_SESSION_CMD="$cmd" _yay_session_launch "$repo" "$slug" "$id") 2>&1)"; then
    printf '%s\n' "$out"; _yay_run_set "$id" running - "$4"; return 0
  fi
  out="$(printf '%s\n' "$out" | sed -n '$s/^yayh: //p')"
  case "$out" in *" is claimed by "*) _yay_run_set "$id" skipped "${out%%:*}" ;; *) _yay_run_set "$id" waiting "$out" ;; esac
}

# yay_run_tick -> one pass of the loop: marks the current item done once it reached the step's goal and
# moves on, waits on a session that works or asks you something, and starts the item's next step when
# nothing else works. Exit 1 when every item is done or skipped.
yay_run_tick() {
  local f slug repo mode goal row id state from rr r waits sess
  f="$(_yay_run_file)"; [ -f "$f" ] || return 1
  _yay_session_need_tmux
  IFS="$YAY_TAB" read -r _ slug repo mode _ < "$f"
  goal="$(_yay_run_goal "$mode")"
  while :; do
    row="$(awk -F '\t' '$1 == "item" && $3 != "done" && $3 != "skipped" { print; exit }' "$f")"
    [ -n "$row" ] || return 1
    IFS="$YAY_TAB" read -r _ id state _ from <<EOT
$row
EOT
    rr="$(_yay_run_rank "$repo" "$id")" || { _yay_run_set "$id" waiting "it is no longer on the roadmap"; return 0; }
    r="${rr%%	*}"; waits="${rr#*	}"
    if [ "$r" -lt 0 ]; then _yay_run_set "$id" skipped "dropped"; continue; fi
    sess="$(yay_board_sessions | awk -F '\t' -v OFS='\t' -v s="$slug" -v i="$id" '$10 == s && $3 == i && $4 != "ended" { print $4, $7; exit }')"
    if ! _yay_session_window "$slug/$id"; then sess=gone; fi
    # Done once the step's goal is reached and its session stopped; a build also needs its PR open.
    if [ "$r" -ge "$goal" ]; then
      case "$sess" in idle*|gone)
        if [ "$goal" -lt 4 ] || ! yay_gh_logged_in || [ -n "$(_yay_run_item_pr "$repo" "$id")" ]; then _yay_run_set "$id" done -; continue; fi
        _yay_run_set "$id" waiting "no PR open for it yet: open its session and see"; return 0 ;;
      esac
    elif [ "$state" = todo ] || [ "$from" = - ]; then _yay_run_start "$repo" "$slug" "$id" "$r" "$waits" "$from" "$mode"; return 0
    fi
    case "$sess" in
      waiting*) _yay_run_set "$id" waiting "${sess#*	}" ;;
      stalled*) _yay_run_set "$id" waiting "no activity for ${YAY_STALL_MIN:-20} minutes: open it and see" ;;
      idle*|gone)
        if [ "$mode" = items ] && [ "$r" -eq 1 ]; then _yay_run_set "$id" waiting "pick a direction in its brainstorm"
        elif [ "$mode" = items ] && [ "$r" -gt "$from" ]; then _yay_run_start "$repo" "$slug" "$id" "$r" "$waits" "$from" "$mode"
        elif [ "$sess" = gone ]; then _yay_run_set "$id" waiting "its session window is gone"
        else _yay_run_set "$id" waiting "it needs you: open its session and see"; fi ;;
      *) _yay_run_set "$id" running - ;;
    esac
    return 0
  done
}

# _yay_run_loop: a tick every $YAY_RUN_TICK seconds (15) until the run is finished.
_yay_run_loop() { while ( _yay_run_lock; yay_run_tick ); do sleep "${YAY_RUN_TICK:-15}"; done; }

# _yay_run_spawn: the loop in the tmux session yay-run, with this kit's yayh.
_yay_run_spawn() {
  $YAY_SESSION_ENV tmux new-session -d -s "$YAY_RUN_SESSION" -n run -e "YAY_HOME=$(yay_home)" \
    "$YAY_SESSION_ENV $(printf '%q' "$YAY_KIT_ROOT/bin/yayh") session run --loop"
  printf 'started\t%s\n' "$YAY_RUN_SESSION"
}

# yay_run_sprint <brainstorm|plan|build|items> --sprint=<n>|--target=<v> [--repo=<slug>] [--yes]
#   | --status | --stop | --skip | --continue | --loop | --tick
yay_run_sprint() {
  local mode="${1:-}" a scope="" repo_arg="" yes="" repo slug sel f id
  local usage="usage: yayh session run brainstorm|plan|build|items --sprint=<n>|--target=<v> [--repo=<slug>] [--yes] | --status | --stop | --skip | --continue"
  f="$(_yay_run_file)"
  case "$mode" in
    --status)
      [ ! -f "$f" ] || cat "$f"
      printf 'live\t%s\n' "$(_yay_run_live && echo yes || echo no)"; return ;;
    --loop) _yay_run_loop; return ;;
    --tick) ( _yay_run_lock; yay_run_tick ) || true; return ;;
    --stop)
      [ -f "$f" ] || yay_die "no run to stop"
      _yay_run_lock
      ! _yay_run_live || tmux kill-session -t "=$YAY_RUN_SESSION"
      printf 'stopped\t%s\n' "$YAY_RUN_SESSION"; return ;;
    --skip|--skip=*)
      _yay_run_lock
      id="$(awk -F '\t' '$1 == "item" && $3 != "done" && $3 != "skipped" { print $2 "\t" $3; exit }' "$f" 2>/dev/null || true)"
      [ -n "$id" ] || yay_die "no item to skip"
      [ "${id#*	}" = waiting ] || yay_die "${id%%	*} isn't waiting for you: nothing skipped"
      id="${id%%	*}"
      [ "$mode" = --skip ] || [ "${mode#--skip=}" = "$id" ] || yay_die "${mode#--skip=} isn't the item the run waits on ($id): nothing skipped"
      _yay_run_set "$id" skipped "skipped by you"; printf 'skipped\t%s\n' "$id"; return ;;
    --continue)
      [ -f "$f" ] || yay_die "no run to continue"
      _yay_session_need_tmux
      ! _yay_run_live || yay_die "the run is still going (yayh session run --status)"
      _yay_run_spawn; return ;;
    brainstorm|plan|build|items) shift ;;
    *) yay_die "$usage" ;;
  esac
  for a in "$@"; do
    case "$a" in --sprint=?*|--target=?*) scope="$a" ;; --repo=*) repo_arg="${a#--repo=}" ;; --yes) yes=1 ;; *) yay_die "$usage" ;; esac
  done
  [ -n "$scope" ] || yay_die "$usage"
  repo="$(_yay_session_repo "$repo_arg")"; slug="$(yay_plugin_slug "$repo")"
  sel="$(_yay_run_select "$repo" "$mode" "$scope")"
  [ -z "$sel" ] || printf '%s\n' "$sel"
  case "
$sel" in *"
item	"*) ;; *) yay_die "nothing to $mode in ${scope#--}" ;; esac
  [ -n "$yes" ] || return 0
  _yay_session_need_tmux; _yay_run_lock
  ! _yay_run_live || yay_die "a run is already going (yayh session run --status, yayh session run --stop)"
  mkdir -p "$(yay_home)"
  { printf 'run\t%s\t%s\t%s\t%s\t%s\n' "$slug" "$repo" "$mode" "${scope#--}" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '%s\n' "$sel" | awk -F '\t' -v OFS='\t' '$1 == "item" { print "item", $2, "todo", "-", "-" } $1 == "skip" { print "item", $2, "skipped", $3, "-" }'
  } > "$f"
  _yay_run_spawn
}
