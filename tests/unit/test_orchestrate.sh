# orchestrate: the rule table in reference/orchestration.md and the state it reads (P-13)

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
