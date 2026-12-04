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

# _yay_board_doc_url <file> <repo url> <default ref> -> its GitHub page on the branch of the worktree it's
# in, else on origin's default branch; - when it isn't on GitHub yet (as of the last fetch or push).
_yay_board_doc_url() {
  local top br rel
  [ -n "$2" ] && top="$(git -C "$(dirname "$1")" rev-parse --show-toplevel 2>/dev/null)" || { echo -; return 0; }
  br="$(git -C "$top" rev-parse --abbrev-ref HEAD 2>/dev/null)"; rel="${1#"$top"/}"
  if [ "$br" != HEAD ] && git -C "$top" cat-file -e "origin/$br:$rel" 2>/dev/null; then printf '%s/blob/%s/%s\n' "$2" "$br" "$rel"
  elif git -C "$top" cat-file -e "$3:$rel" 2>/dev/null; then printf '%s/blob/%s/%s\n' "$2" "${3#origin/}" "$rel"
  else echo -; fi
}

# _yay_board_docs <arts> -> id url, one per artifact in <arts> (_yay_st_arts) and per brief (brief:R-n url).
_yay_board_docs() {
  local base def id f top
  base="$(_links_repo_url)"
  def="$(git -C "$(yay_repo_root)" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
  cut -f2,12 "$1" | while IFS="$YAY_TAB" read -r id f; do printf '%s\t%s\n' "$id" "$(_yay_board_doc_url "$f" "$base" "$def")"; done
  yay_worktree_roots | while IFS= read -r top; do
    for f in "$top"/docs/briefs/*.md; do
      [ -f "$f" ] || continue
      id="$(yay_fm_get "$f" item 2>/dev/null || true)"; [ -n "$id" ] || continue
      printf 'brief:%s\t%s\n' "$id" "$(_yay_board_doc_url "$f" "$base" "$def")"
    done
  done
}

# _yay_board_items [--today=] -> sprint id stage size title next branch pr target rank docs, for $YAY_REPO
# (rank: the item's place in the roadmap files, - when it isn't on the roadmap; docs: kind:id:url
# for its brief, brainstorm, bug and plans, url - when it isn't on GitHub, then web:-:<repo url>):
# every row of `yayh status`, then the roadmap items it doesn't list (shipped ones with stage shipped,
# for the web board's counts).
_yay_board_items() {
  local t
  t="$(yay_mktemp -d)"
  { yay_roadmap_parse 2>/dev/null || true; } > "$t/parse"
  { _yay_st_arts 2>/dev/null || true; } > "$t/arts"
  { yay_status "$@" 2>/dev/null || true; } > "$t/status"
  _yay_board_docs "$t/arts" > "$t/docs" 2>/dev/null || true
  awk -F '\t' -v OFS='\t' -v web="$(_links_repo_url)" '
    function nz(v) { return v == "" ? "-" : v }
    # The item an artifact belongs to: up its roadmap/from links to an R-id, else the first one.
    function root(a,  j, p) {
      for (j = 0; j < 6; j++) {
        if (rm[a] ~ /^R-/) return rm[a]
        p = fr[a]; if (p ~ /^R-/) return p
        if (!(p in kind)) return a
        a = p
      }
      return a
    }
    function docs(id,  k, s, j, a, K) {
      k = id ~ /^R-/ ? id : root(id); split("brief bs bug plan", K, " "); s = ""
      if (("brief:" k) in url) s = "brief:" k ":" url["brief:" k]
      for (j = 2; j <= 4; j++) for (a = 1; a <= na; a++) if (kind[arts[a]] == K[j] && kind[arts[a]] != "" && root(arts[a]) == k && ast[arts[a]] != "dropped") s = s (s == "" ? "" : " ") K[j] ":" arts[a] ":" nz(url[arts[a]])
      return s (s == "" ? "" : " ") "web:-:" nz(web)
    }
    FILENAME == ARGV[1] { if ($1 == "I") { sec[$2] = $5; size[$2] = $4; title[$2] = $7; rst[$2] = $3; order[++n] = $2; rank[$2] = n } else if ($1 == "T") tgt[$2] = $3; next }
    FILENAME == ARGV[2] {
      rm[$2] = $4; fr[$2] = $5; br[$2] = $6; pr[$2] = $7; kind[$2] = $1; ast[$2] = $3; arts[++na] = $2
      if ($1 == "plan" && $3 != "dropped" && $4 != "-") plan[$4] = $2
      next
    }
    FILENAME == ARGV[3] { if (!($1 in url) || url[$1] == "-") url[$1] = $2; next }
    {
      art = $2; sub(/\/.*/, "", art); id = art
      r = rm[art]; if (r == "" || r == "-") r = fr[art]
      if (art !~ /^R-/ && r ~ /^R-/ && (r in sec)) id = r
      if (id in seen) next
      seen[id] = 1
      a = (art in br) ? art : plan[id]
      print nz(sec[id]), id, $3, nz(size[id]), (id == art ? $5 : title[id]), nz($4), nz(br[a]), nz(pr[a]), nz(tgt[id]), nz(rank[id]), docs(id)
    }
    END {
      for (i = 1; i <= n; i++) {
        id = order[i]; if (id in seen) continue
        st = rst[id]; sub(/:.*/, "", st)
        a = plan[id]
        print sec[id], id, st, size[id], title[id], "-", nz(br[a]), nz(pr[a]), nz(tgt[id]), i, docs(id)
      }
    }' "$t/parse" "$t/arts" "$t/docs" "$t/status"
  rm -rf "$t"
}

# A PR's checks as pass|fail|pending|- (jq, for gh --jq): shared by the board and yay_pr_state.
YAY_JQ_CI='def ci: ((.statusCheckRollup // []) | map(.conclusion // .state // "PENDING")) as $c
  | if ($c | length) == 0 then "-"
    elif any($c[]; . == "FAILURE" or . == "ERROR" or . == "TIMED_OUT" or . == "CANCELLED" or . == "ACTION_REQUIRED") then "fail"
    elif all($c[]; . == "SUCCESS" or . == "NEUTRAL" or . == "SKIPPED") then "pass"
    else "pending" end;'

# _yay_board_prs <repo> -> branch number ci owner state items base other, one per recent PR, open ones first
# (ci: pass|fail|pending|-; state: open|draft|merged|closed; items: an open PR's R-ids, from the
# <!-- yay: … --> line `yayh pr open` writes, else the one R-id its "What and why" names, else -;
# other: another plugin's items it builds, <slug>:R-<n>, from that line, else -).
_yay_board_prs() {
  (cd "$1" && gh pr list --state all --limit 200 --json number,headRefName,baseRefName,author,statusCheckRollup,isDraft,state,body --jq '
    def items: (.body // "" | gsub("\r"; "")) as $b
      | ([$b | scan("<!--\\s*yay:[^>]*-->")] | join(" ")) as $m
      | if $m != "" then [$m | gsub("[A-Za-z0-9_-]+:R-[0-9]+"; "") | scan("\\bR-[0-9]+\\b")] | unique
        else ([$b | gsub("<!--[\\s\\S]*?-->"; "") | (split("## What and why")[1] // "") | (split("\n## ")[0] // "") | scan("\\bR-[0-9]+\\b")] | unique) as $w
          | if ($w | length) == 1 then $w else [] end end
      | if length == 0 then "-" else join(",") end;
    '"$YAY_JQ_CI"'
    sort_by(.state != "OPEN") | .[]
    | [.headRefName, (.number | tostring), ci,
       .author.login,
       (if .state == "OPEN" then (if .isDraft then "draft" else "open" end) else (.state | ascii_downcase) end),
       (if .state == "OPEN" then items else "-" end), .baseRefName,
       (if .state == "OPEN" then ([(.body // "") | scan("<!--\\s*yay:[^>]*-->") | scan("[A-Za-z0-9_-]+:R-[0-9]+")] | unique | if length == 0 then "-" else join(",") end) else "-" end)] | @tsv') 2>/dev/null
}

# _yay_board_other_prs <repo> -> the open PRs of the plugins its items keep their code in (- repo:) that name
# one of its items (<this slug>:R-<n>), as _yay_board_prs rows with number <n>@<that slug> and those items.
_yay_board_other_prs() {
  local home r p
  home="$(yay_plugin_slug "$1")"
  YAY_REPO="$1" yay_roadmap_parse 2>/dev/null | awk -F '\t' '$1 == "K" && $3 == "repo" { print $4 }' | sort -u | while IFS= read -r r; do
    p="$(YAY_REPO="$1" yay_peer_repo "$r" 2>/dev/null)" || continue
    _yay_board_prs "$p" | awk -F '\t' -v OFS='\t' -v h="$home" -v s="$(yay_plugin_slug "$p")" '
      { k = split($8, L, ","); ids = ""
        for (j = 1; j <= k; j++) if (index(L[j], h ":") == 1) ids = ids (ids == "" ? "" : ",") substr(L[j], length(h) + 2)
        if (ids == "") next
        $2 = $2 "@" s; $6 = ids; $8 = "-"; print }'
  done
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
#   prby more rank docs (docs: as _yay_board_items prints them)
# (owner: the PR's author, else who claimed it; claim: teammates who claimed it; mine: yes when you
# claimed it, pr when only your open PR names it).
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
      fp="$( { git -C "$repo" worktree list --porcelain 2>/dev/null; git -C "$repo" status --porcelain -- docs 2>/dev/null; printf '%s rank docs\n' "$today_arg"; } | cksum)"
      # A plan or brainstorm written in any worktree changes an item's next step.
      newer="$(git -C "$repo" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p' | while IFS= read -r w; do find "$w/docs" -newer "$key.tsv" -print 2>/dev/null | sed -n 1p; done | sed -n 1p || true)"
      if [ -n "$refresh" ] || [ ! -f "$key.tsv" ] || [ "$(yay_file_age "$key.tsv")" -ge 300 ] || [ "$fp" != "$(cat "$key.fp" 2>/dev/null)" ] || [ -n "$newer" ]; then
        YAY_REPO="$repo" _yay_board_items $today_arg > "$key.tsv.$$" && mv "$key.tsv.$$" "$key.tsv" && printf '%s\n' "$fp" > "$key.fp"
      fi
      if [ -z "${YAY_BOARD_NO_GH:-}" ] && { [ -n "$refresh" ] || [ "$(yay_file_age "$key.gh.tsv")" -ge 120 ]; }; then
        { _yay_board_prs "$repo"; _yay_board_other_prs "$repo"; } > "$key.gh.tsv.$$" && mv "$key.gh.tsv.$$" "$key.gh.tsv"
      fi
      if git -C "$repo" remote get-url origin >/dev/null 2>&1 && { [ -n "$refresh" ] || [ "$(yay_file_age "$key.behind")" -ge 120 ]; }; then
        _yay_board_behind "$repo" > "$key.behind.$$" && mv "$key.behind.$$" "$key.behind"
      fi
      if _yay_board_claiming "$repo" && { [ -n "$refresh" ] || [ "$(yay_file_age "$key.claims")" -ge 120 ]; }; then
        # Your claims on items that left the board (shipped, dropped) are released.
        me="$(_yay_board_me)"; on="$key.tsv"; [ -f "$on" ] || { on=/dev/null; me=""; }
        _yay_board_claims "$repo" | awk -F '\t' -v OFS='\t' -v me="$me" 'FILENAME == ARGV[1] { if ($3 != "shipped") { on[$2] = 1; k++ }; next } me != "" && k && $2 == me && !($1 in on) { print $1 > "/dev/stderr"; next } { print }' "$on" - \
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
  YAY_BOARD_WINS="$(yay_session_windows | cut -f2)"; export YAY_BOARD_WINS
  n=0
  while [ "$n" -lt "$i" ]; do
    n=$((n + 1)); repo="$(cat "$t/$n")"; key="$dir/$(_yay_board_key "$repo")"
    prs="$key.gh.tsv"; { [ -f "$prs" ] && [ -z "${YAY_BOARD_NO_GH:-}" ]; } || prs=/dev/null
    me=""; { [ -s "$key.claims" ] || grep -q '	\(open\|draft\)	' "$prs" 2>/dev/null; } && me="$(_yay_board_me)"
    YAY_BOARD_CLAIMS="$(cat "$key.claims" 2>/dev/null || true)" awk -F '\t' -v OFS='\t' -v slug="$(yay_plugin_slug "$repo")" -v repo="$repo" -v me="$me" -v basebr="$(YAY_REPO="$repo" yay_base_branch 2>/dev/null || true)" '
      BEGIN {
        k = split(ENVIRON["YAY_BOARD_CLAIMS"], L, "\n")
        for (j = 1; j <= k; j++) { split(L[j], c, "\t"); if (c[2] == me) mine[c[1]] = 1; else if (c[2] != "") cl[c[1]] = (c[1] in cl ? cl[c[1]] "," : "") c[2] }
        k = split(ENVIRON["YAY_BOARD_SESS"], L, "\n")
        for (j = 1; j <= k; j++) { split(L[j], c, "\t"); if (c[2] == repo && c[4] != "ended" && !(c[3] in ss)) { ss[c[3]] = c[4]; sn[c[3]] = c[7]; sc[c[3]] = c[8]; sa[c[3]] = c[9] } }
        k = split(ENVIRON["YAY_BOARD_WINS"], L, "\n"); for (j = 1; j <= k; j++) win[L[j]] = 1
      }
      FILENAME == ARGV[1] && ARGV[1] != "/dev/null" {
        if (!($1 in prb)) prb[$1] = $2; ci[$2] = $3; own[$2] = $4; pst[$2] = $5; bs[$2] = $7; if ($5 == "merged") gone[$1] = 1; if ($5 ~ /^(open|draft)$/) live[$1] = 1
        k = split($6 == "-" ? "" : $6, L, ","); for (j = 1; j <= k; j++) byid[L[j]] = byid[L[j]] " " $2
        next
      }
      {
        p = $8; if ($7 != "-" && ($7 in prb)) p = prb[$7]
        # An open PR that names the item (someone else'"'"'s branch) when its own branch has none open.
        n = split(byid[$2], L, " "); more = 0
        if (n && !(pst[p] ~ /^(open|draft)$/)) { p = L[1]; more = n - 1 } else for (j = 1; j <= n; j++) if (L[j] != p) more++
        by = (me != "" && pst[p] ~ /^(open|draft)$/ && own[p] != me) ? own[p] : "-"
        o = (p in own) ? own[p] : ($2 in cl) ? cl[$2] : ($2 in mine) ? me : "-"; sub(/,.*/, "", o)
        # Built in a worktree: the checkout keeps the old stage until the PR merges; its open PR says review.
        st = $3; nx = $6
        if ((p in pst) && pst[p] ~ /^(open|draft)$/ && st ~ /^(todo|brainstorm|decide|plan|implement|draft|ready)$/) { st = "in-review"; nx = "gh pr view " p }
        # A PR in the plugin the item keeps its code in: <n>@<that slug>.
        pn = p; pr2 = "-"; if ((j = index(p, "@")) > 0) { pn = substr(p, 1, j - 1); pr2 = substr(p, j + 1); if (nx == "gh pr view " p) nx = "gh pr view " pn }
        print slug, $1, $2, st, $4, $5, nx, pn, (p in ci ? ci[p] : "-"), o, (($2 in ss) ? ss[$2] : (((slug "/" $2) in win) ? "open" : "-")), ($9 == "" ? "-" : $9), (p in pst ? pst[p] : "-"), ($2 in sn && sn[$2] != "" ? sn[$2] : "-"), ($2 in sc && sc[$2] != "" ? sc[$2] : "-"), ($2 in sa && sa[$2] != "" ? sa[$2] : "-"), (($2 in cl) ? cl[$2] : "-"), (($2 in mine) ? "yes" : (me != "" && pst[p] ~ /^(open|draft)$/ && own[p] == me) ? "pr" : "-"), by, (more ? more : "-"), ($10 == "" ? "-" : $10), ($11 == "" ? "-" : $11),
          # An open PR stacked on a branch whose own PR merged: it still targets that branch.
          ((p in pst) && pst[p] ~ /^(open|draft)$/ && bs[p] != "" && bs[p] != basebr && (bs[p] in gone) && !(bs[p] in live) ? bs[p] : "-"), pr2
      }' "$prs" "$key.tsv"
  done
  rm -rf "$t"
}

# _yay_board_lines [data args] -> slug id pr display, one per item (display for people).
_yay_board_lines() {
  yay_board_data "$@" | awk -F '\t' -v OFS='\t' '
    $4 == "shipped" { next }
    function badge(s) { return s == "running" ? "● run " : s == "waiting" ? "◐ WAIT" : s == "idle" ? "○ turn" : s == "open" ? "□ open" : s == "stalled" ? "◌ STUCK" : "      " }
    {
      pr = $8 == "-" ? "" : "#" $8 ($13 == "-" ? "" : " " $13) ($9 == "-" ? "" : " " $9)
      sp = $2 ~ /^[0-9]+$/ ? "S" $2 : $2
      st = $4 ~ /^(decide|plan)$/ ? "brainstormed" : $4 ~ /^(implement|draft|ready)$/ ? "planned" : $4 ~ /^(continue|in-progress|debug|fix)$/ ? "building" : $4 ~ /^(finished|in-review)$/ ? "review" : $4 == "brainstorm" ? "todo" : $4
      print $1, $3, $8, sprintf("%-14.14s %-6s %-6s %-12.12s %s %-2s %-8.8s %s  %s%s%s", $1, sp, $3, st, badge($11), $5 == "-" ? "" : $5, $12 == "-" ? "" : "v" $12, $6, pr, ($17 == "" || $17 == "-" ? "" : "  @" $17), ($19 == "" || $19 == "-" ? "" : "  PR by @" $19))
    }'
}

# yay_board_preview <slug> <id> -> what the item is about, for the board's preview pane.
yay_board_preview() {
  local repo; repo="$(_yay_session_repo "$1")"
  YAY_REPO="$repo" yay_board_data 2>/dev/null | awk -F '\t' -v i="$2" '$3 == i {
    printf "%s  %s\nstage: %s · size: %s · sprint: %s · target: %s\nnext:  %s\n", $3, $6, $4, $5, $2, $12, $7
    if ($8 != "-") printf "PR:    #%s  CI: %s  by %s\n", $8, $9, $10
    if ($19 != "" && $19 != "-") printf "Taken: %s has PR #%s open for it%s\n", $19, $8, ($20 == "-" ? "" : " (+" $20 " more PR)")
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

# _yay_board_taken <claims> <id> <me> -> "@login, @login" of the teammates who claimed the item, or nothing.
_yay_board_taken() { printf '%s\n' "$1" | awk -F '\t' -v i="$2" -v me="$3" '$1 == i && $2 != me { printf "%s@%s", (n++ ? ", " : ""), $2 }'; }

# yay_board_retarget <slug> <pr> -> moves an open PR whose base branch's own PR merged onto the repo's base
# branch; changes nothing otherwise.
yay_board_retarget() {
  local repo base from
  repo="$(_yay_session_repo "$1")"; base="$(YAY_REPO="$repo" yay_base_branch)"
  from="$(cd "$repo" && gh pr view "$2" --json state,baseRefName --jq 'select(.state == "OPEN") | .baseRefName' 2>/dev/null)" || yay_die "gh could not read PR #$2"
  [ -n "$from" ] || yay_die "PR #$2 is not open"
  [ "$from" != "$base" ] || yay_die "PR #$2 already targets $base"
  [ -n "$(cd "$repo" && gh pr list --head "$from" --state merged --json number --jq '.[0].number' 2>/dev/null)" ] \
    && [ -z "$(cd "$repo" && gh pr list --head "$from" --state open --json number --jq '.[0].number' 2>/dev/null)" ] || yay_die "$from is not merged yet: PR #$2 stays on it"
  (cd "$repo" && gh pr edit "$2" --base "$base" >/dev/null) || yay_die "gh could not change the base of PR #$2"
  printf 'retargeted\t%s\t%s\n' "$2" "$base"
}

# _yay_board_behind <repo> -> "base n": how many commits its checkout of the base branch lacks from origin
# (fetched now); nothing when it's on another branch.
_yay_board_behind() {
  local base; base="$(YAY_REPO="$1" yay_base_branch 2>/dev/null)" || return 0
  [ "$(git -C "$1" branch --show-current)" = "$base" ] || return 0
  git -C "$1" fetch -q origin "$base" 2>/dev/null || return 0
  printf '%s\t%s\n' "$base" "$(git -C "$1" rev-list --count "HEAD..origin/$base" 2>/dev/null || echo 0)"
}

# yay_board_behind -> "slug base n" for each plugin whose base branch checkout is behind origin (as of the
# board's last fetch).
yay_board_behind() {
  local repo
  while IFS= read -r repo; do
    [ -n "$repo" ] || continue
    awk -F '\t' -v OFS='\t' -v s="$(yay_plugin_slug "$repo")" '$2 > 0 { print s, $1, $2 }' "$(yay_home)/cache/board/$(_yay_board_key "$repo").behind" 2>/dev/null || true
  done <<EOT
$(_yay_board_repos all)
EOT
}

# yay_board_pull <slug> -> fast-forwards the plugin's checkout of its base branch from origin; refuses on
# another branch or with uncommitted changes.
yay_board_pull() {
  local repo base
  repo="$(_yay_session_repo "$1")"; base="$(YAY_REPO="$repo" yay_base_branch)"
  [ "$(git -C "$repo" branch --show-current)" = "$base" ] || yay_die "$(basename "$repo") is not on $base: pull it yourself"
  [ -z "$(git -C "$repo" status --porcelain --untracked-files=no)" ] || yay_die "$(basename "$repo") has uncommitted changes: pull it yourself"
  git -C "$repo" pull -q --ff-only origin "$base" >&2 || yay_die "$(basename "$repo") can't fast-forward to origin/$base: pull it yourself"
  rm -f "$(yay_home)/cache/board/$(_yay_board_key "$repo").behind"
  printf 'pulled\t%s\t%s\n' "$1" "$base"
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
  token="${YAY_BOARD_TOKEN:-$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')}"
  # The always-on board (--install) already holds the port: give its link instead of failing.
  if [ -z "${YAY_BOARD_TOKEN:-}" ] && [ -s "$(yay_home)/board-token" ] && command -v curl >/dev/null 2>&1 \
    && [ "$(curl -s -o /dev/null -w '%{http_code}' -H "X-Yay-Token: $(cat "$(yay_home)/board-token")" "http://127.0.0.1:$port/api/sessions" 2>/dev/null)" = 200 ]; then
    printf 'board\thttp://127.0.0.1:%s/#t=%s\nnote\tthe always-on board is running (yayh board --web --uninstall stops it)\n' "$port" "$(cat "$(yay_home)/board-token")"
    return 0
  fi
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

# Always-on web board: a launchd agent starts it at login on a fixed port, with a token kept in
# $YAY_HOME/board-token (mode 600), so one bookmarked link keeps working.
YAY_BOARD_AGENT=com.yay.board
_yay_board_plist() { printf '%s/%s.plist\n' "${YAY_LAUNCH_AGENTS:-$HOME/Library/LaunchAgents}" "$YAY_BOARD_AGENT"; }

# _yay_board_install <port> <repo> -> board <link>, log <file>
_yay_board_install() {
  local port="${1:-4387}" repo="$2" h run plist tok i y
  command -v launchctl >/dev/null 2>&1 || yay_die "--install needs macOS (launchd)"
  command -v node >/dev/null 2>&1 || yay_die "the web board needs node (brew install node)"
  case "$port" in ""|*[!0-9]*) yay_die "bad port '$port'" ;; esac
  h="$(yay_home)"; mkdir -p "$h"
  [ -s "$h/board-token" ] || (umask 077; od -An -tx1 -N24 /dev/urandom | tr -d ' \n' > "$h/board-token")
  tok="$(cat "$h/board-token")"; run="$h/board-run.sh"; plist="$(_yay_board_plist)"
  # From the plugin cache, run the newest installed kit, so a plugin update reaches the board.
  y="$(printf '%q' "$YAY_KIT_ROOT/bin/yayh")"
  case "$YAY_KIT_ROOT" in "$HOME"/.claude/plugins/cache/*)
    y="\"\$(ls -dt \"\$HOME\"/.claude/plugins/cache/*/yay/*/bin/yayh 2>/dev/null | sed -n 1p)\"" ;;
  esac
  { printf '#!/bin/bash\n# Written by yayh board --web --install: runs the always-on board for launchd.\n'
    printf 'export PATH=%q YAY_HOME=%q\n' "$PATH" "$h"
    printf 'YAY_BOARD_TOKEN="$(cat %q)" exec %s board --web --repo=%q --port=%s\n' "$h/board-token" "$y" "$repo" "$port"; } > "$run"
  chmod 700 "$run"; mkdir -p "$(dirname "$plist")"
  cat > "$plist" <<EOT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$YAY_BOARD_AGENT</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$run</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>30</integer>
  <key>StandardOutPath</key><string>$h/board.log</string>
  <key>StandardErrorPath</key><string>$h/board.log</string>
</dict></plist>
EOT
  launchctl bootout "gui/$(id -u)/$YAY_BOARD_AGENT" >/dev/null 2>&1 || true
  launchctl bootstrap "gui/$(id -u)" "$plist" || yay_die "launchctl couldn't load $plist"
  for i in $(seq 1 50); do curl -s -o /dev/null "http://127.0.0.1:$port/" 2>/dev/null && break; sleep 0.2; done
  printf 'board\thttp://127.0.0.1:%s/#t=%s\nlog\t%s\nnote\tit starts at login and restarts if it stops; yayh board --web --uninstall removes it\n' "$port" "$tok" "$h/board.log"
}

_yay_board_uninstall() {
  local plist; plist="$(_yay_board_plist)"
  command -v launchctl >/dev/null 2>&1 && launchctl bootout "gui/$(id -u)/$YAY_BOARD_AGENT" >/dev/null 2>&1 || true
  rm -f "$plist" "$(yay_home)/board-run.sh" "$(yay_home)/board-token"
  printf 'uninstalled\t%s\n' "$YAY_BOARD_AGENT"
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
  local a repos="" y web="" port="" want="" phone="" agent=""
  for a in "$@"; do
    case "$a" in
      --repos=*) repos="$a" ;;
      --repo=*) want="${a#--repo=}" ;;
      --web) web=1 ;;
      --phone) web=1; phone=1 ;;
      --port=*) port="${a#--port=}" ;;
      --install|--uninstall) web=1; agent="${a#--}" ;;
      *) yay_die "usage: yayh board [--repo=<slug|path>] [--repos=all|a,b] | board --web [--phone] [--repo=<slug|path>] [--port=4387] [--install|--uninstall]" ;;
    esac
  done
  [ "$agent" != uninstall ] || { _yay_board_uninstall; return; }
  YAY_REPO="$(_yay_board_home "$want")" || exit 1; export YAY_REPO
  [ "$agent" != install ] || { _yay_board_install "${port:-4387}" "$YAY_REPO"; return; }
  [ -z "$web" ] || { _yay_board_web "$port" "$phone"; return; }
  y="$(printf '%q' "$YAY_KIT_ROOT/bin/yayh")"
  if command -v fzf >/dev/null 2>&1 && [ -t 1 ]; then _yay_board_fzf "$y" "$repos"; else _yay_board_menu "$repos"; fi
}

_yay_board_fzf() {
  local y="$1" repos="$2" port loop
  port=$(( 20000 + RANDOM % 20000 ))
  # fzf's --listen server runs any action it is sent: only a caller with this key may.
  FZF_API_KEY="$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')"; export FZF_API_KEY
  [ -n "${TMUX:-}" ] || printf 'Each item runs Claude in its own tmux session (yay-<plugin>-<id>): Enter opens it in iTerm2\n'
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
