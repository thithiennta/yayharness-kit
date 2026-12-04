# shellcheck shell=bash
# The orchestrator's rules (reference/orchestration.md) and the state of an item they read.

YAY_ORCH_ACTIONS="brainstorm plan build follow-up rebase retry wait done advise gate:answer gate:pick-direction gate:accept-plan gate:human-review gate:conflict gate:retarget gate:merge gate:failed-twice"

_yay_orch_table() { printf '%s/reference/orchestration.md\n' "$YAY_KIT_ROOT"; }

# yay_orch_rules -> the table's rows: stage pr session tries action kind why (cells trimmed, commas without spaces).
yay_orch_rules() {
  awk '/<!-- rules -->/ { on = 1; next } /<!-- \/rules -->/ { on = 0 } on && /^\|/ && !/^\|[- |]+\|$/' "$(_yay_orch_table)" \
    | awk -F '|' -v OFS='\t' 'NR > 1 {
        for (i = 2; i < NF; i++) { gsub(/^[ \t]+|[ \t]+$/, "", $i); gsub(/, +/, ",", $i); gsub(/`/, "", $i) }
        print $2, $3, $4, $5, $6, $7, $8 }'
}

# yay_orch_rule <stage> <pr> <session> <tries> -> "action kind why" from the first row that matches.
yay_orch_rule() {
  yay_orch_rules | awk -F '\t' -v OFS='\t' -v st="$1" -v pr="$2" -v se="$3" -v tr="${4:-0}" '
    function has(cell, v) { return cell == "*" || index("," cell ",", "," v ",") > 0 }
    function tries(cell) { return cell == "*" || (cell == "0" && tr == 0) || (cell == "1+" && tr >= 1) }
    has($1, st) && has($2, pr) && has($3, se) && tries($4) { print $5, $6, $7; f = 1; exit }
    END { if (!f) print "advise", "advice", "no rule for this state" }'
}
