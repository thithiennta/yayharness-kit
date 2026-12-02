# shellcheck shell=bash
# `yayh board`: the roadmap items and work in flight of this repo (and, on request,
# its sibling plugins) with their PRs, CI and the Claude sessions working on them.
# State lives in $YAY_HOME (default ~/.yay), never in the repos.

_yay_board_key() { printf '%s-%s\n' "$(basename "$1")" "$(printf '%s' "$1" | cksum | cut -d' ' -f1)"; }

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

# _yay_board_items [--today=] -> sprint id stage size title next branch pr target, for $YAY_REPO:
# every row of `yayh status`, then the roadmap items it doesn't list (shipped ones left out).
_yay_board_items() {
  local t
  t="$(yay_mktemp -d)"
  { yay_roadmap_parse 2>/dev/null || true; } > "$t/parse"
  { _yay_st_arts 2>/dev/null || true; } > "$t/arts"
  { yay_status "$@" 2>/dev/null || true; } > "$t/status"
  awk -F '\t' -v OFS='\t' '
    function nz(v) { return v == "" ? "-" : v }
    FILENAME == ARGV[1] { if ($1 == "I") { sec[$2] = $5; size[$2] = $4; title[$2] = $7; rst[$2] = $3; order[++n] = $2 } else if ($1 == "T") tgt[$2] = $3; next }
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
      print nz(sec[id]), id, $3, nz(size[id]), (id == art ? $5 : title[id]), nz($4), nz(br[a]), nz(pr[a]), nz(tgt[id])
    }
    END {
      for (i = 1; i <= n; i++) {
        id = order[i]; if (id in seen) continue
        st = rst[id]; sub(/:.*/, "", st); if (st ~ /^shipped/) continue
        a = plan[id]
        print sec[id], id, st, size[id], title[id], "-", nz(br[a]), nz(pr[a]), nz(tgt[id])
      }
    }' "$t/parse" "$t/arts" "$t/status"
  rm -rf "$t"
}

# _yay_board_prs <repo> -> branch number ci owner state, one per recent PR, open ones first
# (ci: pass|fail|pending|-; state: open|draft|merged|closed).
_yay_board_prs() {
  (cd "$1" && gh pr list --state all --limit 200 --json number,headRefName,author,statusCheckRollup,isDraft,state --jq '
    sort_by(.state != "OPEN") | .[] | ((.statusCheckRollup // []) | map(.conclusion // .state // "PENDING")) as $c
    | [.headRefName, (.number | tostring),
       (if ($c | length) == 0 then "-"
        elif any($c[]; . == "FAILURE" or . == "ERROR" or . == "TIMED_OUT" or . == "CANCELLED" or . == "ACTION_REQUIRED") then "fail"
        elif all($c[]; . == "SUCCESS" or . == "NEUTRAL" or . == "SKIPPED") then "pass"
        else "pending" end),
       .author.login,
       (if .state == "OPEN" then (if .isDraft then "draft" else "open" end) else (.state | ascii_downcase) end)] | @tsv') 2>/dev/null
}

# Claims: starting an item pushes an empty branch yay/claim/<id>/<login> to origin, so every teammate's
# board shows who took it before any plan or PR exists. YAY_BOARD_CLAIM=0 turns it off.

# _yay_board_me -> this machine's GitHub login (cached in $YAY_HOME/gh-login; $YAY_BOARD_ME wins).
_yay_board_me() {
  local f me="${YAY_BOARD_ME:-}"
  f="$(yay_home)/gh-login"
  if [ -z "$me" ]; then
    [ -s "$f" ] || { mkdir -p "$(yay_home)"; gh api user --jq .login > "$f.$$" 2>/dev/null && mv "$f.$$" "$f"; rm -f "$f.$$"; }
    me="$(cat "$f" 2>/dev/null || true)"
  fi
  printf '%s' "$me" | tr -cd 'A-Za-z0-9-'
}

_yay_board_claiming() { [ "${YAY_BOARD_CLAIM:-1}" != 0 ] && git -C "$1" remote get-url origin >/dev/null 2>&1; }

# _yay_board_claims <repo> -> id login, one per claim branch on origin.
_yay_board_claims() {
  _yay_board_claiming "$1" || return 0
  git -C "$1" ls-remote --heads origin 'refs/heads/yay/claim/*' 2>/dev/null \
    | awk -F '\t' -v OFS='\t' '{ n = split($2, p, "/"); if (n == 6) print p[5], p[6] }'
}

# _yay_board_claim <repo> <id> [--release] -> claims the item for this machine's user (or releases it).
# The branch holds one empty commit with no parent, so no local work ever leaves the machine.
_yay_board_claim() {
  local repo="$1" id="$2" me ref tree c
  _yay_board_claiming "$repo" || return 0
  me="$(_yay_board_me)"; [ -n "$me" ] || { yay_warn "can't tell your GitHub login (gh auth login): $id is not claimed"; return 0; }
  ref="refs/heads/yay/claim/$id/$me"
  rm -f "$(yay_home)/cache/board/$(_yay_board_key "$repo").claims"
  if [ "${3:-}" = --release ]; then
    git -C "$repo" push -q origin ":$ref" 2>/dev/null || yay_warn "couldn't release the claim on $id"
    return 0
  fi
  _yay_board_claims "$repo" | awk -F '\t' -v i="$id" -v me="$me" '$1 == i && $2 == me { f = 1 } END { exit !f }' && return 0
  tree="$(git -C "$repo" hash-object -t tree -w /dev/null)" \
    && c="$(printf 'yay: %s claimed by %s\n' "$id" "$me" | git -C "$repo" commit-tree "$tree")" \
    && git -C "$repo" push -q origin "$c:$ref" 2>/dev/null \
    || yay_warn "couldn't push the claim on $id: teammates won't see you took it"
}

# yay_board_sessions -> session repo item state pane updated note since active slug, newest first, one
# per $YAY_HOME/sessions/<id>.tsv (session repo slug branch cwd item pane state updated note since;
# its mtime is the last activity). note is what a waiting session asks, else -; since is when it
# entered its state. A session whose tmux pane is gone, or that has been silent for a day, counts as
# ended; one running with no activity for $YAY_STALL_MIN minutes (20) is stalled; files of sessions
# silent for a week are removed.
yay_board_sessions() {
  local d f panes="" day week stall
  d="$(yay_home)/sessions"; [ -d "$d" ] || return 0
  command -v tmux >/dev/null 2>&1 && panes=" $(tmux list-panes -a -F '#{pane_id}' 2>/dev/null | tr '\n' ' ' || true)"
  day="$(date -u -v-1d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '1 day ago' +%Y-%m-%dT%H:%M:%SZ)"
  week="$(date -u -v-7d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '7 days ago' +%Y-%m-%dT%H:%M:%SZ)"
  stall="$(date -u -v-"${YAY_STALL_MIN:-20}"M +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "${YAY_STALL_MIN:-20} minutes ago" +%Y-%m-%dT%H:%M:%SZ)"
  for f in "$d"/*.tsv; do
    [ -f "$f" ] || continue
    if [ "$(cut -f9 "$f")" \< "$week" ]; then rm -f "$f"; else printf '%s\t%s\n' "$(sed -n 1p "$f")" "$(date -u -r "$f" +%Y-%m-%dT%H:%M:%SZ)"; fi
  done \
  | awk -F '\t' -v OFS='\t' -v panes="$panes" -v day="$day" -v stall="$stall" '
    NF >= 10 {
      st = $8; act = $NF; n = NF - 1
      if (st != "ended" && $7 != "-" && panes != "" && index(panes " ", " " $7 " ") == 0) st = "ended"
      if (st != "ended" && $9 < day) st = "ended"
      if (st == "running" && act < stall) st = "stalled"
      print $9, $1, $2, $6, st, $7, (st == "waiting" && n >= 10 && $10 != "" ? $10 : "-"), (n >= 11 && $11 != "" ? $11 : $9), act, $3
    }' | sort -r | awk -F '\t' -v OFS='\t' '{ print $2, $3, $4, $5, $6, $1, $7, $8, $9, $10 }'
}

# yay_board_data [--repos=all|a,b] [--refresh] [--today=] ->
#   repo sprint id stage size title next pr ci owner session target prstate ask since active claim mine
# (owner: the PR's author, else who claimed it; claim: teammates who claimed it; mine: yes when you did).
yay_board_data() {
  local a repos="" refresh="" today_arg="" dir t i=0 n repo key prs me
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
      # Items change with commits (any worktree) or edits under docs/: recompute then, or after 5 min.
      fp="$( { git -C "$repo" worktree list --porcelain 2>/dev/null; git -C "$repo" status --porcelain -- docs 2>/dev/null; printf '%s\n' "$today_arg"; } | cksum)"
      if [ -n "$refresh" ] || [ ! -f "$key.tsv" ] || [ "$(yay_file_age "$key.tsv")" -ge 300 ] || [ "$fp" != "$(cat "$key.fp" 2>/dev/null)" ] \
        || [ -n "$(find "$repo/docs" -newer "$key.tsv" -print 2>/dev/null | sed -n 1p)" ]; then
        YAY_REPO="$repo" _yay_board_items $today_arg > "$key.tsv.$$" && mv "$key.tsv.$$" "$key.tsv" && printf '%s\n' "$fp" > "$key.fp"
      fi
      if [ -z "${YAY_BOARD_NO_GH:-}" ] && { [ -n "$refresh" ] || [ "$(yay_file_age "$key.gh.tsv")" -ge 120 ]; }; then
        _yay_board_prs "$repo" > "$key.gh.tsv.$$" && mv "$key.gh.tsv.$$" "$key.gh.tsv"
      fi
      if _yay_board_claiming "$repo" && { [ -n "$refresh" ] || [ "$(yay_file_age "$key.claims")" -ge 120 ]; }; then
        # Your claims on items that left the board (shipped, dropped) are released.
        me="$(_yay_board_me)"; on="$key.tsv"; [ -f "$on" ] || { on=/dev/null; me=""; }
        _yay_board_claims "$repo" | awk -F '\t' -v OFS='\t' -v me="$me" 'FILENAME == ARGV[1] { on[$2] = 1; next } me != "" && $2 == me && !($1 in on) { print $1 > "/dev/stderr"; next } { print }' "$on" - \
          2> "$key.claims.gone" > "$key.claims.$$"
        while IFS= read -r gone; do _yay_board_claim "$repo" "$gone" --release; done < "$key.claims.gone"
        mv "$key.claims.$$" "$key.claims"; rm -f "$key.claims.gone"
      fi
    ) &
  done <<EOT
$(_yay_board_repos "$repos")
EOT
  wait
  YAY_BOARD_SESS="$(yay_board_sessions)"; export YAY_BOARD_SESS
  # A board window with no tracked session (hooks not installed yet) still counts as open.
  YAY_BOARD_WINS="$(tmux list-windows -t "${YAY_TMUX_SESSION:-yay}" -F '#{window_name}' 2>/dev/null || true)"; export YAY_BOARD_WINS
  n=0
  while [ "$n" -lt "$i" ]; do
    n=$((n + 1)); repo="$(cat "$t/$n")"; key="$dir/$(_yay_board_key "$repo")"
    prs="$key.gh.tsv"; { [ -f "$prs" ] && [ -z "${YAY_BOARD_NO_GH:-}" ]; } || prs=/dev/null
    me=""; [ ! -s "$key.claims" ] || me="$(_yay_board_me)"
    YAY_BOARD_CLAIMS="$(cat "$key.claims" 2>/dev/null || true)" awk -F '\t' -v OFS='\t' -v slug="$(yay_plugin_slug "$repo")" -v repo="$repo" -v me="$me" '
      BEGIN {
        k = split(ENVIRON["YAY_BOARD_CLAIMS"], L, "\n")
        for (j = 1; j <= k; j++) { split(L[j], c, "\t"); if (c[2] == me) mine[c[1]] = 1; else if (c[2] != "") cl[c[1]] = (c[1] in cl ? cl[c[1]] "," : "") c[2] }
        k = split(ENVIRON["YAY_BOARD_SESS"], L, "\n")
        for (j = 1; j <= k; j++) { split(L[j], c, "\t"); if (c[2] == repo && c[4] != "ended" && !(c[3] in ss)) { ss[c[3]] = c[4]; sn[c[3]] = c[7]; sc[c[3]] = c[8]; sa[c[3]] = c[9] } }
        k = split(ENVIRON["YAY_BOARD_WINS"], L, "\n"); for (j = 1; j <= k; j++) win[L[j]] = 1
      }
      FILENAME == ARGV[1] && ARGV[1] != "/dev/null" { if (!($1 in prb)) prb[$1] = $2; ci[$2] = $3; own[$2] = $4; pst[$2] = $5; next }
      {
        p = $8; if ($7 != "-" && ($7 in prb)) p = prb[$7]
        o = (p in own) ? own[p] : ($2 in cl) ? cl[$2] : ($2 in mine) ? me : "-"; sub(/,.*/, "", o)
        print slug, $1, $2, $3, $4, $5, $6, p, (p in ci ? ci[p] : "-"), o, (($2 in ss) ? ss[$2] : (((slug "/" $2) in win) ? "open" : "-")), ($9 == "" ? "-" : $9), (p in pst ? pst[p] : "-"), ($2 in sn && sn[$2] != "" ? sn[$2] : "-"), ($2 in sc && sc[$2] != "" ? sc[$2] : "-"), ($2 in sa && sa[$2] != "" ? sa[$2] : "-"), (($2 in cl) ? cl[$2] : "-"), (($2 in mine) ? "yes" : "-")
      }' "$prs" "$key.tsv"
  done
  rm -rf "$t"
}

# _yay_board_lines [data args] -> slug id pr display, one per item (display for people).
_yay_board_lines() {
  yay_board_data "$@" | awk -F '\t' -v OFS='\t' '
    function badge(s) { return s == "running" ? "● run " : s == "waiting" ? "◐ WAIT" : s == "idle" ? "○ turn" : s == "open" ? "□ open" : s == "stalled" ? "◌ STUCK" : "      " }
    {
      pr = $8 == "-" ? "" : "#" $8 ($13 == "-" ? "" : " " $13) ($9 == "-" ? "" : " " $9)
      sp = $2 ~ /^[0-9]+$/ ? "S" $2 : $2
      st = $4 ~ /^(decide|plan)$/ ? "brainstormed" : $4 ~ /^(implement|draft|ready)$/ ? "planned" : $4 ~ /^(continue|in-progress|debug|fix)$/ ? "building" : $4 ~ /^(finished|in-review)$/ ? "review" : $4 == "brainstorm" ? "todo" : $4
      print $1, $3, $8, sprintf("%-14.14s %-6s %-6s %-12.12s %s %-2s %-8.8s %s  %s%s", $1, sp, $3, st, badge($11), $5 == "-" ? "" : $5, $12 == "-" ? "" : "v" $12, $6, pr, ($17 == "" || $17 == "-" ? "" : "  @" $17))
    }'
}

# yay_board_preview <slug> <id> -> what the item is about, for the board's preview pane.
yay_board_preview() {
  local repo; repo="$(_yay_session_repo "$1")"
  YAY_REPO="$repo" yay_board_data 2>/dev/null | awk -F '\t' -v i="$2" '$3 == i {
    printf "%s  %s\nstage: %s · size: %s · sprint: %s · target: %s\nnext:  %s\n", $3, $6, $4, $5, $2, $12, $7
    if ($8 != "-") printf "PR:    #%s  CI: %s  by %s\n", $8, $9, $10
    if ($17 != "" && $17 != "-") printf "Taken: %s claimed it (start it anyway: yayh session start %s --force)\n", $17, $3
    if ($11 != "-") printf "Claude: %s%s\n", ($11 == "idle" ? "your turn" : $11), ($14 == "-" ? "" : " · " $14)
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
    slug="$(yay_plugin_slug "$repo")"
    f="$( (YAY_REPO="$repo" yay_roadmap_file) 2>/dev/null || true)"
    cur="$( (YAY_REPO="$repo" yay_roadmap_current) 2>/dev/null | cut -f1 || true)"
    printf 'R\t%s\t%s\t%s\t%s\t%s\n' "$slug" "$(YAY_REPO="$repo" yay_config_get plugin.name 2>/dev/null | sed 's/ [-—–] .*//' || echo "$slug")" "$repo" \
      "$( [ -f "$f" ] && yay_fm_get "$f" capacity 2>/dev/null || echo 8)" "${cur:--}"
    [ -f "$f" ] && YAY_REPO="$repo" yay_roadmap_parse "$f" 2>/dev/null | awk -F '\t' -v OFS='\t' -v s="$slug" '$1 == "S" { print "S", s, $2, $3, $4 }'
  done <<EOT
$(_yay_board_repos all)
EOT
  return 0
}

# _yay_board_web [port]: serve the board on 127.0.0.1 behind a new random token each start.
# _yay_board_ts -> the tailscale command, or dies with how to get it.
_yay_board_ts() {
  local ts; ts="$(command -v tailscale 2>/dev/null || true)"
  [ -n "$ts" ] || ts=/Applications/Tailscale.app/Contents/MacOS/Tailscale
  [ -x "$ts" ] || yay_die "--phone needs Tailscale: install it on this Mac (brew install --cask tailscale, or the App Store) and on your phone, and sign in to the same account on both"
  printf '%s\n' "$ts"
}

# _yay_board_tailnet <ts> -> "dnsname login" of this machine in its tailnet, or dies.
_yay_board_tailnet() {
  local ts="$1" st dns uid login
  st="$(yay_mktemp)"
  "$ts" status --json > "$st" 2>/dev/null || true
  [ "$(yay_json_get "$st" BackendState 2>/dev/null || true)" = Running ] || { rm -f "$st"; yay_die "Tailscale isn't connected on this Mac: open it and sign in"; }
  dns="$(yay_json_get "$st" Self.DNSName 2>/dev/null || true)"; dns="${dns%.}"
  uid="$(yay_json_get "$st" Self.UserID 2>/dev/null || true)"
  login="$(yay_json_get "$st" "User.$uid.LoginName" 2>/dev/null || true)"
  rm -f "$st"
  [ -n "$dns" ] && [ -n "$login" ] || yay_die "couldn't read this Mac's Tailscale name (tailscale status)"
  printf '%s\t%s\n' "$dns" "$login"
}

_yay_board_web() {
  local port="${1:-4387}" phone="${2:-}" token ts net host login served
  command -v node >/dev/null 2>&1 || yay_die "the web board needs node (brew install node)"
  case "$port" in ""|*[!0-9]*) yay_die "bad port '$port'" ;; esac
  [ "$port" -ge 1024 ] && [ "$port" -le 65535 ] || yay_die "port must be between 1024 and 65535"
  token="$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')"
  if [ -z "$phone" ]; then
    YAY_BOARD_TOKEN="$token" YAY_BOARD_YAYH="$YAY_KIT_ROOT/bin/yayh" \
      YAY_REPO="$(yay_main_checkout)" exec node "$YAY_KIT_ROOT/board/server.js" --port="$port"
  fi
  # --phone: Tailscale serve gives this Mac's tailnet name an https URL that proxies to the board.
  # Only devices signed in to the tailnet reach it (never funnel), and the server checks the user.
  ts="$(_yay_board_ts)"
  # The App Store app bundles the CLI: it acts as one only with TAILSCALE_BE_CLI=1.
  case "$ts" in /Applications/*) export TAILSCALE_BE_CLI=1 ;; esac
  net="$(_yay_board_tailnet "$ts")"
  host="$(printf '%s' "$net" | cut -f1)"; login="$(printf '%s' "$net" | cut -f2)"
  served="$("$ts" serve status 2>/dev/null || true)"
  case "$served" in *"https://"*) case "$served" in *"127.0.0.1:$port"*) ;; *) yay_die "Tailscale serve already serves something on this Mac (tailscale serve status); turn it off first" ;; esac ;; esac
  "$ts" serve --bg "http://127.0.0.1:$port" >/dev/null 2>&1 || yay_die "tailscale serve failed: in the Tailscale admin, turn on HTTPS certificates and MagicDNS, then try again"
  if command -v qrencode >/dev/null 2>&1; then qrencode -t ansiutf8 "https://$host/#t=$token"; else printf 'tip\tbrew install qrencode to scan the phone link\n'; fi
  # The server runs in the background so a signal reaches this shell (wait can be interrupted),
  # and stopping the board always stops serving it on the tailnet.
  YAY_BOARD_TOKEN="$token" YAY_BOARD_YAYH="$YAY_KIT_ROOT/bin/yayh" YAY_BOARD_HOST="$host" YAY_BOARD_TS_LOGIN="$login" \
    YAY_REPO="$(yay_main_checkout)" node "$YAY_KIT_ROOT/board/server.js" --port="$port" &
  YAY_BOARD_SRV=$!
  trap 'kill "$YAY_BOARD_SRV" 2>/dev/null; "$ts" serve --https=443 off >/dev/null 2>&1 || true' EXIT
  trap 'exit 130' INT TERM
  wait "$YAY_BOARD_SRV"
}

# _yay_board_home [<slug|path>] -> the repo the board opens, remembered in $YAY_HOME/board.last: the
# one asked for (a path, or a plugin next to this or the last repo), else this repo, else the last one.
_yay_board_home() {
  local want="$1" f last="" here base d _n slug h path
  f="$(yay_home)/board.last"
  [ -f "$f" ] && last="$(cat "$f")"
  [ -f "$last/.yay/config.json" ] || last=""
  here="$( (yay_repo_root) 2>/dev/null || true)"
  if [ -n "$here" ] && [ -f "$here/.yay/config.json" ]; then here="$(yay_main_checkout "$here")"; else here=""; fi
  if [ -n "$want" ] && [ -f "$want/.yay/config.json" ]; then
    here="$(yay_main_checkout "$(cd "$want" && pwd -P)")"
  elif [ -n "$want" ]; then
    base="${here:-$last}"; [ -n "$base" ] || yay_die "no plugin '$want' found: run it once with --repo=<path to the plugin repo>"
    here=""
    while IFS="$YAY_TAB" read -r d _n slug h path; do
      if [ "$h" = yes ] && { [ "$d" = "$want" ] || [ "$slug" = "$want" ]; }; then here="$(cd "$path" && pwd -P)"; break; fi
    done <<EOT
$(YAY_REPO="$base" yay_roadmap_peers)
EOT
    [ -n "$here" ] || yay_die "no plugin '$want' next to $base (yayh board repos lists them)"
  fi
  here="${here:-$last}"
  [ -n "$here" ] || yay_die "run the board once inside a plugin repo, or with --repo=<path to it>; it opens that one from anywhere after"
  mkdir -p "$(dirname "$f")" && printf '%s\n' "$here" > "$f"
  printf '%s\n' "$here"
}

# yay_board [--repo=<slug|path>] [--repos=all|a,b] [--web [--port=]]: the board in the terminal. fzf when
# installed (Enter starts or jumps to the item's Claude session), else a numbered menu. Runs from anywhere:
# see _yay_board_home.
yay_board() {
  local a repos="" y web="" port="" want="" phone=""
  for a in "$@"; do
    case "$a" in
      --repos=*) repos="$a" ;;
      --repo=*) want="${a#--repo=}" ;;
      --web) web=1 ;;
      --phone) web=1; phone=1 ;;
      --port=*) port="${a#--port=}" ;;
      *) yay_die "usage: yayh board [--repo=<slug|path>] [--repos=all|a,b] | board --web [--phone] [--repo=<slug|path>] [--port=4387]" ;;
    esac
  done
  YAY_REPO="$(_yay_board_home "$want")" || exit 1; export YAY_REPO
  [ -z "$web" ] || { _yay_board_web "$port" "$phone"; return; }
  y="$(printf '%q' "$YAY_KIT_ROOT/bin/yayh")"
  if command -v fzf >/dev/null 2>&1 && [ -t 1 ]; then _yay_board_fzf "$y" "$repos"; else _yay_board_menu "$repos"; fi
}

_yay_board_fzf() {
  local y="$1" repos="$2" port loop
  port=$(( 20000 + RANDOM % 20000 ))
  # fzf's --listen server runs any action it is sent: only a caller with this key may.
  FZF_API_KEY="$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')"; export FZF_API_KEY
  [ -n "${TMUX:-}" ] || printf 'Claude sessions open in tmux: in iTerm2 run  tmux -CC attach -t yay\n'
  ( while sleep 5; do
      "$YAY_KIT_ROOT/bin/yayh" session drain >/dev/null 2>&1 || true
      curl -s -H "x-api-key: $FZF_API_KEY" -XPOST "localhost:$port" -d "reload($y board lines $repos 2>/dev/null)" >/dev/null 2>&1 || true
    done ) &
  loop=$!
  "$YAY_KIT_ROOT/bin/yayh" board lines $repos 2>/dev/null | fzf --listen="localhost:$port" --ansi --delimiter='\t' --with-nth=4 \
    --header 'Enter: start or jump to Claude · ctrl-o: open PR · ctrl-r: refresh · ctrl-a: all plugins · ctrl-t: this plugin · type to filter' \
    --preview "$y board preview {1} {2}" --preview-window='right,45%,wrap' \
    --bind "enter:execute-silent($y session start {2} --repo={1})+reload($y board lines $repos 2>/dev/null)" \
    --bind "ctrl-o:execute-silent($y board pr {1} {3})" \
    --bind "ctrl-r:reload($y board lines $repos --refresh 2>/dev/null)" \
    --bind "ctrl-a:reload($y board lines --repos=all 2>/dev/null)" \
    --bind "ctrl-t:reload($y board lines 2>/dev/null)" || true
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

_yay_board_ptr() { printf '%s/board-docs/%s\n' "$(yay_home)" "$(_yay_board_key "$1")"; }

# _yay_board_pr_done <repo> <branch>: gh knows a merged or closed PR for it and no open one.
_yay_board_pr_done() {
  local st; yay_gh_logged_in || return 1
  st="$( (cd "$1" && gh pr list --head "$2" --state all --json state --jq '[.[].state] | join(" ")') 2>/dev/null || true)"
  case " $st " in *" OPEN "*|"  ") return 1 ;; *) return 0 ;; esac
}

# _yay_board_docs_branch <repo> <base-ref> -> the branch board edits go to: the board's
# last branch while it holds unsaved or unpushed work, else the open board PR's branch,
# else an unmerged board branch, else a new docs/roadmap-board-<date>. Only board
# branches: a teammate's own docs/roadmap PR is never pushed to.
_yay_board_docs_branch() {
  local repo="$1" from="$2" br="" b wt f
  f="$(_yay_board_ptr "$repo")"
  if [ -f "$f" ] && wt="$(cat "$f")" && [ -d "$wt" ] && b="$(git -C "$wt" branch --show-current 2>/dev/null)" && [ -n "$b" ]; then
    if [ -s "$(_yay_board_pending_file "$wt")" ] || [ -n "$(git -C "$wt" status --porcelain -- docs/roadmap docs/roadmap.md)" ] \
      || { [ -n "$(git -C "$wt" rev-list -n1 "$from..HEAD" 2>/dev/null)" ] && ! _yay_board_pr_done "$repo" "$b"; }; then
      printf '%s\n' "$b"; return
    fi
  fi
  if yay_gh_logged_in; then
    br="$( (cd "$repo" && gh pr list --state open --limit 50 --json headRefName,isCrossRepository \
      --jq '[.[] | select(.isCrossRepository | not) | .headRefName | select(startswith("docs/roadmap-board"))] | .[0] // empty') 2>/dev/null || true)"
  fi
  if [ -z "$br" ]; then
    for b in $(git -C "$repo" branch --format='%(refname:short)' --no-merged "$from" --list 'docs/roadmap-board*' 2>/dev/null); do
      _yay_board_pr_done "$repo" "$b" && continue
      br="$b"; break
    done
  fi
  printf '%s\n' "${br:-docs/roadmap-board-$(yay_today)}"
}

# _yay_board_docs_wt <repo> -> the board's own worktree for the docs branch, fast-forwarded
# to origin when the branch is there. Refuses a branch checked out anywhere else (the
# main checkout, a dev's worktree): the board never writes where someone works.
_yay_board_docs_wt() {
  local repo="$1" base from br want wt
  base="$(YAY_REPO="$repo" yay_base_branch)"; from="$base"
  if git -C "$repo" remote get-url origin >/dev/null 2>&1 && git -C "$repo" fetch -q origin "$base" 2>/dev/null; then from="origin/$base"; fi
  br="$(_yay_board_docs_branch "$repo" "$from")"
  if ! git -C "$repo" show-ref --verify --quiet "refs/heads/$br" && git -C "$repo" ls-remote --exit-code --heads origin "$br" >/dev/null 2>&1; then
    git -C "$repo" fetch -q origin "$br:$br" || yay_die "can't fetch $br"
  fi
  want="$(YAY_REPO="$repo" yay_worktree_path "${br#*/}")"
  wt="$(yay_worktree_of "$br" "$repo")"
  if [ -n "$wt" ]; then
    wt="$(cd "$wt" && pwd -P)"
    case "$wt" in
      "$(cat "$(_yay_board_ptr "$repo")" 2>/dev/null)"|"$(cd "$(dirname "$want")" 2>/dev/null && pwd -P)/$(basename "$want")") ;;
      *) yay_die "$br is checked out at $wt: finish or commit the roadmap work there first" ;;
    esac
  else
    wt="$(YAY_REPO="$repo" yay_worktree_create "$br" "$from")"
  fi
  if git -C "$wt" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1 \
    && git -C "$repo" ls-remote --exit-code --heads origin "$br" >/dev/null 2>&1; then
    git -C "$wt" pull -q --ff-only 2>/dev/null || yay_die "$br has moved on origin in a way that can't fast-forward: a dev needs to sort it out in $wt"
  fi
  mkdir -p "$(yay_home)/board-docs"; printf '%s\n' "$wt" > "$(_yay_board_ptr "$repo")"
  printf '%s\n' "$wt"
}

_yay_board_roadmap_paths() { local p; for p in docs/roadmap docs/roadmap.md; do [ -e "$1/$p" ] && printf '%s\n' "$p"; done; return 0; }

# Edits made from the board, one per line (op id label sprint target title size), kept
# in the docs worktree's git dir so they survive a restart and show for every board.
_yay_board_pending_file() { printf '%s/yay-board-pending\n' "$(git -C "$1" rev-parse --absolute-git-dir)"; }

_yay_board_lock() { # <worktree>: one writer at a time across servers and the CLI; a save can take minutes
  YAY_BOARD_LOCK="$(git -C "$1" rev-parse --absolute-git-dir)/yay-board.lock"
  yay_mkdir_lock "$YAY_BOARD_LOCK" 1500
}
_yay_board_unlock() { [ -z "${YAY_BOARD_LOCK:-}" ] || rmdir "$YAY_BOARD_LOCK" 2>/dev/null; YAY_BOARD_LOCK=""; }

_yay_board_check_errors() { (YAY_REPO="$1" yay_roadmap_check 2>&1 || true) | grep '^error:' | sort -u || true; }

# yay_board_pending <slug> -> the board's unsaved edits for that plugin (op id label sprint
# target title size); "edit - roadmap edits made outside the board" for other changes.
yay_board_pending() {
  local repo wt f
  repo="$(_yay_session_repo "$1")"
  f="$(_yay_board_ptr "$repo")"; [ -f "$f" ] || return 0
  wt="$(cat "$f")"; [ -d "$wt" ] || return 0
  f="$(_yay_board_pending_file "$wt")"
  [ ! -s "$f" ] || cat "$f"
  if [ ! -s "$f" ] && [ -n "$(git -C "$wt" status --porcelain -- $(_yay_board_roadmap_paths "$wt"))" ]; then
    printf 'edit\t-\troadmap edits made outside the board\t-\t-\t-\t-\n'
  fi
  return 0
}

# yay_board_edit <slug> move <R-n> <n|later> | retarget <R-n> <x.y.z> | drop <R-n> "<why>"
#   | add "<title>" <n|later> <S|M|L> "<why>" "<done when>" | discard
# One roadmap edit in the board's docs worktree. An edit that adds a `roadmap check` error
# is undone. Prints ok <id> (discard: discarded).
yay_board_edit() {
  local slug="$1" op="${2:-}" repo wt a snap p id label rc=0
  shift 2 || yay_die "usage: yayh board edit <slug> <move|retarget|drop|add|discard> ..."
  for a in "$@"; do case "$a" in *$'\n'*|*$'\t'*|*'\'*) yay_die "values can't hold newlines, tabs or backslashes" ;; esac; done
  repo="$(_yay_session_repo "$slug")"; wt="$(_yay_board_docs_wt "$repo")" || exit 1
  _yay_board_lock "$wt"; trap _yay_board_unlock EXIT
  if [ "$op" = discard ]; then
    for p in $(git -C "$wt" ls-files -- docs/roadmap docs/roadmap.md); do git -C "$wt" restore --source=HEAD --staged --worktree -- "$p"; done
    git -C "$wt" clean -fdq -- docs/roadmap docs/roadmap.md
    : > "$(_yay_board_pending_file "$wt")"; _yay_board_unlock
    printf 'discarded\t%s\n' "$slug"; return
  fi
  snap="$(yay_mktemp -d)"
  for p in $(_yay_board_roadmap_paths "$wt"); do mkdir -p "$snap/$(dirname "$p")"; cp -R "$wt/$p" "$snap/$p"; done
  _yay_board_check_errors "$wt" > "$snap/before"
  (
    export YAY_REPO="$wt"
    case "$op" in
      move) [ $# -eq 2 ] || yay_die "usage: board edit <slug> move <R-n> <n|later>"; yay_roadmap_move "$1" "$2" >/dev/null; printf '%s\n' "$1" ;;
      retarget) [ $# -eq 2 ] || yay_die "usage: board edit <slug> retarget <R-n> <x.y.z>"; yay_roadmap_set "$1" target "$2" >/dev/null; printf '%s\n' "$1" ;;
      drop) [ $# -eq 2 ] || yay_die "usage: board edit <slug> drop <R-n> \"<why>\""
        yay_roadmap_set "$1" status dropped >/dev/null; yay_roadmap_set "$1" note "$2" >/dev/null; printf '%s\n' "$1" ;;
      add) [ $# -eq 5 ] || yay_die "usage: board edit <slug> add \"<title>\" <n|later> <S|M|L> \"<why>\" \"<done when>\""
        set -- "$1" "sprint=$2" "size=$3" ${4:+"why=$4"} ${5:+"acceptance=$5"}
        yay_roadmap_add "$@" ;;
      *) yay_die "unknown edit '$op'" ;;
    esac > "$snap/id"
    [ "$(yay_roadmap_layout)" != split ] || yay_roadmap_render >/dev/null
  ) || rc=1
  if [ "$rc" = 0 ]; then _yay_board_check_errors "$wt" | comm -13 "$snap/before" - > "$snap/new"; [ ! -s "$snap/new" ] || rc=1; fi
  if [ "$rc" != 0 ]; then
    for p in docs/roadmap docs/roadmap.md; do rm -rf "${wt:?}/$p"; [ ! -e "$snap/$p" ] || cp -R "$snap/$p" "$wt/$p"; done
    local why=""; [ ! -s "$snap/new" ] || why="$(head -3 "$snap/new" | tr '\n' ' ')"
    rm -rf "$snap"; _yay_board_unlock; yay_die "the edit failed and nothing changed${why:+: $why}"
  fi
  id="$(cat "$snap/id")"; rm -rf "$snap"
  case "$op" in
    move) if [ "$2" = later ]; then label="$id to Later"; else label="$id to Sprint $2"; fi
      printf 'move\t%s\t%s\t%s\t-\t-\t-\n' "$id" "$label" "$2" ;;
    retarget) printf 'retarget\t%s\t%s targets %s\t-\t%s\t-\t-\n' "$id" "$id" "$2" "$2" ;;
    drop) printf 'drop\t%s\t%s dropped\t-\t-\t-\t-\n' "$id" "$id" ;;
    add) printf 'add\t%s\tadd %s %s\t%s\t-\t%s\t%s\n' "$id" "$id" "$1" "$2" "$1" "$3" ;;
  esac >> "$(_yay_board_pending_file "$wt")"
  _yay_board_unlock
  printf 'ok\t%s\n' "$id"
}

# yay_board_save <slug> -> commits the board's roadmap edits (only the roadmap) on the docs
# branch and pushes them to its open PR, or opens one; never merges. A save whose push or
# PR failed is retried by the next save. TSV: pr <number> <url> | skipped <reason> | command <cmd>.
yay_board_save() {
  local slug="$1" repo wt br title body n pf pr base committed=""
  repo="$(_yay_session_repo "$slug")"; wt="$(_yay_board_docs_wt "$repo")" || exit 1
  _yay_board_lock "$wt"; trap _yay_board_unlock EXIT
  br="$(git -C "$wt" branch --show-current)"; pf="$(_yay_board_pending_file "$wt")"
  base="$(YAY_REPO="$repo" yay_base_branch)"
  git -C "$wt" rev-parse --verify -q "origin/$base" >/dev/null && base="origin/$base"
  if [ -n "$(git -C "$wt" status --porcelain -- $(_yay_board_roadmap_paths "$wt"))" ]; then
    n="$(grep -c . "$pf" 2>/dev/null || true)"; n="${n:-0}"
    if [ "$n" -eq 1 ]; then title="docs(roadmap): $(cut -f3 "$pf" | cut -c1-56)"
    elif [ "$n" -gt 1 ]; then title="docs(roadmap): $n changes from the board"
    else title="docs(roadmap): roadmap edits from the board"; fi
    git -C "$wt" add -- $(_yay_board_roadmap_paths "$wt")
    git -C "$wt" commit -q -m "$title" -m "$( [ -s "$pf" ] && cut -f3 "$pf" | sed 's/^/- /' || echo '- roadmap edits')" -- $(_yay_board_roadmap_paths "$wt") \
      || yay_die "commit failed"
    : > "$pf"; committed=1
  else
    title="$(git -C "$wt" log -1 --format=%s)"
  fi
  pr=""
  if yay_gh_logged_in; then
    pr="$( (cd "$wt" && gh pr list --head "$br" --state open --json number,url,isCrossRepository \
      --jq '[.[] | select(.isCrossRepository | not)][0] // empty | "\(.number)\t\(.url)"') 2>/dev/null || true)"
  fi
  if [ -n "$pr" ]; then
    [ -n "$committed" ] || [ "$(git -C "$wt" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 1)" -gt 0 ] || yay_die "no roadmap changes to save"
    git -C "$wt" push -q -u origin "$br" >&2 || yay_die "push failed: the commit is kept, Save again to retry"
    printf 'pr\t%s\n' "$pr"
  else
    [ "$(git -C "$wt" rev-list --count "$base..HEAD" 2>/dev/null || echo 0)" -gt 0 ] || yay_die "no roadmap changes to save"
    mkdir -p "$(yay_home)"; body="$(yay_home)/board-pr-$slug.md"
    { echo "Roadmap changes made on the Yay board:"; echo; git -C "$wt" log -n 30 --format='- %s' "$base..HEAD"; echo
      echo "Review before merging: nothing merges from the board."; } > "$body"
    YAY_REPO="$wt" yay_pr_open - --title="$title" --body-file="$body" || yay_die "push or PR failed: the commit is kept, Save again to retry"
  fi
}
