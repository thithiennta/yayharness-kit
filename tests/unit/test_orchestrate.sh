# orchestrate: the rule table in reference/orchestration.md and the state it reads (P-13)

. "$ROOT/tests/unit/test_run.sh"

test_every_rule_row_is_well_formed_and_the_first_match_wins() { # P-13
  local rows bad
  rows="$("$YAYH" session rules)"
  assert_eq 24 "$(printf '%s\n' "$rows" | grep -c .)" "the table's rows"
  bad="$(printf '%s\n' "$rows" | awk -F '\t' -v acts=" $(. "$ROOT/plugins/yay/lib/orchestrate.sh"; echo "$YAY_ORCH_ACTIONS") " '
    NF != 7 || index(acts, " " $5 " ") == 0 || ($6 != "auto" && $6 != "gate" && $6 != "advice") || ($6 == "gate") != ($5 ~ /^gate:/) { print }')"
  assert_eq "" "$bad" "a known action, a kind that matches it"
  # Each row's own values (the first of a list, * as anything) reach that row, or a row above it on purpose.
  printf '%s\n' "$rows" | while IFS="$(printf '\t')" read -r st pr se tr act kind why; do
    st="${st%%,*}"; pr="${pr%%,*}"; se="${se%%,*}"
    [ "$st" != "*" ] || st=zz; [ "$pr" != "*" ] || pr=zz; [ "$se" != "*" ] || se=free
    case "$tr" in "1+") tr=1 ;; *) tr=0 ;; esac
    got="$("$YAYH" session rule "$st" "$pr" "$se" "$tr" | cut -f1,2)"
    [ "$got" = "$act	$kind" ] || echo "$st $pr $se $tr: $got, row says $act $kind" >> "$T_TMP/unreached"
  done
  assert_eq "" "$(cat "$T_TMP/unreached" 2>/dev/null)" "every row is reachable"
}

test_the_gate_table_bs8_approved() { # P-13
  _r() { "$YAYH" session rule "$@" | cut -f1,2; }
  assert_eq "brainstorm	auto" "$(_r brainstorm - free 0)"
  assert_eq "gate:pick-direction	gate" "$(_r decide - free 0)"
  assert_eq "gate:accept-plan	gate" "$(_r accept - free 0)"
  assert_eq "build	auto" "$(_r continue - free 0)"
  assert_eq "follow-up	auto" "$(_r review checks-failing free 0)"
  assert_eq "follow-up	auto" "$(_r review bot-comments free 0)"
  assert_eq "gate:human-review	gate" "$(_r review human-review free 0)"
  assert_eq "rebase	auto" "$(_r review behind free 0)"
  assert_eq "gate:conflict	gate" "$(_r review conflict free 0)"
  assert_eq "gate:retarget	gate" "$(_r review base-merged free 0)"
  assert_eq "gate:merge	gate" "$(_r review ready free 0)"
  assert_eq "done	auto" "$(_r review merged idle 0)" "merged is done whatever its window does"
  assert_eq "wait	auto" "$(_r review ready running 0)" "a working session is never interrupted"
  assert_eq "gate:answer	gate" "$(_r plan - waiting 0)"
  assert_eq "retry	auto" "$(_r implement - stalled 0)"
  assert_eq "gate:failed-twice	gate" "$(_r implement - gone 1)"
  assert_eq "advise	advice" "$(_r implement - stuck 0)"
  assert_eq "gate:failed-twice	gate" "$(_r implement - stuck 1)"
  assert_eq "gate:answer	gate" "$(_r done none free 0)"
  assert_eq "done	auto" "$(_r done - free 0)"
  assert_eq "advise	advice" "$(_r someday - free 0)" "a state the table doesn't know"
}

_ostuck() { # a one-item run whose brainstorm step ended its turn without moving the item
  _rrepo; _rone
  "$YAYH" session run items --sprint=1 --yes >/dev/null
  "$YAYH" session run --tick >/dev/null; _rsess R-1 idle
}

test_the_advisor_is_asked_once_and_a_two_way_answer_is_applied() { # P-13
  local out; _ostuck
  out="$("$YAYH" session run --tick)"
  assert_contains "$out" "advising	alpha/R-1	opus"
  assert_eq "running	asking the advisor" "$(_rrow R-1)"
  assert_contains "$(cat "$T_TMP/tmux.log")" "new-window -d -t =yay-run -n advise-R-1"
  assert_contains "$(cat "$T_TMP/tmux.log")" "claude -p --model opus --effort high <"
  assert_contains "$(cat "$YAY_HOME/runs/alpha-R-1-advice.md")" "Do not ask anything"
  assert_contains "$(cat "$YAY_HOME/runs/alpha-R-1-advice.md")" "| review | ready | free | * | gate:merge | gate |" "it reads the rules"
  printf 'Sure.\naction: brainstorm\ndoor: two-way\nwhy: the turn ended early; one more go is cheap\nassumptions: nothing broke (high)\n' > "$YAY_HOME/runs/alpha-R-1-advice.out"
  assert_contains "$("$YAYH" session run --tick)" "started	alpha/R-1	$R	/yay:brainstorm --from=R-1" "two-way: applied"
  assert_eq "1" "$(awk -F '\t' '$2 == "R-1" { print $6 }' "$YAY_HOME/run.tsv")" "it counts as a try"
  _rsess R-1 idle; "$YAYH" session run --tick >/dev/null
  assert_contains "$(_rrow R-1)" "the same step failed twice" "never a second advice for the same state"
  assert_eq 1 "$(grep -c 'new-window.*advise-R-1' "$T_TMP/tmux.log")"
}

test_a_one_way_or_unusable_answer_becomes_a_gate() { # P-13
  _ostuck; "$YAYH" session run --tick >/dev/null
  printf 'action: done\ndoor: one-way\nwhy: the brainstorm is not needed, close the item\n' > "$YAY_HOME/runs/alpha-R-1-advice.out"
  "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	it ended its turn without moving the item and without asking · Recommended: done (advisor): the brainstorm is not needed, close the item" "$(_rrow R-1)"
  printf 'I think you should merge it.\n' > "$YAY_HOME/runs/alpha-R-1-advice.out"
  "$YAYH" session run --tick >/dev/null
  assert_eq "waiting	the advisor gave no usable answer: open its session and see" "$(_rrow R-1)"
  printf 'action: gate:merge\ndoor: two-way\nwhy: x\n' > "$YAY_HOME/runs/alpha-R-1-advice.out"
  "$YAYH" session run --tick >/dev/null
  assert_contains "$(_rrow R-1)" "Recommended: gate:merge (advisor)" "a gate is never applied for you"
}
