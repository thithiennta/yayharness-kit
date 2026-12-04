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

# _yay_orch_stage <repo> <id> -> "stage artifact": the rules' stage of an item (accept: its next plan has no
# person's acceptance), from its first unfinished queue row, else its first open PR (review), else done;
# "gone -" when it left the roadmap.
_yay_orch_stage() {
  local q row
  q="$(YAY_REPO="$1" yay_roadmap_queue "$2" 2>/dev/null)" || { printf 'gone\t-\n'; return; }
  [ -n "$q" ] || { printf 'gone\t-\n'; return; }
  row="$(printf '%s\n' "$q" | awk -F '\t' -v OFS='\t' '$2 != "done" && $2 != "review" && $2 != "dropped" { print $2, $3; exit }')"
  [ -n "$row" ] || row="$(printf '%s\n' "$q" | awk -F '\t' -v OFS='\t' '$2 == "review" { print $2, $3; exit }')"
  [ -n "$row" ] || row="$(printf '%s\n' "$q" | awk -F '\t' -v OFS='\t' '$2 == "done" { d = 1 } END { print (d ? "done" : "dropped"), "-" }')"
  if [ "${row%%	*}" = implement ] && [ -n "$(_yay_run_unaccepted "$1" "$2")" ]; then row="accept	${row#*	}"; fi
  printf '%s\n' "$row"
}

# _yay_orch_pr <dir> <n> -> the rules' PR state of PR #n in <dir> (reference/orchestration.md), and its author:
# "state author". Comments count only when newer than its last commit; yours (the PR's author) never do.
# Cached for a minute in $YAY_HOME/cache/orch/.
_yay_orch_pr() {
  local dir="$1" n="$2" c st more ms last author since cm
  c="$(yay_home)/cache/orch/$(_yay_board_key "$dir")-$n"
  if [ -f "$c" ] && [ "$(yay_file_age "$c")" -lt 60 ]; then cat "$c"; return 0; fi
  st="$(yay_pr_state "$dir" "$n")"
  case "$st" in
    merged|closed|unknown) printf '%s\t-\n' "$st"; return 0 ;;
    *" gone") printf 'base-merged\t-\n'; return 0 ;;
  esac
  more="$(cd "$dir" && gh pr view "$n" --json mergeStateStatus,commits,author --jq '[.mergeStateStatus, (.commits[-1].committedDate // ""), .author.login] | @tsv' 2>/dev/null)" || more=""
  IFS="$YAY_TAB" read -r ms last author <<EOT
$more
EOT
  since="${last:-1970-01-01T00:00:00Z}"
  cm="$(yay_pr_comments "$n" --since="$since" --repo="$dir" | awk -F '\t' -v a="${author:-}" '$1 != a { print $2 }' | sort -u | tr '\n' ' ')"
  case "$st|$ms|$cm" in
    *"|DIRTY|"*) st=conflict ;;
    "open fail "*) st=checks-failing ;;
    "open "*" changes "*|*"human"*|*"|BLOCKED|"*) st=human-review ;;
    *"bot"*) st=bot-comments ;;
    *"|BEHIND|"*) st=behind ;;
    "open pending "*|*"|UNKNOWN|"*|*"||"*) st=checks-pending ;;
    *) st=ready ;;
  esac
  mkdir -p "$(dirname "$c")"; printf '%s\t%s\n' "$st" "${author:--}" | tee "$c"
}

# _yay_orch_files <dir> <P-n> -> the files the plan's tasks name (backticked paths), one per line.
_yay_orch_files() {
  local f; f="$(YAY_REPO="$1" yay_plan_file "$2" 2>/dev/null)" || return 0
  awk '/^## /{ t = ($0 ~ /^## Tasks/) } t' "$f" | grep -oE '`[A-Za-z0-9_./-]+/[A-Za-z0-9_.-]+`' | tr -d '`' | sort -u
}
