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
  assert_contains "$out" "alpha	later	R-4	shipped	S	Old" "shipped items come for the web board's counts"
  assert_not_contains "$("$YAYH" board lines 2>/dev/null)" "R-4" "the terminal list leaves them out"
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

test_board_sessions_prunes_old_and_ends_silent_ones() {
  mkdir -p "$YAY_HOME/sessions"
  printf 'old\t/r\tx\tmain\t/r\tR-1\t-\trunning\t2000-01-01T00:00:00Z\n' > "$YAY_HOME/sessions/old.tsv"
  printf 'quiet\t/r\tx\tmain\t/r\tR-2\t-\trunning\t%s\n' "$(date -u -v-2d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '2 days ago' +%Y-%m-%dT%H:%M:%SZ)" > "$YAY_HOME/sessions/quiet.tsv"
  local out; out="$(YAY_REPO="$(mk_repo)" "$YAYH" session list)"
  assert_no_file "$YAY_HOME/sessions/old.tsv"
  assert_contains "$out" "quiet	/r	R-2	ended"
}

test_board_data_puts_teammates_open_prs_on_the_item_they_name() {
  local p out d; p="$(_bpeers)"; export YAY_REPO="$p/alpha" YAY_BOARD_ME=me
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/prs.json" <<'EOS'
[
 {"number":21,"headRefName":"feat/p-3-wrap","author":{"login":"carol"},"state":"OPEN","isDraft":true,"body":"Wrap it.\n\n<!-- yay: R-2 P-3 -->\n"},
 {"number":20,"headRefName":"feat/p-7-gift","author":{"login":"bob"},"state":"OPEN","isDraft":false,"body":"## What and why\r\n<!-- Link the artifact: R-<n> -->\r\nGift wrap for R-2.\r\n\r\n## Changes\r\n- unlike R-3\r\n"},
 {"number":22,"headRefName":"chore/x","author":{"login":"dave"},"state":"OPEN","isDraft":false,"body":"## What and why\nR-1 and R-3 both.\n"},
 {"number":23,"headRefName":"feat/old","author":{"login":"erin"},"state":"MERGED","isDraft":false,"body":"<!-- yay: R-3 P-9 -->"},
 {"number":24,"headRefName":"feat/p-8-wish","author":{"login":"me"},"state":"OPEN","isDraft":false,"body":"<!-- yay: R-3 P-8 -->"},
 {"number":12,"headRefName":"feat/p-1-coupons","author":{"login":"alice"},"state":"OPEN","isDraft":false,"body":""}
]
EOS
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") while [ "\$#" -gt 0 ]; do [ "\$1" = --jq ] && exec jq -r "\$2" "$d/prs.json"; shift; done ;;
esac
EOS
  chmod +x "$d/gh"
  out="$(PATH="$d:$PATH" "$YAYH" board data --today=2026-11-30)"
  assert_contains "$out" "R-1	continue	M	Coupons · 0/1 tasks	/yay:implement P-1 --continue	12	-	alice	" "its own branch wins; dave's PR names two items, so neither"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-1	')" "	alice	-"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-2	')" "	21	-	carol	-	-	draft	"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-2	')" "	-	-	carol	1" "carol's hidden line, bob's What and why: newest shown, +1"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-3	')" "	24	-	me	"
  assert_eq "- pr - -" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-3" { print $17, $18, $19, $20 }')" "your own PR doesn't take it but marks it yours; the merged one doesn't count"
  assert_eq "- -" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-2" { print $17, $18 }')" "a teammate's PR isn't yours"
}

test_board_prs_keep_another_plugins_items_apart() {
  # P-12
  local p d out; p="$(_bpeers)"; export YAY_REPO="$p/beta"
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/prs.json" <<'EOS'
[
 {"number":208,"headRefName":"feat/p-3-gradient","baseRefName":"dev","author":{"login":"me"},"state":"OPEN","isDraft":false,"body":"Gradient.\n\n<!-- yay: alpha:R-2 P-3 -->\n"},
 {"number":209,"headRefName":"feat/p-4-own","baseRefName":"dev","author":{"login":"me"},"state":"OPEN","isDraft":false,"body":"<!-- yay: R-1 P-4 -->"}
]
EOS
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") while [ "\$#" -gt 0 ]; do [ "\$1" = --jq ] && exec jq -r "\$2" "$d/prs.json"; shift; done ;;
esac
EOS
  chmod +x "$d/gh"
  out="$(PATH="$d:$PATH" bash -c 'for l in "$KIT"/lib/*.sh; do . "$l"; done; _yay_board_prs "$YAY_REPO"')"
  assert_contains "$out" "feat/p-3-gradient	208	-	me	open	-	dev	alpha:R-2" "alpha's item is not beta's R-2"
  assert_contains "$out" "feat/p-4-own	209	-	me	open	R-1	dev	-"
}

test_board_shows_the_pr_an_item_has_in_the_plugin_its_code_lives_in() {
  # P-12
  local p d out; p="$(_bpeers)"; export YAY_REPO="$p/alpha" YAY_BOARD_ME=me
  awk '{ print } /^### R-2 Gift wrap$/ { print "- repo: beta" }' "$p/alpha/docs/roadmap.md" > "$T_TMP/rm.md" && cp "$T_TMP/rm.md" "$p/alpha/docs/roadmap.md"
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  printf '[{"number":5,"headRefName":"feat/p-3-wrap","baseRefName":"main","author":{"login":"me"},"state":"OPEN","isDraft":false,"body":"<!-- yay: alpha:R-2 P-3 -->"}]' > "$d/prs.json"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") while [ "\$#" -gt 0 ]; do [ "\$1" = --jq ] && exec jq -r "\$2" "$d/prs.json"; shift; done ;;
esac
EOS
  chmod +x "$d/gh"
  out="$(PATH="$d:$PATH" "$YAYH" board data --today=2026-11-30)"
  assert_eq "5 open beta" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-2" { print $8, $13, $24 }')" "beta's PR #5, not alpha's"
  assert_eq "-" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-1" { print $24 }')" "alpha's own items keep PRs from alpha"
}

test_board_data_links_each_items_files_on_github_once_pushed() {
  local p a out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"; export YAY_REPO="$a"
  mkdir -p "$a/docs/briefs" "$a/docs/brainstorms"
  printf -- '---\nitem: R-2\n---\n# Gift wrap\n' > "$a/docs/briefs/R-2-gift-wrap.md"
  commit_all "$a"
  git -C "$a" remote add origin git@github.com:o/alpha.git
  git -C "$a" update-ref refs/remotes/origin/main HEAD
  printf -- '---\nid: BS-1\ntitle: Gift wrap\nstatus: decided\nfrom: R-2\n---\n' > "$a/docs/brainstorms/gift-wrap.md"
  out="$(YAY_BOARD_CLAIM=0 "$YAYH" board data --today=2026-11-30 2>/dev/null)"
  assert_eq "brief:R-2:https://github.com/o/alpha/blob/main/docs/briefs/R-2-gift-wrap.md bs:BS-1:- web:-:https://github.com/o/alpha" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-2" { print $22 }')" "a pushed brief links to GitHub; a brainstorm not pushed yet has no link"
  assert_eq "plan:P-1:https://github.com/o/alpha/blob/main/docs/plans/coupons.md web:-:https://github.com/o/alpha" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-1" { print $22 }')" "the plan goes on the item it builds"
}

test_board_data_sees_a_brainstorm_written_in_another_worktree() {
  local p wt; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; export YAY_REPO="$p/alpha" YAY_BOARD_CLAIM=0
  wt="$p/alpha-wt"; git -C "$YAY_REPO" worktree add -q -b feat/x "$wt"
  assert_contains "$("$YAYH" board data --today=2026-11-30 2>/dev/null | grep '	R-2	')" "/yay:brainstorm --from=R-2"
  mkdir -p "$wt/docs/brainstorms"
  printf -- '---\nid: BS-1\ntitle: Gift wrap\nstatus: decided\nfrom: R-2\n---\n' > "$wt/docs/brainstorms/gift.md"
  touch -t 203001010000 "$wt/docs/brainstorms/gift.md"
  assert_contains "$("$YAYH" board data --today=2026-11-30 2>/dev/null | grep '	R-2	')" "/yay:plan --from=BS-1" "the next step follows at once, not after the 5-minute cache"
}

test_board_data_keeps_each_items_place_in_the_roadmap() {
  local p out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; export YAY_REPO="$p/alpha"
  printf '## Sprint 1 (2026-11-24 → 2026-12-07)\n\n### R-9 Urgent first\n- status: todo\n- size: S\n\n### R-1 Coupons\n- status: in-progress\n- size: M\n\n### R-2 Gift wrap\n- status: todo\n- size: S\n' > "$YAY_REPO/docs/roadmap.md"
  out="$("$YAYH" board data --today=2026-11-30 2>/dev/null)"
  assert_eq "R-9 1|R-1 2|R-2 3" "$(printf '%s\n' "$out" | awk -F '\t' '{print $21 "\t" $3}' | sort -n | awk -F '\t' '{printf "%s%s %s", (NR > 1 ? "|" : ""), $2, $1}')" "the rank follows the file, not the id"
}

test_board_flags_and_retargets_a_pr_whose_base_merged() { # P-11
  local p d out
  p="$(_bpeers)"; export YAY_REPO="$p/alpha"
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOT
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") case " \$* " in
      *" --head "*"--state merged"*) cat "$T_TMP/merged" 2>/dev/null ;;
      *" --head "*) cat "$T_TMP/open" 2>/dev/null ;;
      *) printf 'feat/p-1-coupons\t12\tpass\talice\topen\t-\tfeat/p-0-first\nfeat/p-0-first\t11\tpass\talice\tmerged\t-\tmain\n' ;;
    esac ;;
  "pr view") echo feat/p-0-first ;;
  "pr edit") echo "\$*" >> "$T_TMP/gh.edits" ;;
esac
EOT
  chmod +x "$d/gh"; PATH="$d:$PATH"
  out="$("$YAYH" board data --today=2026-11-30)"
  assert_eq "feat/p-0-first" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-1" { print $23 }')" "its base branch merged"
  assert_eq "-" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-2" { print $23 }')"
  assert_exit 1 "$YAYH" board retarget alpha 12
  assert_contains "$("$YAYH" board retarget alpha 12 2>&1)" "feat/p-0-first is not merged yet"
  assert_eq "" "$(cat "$T_TMP/gh.edits" 2>/dev/null)" "nothing changed"
  echo 11 > "$T_TMP/merged"; echo 13 > "$T_TMP/open"
  assert_exit 1 "$YAYH" board retarget alpha 12   # the branch has a new open PR: its base isn't merged
  rm -f "$T_TMP/open"
  assert_contains "$("$YAYH" board retarget alpha 12)" "retargeted	12	"
  assert_contains "$(cat "$T_TMP/gh.edits")" "pr edit 12 --base"
  assert_exit 1 "$YAYH" board retarget alpha "12;x"
}

test_board_shows_a_checkout_behind_origin_and_pulls_it() {
  local p a o out; p="$(_bpeers)"; a="$p/alpha"; o="$T_TMP/alpha-origin.git"; PATH="$(_gh_stub 0):$PATH"
  git -C "$a" add -A && git -C "$a" commit -q -m init --no-verify
  git init -q --bare "$o"; git -C "$a" remote add origin "$o"; git -C "$a" push -q origin main
  git clone -q -b main "$o" "$T_TMP/other"; git -C "$T_TMP/other" config user.email t@example.invalid; git -C "$T_TMP/other" config user.name t
  git -C "$T_TMP/other" commit -q --allow-empty -m "docs(roadmap): retarget" --no-verify; git -C "$T_TMP/other" push -q origin HEAD:main
  export YAY_REPO="$a"
  "$YAYH" board data --refresh >/dev/null 2>&1
  assert_eq "alpha	main	1" "$("$YAYH" board behind)"
  echo dirty >> "$a/docs/roadmap.md"
  assert_exit 1 "$YAYH" board pull alpha
  assert_contains "$("$YAYH" board pull alpha 2>&1)" "uncommitted changes"
  git -C "$a" checkout -q -- docs/roadmap.md
  assert_eq "pulled	alpha	main" "$("$YAYH" board pull alpha 2>/dev/null)"
  assert_eq "" "$("$YAYH" board behind)" "nothing behind after the pull"
  assert_eq "docs(roadmap): retarget" "$(git -C "$a" log -1 --format=%s)"
  git -C "$a" switch -q -c feat/x
  assert_contains "$("$YAYH" board pull alpha 2>&1)" "is not on main"
}

test_board_data_puts_an_item_built_in_a_worktree_in_review() {
  local p out d; p="$(_bpeers)"; export YAY_REPO="$p/alpha" YAY_BOARD_ME=me
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") printf 'feat/p-5-wrap\t31\tpass\tme\topen\tR-2\tmain\nfeat/p-1-coupons\t12\tpass\talice\tdraft\t-\tmain\n' ;;
esac
EOS
  chmod +x "$d/gh"
  out="$(PATH="$d:$PATH" "$YAYH" board data --today=2026-11-30)"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-2	')" "	R-2	in-review	S	Gift wrap	gh pr view 31	31	" "the checkout still says todo; its open PR says review"
  assert_contains "$(printf '%s\n' "$out" | grep '	R-1	')" "	R-1	continue	" "a plan still being built keeps its stage"
}
