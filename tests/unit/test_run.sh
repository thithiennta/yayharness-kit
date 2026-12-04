# run: a sprint's items one at a time, each in its own board session, waiting for you when one asks

. "$ROOT/tests/unit/test_session.sh"

_rrepo() { # -> a harnessed plugin "alpha" with Sprint 1 items at every stage; sets YAY_REPO, R (its real path)
  local p a; p="$(mktemp -d "$T_TMP/plugins.XXXXXX")"; a="$p/alpha"
  mkdir -p "$a/.yay" "$a/docs/plans" "$a/docs/brainstorms"; git -C "$a" init -q -b main
  git -C "$a" config user.email t@example.invalid; git -C "$a" config user.name t; git -C "$a" config commit.gpgsign false
  printf '{ "plugin": { "slug": "alpha", "name": "alpha" } }\n' > "$a/.yay/config.json"
  cat > "$a/docs/roadmap.md" <<'EOT'
## Sprint 1 (2026-11-24 → 2026-12-07)

### R-1 One
- status: todo
- size: S

### R-2 Two
- status: todo
- size: S
- depends: R-3

### R-3 Three
- status: todo
- size: S

### R-4 Four
- status: todo
- size: S

### R-5 Five
- status: in-progress
- size: S

### R-6 Six
- status: shipped:1.0.0
- size: S

### R-7 Seven
- status: todo
- size: S

### R-8 Eight
- status: todo
- size: S

### R-9 Nine
- status: todo
- size: S

## Later

### R-10 Ten
- status: todo
- size: S
EOT
  _rbs 1 R-2 open "$a"; _rbs 2 R-3 decided "$a"; _rplan 1 R-4 ready "$a"; _rplan 2 R-5 in-progress "$a"
  commit_all "$a"
  export YAY_REPO="$a"; R="$(cd "$a" && pwd -P)"
  PATH="$(_tmux_stub):$(_rgh):$PATH"; unset TMUX
}
_rbs() { printf -- '---\nid: BS-%s\ntitle: b\nstatus: %s\nfrom: %s\n---\n' "$1" "$3" "$2" > "${4:-$YAY_REPO}/docs/brainstorms/bs-$1.md"; }
_rplan() { printf -- '---\nid: P-%s\ntitle: p\nstatus: %s\nroadmap: %s\n---\n## Tasks\n- [ ] T1 a\n' "$1" "$3" "$2" > "${4:-$YAY_REPO}/docs/plans/p-$1.md"; }
_rgh() { # -> dir with a gh whose `pr list` prints $T_TMP/prs (branch number ci author state items)
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  printf '#!/usr/bin/env bash\ncase "$1 $2" in "pr list") cat "%s/prs" 2>/dev/null ;; esac\nexit 0\n' "$T_TMP" > "$d/gh"
  chmod +x "$d/gh"; printf '%s\n' "$d"
}
_rsess() { # <id> <state> [note]: the item's tracked Claude session
  mkdir -p "$YAY_HOME/sessions"
  printf 's\t%s\talpha\tmain\t%s\t%s\t%%1\t%s\t%s\t%s\n' "$R" "$R" "$1" "$2" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${3:--}" > "$YAY_HOME/sessions/$1.tsv"
}
_rrow() { awk -F '\t' -v i="$1" '$1 == "item" && $2 == i { print $3 "\t" $4 }' "$YAY_HOME/run.tsv"; }

test_run_lists_each_modes_items_in_depends_order_with_skips() { # P-11
  local out o c; _rrepo; export YAY_BOARD_ME=me
  o="$T_TMP/origin.git"; git init -q --bare "$o"; git -C "$YAY_REPO" remote add origin "$o"
  c="$(git -C "$YAY_REPO" commit-tree "$(git -C "$YAY_REPO" hash-object -t tree -w /dev/null)" -m claim)"
  git -C "$YAY_REPO" push -q origin "$c:refs/heads/yay/claim/R-7/bob" "$c:refs/heads/yay/claim/R-1/me"
  printf 'feat/r-8\t21\t-\tbob\topen\tR-8\nfeat/r-1\t22\t-\tme\tdraft\tR-1\n' > "$T_TMP/prs"
  printf 'yay-alpha-R-9\talpha/R-9\n' > "$T_TMP/tmux.windows"
  out="$("$YAYH" session run brainstorm --sprint=1)"; assert_eq 0 "$?"
  assert_eq "item	R-1	brainstorm	One
skip	R-7	claimed by @bob
skip	R-8	@bob has PR #21 open on it
skip	R-9	its session is open here: yayh session stop R-9" "$out" "your own claim and PR don't skip an item"
  assert_eq "item	R-3	plan	Three
item	R-2	decide	Two
chain	R-2	R-3" "$("$YAYH" session run plan --sprint=1)" "depends order"
  assert_eq "item	R-4	implement	Four
item	R-5	continue	Five" "$("$YAYH" session run build --sprint=1)"
  assert_eq "R-1 R-3 R-2 R-4 R-5 R-7 R-8 R-9" "$("$YAYH" session run items --sprint=1 | awk '$1 != "chain" { printf "%s%s", (n++ ? " " : ""), $2 }')" "every item not done"
  assert_no_file "$YAY_HOME/run.tsv" "without --yes nothing starts"
  assert_not_contains "$(cat "$T_TMP/tmux.log" 2>/dev/null)" "yay-run"
  assert_exit 1 "$YAYH" session run build --sprint=later
  assert_contains "$("$YAYH" session run build --sprint=later 2>&1)" "nothing to build in sprint=later"
  assert_exit 1 "$YAYH" session run ship --sprint=1
  assert_exit 1 "$YAYH" session run items
}

test_run_tick_waits_on_the_session_and_moves_on_when_nothing_works() { # P-11
  local out; _rrepo
  out="$("$YAYH" session run brainstorm --sprint=1 --yes)"
  assert_contains "$out" "started	yay-run"
  assert_contains "$(sed -n 1p "$YAY_HOME/run.tsv")" "run	alpha	$R	brainstorm	sprint=1	"
  assert_contains "$(cat "$T_TMP/tmux.log")" "new-session -d -s yay-run -n run -e YAY_HOME=$YAY_HOME"
  assert_contains "$(cat "$T_TMP/tmux.log")" "/bin/yayh session run --loop"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$R	/yay:brainstorm --from=R-1"
  assert_eq "running	-" "$(_rrow R-1)"
  assert_eq "" "$("$YAYH" session run --tick)" "running: wait"
  assert_eq "running	-" "$(_rrow R-1)"
  _rsess R-1 waiting "Which way? A / B"; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	Which way? A / B" "$(_rrow R-1)" "the session's question"
  _rbs 3 R-1 decided; _rsess R-1 idle
  printf 'yay-beta-R-1\tbeta/R-1\n' >> "$T_TMP/tmux.windows"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-7	$R	/yay:brainstorm --from=R-7" "a session the run did not start does not hold it"
  assert_eq "done	-" "$(_rrow R-1)" "the brainstorm is decided"
  sed -i.bak '/beta/d' "$T_TMP/tmux.windows"
  _rsess R-7 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	it needs you: open its session and see" "$(_rrow R-7)"
  _rsess R-7 running; "$YAYH" session run --tick >/dev/null
  assert_eq "running	-" "$(_rrow R-7)" "you answered: it works again"
  sed -i.bak '/R-7/d' "$T_TMP/tmux.windows"; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	its session window is gone" "$(_rrow R-7)"
}

_rone() { # [roadmap items...]: the sprint holds only these items (default R-1 One, todo)
  { printf '## Sprint 1 (2026-11-24 → 2026-12-07)\n'; if [ $# -eq 0 ]; then printf '\n### R-1 One\n- status: todo\n'; else printf '%b' "$@"; fi; } > "$YAY_REPO/docs/roadmap.md"
  rm -f "$YAY_REPO"/docs/plans/* "$YAY_REPO"/docs/brainstorms/*
}
_rghpr() { # -> dir with a gh for review states: pr view N reads $T_TMP/pr-N.json, api reads $T_TMP/api-{issues,pulls,reviews}.json
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr list") cat "$T_TMP/prs" 2>/dev/null; exit 0 ;;
  "pr view") n="\$3"; while [ \$# -gt 0 ]; do [ "\$1" = --jq ] && exec jq -r "\$2" "$T_TMP/pr-\$n.json"; shift; done ;;
  api*) case "\$3" in */issues/*) f=issues ;; */pulls/*/comments) f=pulls ;; *) f=reviews ;; esac
        [ -f "$T_TMP/api-\$f.json" ] || { echo '[]' > "$T_TMP/api-\$f.json"; }; exec jq -r "\$5" "$T_TMP/api-\$f.json" ;;
esac
exit 0
EOS
  chmod +x "$d/gh"; printf '%s\n' "$d"
}
_rpr() { # <state> <ci conclusion|-> <review> <merge state>: PR #30's state, read fresh
  local c=""; [ "$2" = - ] || c="{\"conclusion\":\"$2\"}"
  printf '{"state":"%s","statusCheckRollup":[%s],"reviewDecision":"%s","baseRefName":"main","mergeStateStatus":"%s","commits":[{"committedDate":"2026-12-04T10:00:00Z"}],"author":{"login":"me"}}' "$1" "$c" "$3" "$4" > "$T_TMP/pr-30.json"
  rm -rf "$YAY_HOME/cache/orch" "$YAY_HOME/cache/pr"
}

test_run_items_takes_each_item_through_every_step() { # P-11, P-13
  local out; _rrepo; _rone; export YAY_BOARD_ME=me
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$R	/yay:brainstorm --from=R-1"
  _rbs 3 R-1 open; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	pick a direction in its brainstorm" "$(_rrow R-1)" "an open brainstorm is never planned for you"
  _rbs 3 R-1 decided
  out="$("$YAYH" session run --tick)"
  assert_contains "$out" "stopped	alpha/R-1" "the finished step's window closes"
  assert_contains "$out" "started	alpha/R-1	$R	/yay:plan --from=BS-3" "the same item's next step"
  _rplan 3 R-1 ready; _rsess R-1 idle
  assert_not_contains "$("$YAYH" session run --tick)" "/yay:implement P-3" "P-12: a ready plan isn't accepted"
  assert_eq "waiting	accept P-3: yayh plan accept P-3" "$(_rrow R-1)"
  "$YAYH" fm set "$YAY_REPO/docs/plans/p-3.md" accepted "2026-12-04 me"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$R	/yay:implement P-3"
  assert_eq "running	-" "$(_rrow R-1)"
  _rplan 3 R-1 done; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	no PR open for it yet: open its session and see" "$(_rrow R-1)" "built means its PR is open"
  "$YAYH" fm set "$YAY_REPO/docs/plans/p-3.md" pr 30
  printf 'feat/p-3-p\t30\tpass\tme\topen\tR-1\n' > "$T_TMP/prs"
  PATH="$(_rghpr):$PATH"; _rpr OPEN SUCCESS APPROVED CLEAN
  "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	ready to merge: merging is yours (PR #30)" "$(_rrow R-1)" "the run goes on to the merge, and leaves it to you"
  _rpr MERGED - APPROVED CLEAN; : > "$T_TMP/prs"
  "$YAYH" session run --tick >/dev/null
  assert_eq "done	-" "$(_rrow R-1)" "merged from the gate: done, not 'no PR open'"
}

test_run_follows_up_a_pr_and_stops_at_a_person() { # P-13
  local out; _rrepo; _rone; PATH="$(_rghpr):$PATH"; export YAY_BOARD_ME=me
  _rplan 3 R-1 done; "$YAYH" fm set "$YAY_REPO/docs/plans/p-3.md" pr 30
  _rpr OPEN FAILURE "" BLOCKED
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$R	/yay:implement P-3 --pr" "failing checks: a follow-up"
  assert_eq "follow-up" "$(awk -F '\t' '$2 == "R-1" { print $7 }' "$YAY_HOME/run.tsv")"
  _rsess R-1 running; _rpr OPEN FAILURE "" BLOCKED; "$YAYH" session run --tick >/dev/null
  assert_eq "running	-" "$(_rrow R-1)" "a working session is left alone"
  _rpr OPEN SUCCESS "" CLEAN
  printf '[{"user":{"login":"linh","type":"User"},"created_at":"2026-12-04T11:00:00Z","body":"Rename it?"}]' > "$T_TMP/api-issues.json"
  _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	a reviewer is a person: reply or let it fix (PR #30)" "$(_rrow R-1)" "a person's comment since the last push is yours"
  printf '[{"user":{"login":"lint[bot]","type":"Bot"},"created_at":"2026-12-04T11:00:00Z","body":"Trailing space"}]' > "$T_TMP/api-issues.json"
  _rpr OPEN SUCCESS "" CLEAN
  assert_contains "$("$YAYH" session run --tick)" "/yay:implement P-3 --pr" "a bot's comment: a follow-up"
  echo '[]' > "$T_TMP/api-issues.json"; _rpr OPEN SUCCESS "" BEHIND; _rsess R-1 idle
  assert_contains "$("$YAYH" session run --tick)" "/yay:implement P-3 --pr" "behind with no conflict: a rebase"
  assert_eq "rebase" "$(awk -F '\t' '$2 == "R-1" { print $7 }' "$YAY_HOME/run.tsv")"
  _rpr OPEN SUCCESS "" DIRTY; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	its PR conflicts with the base (PR #30)" "$(_rrow R-1)"
  sed -i.bak 's/"login":"me"/"login":"bob"/' "$T_TMP/pr-30.json"; rm -rf "$YAY_HOME/cache/orch"
  _rpr OPEN FAILURE "" BLOCKED; sed -i.bak 's/"login":"me"/"login":"bob"/' "$T_TMP/pr-30.json"; _rsess R-1 idle
  assert_not_contains "$("$YAYH" session run --tick)" "started" "never a follow-up on a teammate's branch"
  assert_eq "skipped	PR #30 is @bob's" "$(_rrow R-1)"
}

test_run_follow_ups_stop_when_the_same_failure_comes_back() { # P-13
  _rrepo; _rone; PATH="$(_rghpr):$PATH"; export YAY_BOARD_ME=me
  _rplan 3 R-1 done; "$YAYH" fm set "$YAY_REPO/docs/plans/p-3.md" pr 30
  _rpr OPEN FAILURE "" BLOCKED
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  "$YAYH" session run --tick >/dev/null
  _rpr OPEN - "" UNKNOWN; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "running	its checks are running" "$(_rrow R-1)" "pushed: checks run (not a person's review)"
  _rpr OPEN FAILURE "" BLOCKED; "$YAYH" session run --tick >/dev/null
  assert_eq "running	asking the advisor" "$(_rrow R-1)" "the same failure: the follow-up didn't fix it"
  printf 'action: follow-up\ndoor: two-way\nwhy: try once more\n' > "$YAY_HOME/runs/alpha-R-1-advice.out"
  assert_contains "$("$YAYH" session run --tick)" "/yay:implement P-3 --pr"
  _rpr OPEN - "" UNKNOWN; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  _rpr OPEN FAILURE "" BLOCKED; "$YAYH" session run --tick >/dev/null
  assert_contains "$(_rrow R-1)" "the same step failed twice" "never an endless follow-up loop"
}

test_run_leaves_a_session_you_opened_alone() { # P-13
  _rrepo; _rone
  printf 'yay-alpha-R-1\talpha/R-1\n' > "$T_TMP/tmux.windows"
  assert_eq "item	R-1	brainstorm	One" "$("$YAYH" session run items --sprint=1)" "an items run takes an item whose session is open"
  assert_exit 1 "$YAYH" session run brainstorm --sprint=1
  assert_contains "$("$YAYH" session run brainstorm --sprint=1 2>&1)" "every item is skipped above"
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  assert_not_contains "$("$YAYH" session run --tick)" "started"
  assert_eq "waiting	a session you opened is idle: finish or close it" "$(_rrow R-1)" "a window no hook reported on is yours"
  "$YAYH" session run --stop >/dev/null; rm -f "$YAY_HOME/run.tsv" "$T_TMP/tmux.windows"
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  printf 'yay-alpha-R-1\talpha/R-1\n' >> "$T_TMP/tmux.windows"; _rsess R-1 idle
  assert_not_contains "$("$YAYH" session run --tick)" "started"
  assert_eq "waiting	a session you opened is idle: finish or close it" "$(_rrow R-1)"
}

test_run_follows_the_kind_the_table_gives() { # P-13
  local k; k="$T_TMP/kit"; cp -R "$ROOT/plugins/yay" "$k"
  sed -i.bak 's/^| brainstorm | \* | free | \* | brainstorm | auto |/| brainstorm | * | free | * | brainstorm | gate |/' "$k/reference/orchestration.md"
  _rrepo; _rone
  "$k/bin/yayh" session run items --sprint=1 --yes >/dev/null
  assert_not_contains "$("$k/bin/yayh" session run --tick)" "started" "a row turned into a gate starts nothing"
  assert_eq "waiting	choosing the skill is a two-way door · Recommended: brainstorm" "$(_rrow R-1)"
}

test_run_items_run_side_by_side_within_the_slots() { # P-13
  local out; _rrepo; export YAY_MAX_SESSIONS=2
  _rone '\n### R-1 One\n- status: todo\n' '\n### R-2 Two\n- status: todo\n' '\n### R-3 Three\n- status: todo\n' \
    '\n### R-4 Four\n- status: todo\n- depends: R-1\n' '\n### R-5 Five\n- status: todo\n' '\n### R-7 Seven\n- status: todo\n'
  printf -- '---\nid: P-4\ntitle: p\nstatus: ready\nroadmap: R-4\naccepted: 2026-12-04 me\n---\n## Tasks\n- [ ] T1 a in `inc/a.php`\n' > "$YAY_REPO/docs/plans/p-4.md"
  printf -- '---\nid: P-5\ntitle: p\nstatus: ready\nroadmap: R-5\naccepted: 2026-12-04 me\n---\n## Tasks\n- [ ] T1 a in `inc/a.php`\n' > "$YAY_REPO/docs/plans/p-5.md"
  printf -- '---\nid: P-7\ntitle: p\nstatus: ready\nroadmap: R-7\naccepted: 2026-12-04 me\n---\n## Tasks\n- [ ] T1 a in `inc/a.php`\n' > "$YAY_REPO/docs/plans/p-7.md"
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  out="$("$YAYH" session run --tick)"
  assert_eq "alpha/R-5 alpha/R-1" "$(printf '%s\n' "$out" | awk '$1 == "started" { printf "%s%s", (n++ ? " " : ""), $2 }')" "builds first, then roadmap order; two slots"
  assert_eq "todo	needs R-1 first" "$(_rrow R-4)" "a dependency not built yet"
  assert_eq "todo	shares inc/a.php with R-5" "$(_rrow R-7)" "the same file: one at a time"
  assert_eq "todo	waiting for a free slot" "$(_rrow R-2)"
  _rsess R-1 waiting "Which way?"; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	Which way?" "$(_rrow R-1)"
  assert_eq "running	-" "$(_rrow R-2)" "a session waiting for you frees its slot"
  assert_eq "todo	waiting for a free slot" "$(_rrow R-3)"
  assert_eq 9 "$(awk -F '\t' '$2 == "R-2" { print NF }' "$YAY_HOME/run.tsv")" "rows grow tries, step, stamp and artifact"
  assert_eq "skipped	R-1" "$("$YAYH" session run --skip=R-1)" "any waiting item can be skipped"
  assert_contains "$("$YAYH" session run --skip=R-2 2>&1)" "R-2 isn't waiting for you"
}

test_run_retries_a_stalled_step_once_then_stops_with_its_pane() { # P-13
  local out; _rrepo; _rone
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  "$YAYH" session run --tick >/dev/null
  _rsess R-1 stalled
  out="$("$YAYH" session run --tick)"
  assert_contains "$out" "started	alpha/R-1	$R	/yay:brainstorm --from=R-1" "one fresh try"
  assert_eq "1" "$(awk -F '\t' '$2 == "R-1" { print $6 }' "$YAY_HOME/run.tsv")"
  printf 'line 1\nError: something broke\n' > "$T_TMP/pane"; _rsess R-1 stalled
  assert_not_contains "$("$YAYH" session run --tick)" "started" "its pane changed since the last tick: it still works"
  assert_eq "running	-" "$(_rrow R-1)"
  assert_not_contains "$("$YAYH" session run --tick)" "started" "the same pane: stalled, and never a third time"
  assert_eq "waiting	the same step failed twice: see $YAY_HOME/runs/alpha-R-1-brainstorm.txt" "$(_rrow R-1)"
  assert_contains "$(cat "$YAY_HOME/runs/alpha-R-1-brainstorm.txt")" "Error: something broke" "its pane is the evidence"
  _rbs 3 R-1 open; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	pick a direction in its brainstorm" "$(_rrow R-1)" "the item moved: the tries start over"
  assert_eq "0" "$(awk -F '\t' '$2 == "R-1" { print $6 }' "$YAY_HOME/run.tsv")"
}

test_run_journals_each_decision_once() { # P-13
  local log; _rrepo; _rone
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  "$YAYH" session run --tick >/dev/null; "$YAYH" session run --tick >/dev/null
  _rbs 3 R-1 open; _rsess R-1 idle; "$YAYH" session run --tick >/dev/null; "$YAYH" session run --tick >/dev/null
  log="$("$YAYH" session run --log)"
  assert_eq "R-1	brainstorm	-	free	brainstorm	auto	choosing the skill is a two-way door
R-1	decide	-	free	gate:pick-direction	gate	pick a direction in its brainstorm" "$(printf '%s\n' "$log" | cut -f2-)" "one line per decision, none for a tick that changed nothing"
  assert_eq "" "$("$YAYH" session run --log --id=R-9)"
  assert_eq 2 "$("$YAYH" session run --log --id=R-1 | grep -c .)"
  assert_contains "$("$YAYH" session run --status)" "last	R-1	" 
  assert_contains "$("$YAYH" session run --status | grep '^last')" "gate:pick-direction	pick a direction in its brainstorm"
}

test_run_stacks_an_item_on_its_dependencys_open_pr() { # P-11
  local out; _rrepo
  cat > "$YAY_REPO/docs/roadmap.md" <<'EOT'
## Sprint 1 (2026-11-24 → 2026-12-07)

### R-1 One
- status: in-progress

### R-2 Two
- status: todo
- depends: R-1

### R-3 Three
- status: todo
- depends: R-1

### R-4 Four
- status: todo
- depends: R-10

## Later

### R-10 Ten
- status: todo
EOT
  rm -f "$YAY_REPO"/docs/plans/* "$YAY_REPO"/docs/brainstorms/*
  _rplan 1 R-1 done; _rplan 2 R-2 ready; _rbs 1 R-3 decided
  "$YAYH" fm set "$YAY_REPO/docs/plans/p-2.md" accepted "2026-12-04 me"
  printf 'feat/p-1-one\t12\tpass\tme\topen\tR-1\n' > "$T_TMP/prs"
  git init -q --bare "$T_TMP/origin.git"; git -C "$YAY_REPO" remote add origin "$T_TMP/origin.git"
  git -C "$YAY_REPO" push -q origin HEAD:refs/heads/feat/p-1-one
  out="$("$YAYH" session run build --sprint=1 --yes)"
  assert_contains "$out" "item	R-2	implement	Two"
  assert_contains "$out" "chain	R-2	R-1" "the confirm shows the chain"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-2	$R	/yay:implement P-2 --base=feat/p-1-one"
  "$YAYH" session run --stop >/dev/null; : > "$T_TMP/tmux.windows"
  "$YAYH" session run plan --sprint=1 --yes >/dev/null
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-3	$R	/yay:plan --from=BS-1 (builds on R-1, PR #12: read its diff)"
  "$YAYH" session run --stop >/dev/null; : > "$T_TMP/tmux.windows"
  "$YAYH" session run brainstorm --sprint=1 --yes >/dev/null
  assert_contains "$("$YAYH" session run --tick 2>&1)" "started	alpha/R-4" "brainstorming doesn't wait for a dependency"
  "$YAYH" session run --stop >/dev/null; : > "$T_TMP/tmux.windows"; : > "$T_TMP/tmux.log"
  _rplan 2 R-2 done; _rplan 4 R-4 ready; "$YAYH" fm set "$YAY_REPO/docs/plans/p-4.md" accepted "2026-12-04 me"
  "$YAYH" session run build --sprint=1 --yes >/dev/null
  "$YAYH" session run --tick >/dev/null 2>&1
  assert_eq "waiting	needs R-10 first" "$(_rrow R-4)" "building waits for a dependency outside the run with no PR"
  assert_eq 0 "$(grep -c 'new-session -d -s yay-alpha-R-4' "$T_TMP/tmux.log")"
}

test_run_builds_an_item_whose_code_is_in_another_repo_there() { # P-12
  local c; _rrepo
  c="$(dirname "$YAY_REPO")/code"; mkdir -p "$c/.yay" "$c/docs/plans"; git -C "$c" init -q -b main
  git -C "$c" config user.email t@example.invalid; git -C "$c" config user.name t; git -C "$c" config commit.gpgsign false
  printf '{ "plugin": { "slug": "code", "name": "code" } }\n' > "$c/.yay/config.json"
  printf -- '---\nid: P-7\ntitle: p\nstatus: ready\nroadmap: alpha:R-1\naccepted: 2026-12-04 me\n---\n## Tasks\n- [ ] T1 a\n' > "$c/docs/plans/p-7.md"
  commit_all "$c"; c="$(cd "$c" && pwd -P)"
  cp "$YAY_REPO/docs/roadmap.md" "$T_TMP/roadmap.md"
  awk '{ print } /^### R-1 One$/ { print "- repo: code" }' "$T_TMP/roadmap.md" > "$YAY_REPO/docs/roadmap.md"
  "$YAYH" session run build --sprint=1 --yes >/dev/null
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$c	/yay:implement P-7" "built in the code repo"
  "$YAYH" fm set "$c/docs/plans/p-7.md" status done; _rsess R-1 idle
  printf 'feat/p-7-p\t31\tpass\tme\topen\t-\tmain\talpha:R-1\n' > "$T_TMP/prs"
  "$YAYH" session run --tick >/dev/null 2>&1
  assert_eq "done	-" "$(_rrow R-1)" "its PR is in the code repo, naming alpha:R-1"
}

test_run_gate_reads_the_plan_still_to_build() { # P-12
  _rrepo
  _rplan 6 R-1 done; _rplan 7 R-1 draft
  "$YAYH" fm set "$YAY_REPO/docs/plans/p-6.md" accepted "2026-12-04 me"
  "$YAYH" session run build --sprint=1 --yes >/dev/null
  assert_not_contains "$("$YAYH" session run --tick)" "/yay:implement P-7" "a split item's second plan isn't accepted"
  assert_eq "waiting	accept P-7: yayh plan accept P-7" "$(_rrow R-1)"
  rm "$YAY_REPO/docs/plans/p-7.md"
  git -C "$YAY_REPO" worktree add -q "$YAY_REPO/.claude/worktrees/p7" -b feat/p-7-p
  _rplan 7 R-1 ready "$YAY_REPO/.claude/worktrees/p7"
  "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	accept P-7: yayh plan accept P-7" "$(_rrow R-1)" "a plan only in its worktree isn't accepted either"
  assert_fails "$YAYH" plan accept P-7                          # this fixture plan has no Verify: the ready gate still holds
  assert_contains "$("$YAYH" plan accept P-7 2>&1)" "Verify"   # but it was found in the worktree
}

test_run_add_joins_another_sprint_to_the_run_going() {
  _rrepo; _rone '\n### R-1 One\n- status: todo\n\n## Sprint 2 (2026-12-08 → 2026-12-21)\n\n### R-2 Two\n- status: todo\n'
  assert_contains "$("$YAYH" session run add --sprint=2 2>&1)" "no run going"
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  assert_eq "item	R-2	brainstorm	Two" "$("$YAYH" session run add --sprint=2)" "a preview adds nothing"
  assert_eq "added	sprint=2" "$("$YAYH" session run add --sprint=2 --yes | awk "END { print }")"
  assert_eq "todo	-" "$(_rrow R-2)"
  assert_eq "sprint=1,2" "$(awk -F '\t' 'NR == 1 { print $5 }' "$YAY_HOME/run.tsv")"
  assert_contains "$("$YAYH" session run items --sprint=2 --yes 2>&1)" "nothing to items in sprint=2" "items already in the run aren't added twice"
  assert_contains "$("$YAYH" session run brainstorm --sprint=2 --yes 2>&1)" "a run is already going" "another mode doesn't join"
  assert_eq 1 "$(grep -c '^item	R-2	' "$YAY_HOME/run.tsv")"
}

test_run_is_one_per_machine_and_stop_skip_continue_work() { # P-11
  local out; _rrepo
  "$YAYH" session run brainstorm --sprint=1 --yes >/dev/null
  assert_exit 1 "$YAYH" session run plan --sprint=1 --yes
  assert_contains "$("$YAYH" session run plan --sprint=1 --yes 2>&1)" "a run is already going"
  assert_contains "$("$YAYH" session run --status)" "live	yes"
  "$YAYH" session run --tick >/dev/null; _rsess R-1 waiting "Pick one"; "$YAYH" session run --tick >/dev/null
  assert_exit 1 "$YAYH" session run --skip=R-7
  assert_eq "skipped	R-1" "$("$YAYH" session run --skip=R-1)"
  assert_eq "skipped	skipped by you" "$(_rrow R-1)"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-7" "the run moves on"
  assert_contains "$("$YAYH" session run --skip 2>&1)" "R-7 isn't waiting for you" "a running item is never skipped"
  assert_eq "stopped	yay-run" "$("$YAYH" session run --stop)"
  assert_eq "yay-alpha-R-1	alpha/R-1
yay-alpha-R-7	alpha/R-7" "$(cat "$T_TMP/tmux.windows")" "the item sessions stay"
  out="$("$YAYH" session run --status)"
  assert_contains "$out" "live	no"
  assert_contains "$("$YAYH" session run --continue)" "started	yay-run"
  out="$("$YAYH" session run --status)"
  assert_contains "$out" "live	yes"
  assert_contains "$out" "item	R-7	running"
}

test_run_keeps_its_plugins_queued_items_in_the_queue() { # P-11
  local p root broot; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"; root="$(cd "$p/alpha" && pwd -P)"; broot="$(cd "$p/beta" && pwd -P)"
  mkdir -p "$YAY_HOME"
  printf 'run\talpha\t%s\titems\tsprint=1\t2026-12-03T00:00:00Z\n' "$root" > "$YAY_HOME/run.tsv"
  printf 'yay-run\trun\n' > "$T_TMP/tmux.windows"
  printf 'alpha\t%s\tR-2\tx\nbeta\t%s\tR-1\tx\n' "$root" "$broot" > "$YAY_HOME/queue.tsv"
  local out; out="$("$YAYH" session drain)"
  assert_contains "$out" "started	beta/R-1"
  assert_not_contains "$out" "alpha/R-2" "the run's plugin waits for the run"
  assert_eq "alpha	$root	R-2	x" "$(cat "$YAY_HOME/queue.tsv")"
  : > "$T_TMP/tmux.windows"
  assert_contains "$("$YAYH" session drain)" "started	alpha/R-2" "no live run: it starts"
}

test_run_follows_a_session_it_did_not_start() { # P-11
  _rrepo
  "$YAYH" session run brainstorm --sprint=1 --yes >/dev/null
  printf 'yay-alpha-R-1\talpha/R-1\n' >> "$T_TMP/tmux.windows"; _rsess R-1 waiting "Pick one"
  assert_eq "" "$("$YAYH" session run --tick)" "its window stays"
  assert_eq 0 "$(grep -c 'new-session -d -s yay-alpha-R-1' "$T_TMP/tmux.log")"
  "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	Pick one" "$(_rrow R-1)"
}
