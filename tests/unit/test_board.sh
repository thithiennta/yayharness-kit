# board: one view of the items in this repo (and its peers), with PRs, CI and sessions

_bpeers() { # -> parent dir holding alpha (current) and beta, both harnessed
  local p a b
  p="$(mktemp -d "$T_TMP/plugins.XXXXXX")"
  a="$p/alpha"; b="$p/beta"
  for r in "$a" "$b"; do
    mkdir -p "$r"; git -C "$r" init -q -b main
    git -C "$r" config user.email t@example.invalid; git -C "$r" config user.name t; git -C "$r" config commit.gpgsign false
    mkdir -p "$r/.yay" "$r/docs/plans"
    printf '{ "plugin": { "slug": "%s", "name": "%s" } }\n' "$(basename "$r")" "$(basename "$r")" > "$r/.yay/config.json"
  done
  cat > "$a/docs/roadmap.md" <<'EOT'
## Sprint 1 (2026-11-24 → 2026-12-07)

### R-1 Coupons
- status: in-progress
- size: M
- target: 1.1.0

### R-2 Gift wrap
- status: todo
- size: S

## Later

### R-3 Wishlist
- status: todo
- size: L

### R-4 Old
- status: shipped:1.0.0
- size: S
EOT
  printf -- '---\nid: P-1\ntitle: Coupons\nstatus: in-progress\nroadmap: R-1\nbranch: feat/p-1-coupons\n---\n## Tasks\n- [ ] T1 a\n' > "$a/docs/plans/coupons.md"
  printf '## Sprint 1 (2026-11-24 → 2026-12-07)\n\n### R-1 Beta thing\n- status: todo\n- size: S\n' > "$b/docs/roadmap.md"
  commit_all "$a"; commit_all "$b"
  printf '%s\n' "$p"
}

_gh_stub() { # <logged-in 0|1> -> dir with a gh that counts `pr list` calls in $T_TMP/gh.calls
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOT
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit $1 ;;
  "pr list") echo x >> "$T_TMP/gh.calls"; printf 'feat/p-1-coupons\t12\tpass\talice\topen\n' ;;
esac
EOT
  chmod +x "$d/gh"; printf '%s\n' "$d"
}

test_board_data_lists_this_repo_then_peers_on_request() {
  local p out; p="$(_bpeers)"; PATH="$(_gh_stub 0):$PATH"
  export YAY_REPO="$p/alpha"
  out="$("$YAYH" board data --today=2026-11-30)"
  assert_contains "$out" "alpha	1	R-1	continue	M	Coupons · 0/1 tasks	/yay:implement P-1 --continue	12	pass	alice	-	1.1.0	open"
  assert_contains "$out" "alpha	1	R-2	brainstorm	S	Gift wrap	/yay:brainstorm --from=R-2	-	-	-	-	-"
  assert_contains "$out" "alpha	later	R-3	todo	L	Wishlist	-	-	-	-	-	-"
  assert_not_contains "$out" "R-4" "shipped items are left out"
  assert_not_contains "$out" "beta" "peers only on request"
  out="$("$YAYH" board data --repos=all --today=2026-11-30)"
  assert_contains "$out" "beta	1	R-1	brainstorm	S	Beta thing"
  assert_eq "alpha" "$(printf '%s\n' "$out" | sed -n 1p | cut -f1)" "this repo comes first"
  assert_contains "$("$YAYH" board data --repos=beta --today=2026-11-30)" "beta	1	R-1"
}

test_board_data_caches_items_and_prs() {
  local p; p="$(_bpeers)"; PATH="$(_gh_stub 0):$PATH"
  export YAY_REPO="$p/alpha"
  local c; "$YAYH" board data >/dev/null
  c="$(ls "$YAY_HOME"/cache/board/*.tsv | grep -v '\.gh\.tsv$' | sed -n 1p)"; touch "$T_TMP/ref"; sleep 1
  "$YAYH" board data >/dev/null
  if [ "$c" -nt "$T_TMP/ref" ]; then _fail "nothing changed: the items should come from the cache"; else _pass; fi
  assert_eq 1 "$(wc -l < "$T_TMP/gh.calls" | tr -d ' ')" "gh called once"
  sleep 1; sed -i.bak 's/Gift wrap/Gift box/' "$YAY_REPO/docs/roadmap.md"; rm -f "$YAY_REPO/docs/roadmap.md.bak"
  assert_contains "$("$YAYH" board data)" "Gift box" "an edit under docs/ shows at once"
  assert_eq 1 "$(wc -l < "$T_TMP/gh.calls" | tr -d ' ')" "PRs keep their own cache"
  assert_contains "$("$YAYH" board data --refresh)" "Gift box"
  assert_eq 2 "$(wc -l < "$T_TMP/gh.calls" | tr -d ' ')"
}

test_board_data_without_gh_keeps_rows() {
  local p out err; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  export YAY_REPO="$p/alpha"
  out="$("$YAYH" board data --today=2026-11-30 2>"$T_TMP/err")"; err="$(cat "$T_TMP/err")"
  assert_contains "$out" "alpha	1	R-1	continue	M	Coupons · 0/1 tasks	/yay:implement P-1 --continue	-	-	-	-"
  assert_contains "$err" "gh is not logged in"
  assert_no_file "$T_TMP/gh.calls"
}

test_board_data_shows_live_session_state() {
  local p root; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  export YAY_REPO="$p/alpha"; root="$(cd "$YAY_REPO" && pwd -P)"
  mkdir -p "$YAY_HOME/sessions"
  local now; now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 's1\t%s\talpha\tmain\t%s\tR-2\t-\twaiting\t%s\tWhich way? A / B\n' "$root" "$root" "$now" > "$YAY_HOME/sessions/s1.tsv"
  printf 's2\t%s\talpha\tmain\t%s\tR-3\t-\tended\t%s\t-\n' "$root" "$root" "$now" > "$YAY_HOME/sessions/s2.tsv"
  local out; out="$("$YAYH" board data --today=2026-11-30 2>/dev/null)"
  assert_contains "$out" "Gift wrap	/yay:brainstorm --from=R-2	-	-	-	waiting	-	-	Which way? A / B	$now	"
  assert_contains "$("$YAYH" board preview alpha R-2 2>/dev/null)" "Claude: waiting · Which way? A / B"
  assert_contains "$out" "Wishlist	-	-	-	-	-	-"
}

test_board_sessions_mark_a_quiet_running_session_stalled() {
  local root f; root="$(cd "$(mk_repo)" && pwd -P)"; mkdir -p "$YAY_HOME/sessions"; f="$YAY_HOME/sessions/q.tsv"
  printf 'q\t%s\tx\tmain\t%s\tR-5\t-\trunning\t%s\t-\t2026-12-01T00:00:00Z\n' "$root" "$root" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$f"
  assert_contains "$(YAY_REPO="$root" "$YAYH" session list)" "R-5	running	-"
  touch -t "$(date -v-30M +%Y%m%d%H%M 2>/dev/null || date -d '30 minutes ago' +%Y%m%d%H%M)" "$f"
  assert_contains "$(YAY_REPO="$root" "$YAYH" session list)" "R-5	stalled	-"
  assert_contains "$(YAY_REPO="$root" "$YAYH" session list)" "	2026-12-01T00:00:00Z	"
}

test_board_data_shows_an_items_brainstorm_on_the_item() {
  local p out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  export YAY_REPO="$p/alpha"; mkdir -p "$YAY_REPO/docs/brainstorms"
  printf -- '---\nid: BS-4\ntitle: Wishlist ideas\nstatus: decided\nfrom: R-3\n---\n' > "$YAY_REPO/docs/brainstorms/w.md"
  out="$("$YAYH" board data --today=2026-11-30 2>/dev/null)"
  assert_contains "$out" "alpha	later	R-3	plan	L	Wishlist	/yay:plan --from=BS-4"
  assert_not_contains "$out" "	BS-4	"
}

_docs_wt() { git -C "$1" worktree list | awk '/roadmap-board/ { print $1 }'; }

test_board_edit_goes_to_a_docs_branch_and_undoes_a_failing_edit() {
  local p a wt; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  assert_eq "ok	R-2" "$("$YAYH" board edit alpha move R-2 later)"
  assert_eq "ok	R-5" "$("$YAYH" board edit alpha add "Gift box" 1 S "asked twice" "a shopper picks a box")"
  wt="$(_docs_wt "$a")"
  assert_contains "$wt" "roadmap-board-"
  assert_eq main "$(git -C "$a" branch --show-current)" "the main checkout stays on its branch"
  assert_eq "" "$(git -C "$a" status --porcelain --untracked-files=no)" "the main checkout is untouched"
  assert_exit 1 "$YAYH" board edit alpha retarget R-1 abc
  assert_exit 1 "$YAYH" board edit alpha move R-99 later
  assert_exit 1 "$YAYH" board edit alpha drop R-1 "$(printf 'a\nb')"
  local f="$wt/docs/roadmap.md"
  assert_contains "$(cat "$f")" "### R-5 Gift box"
  assert_eq "later" "$(YAY_REPO="$wt" "$YAYH" roadmap list 2>/dev/null | awk -F '\t' '$1 == "R-2" { print $4 }')" "earlier edits survive a failing one"
  "$YAYH" board edit alpha discard >/dev/null
  assert_not_contains "$(cat "$f")" "Gift box"
}

test_board_save_commits_once_per_save_on_one_branch() {
  local p a wt out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  assert_eq "move	R-2	R-2 to Later	later	-	-	-" "$("$YAYH" board pending alpha)"
  out="$("$YAYH" board save alpha)"
  assert_contains "$out" "skipped	no origin remote"
  wt="$(_docs_wt "$a")"
  assert_eq "docs(roadmap): R-2 to Later" "$(git -C "$wt" log -1 --format=%s)"
  assert_eq "" "$("$YAYH" board pending alpha)" "saved edits are no longer pending"
  assert_file "$YAY_HOME/board-pr-alpha.md"
  "$YAYH" board edit alpha drop R-3 "covered elsewhere" >/dev/null
  "$YAYH" board edit alpha retarget R-1 1.2.0 >/dev/null
  "$YAYH" board save alpha >/dev/null
  assert_eq "$wt" "$(_docs_wt "$a")" "the unmerged board branch is reused"
  assert_eq "docs(roadmap): 2 changes from the board" "$(git -C "$wt" log -1 --format=%s)"
  assert_contains "$(git -C "$wt" log -1 --format=%b)" "- R-1 targets 1.2.0"
}

test_board_save_commits_only_the_roadmap() {
  local p a wt; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  wt="$(_docs_wt "$a")"; printf 'x\n' > "$wt/other.txt"; git -C "$wt" add other.txt
  "$YAYH" board save alpha >/dev/null
  assert_eq "docs/roadmap.md" "$(git -C "$wt" show --name-only --format= HEAD)"
}

test_board_never_writes_where_the_branch_is_checked_out() {
  local p a; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  git -C "$a" switch -q -c "docs/roadmap-board-2026-01-01"
  printf '\n' >> "$a/docs/roadmap.md"; commit_all "$a" "docs(roadmap): unmerged"
  sed -i.bak 's/Gift wrap/Gift wrap (dev edit)/' "$a/docs/roadmap.md"
  assert_exit 1 "$YAYH" board edit alpha move R-2 later
  assert_contains "$("$YAYH" board edit alpha move R-2 later 2>&1)" "is checked out at"
  assert_contains "$(cat "$a/docs/roadmap.md")" "Gift wrap (dev edit)" "the dev's edit is untouched"
}

test_board_discard_and_rejected_values() {
  local p a wt; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  wt="$(_docs_wt "$a")"; mkdir -p "$wt/docs/roadmap"; printf 'x\n' > "$wt/docs/roadmap/sprint-9.md"
  "$YAYH" board edit alpha discard >/dev/null
  assert_no_file "$wt/docs/roadmap/sprint-9.md"
  assert_eq "" "$(git -C "$wt" status --porcelain)"
  assert_eq "" "$("$YAYH" board pending alpha)"
  assert_exit 1 "$YAYH" board edit alpha drop R-1 'covered\n- status: done'
}

test_board_edit_allows_errors_that_were_already_there() {
  local p a; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  printf '\n### R-1 Duplicate\n- status: todo\n' >> "$a/docs/roadmap.md"; commit_all "$a" "chore: broken roadmap"
  assert_contains "$("$YAYH" roadmap check 2>&1 || true)" "error:"
  assert_eq "ok	R-2" "$("$YAYH" board edit alpha move R-2 later)"
}

test_board_failed_edit_says_so_and_frees_the_lock() {
  local p a; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  assert_contains "$("$YAYH" board edit alpha move R-99 later 2>&1)" "the edit failed and nothing changed"
  assert_eq "" "$(find "$a/.git" -name yay-board.lock)" "no lock left behind"
}

_gh_pr_stub() { # gh logged in that opens PR #7; $T_TMP/pr.fail makes `pr create` fail
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOT
#!/usr/bin/env bash
a="\$*"
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr create") [ -f "$T_TMP/pr.fail" ] && exit 1; touch "$T_TMP/pr.open"; echo https://github.com/o/r/pull/7 ;;
  "pr list")
    [ -f "$T_TMP/pr.open" ] || exit 0
    case "\$a" in
      *"--state all"*) echo OPEN ;;
      *"--head"*) printf '7\thttps://github.com/o/r/pull/7\n' ;;
      *isCrossRepository*) git -C "\$PWD" branch --list 'docs/roadmap-board*' --format='%(refname:short)' | head -1 ;;
    esac ;;
esac
exit 0
EOT
  chmod +x "$d/gh"; printf '%s\n' "$d"
}

_with_origin() { # <repo>: a bare origin with main pushed
  git init -q --bare "$T_TMP/origin.git"; git -C "$1" remote add origin "$T_TMP/origin.git"; git -C "$1" push -q origin main
}

test_board_save_opens_a_pr_then_pushes_to_it() {
  local p a; p="$(_bpeers)"; PATH="$(_gh_pr_stub):$PATH"; a="$p/alpha"; export YAY_REPO="$a"; _with_origin "$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  assert_eq "pr	7	https://github.com/o/r/pull/7" "$("$YAYH" board save alpha 2>/dev/null)"
  "$YAYH" board edit alpha retarget R-1 1.2.0 >/dev/null
  assert_eq "pr	7	https://github.com/o/r/pull/7" "$("$YAYH" board save alpha 2>/dev/null)"
  assert_eq 2 "$(git -C "$T_TMP/origin.git" rev-list --count "main..docs/roadmap-board-$(date +%Y-%m-%d)")" "both saves reached the PR branch"
}

test_board_save_retries_a_failed_pr() {
  local p a; p="$(_bpeers)"; PATH="$(_gh_pr_stub):$PATH"; a="$p/alpha"; export YAY_REPO="$a"; _with_origin "$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  touch "$T_TMP/pr.fail"
  assert_exit 1 "$YAYH" board save alpha
  rm -f "$T_TMP/pr.fail"
  assert_eq "pr	7	https://github.com/o/r/pull/7" "$("$YAYH" board save alpha 2>/dev/null | grep '^pr')" "the next save opens the PR"
}

test_board_keeps_unsaved_edits_across_days() {
  local p a wt; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  "$YAYH" board edit alpha move R-2 later >/dev/null
  wt="$(_docs_wt "$a")"; git -C "$wt" branch -q -m docs/roadmap-board-2000-01-01
  "$YAYH" board edit alpha retarget R-1 1.2.0 >/dev/null
  assert_eq "$wt" "$(_docs_wt "$a")" "yesterday's board branch is still the one"
  assert_eq 2 "$("$YAYH" board pending alpha | grep -c .)"
}

test_board_sessions_prunes_old_and_ends_silent_ones() {
  mkdir -p "$YAY_HOME/sessions"
  printf 'old\t/r\tx\tmain\t/r\tR-1\t-\trunning\t2000-01-01T00:00:00Z\n' > "$YAY_HOME/sessions/old.tsv"
  printf 'quiet\t/r\tx\tmain\t/r\tR-2\t-\trunning\t%s\n' "$(date -u -v-2d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '2 days ago' +%Y-%m-%dT%H:%M:%SZ)" > "$YAY_HOME/sessions/quiet.tsv"
  local out; out="$(YAY_REPO="$(mk_repo)" "$YAYH" session list)"
  assert_no_file "$YAY_HOME/sessions/old.tsv"
  assert_contains "$out" "quiet	/r	R-2	ended"
}
