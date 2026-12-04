# shellcheck shell=bash
# The steps /yay:implement and /yay:fix repeat around the work itself: start a branch,
# run the checks, open the PR, finish a plan, and /yay:debug's clean-tree check.

# _flow_id <file> -> its id (P-4, B-7).
_flow_id() { yay_fm_get "$1" id 2>/dev/null || yay_die "$1 has no id"; }

# yay_start <P-n|B-n> [--hotfix[=<tag>]] [--base=<branch>] [--no-worktree] [--no-commit]
#   Branch (and worktree) for a plan or a bug, carry its untracked artifacts in, record
#   the branch and status, and (plans) commit "docs(plan): P-<n> start". TSV lines:
#   branch, from, worktree, carried, set, conflict, commit. Reuses a branch that exists.
yay_start() {
  local arg="" hotfix="" base="" nowt=0 nocommit=0 a
  for a in "$@"; do
    case "$a" in
      --hotfix) hotfix=last ;; --hotfix=*) hotfix="${a#--hotfix=}" ;;
      --base=*) base="${a#--base=}" ;; --no-worktree) nowt=1 ;; --no-commit) nocommit=1 ;;
      -*) yay_die "unknown option $a" ;; *) arg="$a" ;;
    esac
  done
  [ -n "$arg" ] || yay_die "usage: yayh start <P-n|B-n> [--hotfix[=<tag>]] [--base=<branch>] [--no-worktree] [--no-commit]"
  local root rel f id kind type title branch from wt
  root="$(yay_repo_root)"
  if ! rel="$(yay_artifact_resolve "$arg" 2>/dev/null)"; then
    # Carried already (a resumed run): read it from the worktree that has it.
    local w
    while IFS= read -r w; do
      [ "$w" != "$root" ] || continue
      rel="$(YAY_REPO="$w" yay_artifact_resolve "$arg" 2>/dev/null)" && { root="$w"; break; }
    done <<EOF
$(yay_worktree_roots)
EOF
    [ -n "${rel:-}" ] || yay_die "no plan or bug matches '$arg'"
  fi
  f="$root/$rel"; id="$(_flow_id "$f")"; title="$(yay_fm_get "$f" title)"
  root="$(yay_repo_root)"
  case "$id" in
    P-*) kind=plan; type="$(yay_fm_get "$f" type 2>/dev/null || echo feat)"; [ -n "$type" ] || type=feat
         [ -z "$hotfix" ] || yay_die "--hotfix is for bugs" ;;
    B-*) kind=bug; type=fix; [ -z "$hotfix" ] || type=hotfix ;;
    *) yay_die "start takes a plan (P-<n>) or a bug (B-<n>), not $id" ;;
  esac
  branch="$(yay_branch_name "$type" "$title" --id="$id")"
  if [ -n "$hotfix" ]; then
    from="$hotfix"; [ "$from" != last ] || from="$(yay_last_tag)" || yay_die "no release tag to branch the hotfix from (--hotfix=<tag>)"
  else
    from="${base:-$(yay_base_branch)}"
  fi
  printf 'branch\t%s\nfrom\t%s\n' "$branch" "$from"

  # What to carry: the artifact, its untracked source, untracked notes it wrote.
  local carry="" src srcrel note
  _untracked() { [ -f "$root/$1" ] && ! git -C "$root" ls-files --error-unmatch -- "$1" >/dev/null 2>&1; }
  _untracked "$rel" && carry="$rel"
  src="$(yay_fm_get "$f" from 2>/dev/null || true)"
  case "$src" in BS-*|B-*|UX-*)
    if srcrel="$(yay_artifact_resolve "$src" 2>/dev/null)" && _untracked "$srcrel"; then carry="$carry $srcrel"; fi ;;
  esac
  for note in "$root"/docs/backlog/*.md; do
    [ -f "$note" ] || continue
    [ "$(yay_fm_get "$note" from 2>/dev/null || true)" = "$id" ] || continue
    _untracked "docs/backlog/${note##*/}" && carry="$carry docs/backlog/${note##*/}"
  done

  if [ "$nowt" = 1 ]; then
    if git -C "$root" show-ref --verify --quiet "refs/heads/$branch"; then git -C "$root" switch -q "$branch"
    else git -C "$root" switch -q -c "$branch" "$from"; fi
    wt="$root"
  else
    wt="$(yay_worktree_create "$branch" "$from")"
    # shellcheck disable=SC2086
    [ -z "$carry" ] || yay_artifact_carry "$wt" $carry
    yay_artifact_tidy --yes >/dev/null || true
  fi
  wt="$(cd "$wt" && pwd -P)"
  printf 'worktree\t%s\n' "$wt"

  # Record the branch and status in the branch's copy.
  local wf="$wt/$rel" item st
  [ -f "$wf" ] || yay_die "$rel isn't in $wt (commit it on the base branch, or carry it)"
  YAY_REPO="$wt" yay_fm_set "$wf" branch "$branch" >/dev/null; printf 'set\t%s\tbranch %s\n' "$rel" "$branch"
  # A stacked branch: `pr open` targets the branch it was made from.
  [ -z "$base" ] || [ -n "$hotfix" ] || { YAY_REPO="$wt" yay_fm_set "$wf" base "$base" >/dev/null; printf 'set\t%s\tbase %s\n' "$rel" "$base"; }
  if [ "$kind" = plan ]; then
    case "$(yay_fm_get "$wf" status)" in ready|draft) YAY_REPO="$wt" yay_fm_set "$wf" status in-progress >/dev/null; printf 'set\t%s\tstatus in-progress\n' "$rel" ;; esac
    item="$(yay_fm_get "$wf" roadmap 2>/dev/null || true)"
    if [ -n "$item" ] && st="$(YAY_REPO="$wt" yay_roadmap_get "$item" status 2>/dev/null)"; then
      case "$st" in in-progress|done|shipped:*|dropped) ;;
        *) YAY_REPO="$wt" yay_roadmap_set "$item" status in-progress >/dev/null; printf 'set\t%s\tstatus in-progress\n' "$item" ;;
      esac
    fi
  fi
  YAY_REPO="$wt" yay_id_conflicts "$from" || true

  [ "$kind" = plan ] && [ "$nocommit" = 0 ] || return 0
  local paths
  paths="$(git -C "$wt" status --porcelain -- docs | awk '{print $NF}')"
  [ -n "$paths" ] || return 0
  # shellcheck disable=SC2086
  git -C "$wt" add -- $paths
  git -C "$wt" commit -q -m "docs(plan): $id start $(printf '%s' "$title" | tr '[:upper:]' '[:lower:]')" -m "Plan: $id" \
    && printf 'commit\t%s\n' "$(git -C "$wt" rev-parse --short HEAD)"
}

# yay_check [--base=<ref>] [--plan=P-n] [--quick]
#   Every configured check, one TSV line each: name, passed|failed|skipped|warn, detail.
#   lint, typecheck, build (each edition the plan touches), tests (all layers), debug
#   markers, unused new symbols. --quick: lint, typecheck, markers, unused (one task).
#   Logs of failures are kept under $TMPDIR. Exit 1 when anything failed.
yay_check() {
  local base="" plan="" quick=0 a rc=0 log out
  for a in "$@"; do
    case "$a" in --base=*) base="${a#--base=}" ;; --plan=*) plan="${a#--plan=}" ;; --quick) quick=1 ;;
      *) yay_die "usage: yayh check [--base=<ref>] [--plan=P-n] [--quick]" ;; esac
  done
  [ -n "$base" ] || base="$(yay_base_branch)"
  _chk() { # <label> <cmd...>: the passed line names the command(s) run, from yay_run's trace
    local label="$1" ran; shift
    log="$(yay_mktemp)"
    if ( "$@" ) >"$log" 2>&1; then
      ran="$(sed -n 's/^yayh run [^:]*: //p' "$log" | paste -sd ';' - | sed 's/;/; /g')"
      printf '%s\tpassed\t%s\n' "$label" "$ran"; rm -f "$log"
    else printf '%s\tfailed\t%s\n' "$label" "$log"; rc=1; fi
  }
  local n
  for n in lint typecheck; do
    if yay_config_get "commands.$n" >/dev/null 2>&1; then _chk "$n" yay_run "$n"; else printf '%s\tskipped\tnot configured\n' "$n"; fi
  done
  if [ "$quick" = 0 ]; then
    if yay_config_get commands.build >/dev/null 2>&1; then
      local eds e
      eds="$( { [ -n "$plan" ] && _bl_list "$(yay_fm_get "$(yay_repo_root)/$(yay_artifact_resolve "$plan")" editions 2>/dev/null)"; } || true)"
      [ -n "$eds" ] || eds="$(yay_config_get editions 2>/dev/null || true)"
      case "$(yay_config_get commands.build)" in
        *'{edition}'*) while IFS= read -r e; do [ -n "$e" ] && _chk "build $e" yay_run build "edition=$e"; done <<EOF
$eds
EOF
        ;;
        *) _chk build yay_run build ;;
      esac
    else printf 'build\tskipped\tnot configured\n'; fi
    if yay_config_get commands.test >/dev/null 2>&1 || yay_config_get commands.test-unit >/dev/null 2>&1 \
       || yay_config_get commands.test-js >/dev/null 2>&1 || yay_config_get commands.test-integration >/dev/null 2>&1; then
      _chk tests yay_tests_run all
    else printf 'tests\tskipped\tnot configured\n'; fi
  fi
  out="$(yay_debug_markers 2>/dev/null || true)"
  if [ -z "$out" ]; then printf 'debug markers\tpassed\t\n'
  else printf 'debug markers\tfailed\t%s\n' "$(printf '%s' "$out" | paste -sd ' ' -)"; rc=1; fi
  out="$(yay_code_unused "$base" 2>/dev/null || true)"
  if [ -z "$out" ]; then printf 'unused symbols\tpassed\t\n'
  else printf 'unused symbols\twarn\t%s\n' "$(printf '%s\n' "$out" | awk -F '\t' '{print $2 " " $4}' | paste -sd ',' - | sed 's/,/, /g')"; fi
  return "$rc"
}

# yay_pr_open <P-n|B-n|-> --title="<title>" --body-file=<file> [--draft] [--base=<branch>]
#   Push this branch, open its PR assigned to you, and record `pr:` on the plan or bug
#   (committed and pushed). Without an origin remote or a logged-in gh, prints the
#   commands instead (`skipped`). TSV: pr <number> <url> | skipped <reason> | command <cmd>.
yay_pr_open() {
  local id="" title="" body="" draft="" base="" a root branch url num rel
  for a in "$@"; do
    case "$a" in --title=*) title="${a#--title=}" ;; --body-file=*) body="${a#--body-file=}" ;;
      --draft) draft=--draft ;; --base=*) base="${a#--base=}" ;; -) id=- ;; -*) yay_die "unknown option $a" ;; *) id="$a" ;; esac
  done
  [ -n "$id" ] && [ -n "$title" ] && [ -n "$body" ] || yay_die "usage: yayh pr open <P-n|B-n|-> --title=\"<title>\" --body-file=<file> [--draft] [--base=<branch>]"
  [ -f "$body" ] || yay_die "no body file $body"
  root="$(yay_repo_root)"
  if [ -z "$base" ] && [ "$id" != - ] && rel="$(yay_artifact_resolve "$id" 2>/dev/null)"; then
    base="$(yay_fm_get "$root/$rel" base 2>/dev/null || true)"
    # The branch it was stacked on merged and is gone: the PR goes to the base branch.
    if [ -n "$base" ] && git -C "$root" remote get-url origin >/dev/null 2>&1 && ! git -C "$root" ls-remote --exit-code -q origin "refs/heads/$base" >/dev/null 2>&1; then
      yay_warn "$base is gone from origin: the PR targets $(yay_base_branch)"; base=""
    fi
  fi
  [ -n "$base" ] || base="$(yay_base_branch)"
  branch="$(git -C "$root" branch --show-current)"
  [ -n "$branch" ] && [ "$branch" != "$base" ] || yay_die "on '$branch': open a PR from a work branch, not the base"
  local why=""
  git -C "$root" remote get-url origin >/dev/null 2>&1 || why="no origin remote"
  [ -n "$why" ] || command -v gh >/dev/null 2>&1 || why="gh isn't installed"
  [ -n "$why" ] || yay_gh_logged_in || why="gh isn't logged in"
  if [ -n "$why" ]; then
    printf 'skipped\t%s\n' "$why"
    printf 'command\tgit push -u origin %s\n' "$branch"
    printf 'command\tgh pr create --base %s --head %s --assignee @me %s--title %q --body-file %s\n' "$base" "$branch" "${draft:+--draft }" "$title" "$body"
    return 0
  fi
  # A hidden line naming the roadmap item, so teammates' boards show this PR on it.
  local tagged item=""
  [ "$id" = - ] || { rel="$(yay_artifact_resolve "$id" 2>/dev/null)" && item="$(yay_fm_get "$root/$rel" roadmap 2>/dev/null || true)"; }
  case "$item" in R-[0-9]*|*:R-[0-9]*) ;; *) item="" ;; esac
  tagged="$(yay_mktemp)"; cat "$body" > "$tagged"
  [ "$id" = - ] || printf '\n<!-- yay: %s -->\n' "$(printf '%s %s' "$item" "$id" | sed 's/^ //')" >> "$tagged"
  git -C "$root" push -q -u origin "$branch" >&2
  url="$(cd "$root" && gh pr create --base "$base" --head "$branch" --assignee @me $draft --title "$title" --body-file "$tagged")" \
    || { rm -f "$tagged"; yay_die "gh pr create failed"; }
  rm -f "$tagged"
  url="$(printf '%s\n' "$url" | tail -1)"; num="${url##*/}"
  printf 'pr\t%s\t%s\n' "$num" "$url"
  [ "$id" != - ] || return 0
  rel="$(yay_artifact_resolve "$id")" || return 0
  yay_fm_set "$root/$rel" pr "$num" >/dev/null
  git -C "$root" add -- "$rel"
  case "$id" in
    P-*) git -C "$root" commit -q -m "docs(plan): $id record pr #$num" -m "Plan: $id" ;;
    *) git -C "$root" commit -q -m "docs(bug): $id record pr #$num" ;;
  esac
  git -C "$root" push -q >&2
}

# yay_pr_state <repo> <n> -> merged | closed | open <ci> <review> <base>, or unknown without gh.
# ci: pass|fail|pending|-; review: approved|changes|review; base: ok|gone (the branch it targets left origin).
# Cached in $YAY_HOME/cache/pr/: merged and closed for good, the rest for 2 minutes.
yay_pr_state() {
  local repo="$1" n="$2" c out
  c="$(yay_home)/cache/pr/$(printf '%s' "$repo" | cksum | cut -d' ' -f1)-$n"
  # merged and closed never change; the rest is read again after 2 minutes.
  if [ -f "$c" ] && { grep -qx 'merged\|closed' "$c" || [ "$(yay_file_age "$c")" -lt 120 ]; }; then cat "$c"; return 0; fi
  mkdir -p "$(dirname "$c")"
  if [ -n "${YAY_BOARD_NO_GH:-}" ] || ! command -v gh >/dev/null 2>&1 || ! yay_gh_logged_in; then echo unknown | tee "$c"; return 0; fi
  out="$(cd "$repo" && gh pr view "$n" --json state,statusCheckRollup,reviewDecision,baseRefName --jq "$YAY_JQ_CI"'
    if .state == "MERGED" then "merged" elif .state == "CLOSED" then "closed"
      else ["open", ci,
        (if .reviewDecision == "APPROVED" then "approved" elif .reviewDecision == "CHANGES_REQUESTED" then "changes" else "review" end),
        .baseRefName] | join(" ") end' 2>/dev/null)" || { echo unknown | tee "$c"; return 0; }
  case "$out" in
    open\ *)
      # exit 2: origin answered and has no such branch; anything else (no origin, offline) isn't proof it's gone.
      local rc=0; git -C "$repo" ls-remote --exit-code -q origin "refs/heads/${out##* }" >/dev/null 2>&1 || rc=$?
      if [ "$rc" = 2 ]; then out="${out% *} gone"; else out="${out% *} ok"; fi ;;
    merged|closed) ;;
    *) out=unknown ;;
  esac
  printf '%s\n' "$out" | tee "$c"
}

# yay_pr_state_words <state> -> what a person reads: "checks failing", "changes requested", "ready to merge"…
yay_pr_state_words() {
  case "$1" in
    merged) echo merged ;; closed) echo closed ;; unknown) echo "state unknown" ;;
    "open "*" gone") echo "base branch merged: retarget" ;;
    "open fail "*) echo "checks failing" ;;
    "open "*" changes "*) echo "changes requested" ;;
    "open pending "*) echo "checks running" ;;
    "open "*" approved "*) echo "ready to merge" ;;
    *) echo "waiting for review" ;;
  esac
}

# yay_pr_comments <n> [--since=<ISO time>] [--repo=<dir>] -> author kind where created body, one per comment,
# review and review comment on the PR, oldest first (kind: bot when GitHub says the author is a bot or the
# login ends in [bot], else human; where: path:line, review, or -; body: its first line).
yay_pr_comments() {
  local n="" since="" dir a
  for a in "$@"; do case "$a" in --since=*) since="${a#--since=}" ;; --repo=*) dir="${a#--repo=}" ;; *) n="$a" ;; esac; done
  case "$n" in ''|*[!0-9]*) yay_die "usage: yayh pr comments <number> [--since=<ISO time>]" ;; esac
  dir="${dir:-$(yay_repo_root)}"
  local kind='(if .user.type == "Bot" or (.user.login | endswith("[bot]")) then "bot" else "human" end)'
  local first='((.body // "") | gsub("\r"; "") | split("\n") | map(select(test("\\S"))) | (.[0] // "") | gsub("\t"; " "))'
  ( cd "$dir" || exit 1
    gh api --paginate "repos/{owner}/{repo}/issues/$n/comments" --jq ".[] | [.user.login, $kind, \"-\", .created_at, $first] | @tsv"
    gh api --paginate "repos/{owner}/{repo}/pulls/$n/comments" --jq ".[] | [.user.login, $kind, \"\\(.path):\\(.line // .original_line // 0)\", .created_at, $first] | @tsv"
    gh api --paginate "repos/{owner}/{repo}/pulls/$n/reviews" --jq ".[] | select(.state == \"CHANGES_REQUESTED\" or (.body // \"\") != \"\") | [.user.login, $kind, \"review\", .submitted_at, (if (.body // \"\") == \"\" then \"changes requested\" else $first end)] | @tsv"
  ) 2>/dev/null | awk -F '\t' -v s="$since" 's == "" || $4 > s' | sort -t "$YAY_TAB" -k4,4
}

# yay_plan_done <P-n> [--no-commit] -> status done; when it's the roadmap item's last
# open plan, the item's built date. Commits "docs(plan): P-<n> complete". TSV set lines.
yay_plan_done() {
  local arg="" nocommit=0 a root rel f id item other st
  for a in "$@"; do case "$a" in --no-commit) nocommit=1 ;; *) arg="$a" ;; esac; done
  root="$(yay_repo_root)"
  rel="$(yay_artifact_resolve "$arg")" || yay_die "no plan '$arg'"
  f="$root/$rel"; id="$(_flow_id "$f")"
  case "$id" in P-*) ;; *) yay_die "plan done takes a plan" ;; esac
  yay_fm_set "$f" status done >/dev/null; printf 'set\t%s\tstatus done\n' "$rel"
  item="$(yay_fm_get "$f" roadmap 2>/dev/null || true)"
  # A plan for another plugin's item (<slug>:R-<n>): that plugin's roadmap gets the built date.
  case "$item" in *:R-[0-9]*)
    local home; home="$(yay_peer_repo "${item%%:*}" 2>/dev/null || true)"
    if [ -n "$home" ] && YAY_REPO="$home" yay_roadmap_get "${item#*:}" status >/dev/null 2>&1; then
      other=""
      for a in "$root"/docs/plans/*.md; do
        [ "$a" != "$f" ] && [ -f "$a" ] && [ "$(yay_fm_get "$a" roadmap 2>/dev/null || true)" = "$item" ] || continue
        case "$(yay_fm_get "$a" status 2>/dev/null || true)" in done|dropped) ;; *) other="$other $(yay_fm_get "$a" id)" ;; esac
      done
      if [ -z "$other" ]; then
        YAY_REPO="$home" yay_roadmap_set "${item#*:}" built "$(yay_today)" >/dev/null
        printf 'set\t%s\tbuilt %s\t%s\n' "${item#*:}" "$(yay_today)" "$home"
        printf 'uncommitted\t%s\tdocs/roadmap\n' "$home"
      else printf 'open\t%s\tstill has%s\n' "$item" "$other"; fi
    fi
    item="" ;;
  esac
  if [ -n "$item" ] && yay_roadmap_get "$item" status >/dev/null 2>&1; then
    other=""
    for a in "$root"/docs/plans/*.md; do
      [ "$a" != "$f" ] && [ -f "$a" ] || continue
      [ "$(yay_fm_get "$a" roadmap 2>/dev/null || true)" = "$item" ] || continue
      st="$(yay_fm_get "$a" status 2>/dev/null || true)"
      case "$st" in done|dropped) ;; *) other="$other $(yay_fm_get "$a" id)" ;; esac
    done
    if [ -z "$other" ]; then yay_roadmap_set "$item" built "$(yay_today)" >/dev/null; printf 'set\t%s\tbuilt %s\n' "$item" "$(yay_today)"
    else printf 'open\t%s\tstill has%s\n' "$item" "$other"; fi
  fi
  [ "$nocommit" = 0 ] || return 0
  local paths; paths="$(git -C "$root" status --porcelain -- docs | awk '{print $NF}')"
  [ -n "$paths" ] || return 0
  # shellcheck disable=SC2086
  git -C "$root" add -- $paths
  git -C "$root" commit -q -m "docs(plan): $id complete" -m "Plan: $id" && printf 'commit\t%s\n' "$(git -C "$root" rev-parse --short HEAD)"
}

# yay_debug_clean -> exit 0 when no yay:debug marker is left and no product file is
# changed (only docs/ may differ); else the markers and files, exit 1.
yay_debug_clean() {
  local root m files rc=0
  root="$(yay_repo_root)"
  m="$(yay_debug_markers 2>/dev/null || true)"
  [ -z "$m" ] || { printf '%s\n' "$m" | sed 's/^/marker\t/'; rc=1; }
  files="$( { git -C "$root" diff --name-only HEAD; git -C "$root" ls-files --others --exclude-standard; } 2>/dev/null \
    | grep -v '^docs/' | grep -v '^\.yay/' | sort -u || true)"
  [ -z "$files" ] || { printf '%s\n' "$files" | sed 's/^/changed\t/'; rc=1; }
  return "$rc"
}
