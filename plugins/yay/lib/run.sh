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
    # An items run follows an open PR too: its checks, its comments and the merge gate.
    $2 == "done" || ($2 == "review" && mode != "items") || $2 == "dropped" || (id in seen) { next }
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
      elif [ "$mode" != items ] && _yay_session_window "$slug/$id"; then printf 'skip\t%s\tits session is open here: yayh session stop %s\n' "$id" "$id"
      else printf 'item\t%s\t%s\t%s\n' "$id" "$stage" "$title"; fi
      # Chains: dependencies not built yet, and ones with an open PR to build on.
      { printf '%s,%s\n' "$after" "$waits" | tr ',' '\n' | sed 's|/.*||'
        for d in $(YAY_REPO="$repo" yay_roadmap_get "$id" depends 2>/dev/null | tr ',' ' '); do [ -z "$(_yay_run_open_pr "$prs" "$d")" ] || echo "$d"; done
      } | awk -v i="$id" '$0 != "-" && $0 != "" && !s[$0]++ { print "chain\t" i "\t" $0 }'
    done
}

# _yay_run_set <id> <state> <reason> [from] [tries step stamp]: one item's row in run.tsv. A skipped item stays skipped.
_yay_run_set() {
  local f; f="$(_yay_run_file)"
  awk -F '\t' -v OFS='\t' -v i="$1" -v s="$2" -v r="${3:--}" -v fr="${4:-}" -v t="${5:-}" -v st="${6:-}" -v sp="${7:-}" -v x="${5+1}" '
    $1 == "item" && $2 == i && ($3 != "skipped" || s == "skipped") {
      $3 = s; $4 = r; if (fr != "") $5 = fr
      # An items run (P-13) keeps tries, step and stamp too.
      if (x) { if ($5 == "") $5 = "-"; if (t != "") $6 = t; else if ($6 == "") $6 = 0
               if (st != "") $7 = st; else if ($7 == "") $7 = "-"; if (sp != "") $8 = sp; else if ($8 == "") $8 = "-" } }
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
  _yay_run_launch _yay_run_set "$repo" "$slug" "$id" "$cmd" && _yay_run_set "$id" running - "$4"
  return 0
}

# _yay_run_launch <setter> <repo> <slug> <id> <cmd>: the item's session on <cmd>; when it can't start, <setter> marks the
# item skipped (a teammate claimed it) or waiting (why), and exit 1.
_yay_run_launch() {
  local out
  if out="$( (YAY_SESSION_CMD="$5" _yay_session_launch "$2" "$3" "$4") 2>&1)"; then printf '%s\n' "$out"; return 0; fi
  out="$(printf '%s\n' "$out" | sed -n '$s/^yayh: //p')"
  case "$out" in *" is claimed by "*) "$1" "$4" skipped "${out%%:*}" ;; *) "$1" "$4" waiting "$out" ;; esac
  return 1
}

# yay_run_tick -> one pass of the loop: marks the current item done once it reached the step's goal and
# moves on, waits on a session that works or asks you something, and starts the item's next step when
# nothing else works. Exit 1 when every item is done or skipped.
yay_run_tick() {
  local f slug repo mode goal row id state from rr r waits sess
  f="$(_yay_run_file)"; [ -f "$f" ] || return 1
  _yay_session_need_tmux
  IFS="$YAY_TAB" read -r _ slug repo mode _ < "$f"
  [ "$mode" != items ] || { _yay_orch_tick; return; }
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

# _yay_orch_set <id> <state> <reason> [tries step stamp]: an items run's row (columns 6-8 kept when not given). A
# change of state or reason is a decision: it goes to the journal with the state the rules read ($_ctx).
_yay_orch_set() {
  local old; old="$(awk -F '\t' -v i="$1" '$1 == "item" && $2 == i { print $3 "\t" $4 }' "$(_yay_run_file)")"
  _yay_run_set "$1" "$2" "${3:--}" "" "${4:-}" "${5:-}" "${6:-}"
  [ "$old" = "$2	${3:--}" ] || _yay_orch_journal "$1" "$2" "${3:--}"
}

# _yay_orch_journal <id> <state> <reason>: one line in $YAY_HOME/runs/<slug>.log: time id stage pr session action
# kind reason (the rule's why when the reason is -).
_yay_orch_journal() {
  local slug j c="${_ctx:-}"
  slug="$(awk -F '\t' 'NR == 1 { print $2 }' "$(_yay_run_file)")"; j="$(yay_home)/runs/$slug.log"
  [ -n "$c" ] || c="-	-	-	$2	-	-"
  mkdir -p "$(dirname "$j")"
  printf '%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$(printf '%s' "$c" | cut -f1-5)" "$([ "$3" != - ] && echo "$3" || printf '%s' "$c" | cut -f6)" >> "$j"
}

# _yay_orch_log [--id=<R-n>] -> the run's journal (all of it, or one item's lines).
_yay_orch_log() {
  local id="" a slug f
  for a in "$@"; do case "$a" in --id=?*) id="${a#--id=}" ;; *) yay_die "usage: yayh session run --log [--id=<R-n>]" ;; esac; done
  f="$(_yay_run_file)"; [ -f "$f" ] || yay_die "no run yet"
  slug="$(awk -F '\t' 'NR == 1 { print $2 }' "$f")"
  [ -f "$(yay_home)/runs/$slug.log" ] || return 0
  awk -F '\t' -v i="$id" 'i == "" || $2 == i' "$(yay_home)/runs/$slug.log"
}

# _yay_orch_prio <stage> -> the closest to merge goes first.
_yay_orch_prio() { case "$1" in review) echo 0 ;; implement|continue|accept) echo 1 ;; plan|decide) echo 2 ;; brainstorm) echo 3 ;; *) echo 4 ;; esac; }

# _yay_orch_blocked <repo> <id> <action> <art> -> why a build-like step can't start now, or nothing: a dependency
# not built (shipped, done in this run, or with an open PR to build on), or a file another running build changes.
_yay_orch_blocked() {
  local repo="$1" id="$2" d st prs="" mine other o oart
  case "$3" in build|follow-up|rebase) ;; *) return 0 ;; esac
  for d in $(YAY_REPO="$repo" yay_roadmap_get "$id" depends 2>/dev/null | tr ',' ' '); do
    case "$d" in *:*) continue ;; esac
    case "$(YAY_REPO="$repo" yay_roadmap_get "$d" status 2>/dev/null || true)" in shipped*|done|dropped) continue ;; esac
    awk -F '\t' -v i="$d" '$1 == "item" && $2 == i && $3 == "done" { f = 1 } END { exit !f }' "$(_yay_run_file)" && continue
    [ -n "$prs" ] || prs="$(_yay_board_prs "$repo" || true)"
    [ -n "$(_yay_run_open_pr "$prs" "$d")" ] && continue
    printf 'needs %s first\n' "$d"; return 0
  done
  case "$4" in P-*) ;; *) return 0 ;; esac
  mine="$(_yay_orch_files "$(YAY_REPO="$repo" yay_roadmap_code_repo "$id" 2>/dev/null || echo "$repo")" "$4")"
  [ -n "$mine" ] || return 0
  awk -F '\t' -v i="$id" '$1 == "item" && $2 != i && $3 == "running" && ($7 == "build" || $7 == "follow-up" || $7 == "rebase") { print $2 "\t" $9 }' "$(_yay_run_file)" \
  | while IFS="$YAY_TAB" read -r o oart; do
      [ -n "$oart" ] && [ "$oart" != - ] || continue
      other="$(_yay_orch_files "$(YAY_REPO="$repo" yay_roadmap_code_repo "$o" 2>/dev/null || echo "$repo")" "$oart")"
      d="$(printf '%s\n' "$other" | awk 'NR == FNR { o[$0] = 1; next } ($0 in o) && !f { print; f = 1 }' - <(printf '%s\n' "$mine"))"
      [ -z "$d" ] || { printf 'shares %s with %s\n' "$d" "$o"; break; }
    done
}

# _yay_orch_evidence <slug> <id> <step> -> the file holding the last 20 lines of the item's pane (kept when the
# window is gone): $YAY_HOME/runs/<slug>-<id>-<step>.txt.
_yay_orch_evidence() {
  local f lines
  f="$(yay_home)/runs/$1-$2-$3.txt"; mkdir -p "$(dirname "$f")"
  lines="$(tmux capture-pane -p -t "$(_yay_session_of "$1/$2" 2>/dev/null):=$1/$2" -S -20 2>/dev/null | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' | tail -20 || true)"
  if [ -n "$lines" ]; then printf '%s\n' "$lines" > "$f"; elif [ ! -f "$f" ]; then echo "(its window was gone)" > "$f"; fi
  printf '%s\n' "$f"
}

# _yay_orch_cmd <repo> <id> <action> <art> -> the command of the item's step.
_yay_orch_cmd() {
  local prs=""
  case "$3" in
    follow-up|rebase) printf '/yay:implement %s --pr\n' "$4" ;;
    *) [ -z "$(YAY_REPO="$1" yay_roadmap_get "$2" depends 2>/dev/null)" ] || prs="$(_yay_board_prs "$1" || true)"
       _yay_run_cmd "$1" "$2" "$prs" ;;
  esac
}

# _yay_orch_decide <repo> <slug> <sessions> <n> <id> <tries> <step> <stamp> <last art> <pane hash> -> "prio n id action
# kind why stage art pr session note tries step state hash": one item's state looked up in the rules.
_yay_orch_decide() {
  local repo="$1" slug="$2" sessions="$3" n="$4" id="$5" tries="$6" step="$7" stamp="$8" last="${9:--}" seen="${10:--}" x st art pr author code prn cur sess note act kind why hash=-
  x="$(_yay_orch_stage "$repo" "$id")"; st="${x%%	*}"; art="${x#*	}"
  pr=-; author=-; prn=""
  code="$(YAY_REPO="$repo" yay_roadmap_code_repo "$id" 2>/dev/null || echo "$repo")"
  if [ "$st" = review ]; then
    prn="$(yay_fm_get "$(YAY_REPO="$code" yay_plan_file "$art" 2>/dev/null || echo /dev/null)" pr 2>/dev/null || true)"
    case "$prn" in ''|*[!0-9]*) pr=unknown ;; *) x="$(_yay_orch_pr "$code" "$prn")"; pr="${x%%	*}"; author="${x#*	}" ;; esac
  elif [ "$st" = done ] && [ "$step" = build ] && yay_gh_logged_in && [ -z "$(_yay_run_item_pr "$repo" "$id")" ] \
    && [ -z "$(yay_fm_get "$(YAY_REPO="$code" yay_plan_file "$last" 2>/dev/null || echo /dev/null)" pr 2>/dev/null || true)" ]; then pr=none; fi
  cur="$st|$pr"
  # A follow-up that just ended: read its PR again before calling it stuck.
  if [ "$stamp" = "$cur" ] && [ -n "$prn" ] && { [ "$step" = follow-up ] || [ "$step" = rebase ]; }; then
    rm -f "$(yay_home)/cache/orch/$(_yay_board_key "$code")-$prn" "$(yay_home)/cache/pr/$(printf '%s' "$code" | cksum | cut -d' ' -f1)-$prn"
    x="$(_yay_orch_pr "$code" "$prn")"; pr="${x%%	*}"; author="${x#*	}"
    cur="$st|$pr"
  fi
  x="$(printf '%s\n' "$sessions" | awk -F '\t' -v OFS='\t' -v s="$slug" -v i="$id" '$10 == s && $3 == i && $4 != "ended" { print $4, $7; exit }')"
  sess="${x%%	*}"; note="${x#*	}"; [ -n "$x" ] || note=-
  # The item moved: tries start over. A PR still settling (checks, comments, base) hasn't moved it yet, so a
  # follow-up that leaves the same failure counts as a failed try.
  if [ "$stamp" != "$cur" ]; then
    case "${stamp%%|*}|$pr" in "$st|checks-pending"|"$st|checks-failing"|"$st|bot-comments"|"$st|behind"|"$st|unknown") ;; *) tries=0 ;; esac
  fi
  if ! _yay_session_window "$slug/$id"; then sess=gone
  # A window no hook reported on yet: yours when the run didn't start it.
  elif [ -z "$x" ] && [ "$step" = - ]; then sess=idle; fi
  if [ "$sess" = stalled ]; then
    # Quiet hooks aren't proof: a long test run prints but calls no tool. Stalled only when its pane didn't change.
    x="$(tmux capture-pane -p -t "$(_yay_session_of "$slug/$id" 2>/dev/null):=$slug/$id" 2>/dev/null || true)"
    if [ -n "$x" ]; then hash="$(printf '%s' "$x" | cksum | cut -d' ' -f1)"; [ "$hash" = "$seen" ] || sess=running; fi
  fi
  # A session you opened yourself and left idle is yours to finish: the run never replaces it.
  if [ "$sess" = idle ] && [ "$step" = - ]; then sess=waiting; [ "$note" != - ] || note="a session you opened is idle: finish or close it"; fi
  case "$sess" in
    waiting|stalled|running) ;;
    idle|gone) if [ "$step" != - ] && [ "$stamp" = "$cur" ]; then [ "$sess" = idle ] && sess=stuck; else sess=free; fi ;;
    *) sess=running ;;
  esac
  # A follow-up never runs on a teammate's branch.
  if [ "$st" = review ] && [ "$author" != - ] && [ "$author" != "$(_yay_board_me 2>/dev/null || true)" ]; then
    printf '%s\t%s\t%s\t%s\t-\tPR #%s is @%s'"'"'s\n' 9 "$n" "$id" theirs "$prn" "$author"; return 0
  fi
  if [ "$st" = gone ]; then printf '%s\t%s\t%s\t%s\n' 9 "$n" "$id" "gone"; return 0; fi
  x="$(yay_orch_rule "$st" "$pr" "$sess" "$tries")"; act="${x%%	*}"; x="${x#*	}"; kind="${x%%	*}"; why="${x#*	}"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(_yay_orch_prio "$st")" "$n" "$id" "$act" "$kind" "$why" "$st" "$art" "$pr" "$sess" "${note:--}" "$tries" "$step" "$cur" "${hash:--}"
}

# _yay_orch_tick -> one pass of an items run: every item's state (stage, PR, session, tries) looked up in the
# rule table (reference/orchestration.md); gates wait for you, auto steps start while slots are free, the
# item closest to merge first. Exit 1 when every item is done or skipped.
_yay_orch_tick() {
  local f slug repo sessions plan id state tries step stamp art st pr cur sess note act kind why
  f="$(_yay_run_file)"
  IFS="$YAY_TAB" read -r _ slug repo _ _ < "$f"
  awk -F '\t' '$1 == "item" && $3 != "done" && $3 != "skipped" { f = 1 } END { exit !f }' "$f" || return 1
  sessions="$(yay_board_sessions)"
  plan="$(awk -F '\t' -v OFS='\t' '$1 == "item" && $3 != "done" && $3 != "skipped" { print NR, $2, $3, ($6 == "" ? 0 : $6), ($7 == "" ? "-" : $7), ($8 == "" ? "-" : $8), ($9 == "" ? "-" : $9), ($11 == "" ? "-" : $11) }' "$f" \
  | while IFS="$YAY_TAB" read -r n id state tries step stamp last seen; do _yay_orch_decide "$repo" "$slug" "$sessions" "$n" "$id" "$tries" "$step" "$stamp" "$last" "$seen"; done \
  | sort -t "$YAY_TAB" -k1,1n -k2,2n)"
  printf '%s\n' "$plan" | while IFS="$YAY_TAB" read -r _ _ id act kind why st art pr sess note tries step cur hash; do
    [ -n "$id" ] || continue
    [ "${hash:--}" = - ] || _yay_orch_col "$id" 11 "$hash"
    _ctx="$st	$pr	$sess	$act	$kind	$why"
    # The table's kind decides: a row turned into a gate only recommends its action, and advice goes to the advisor.
    case "$kind:$act" in
      gate:gate:*|auto:*|advice:advise|:*) ;;
      gate:advise) _yay_orch_set "$id" waiting "$why: open its session and see" "$tries"; continue ;;
      gate:*) _yay_orch_set "$id" waiting "$why · Recommended: $act" "$tries"; continue ;;
      advice:*) act=advise ;;
    esac
    case "$act" in
      gone) _yay_orch_set "$id" waiting "it is no longer on the roadmap" "$tries" ;;
      theirs) _yay_orch_set "$id" skipped "$why" ;;
      done) _yay_orch_set "$id" done - ;;
      wait) _yay_orch_set "$id" running "$([ "$sess" = running ] && echo - || echo "$why")" "$tries" ;;
      gate:answer) _yay_orch_set "$id" waiting "$([ "$note" != - ] && echo "$note" || echo "$why")" "$tries" ;;
      gate:accept-plan) _yay_orch_set "$id" waiting "accept $art: yayh plan accept $art" "$tries" ;;
      gate:failed-twice) _yay_orch_set "$id" waiting "the same step failed twice: see $(_yay_orch_evidence "$slug" "$id" "$step")" "$tries" ;;
      gate:*) _yay_orch_set "$id" waiting "$why$([ "$st" != review ] || printf ' (PR %s)' "$(yay_fm_get "$(YAY_REPO="$(YAY_REPO="$repo" yay_roadmap_code_repo "$id" 2>/dev/null || echo "$repo")" yay_plan_file "$art" 2>/dev/null || echo /dev/null)" pr 2>/dev/null | sed 's/^/#/')")" "$tries" ;;
      advise) _yay_orch_advise_step "$repo" "$slug" "$id" "$st" "$art" "$tries" "$step" "$cur" "$why" ;;
      *) _yay_orch_start "$repo" "$slug" "$id" "$act" "$art" "$st" "$tries" "$cur" "$step" ;;
    esac
  done
  return 0
}

# _yay_orch_col <id> <column> <value>: one more column of an items run's row (9: the step's artifact, 10: the
# state the advisor was asked about).
_yay_orch_col() {
  local f; f="$(_yay_run_file)"
  awk -F '\t' -v OFS='\t' -v i="$1" -v c="$2" -v a="$3" '$1 == "item" && $2 == i { for (k = NF + 1; k < c; k++) $k = "-"; $c = a } { print }' "$f" > "$f.$$" && mv "$f.$$" "$f"
}

# _yay_orch_start <repo> <slug> <id> <action> <art> <stage> <tries> <state> <step>: an auto step in a fresh session,
# when nothing blocks it and a slot is free (retry: the same step again, one more try).
_yay_orch_start() {
  local repo="$1" slug="$2" id="$3" act="$4" art="$5" tries="$7" why_not cmd
  [ "$act" != retry ] || { act="$9"; tries=$((tries + 1)); }
  why_not="$(_yay_orch_blocked "$repo" "$id" "$act" "$art")"
  if [ -n "$why_not" ]; then _yay_orch_set "$id" todo "$why_not"; return 0; fi
  if [ "$(_yay_session_working)" -ge "$(_yay_session_max)" ]; then _yay_orch_set "$id" todo "waiting for a free slot"; return 0; fi
  cmd="$(_yay_orch_cmd "$repo" "$id" "$act" "$art")"
  [ -n "$cmd" ] || { _yay_orch_set "$id" waiting "nothing left to do for $id"; return 0; }
  _yay_run_launch _yay_orch_set "$repo" "$slug" "$id" "$cmd" || return 0
  _yay_orch_set "$id" running - "$tries" "$act" "$8"; _yay_orch_col "$id" 9 "$art"
}

# _yay_orch_advise_step <repo> <slug> <id> <stage> <art> <tries> <step> <state> <why>: no rule settles the item:
# ask the advisor once for this state, then apply a two-way answer (a step counts as one more try) or make a
# one-way answer the gate's recommendation.
_yay_orch_advise_step() {
  local repo="$1" slug="$2" id="$3" st="$4" art="$5" tries="$6" step="$7" cur="$8" why="$9" a act door awhy
  if [ "$(awk -F '\t' -v i="$id" '$1 == "item" && $2 == i { print $10 }' "$(_yay_run_file)")" != "$cur" ]; then
    yay_orch_advise "$repo" "$slug" "$id" "$st" "$art" "$step" "$why"
    _yay_orch_set "$id" running "asking the advisor" "$tries"; _yay_orch_col "$id" 10 "$cur"; return 0
  fi
  a="$(yay_orch_advice "$slug" "$id")"
  case "$a" in
    asking) _yay_orch_set "$id" running "asking the advisor" "$tries"; return 0 ;;
    none) _yay_orch_set "$id" waiting "the advisor gave no usable answer: open its session and see" "$tries"; return 0 ;;
  esac
  act="${a%%	*}"; a="${a#*	}"; door="${a%%	*}"; awhy="${a#*	}"
  _ctx="$(printf '%s' "${_ctx:-}" | cut -f1-3)	$act	advice	$awhy ($door)"
  if [ "$door" = one-way ] || [ "${act#gate:}" != "$act" ] || [ "$act" = advise ] || { [ "$act" = done ] && [ "$st" != done ]; }; then
    _yay_orch_set "$id" waiting "$why · Recommended: $act (advisor): $awhy" "$tries"; return 0
  fi
  # Applied once: the same state later asks again rather than replaying this answer.
  _yay_orch_col "$id" 10 "applied"
  case "$act" in
    done) _yay_orch_set "$id" done "advisor: $awhy" ;;
    wait) _yay_orch_set "$id" running "advisor: $awhy" "$tries" ;;
    *) [ "$act" = retry ] || step="$act"
       _yay_orch_start "$repo" "$slug" "$id" retry "$art" "$st" "$tries" "$cur" "$step" ;;
  esac
}

# _yay_run_loop: a tick every $YAY_RUN_TICK seconds (15) until the run is finished.
_yay_run_loop() { while ( _yay_run_lock; yay_run_tick ); do sleep "${YAY_RUN_TICK:-15}"; done; }

# _yay_run_spawn: the loop in the tmux session yay-run, with this kit's yayh.
_yay_run_spawn() {
  $YAY_SESSION_ENV tmux new-session -d -s "$YAY_RUN_SESSION" -n run -e "YAY_HOME=$(yay_home)" \
    "$YAY_SESSION_ENV $(printf '%q' "$YAY_KIT_ROOT/bin/yayh") session run --loop"
  printf 'started\t%s\n' "$YAY_RUN_SESSION"
}

# yay_run_sprint <brainstorm|plan|build|items|add> --sprint=<n>|--target=<v> [--repo=<slug>] [--yes]
#   (a run of the same plugin and mode already going, or add: the items join it)
#   | --status | --log [--id=] | --stop | --skip | --continue | --loop | --tick
yay_run_sprint() {
  local mode="${1:-}" a scope="" repo_arg="" yes="" repo slug sel f id join=""
  local usage="usage: yayh session run brainstorm|plan|build|items|add --sprint=<n>|--target=<v> [--repo=<slug>] [--yes] | --status | --stop | --skip | --continue"
  f="$(_yay_run_file)"
  case "$mode" in
    --log|--log=*) shift; _yay_orch_log "$@"; return ;;
    --status)
      [ ! -f "$f" ] || cat "$f"
      # The last decision on each item of an items run.
      [ ! -f "$f" ] || awk -F '\t' 'NR == 1 { print $2 }' "$f" | while read -r a; do
        [ ! -f "$(yay_home)/runs/$a.log" ] || awk -F '\t' -v OFS='\t' '{ l[$2] = $1 OFS $6 OFS $8; if (!(($2) in o)) { o[$2] = ++n; ids[n] = $2 } } END { for (k = 1; k <= n; k++) print "last", ids[k], l[ids[k]] }' "$(yay_home)/runs/$a.log"
      done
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
      if [ "$mode" = --skip ]; then
        id="$(awk -F '\t' '$1 == "item" && $3 == "waiting" { print $2 "\t" $3; exit }' "$f" 2>/dev/null || true)"
        [ -n "$id" ] || id="$(awk -F '\t' '$1 == "item" && $3 != "done" && $3 != "skipped" { print $2 "\t" $3; exit }' "$f" 2>/dev/null || true)"
      else
        id="$(awk -F '\t' -v i="${mode#--skip=}" '$1 == "item" && $2 == i && $3 != "done" && $3 != "skipped" { print $2 "\t" $3 }' "$f" 2>/dev/null || true)"
        [ -n "$id" ] || yay_die "${mode#--skip=} isn't left in the run: nothing skipped"
      fi
      [ -n "$id" ] || yay_die "no item to skip"
      [ "${id#*	}" = waiting ] || yay_die "${id%%	*} isn't waiting for you: nothing skipped"
      id="${id%%	*}"
      _yay_run_set "$id" skipped "skipped by you"; printf 'skipped\t%s\n' "$id"; return ;;
    --continue)
      [ -f "$f" ] || yay_die "no run to continue"
      _yay_session_need_tmux
      ! _yay_run_live || yay_die "the run is still going (yayh session run --status)"
      _yay_run_spawn; return ;;
    brainstorm|plan|build|items) shift ;;
    add)
      shift; _yay_run_live && [ -f "$f" ] || yay_die "no run going: start one with yayh session run items --sprint=<n> --yes"
      mode="$(awk -F '\t' 'NR == 1 { print $4 }' "$f")"; set -- "$@" "--repo=$(awk -F '\t' 'NR == 1 { print $2 }' "$f")" ;;
    *) yay_die "$usage" ;;
  esac
  for a in "$@"; do
    case "$a" in --sprint=?*|--target=?*) scope="$a" ;; --repo=*) repo_arg="${a#--repo=}" ;; --yes) yes=1 ;; *) yay_die "$usage" ;; esac
  done
  [ -n "$scope" ] || yay_die "$usage"
  repo="$(_yay_session_repo "$repo_arg")"; slug="$(yay_plugin_slug "$repo")"
  sel="$(_yay_run_select "$repo" "$mode" "$scope")"
  # A run of the same plugin and mode going: these items join it, minus the ones it already has.
  if [ -f "$f" ] && _yay_run_live && [ "$(awk -F '\t' 'NR == 1 { print $2 "\t" $4 }' "$f")" = "$slug	$mode" ]; then
    join=1; sel="$(printf '%s\n' "$sel" | awk -F '\t' 'NR == FNR { if ($1 == "item") have[$2] = 1; next } $0 != "" && !($2 in have)' "$f" -)"
  fi
  [ -z "$sel" ] || printf '%s\n' "$sel"
  case "
$sel" in *"
item	"*) ;; *) yay_die "nothing to $mode in ${scope#--}$([ -z "$sel" ] || echo ": every item is skipped above")" ;; esac
  [ -n "$yes" ] || return 0
  _yay_session_need_tmux; _yay_run_lock
  if [ -n "$join" ] && _yay_run_live; then
    printf '%s\n' "$sel" | awk -F '\t' -v OFS='\t' '$1 == "item" { print "item", $2, "todo", "-", "-" } $1 == "skip" { print "item", $2, "skipped", $3, "-" }' >> "$f"
    awk -F '\t' -v OFS='\t' -v n="${scope#--}" 'NR == 1 { k = n; sub(/=.*/, "", k); $5 = (index($5, k "=") == 1 ? $5 "," substr(n, length(k) + 2) : $5 "," n) } { print }' "$f" > "$f.$$" && mv "$f.$$" "$f"
    printf 'added\t%s\n' "${scope#--}"; return 0
  fi
  ! _yay_run_live || yay_die "a run is already going (yayh session run --status, yayh session run --stop); yayh session run add --sprint=<n> adds to it"
  mkdir -p "$(yay_home)"
  { printf 'run\t%s\t%s\t%s\t%s\t%s\n' "$slug" "$repo" "$mode" "${scope#--}" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '%s\n' "$sel" | awk -F '\t' -v OFS='\t' '$1 == "item" { print "item", $2, "todo", "-", "-" } $1 == "skip" { print "item", $2, "skipped", $3, "-" }'
  } > "$f"
  _yay_run_spawn
}
