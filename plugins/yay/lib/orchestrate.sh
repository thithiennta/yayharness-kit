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
# "state author". A person's comment counts until the PR's author answers after it; a bot's only when newer than
# the head commit.
# Cached for a minute in $YAY_HOME/cache/orch/.
_yay_orch_pr() {
  local dir="$1" n="$2" c st more ms head last="" author cm
  c="$(yay_home)/cache/orch/$(_yay_board_key "$dir")-$n"
  if [ -f "$c" ] && [ "$(yay_file_age "$c")" -lt 60 ]; then cat "$c"; return 0; fi
  st="$(yay_pr_state "$dir" "$n")"
  case "$st" in
    merged|closed|unknown) printf '%s\t-\n' "$st"; return 0 ;;
    *" gone") printf 'base-merged\t-\n'; return 0 ;;
  esac
  more="$(cd "$dir" && gh pr view "$n" --json mergeStateStatus,headRefOid,author --jq '[.mergeStateStatus, .headRefOid, .author.login] | @tsv' 2>/dev/null)" || more=""
  ms="${more%%	*}"; more="${more#*	}"; head="${more%%	*}"; author="${more#*	}"
  [ -z "$head" ] || last="$(cd "$dir" && gh api "repos/{owner}/{repo}/commits/$head" --jq '.commit.committer.date' 2>/dev/null || true)"
  cm="$(yay_pr_comments "$n" --repo="$dir" | awk -F '\t' -v a="${author:-}" -v since="${last:-1970-01-01T00:00:00Z}" '
    $1 == a { said = $4; next }
    $2 == "human" { heard = $4 }
    $2 == "bot" && $4 > since { bot = 1 }
    END { if (heard != "" && heard > said) printf "human "; if (bot) printf "bot" }')"
  case "$st|$ms|$cm" in
    *"|DIRTY|"*) st=conflict ;;
    "open fail "*) st=checks-failing ;;
    "open pending "*|*"|UNKNOWN|"*|*"||"*) st=checks-pending ;;
    "open "*" changes "*|*"human"*|*"|BLOCKED|"*) st=human-review ;;
    *"bot"*) st=bot-comments ;;
    *"|BEHIND|"*) st=behind ;;
    *) st=ready ;;
  esac
  mkdir -p "$(dirname "$c")"; printf '%s\t%s\n' "$st" "${author:--}" | tee "$c"
}

# _yay_orch_files <dir> <P-n> -> the files the plan's tasks name (backticked paths), one per line.
_yay_orch_files() {
  local f; f="$(YAY_REPO="$1" yay_plan_file "$2" 2>/dev/null)" || return 0
  awk '/^## /{ t = ($0 ~ /^## Tasks/) } t' "$f" | grep -oE '`[A-Za-z0-9_./-]+/[A-Za-z0-9_.-]+`' | tr -d '`' | sort -u
}

_yay_orch_advice_file() { printf '%s/runs/%s-%s-advice.%s\n' "$(yay_home)" "$1" "$2" "$3"; }

# yay_orch_advise <repo> <slug> <id> <stage> <art> <step> <why>: asks the one-shot advisor about the item in tmux
# window advise-<id> of the run (claude -p on models.steps.advise, deep). It never asks anything back; its answer
# lands in $YAY_HOME/runs/<slug>-<id>-advice.out.
yay_orch_advise() {
  local repo="$1" slug="$2" id="$3" prompt out m model effort pane path
  prompt="$(_yay_orch_advice_file "$slug" "$id" md)"; out="$(_yay_orch_advice_file "$slug" "$id" out)"
  mkdir -p "$(dirname "$prompt")"; rm -f "$out" "$out.tmp"
  tmux kill-window -t "=$YAY_RUN_SESSION:=advise-$id" 2>/dev/null || true
  pane="$(tmux capture-pane -p -t "$(_yay_session_of "$slug/$id" 2>/dev/null):=$slug/$id" -S -40 2>/dev/null | tail -40 || true)"
  path="$(YAY_REPO="$(YAY_REPO="$repo" yay_roadmap_code_repo "$id" 2>/dev/null || echo "$repo")" yay_artifact_resolve "$5" 2>/dev/null || echo -)"
  { printf 'You advise the orchestrator of a yay sprint run. Decide its next action for one item. Do not ask anything: answer from what is here, and read the files named if you need to.\n\n'
    printf 'Plugin: %s (%s)\nItem: %s\nStage: %s\nWorking on: %s (%s)\nLast step: %s\nWhy you are asked: %s\n\n' "$slug" "$repo" "$id" "$4" "$5" "$path" "$6" "$7"
    printf 'The last lines of its session:\n```\n%s\n```\n\n' "${pane:-(nothing: its window is gone)}"
    printf 'The rules (a gate is a person'"'"'s call; never pick an action that merges, releases, retargets or replies to a person):\n'
    awk '/<!-- rules -->/ { on = 1; next } /<!-- \/rules -->/ { on = 0 } on' "$(_yay_orch_table)"
    printf '\nAnswer with exactly these lines and nothing else:\naction: <one of: %s>\ndoor: <two-way if it is cheap to undo, one-way if not>\nwhy: <one sentence>\nassumptions: <each with (high), (medium) or (low)>\n' "$YAY_ORCH_ACTIONS"
  } > "$prompt"
  m="$(YAY_REPO="$repo" yay_model_resolve advise 2>/dev/null || echo '{"model":"opus","effort":"high"}')"
  model="$(printf '%s' "$m" | sed -n 's/.*"model":"\([^"]*\)".*/\1/p')"; effort="$(printf '%s' "$m" | sed -n 's/.*"effort":"\([^"]*\)".*/\1/p')"
  tmux new-window -d -t "=$YAY_RUN_SESSION" -n "advise-$id" -c "$repo" \
    "$YAY_SESSION_ENV claude -p ${model:+--model $model }${effort:+--effort $effort }< $(printf '%q' "$prompt") > $(printf '%q' "$out.tmp") 2>&1; mv $(printf '%q' "$out.tmp") $(printf '%q' "$out")"
  printf 'advising\t%s/%s\t%s\n' "$slug" "$id" "${model:-opus}"
}

# yay_orch_advice <slug> <id> -> "action door why" from the advisor's answer, "asking" while it works, or
# "none" when it gave no usable answer.
yay_orch_advice() {
  local out; out="$(_yay_orch_advice_file "$1" "$2" out)"
  if [ ! -f "$out" ]; then
    if tmux list-windows -t "=$YAY_RUN_SESSION" -F '#{window_name}' 2>/dev/null | awk -v w="advise-$2" '$0 == w { f = 1 } END { exit !f }'; then echo asking; else echo none; fi
    return 0
  fi
  awk -v acts=" $YAY_ORCH_ACTIONS " '
    { l = $0; sub(/^[ *`-]+/, "", l) }
    tolower(l) ~ /^action:/ { a = l; sub(/^[^:]*:[ `]*/, "", a); sub(/[` ]+$/, "", a) }
    tolower(l) ~ /^door:/   { d = tolower(l); sub(/^[^:]*:[ `]*/, "", d); sub(/[^a-z-].*$/, "", d) }
    tolower(l) ~ /^why:/    { w = l; sub(/^[^:]*:[ ]*/, "", w) }
    END { if (index(acts, " " a " ") && (d == "one-way" || d == "two-way")) printf "%s\t%s\t%s\n", a, d, w; else print "none" }' "$out"
}
