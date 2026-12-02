# shellcheck shell=bash
# `yayh board`: the roadmap items and work in flight of this repo (and, on request,
# its sibling plugins) with their PRs, CI and the Claude sessions working on them.
# State lives in $YAY_HOME (default ~/.yay), never in the repos.

yay_home() { printf '%s\n' "${YAY_HOME:-$HOME/.yay}"; }

_yay_board_age() { # <file> -> seconds since it changed (large when missing)
  local m
  m="$(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null)" || { echo 999999; return; }
  echo $(( $(date +%s) - m ))
}

_yay_board_key() { printf '%s-%s\n' "$(basename "$1")" "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"; }

_yay_board_slug() { YAY_REPO="$1" yay_config_get plugin.slug 2>/dev/null || basename "$1"; }

# _yay_board_repos [all|a,b] -> repo paths, this one first, then the harnessed peers asked for.
_yay_board_repos() {
  local want="${1:-}" root d _n slug h path list
  root="$(cd "$(yay_repo_root)" && pwd -P)"; printf '%s\n' "$root"
  [ -n "$want" ] || return 0
  list="$(printf '%s' "$want" | tr ',' '\n')"
  while IFS="$YAY_TAB" read -r d _n slug h path; do
    [ "$h" = yes ] || continue
    path="$(cd "$path" && pwd -P)"; [ "$path" != "$root" ] || continue
    if [ "$want" = all ] || yay_in_list "$d" "$list" || yay_in_list "$slug" "$list"; then printf '%s\n' "$path"; fi
  done <<EOT
$(yay_roadmap_peers)
EOT
}

# _yay_board_items [--today=] -> sprint id stage size title next branch pr, for $YAY_REPO:
# every row of `yayh status`, then the roadmap items it doesn't list (shipped ones left out).
_yay_board_items() {
  local t
  t="$(yay_mktemp -d)"
  { yay_roadmap_parse 2>/dev/null || true; } > "$t/parse"
  { _yay_st_arts 2>/dev/null || true; } > "$t/arts"
  { yay_status "$@" 2>/dev/null || true; } > "$t/status"
  awk -F '\t' -v OFS='\t' '
    function nz(v) { return v == "" ? "-" : v }
    FILENAME == ARGV[1] { if ($1 == "I") { sec[$2] = $5; size[$2] = $4; title[$2] = $7; rst[$2] = $3; order[++n] = $2 } next }
    FILENAME == ARGV[2] {
      rm[$2] = $4; fr[$2] = $5; br[$2] = $6; pr[$2] = $7
      if ($1 == "plan" && $3 != "dropped" && $4 != "-") plan[$4] = $2
      next
    }
    {
      art = $2; sub(/\/.*/, "", art); id = art
      r = rm[art]; if (r == "" || r == "-") r = fr[art]
      if (art !~ /^R-/ && r ~ /^R-/ && (r in sec)) id = r
      if (id in seen) next
      seen[id] = 1
      a = (art in br) ? art : plan[id]
      print nz(sec[id]), id, $3, nz(size[id]), (id == art ? $5 : title[id]), nz($4), nz(br[a]), nz(pr[a])
    }
    END {
      for (i = 1; i <= n; i++) {
        id = order[i]; if (id in seen) continue
        st = rst[id]; sub(/:.*/, "", st); if (st ~ /^shipped/) continue
        a = plan[id]
        print sec[id], id, st, size[id], title[id], "-", nz(br[a]), nz(pr[a])
      }
    }' "$t/parse" "$t/arts" "$t/status"
  rm -rf "$t"
}

# _yay_board_prs <repo> -> branch number ci owner, one per open PR (ci: pass|fail|pending|-).
_yay_board_prs() {
  (cd "$1" && gh pr list --state open --limit 100 --json number,headRefName,author,statusCheckRollup --jq '
    .[] | ((.statusCheckRollup // []) | map(.conclusion // .state // "PENDING")) as $c
    | [.headRefName, (.number | tostring),
       (if ($c | length) == 0 then "-"
        elif any($c[]; . == "FAILURE" or . == "ERROR" or . == "TIMED_OUT" or . == "CANCELLED" or . == "ACTION_REQUIRED") then "fail"
        elif all($c[]; . == "SUCCESS" or . == "NEUTRAL" or . == "SKIPPED") then "pass"
        else "pending" end),
       .author.login] | @tsv') 2>/dev/null
}

# yay_board_sessions -> session repo item state pane updated, newest first, one per
# $YAY_HOME/sessions/<id>.tsv (session repo slug branch cwd item pane state updated).
# A session whose tmux pane is gone counts as ended.
yay_board_sessions() {
  local d f panes=""
  d="$(yay_home)/sessions"; [ -d "$d" ] || return 0
  command -v tmux >/dev/null 2>&1 && panes=" $(tmux list-panes -a -F '#{pane_id}' 2>/dev/null | tr '\n' ' ')"
  for f in "$d"/*.tsv; do [ -f "$f" ] && cat "$f"; done | awk -F '\t' -v OFS='\t' -v panes="$panes" '
    NF >= 9 {
      st = $8
      if (st != "ended" && $7 != "-" && panes != "" && index(panes " ", " " $7 " ") == 0) st = "ended"
      print $9, $1, $2, $6, st, $7
    }' | sort -r | awk -F '\t' -v OFS='\t' '{ print $2, $3, $4, $5, $6, $1 }'
}

# yay_board_data [--repos=all|a,b] [--refresh] [--today=] ->
#   repo sprint id stage size title next pr ci owner session
yay_board_data() {
  local a repos="" refresh="" today_arg="" dir t i=0 n repo key prs
  for a in "$@"; do
    case "$a" in
      --repos=*) repos="${a#--repos=}" ;;
      --refresh) refresh=1 ;;
      --today=*) today_arg="$a" ;;
      *) yay_die "usage: yayh board data [--repos=all|a,b] [--refresh]" ;;
    esac
  done
  dir="$(yay_home)/cache/board"; mkdir -p "$dir"
  if [ -z "${YAY_BOARD_NO_GH:-}" ] && ! yay_gh_logged_in; then
    yay_warn "gh is not logged in: the PR and CI columns stay empty (gh auth login)"; YAY_BOARD_NO_GH=1
  fi
  t="$(yay_mktemp -d)"
  while IFS= read -r repo; do
    [ -n "$repo" ] || continue
    i=$((i + 1)); key="$dir/$(_yay_board_key "$repo")"
    printf '%s\n' "$repo" > "$t/$i"
    (
      if [ -n "$refresh" ] || [ "$(_yay_board_age "$key.tsv")" -ge "${YAY_BOARD_TTL:-30}" ]; then
        YAY_REPO="$repo" _yay_board_items $today_arg > "$key.tsv.$$" && mv "$key.tsv.$$" "$key.tsv"
      fi
      if [ -z "${YAY_BOARD_NO_GH:-}" ] && { [ -n "$refresh" ] || [ "$(_yay_board_age "$key.gh.tsv")" -ge "${YAY_BOARD_GH_TTL:-120}" ]; }; then
        _yay_board_prs "$repo" > "$key.gh.tsv.$$" && mv "$key.gh.tsv.$$" "$key.gh.tsv"
      fi
    ) &
  done <<EOT
$(_yay_board_repos "$repos")
EOT
  wait
  YAY_BOARD_SESS="$(yay_board_sessions)"; export YAY_BOARD_SESS
  n=0
  while [ "$n" -lt "$i" ]; do
    n=$((n + 1)); repo="$(cat "$t/$n")"; key="$dir/$(_yay_board_key "$repo")"
    prs="$key.gh.tsv"; { [ -f "$prs" ] && [ -z "${YAY_BOARD_NO_GH:-}" ]; } || prs=/dev/null
    awk -F '\t' -v OFS='\t' -v slug="$(_yay_board_slug "$repo")" -v repo="$repo" '
      BEGIN {
        k = split(ENVIRON["YAY_BOARD_SESS"], L, "\n")
        for (j = 1; j <= k; j++) { split(L[j], c, "\t"); if (c[2] == repo && c[4] != "ended" && !(c[3] in ss)) ss[c[3]] = c[4] }
      }
      FILENAME == ARGV[1] && ARGV[1] != "/dev/null" { prb[$1] = $2; ci[$2] = $3; own[$2] = $4; next }
      {
        p = $8; if ($7 != "-" && ($7 in prb)) p = prb[$7]
        print slug, $1, $2, $3, $4, $5, $6, p, (p in ci ? ci[p] : "-"), (p in own ? own[p] : "-"), ($2 in ss ? ss[$2] : "-")
      }' "$prs" "$key.tsv"
  done
  rm -rf "$t"
}

# _yay_board_lines [data args] -> slug id pr display, one per item (display for people).
_yay_board_lines() {
  yay_board_data "$@" | awk -F '\t' -v OFS='\t' '
    function badge(s) { return s == "running" ? "● run " : s == "waiting" ? "◐ WAIT" : s == "idle" ? "○ idle" : "      " }
    {
      pr = $8 == "-" ? "" : "#" $8 ($9 == "-" ? "" : " " $9)
      sp = $2 ~ /^[0-9]+$/ ? "S" $2 : $2
      print $1, $3, $8, sprintf("%-14.14s %-6s %-6s %-12.12s %s %-2s %s  %s", $1, sp, $3, $4, badge($11), $5 == "-" ? "" : $5, $6, pr)
    }'
}

# yay_board_preview <slug> <id> -> what the item is about, for the board's preview pane.
yay_board_preview() {
  local repo; repo="$(_yay_session_repo "$1")"
  YAY_REPO="$repo" yay_board_data 2>/dev/null | awk -F '\t' -v i="$2" '$3 == i {
    printf "%s  %s\nstage: %s · size: %s · sprint: %s\nnext:  %s\n", $3, $6, $4, $5, $2, $7
    if ($8 != "-") printf "PR:    #%s  CI: %s  by %s\n", $8, $9, $10
    if ($11 != "-") printf "Claude: %s\n", $11
    exit }'
  echo
  (cd "$repo" && YAY_REPO="$repo" "$YAY_KIT_ROOT/bin/yayh" artifact context "$2" 2>/dev/null) || true
}

# yay_board_pr <slug> <pr> -> opens the PR in the browser.
yay_board_pr() {
  [ "${2:-}" != - ] && [ -n "${2:-}" ] || { yay_warn "no PR for this item yet"; return 0; }
  (cd "$(_yay_session_repo "$1")" && gh pr view "$2" --web >/dev/null 2>&1) || yay_warn "gh could not open PR #$2"
}

# yay_board_repos_meta -> this repo, then every harnessed peer:
#   R slug name path capacity current-sprint, then S slug n start end per sprint.
yay_board_repos_meta() {
  local repo f slug cur
  while IFS= read -r repo; do
    [ -n "$repo" ] || continue
    slug="$(_yay_board_slug "$repo")"
    f="$( (YAY_REPO="$repo" yay_roadmap_file) 2>/dev/null || true)"
    cur="$( (YAY_REPO="$repo" yay_roadmap_current) 2>/dev/null | cut -f1 || true)"
    printf 'R\t%s\t%s\t%s\t%s\t%s\n' "$slug" "$(YAY_REPO="$repo" yay_config_get plugin.name 2>/dev/null | sed 's/ - .*//' || echo "$slug")" "$repo" \
      "$( [ -f "$f" ] && yay_fm_get "$f" capacity 2>/dev/null || echo 8)" "${cur:--}"
    [ -f "$f" ] && YAY_REPO="$repo" yay_roadmap_parse "$f" 2>/dev/null | awk -F '\t' -v OFS='\t' -v s="$slug" '$1 == "S" { print "S", s, $2, $3, $4 }'
  done <<EOT
$(_yay_board_repos all)
EOT
  return 0
}

# _yay_board_web [port]: serve the board on 127.0.0.1 behind a new random token each start.
_yay_board_web() {
  local port="${1:-4387}"
  command -v node >/dev/null 2>&1 || yay_die "the web board needs node (brew install node)"
  case "$port" in ""|*[!0-9]*) yay_die "bad port '$port'" ;; esac
  [ "$port" -ge 1024 ] && [ "$port" -le 65535 ] || yay_die "port must be between 1024 and 65535"
  YAY_BOARD_TOKEN="$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')" YAY_BOARD_YAYH="$YAY_KIT_ROOT/bin/yayh" \
    YAY_REPO="$(_yay_session_repo)" exec node "$YAY_KIT_ROOT/board/server.js" --port="$port"
}

# yay_board [--repos=all|a,b] [--web [--port=]]: the board in the terminal. fzf when installed (Enter starts
# or jumps to the item's Claude session), else a numbered menu.
yay_board() {
  local a repos="" y web="" port=""
  for a in "$@"; do
    case "$a" in
      --repos=*) repos="$a" ;;
      --web) web=1 ;;
      --port=*) port="${a#--port=}" ;;
      *) yay_die "usage: yayh board [--repos=all|a,b] | board --web [--port=4387]" ;;
    esac
  done
  [ -z "$web" ] || { _yay_board_web "$port"; return; }
  y="$(printf '%q' "$YAY_KIT_ROOT/bin/yayh")"
  if command -v fzf >/dev/null 2>&1 && [ -t 1 ]; then _yay_board_fzf "$y" "$repos"; else _yay_board_menu "$repos"; fi
}

_yay_board_fzf() {
  local y="$1" repos="$2" port loop
  port=$(( 20000 + RANDOM % 20000 ))
  ( while sleep "${YAY_BOARD_RELOAD:-5}"; do
      curl -s -XPOST "localhost:$port" -d "reload($y board lines $repos)" >/dev/null 2>&1 || true
    done ) &
  loop=$!
  "$YAY_KIT_ROOT/bin/yayh" board lines $repos 2>/dev/null | fzf --listen="$port" --ansi --delimiter='\t' --with-nth=4 \
    --header 'Enter: start or jump to Claude · ctrl-o: open PR · ctrl-r: refresh · ctrl-a: all plugins · ctrl-t: this plugin · type to filter' \
    --preview "$y board preview {1} {2}" --preview-window='right,45%,wrap' \
    --bind "enter:execute-silent($y session start {2} --repo={1})+reload($y board lines $repos)" \
    --bind "ctrl-o:execute-silent($y board pr {1} {3})" \
    --bind "ctrl-r:reload($y board lines $repos --refresh)" \
    --bind "ctrl-a:reload($y board lines --repos=all)" \
    --bind "ctrl-t:reload($y board lines)" || true
  kill "$loop" 2>/dev/null || true
}

_yay_board_menu() {
  local repos="$1" lines n pick slug id
  command -v fzf >/dev/null 2>&1 || yay_warn "fzf is not installed (brew install fzf): showing a numbered menu"
  while :; do
    lines="$(_yay_board_lines $repos 2>/dev/null)"
    printf '%s\n' "$lines" | awk -F '\t' 'NF { printf "%3d  %s\n", NR, $4 }'
    printf 'Number to start or jump to Claude, r to refresh, q to quit: '
    IFS= read -r pick || return 0
    case "$pick" in
      q|Q) return 0 ;;
      r|R|"") continue ;;
      *[!0-9]*) continue ;;
    esac
    n="$(printf '%s\n' "$lines" | sed -n "${pick}p")"; [ -n "$n" ] || continue
    slug="$(printf '%s' "$n" | cut -f1)"; id="$(printf '%s' "$n" | cut -f2)"
    yay_session start "$id" --repo="$slug" || true
  done
}
