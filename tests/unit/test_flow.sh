# start, check, pr open, plan done, debug clean

_frepo() { # bare fixture, harness merged into dev, on dev
  local d; d="$(fixture_repo bare merged)" || return 1
  printf '%s\n' "$d"
}

_cmds() { # <repo> <json object for commands>
  python3 -I - "$1/.yay/config.json" "$2" <<'PY'
import json, sys
p, cmds = sys.argv[1], json.loads(sys.argv[2])
c = json.load(open(p)); c["commands"] = cmds; json.dump(c, open(p, "w"), indent=2)
PY
}

test_start_plan_makes_worktree_carries_and_commits() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local r b p out wt
  r="$("$YAYH" roadmap add "Gift wrap" sprint=later size=S | grep -Eo 'R-[0-9]+' | head -1)"
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -q -m "docs(roadmap): add $r" --no-verify
  b="$("$YAYH" artifact new brainstorm "Gift wrap" from="$r")"
  p="$("$YAYH" artifact new plan "Gift wrap" from=BS-1 roadmap="$r")"
  "$YAYH" artifact new backlog "Which paper?" kind=decision from=P-1 default="plain" >/dev/null
  "$YAYH" artifact new backlog "Unrelated idea" >/dev/null
  out="$("$YAYH" start P-1)"; assert_eq 0 "$?"
  assert_contains "$out" "branch	feat/p-1-gift-wrap"
  assert_contains "$out" "from	dev"
  wt="$(printf '%s\n' "$out" | awk -F '\t' '$1 == "worktree" {print $2}')"
  assert_contains "$out" "carried	$p"
  assert_contains "$out" "carried	$b"
  assert_contains "$out" "carried	docs/backlog/which-paper.md"
  assert_not_contains "$out" "unrelated-idea"
  assert_file "$YAY_REPO/docs/backlog/unrelated-idea.md"
  assert_eq "in-progress" "$("$YAYH" fm get "$wt/$p" status)"
  assert_eq "feat/p-1-gift-wrap" "$("$YAYH" fm get "$wt/$p" branch)"
  assert_eq "in-progress" "$(YAY_REPO="$wt" "$YAYH" roadmap get "$r" status)"
  assert_contains "$out" "commit	"
  assert_eq "docs(plan): P-1 start gift wrap" "$(git -C "$wt" log -1 --format=%s)"
  assert_eq "" "$(git -C "$wt" status --porcelain -- docs)"
  # Again (a resumed session): same worktree, nothing new to commit.
  out="$("$YAYH" start P-1)"
  assert_contains "$out" "worktree	$wt"
  assert_not_contains "$out" "commit	"
}

test_start_bug_and_hotfix_and_no_worktree() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local g out
  g="$("$YAYH" artifact new bug "Coupon vanishes" severity=high found_in=1.0.0)"
  assert_eq "1.0.0" "$("$YAYH" fm get "$YAY_REPO/$g" found_in)"
  out="$("$YAYH" start B-1 --hotfix)"
  assert_contains "$out" "branch	hotfix/b-1-coupon-vanishes"
  assert_contains "$out" "from	$("$YAYH" git last-tag)"
  assert_contains "$("$YAYH" start B-1 --hotfix=v1.0.0 2>&1)" "from	v1.0.0"   # reuses the branch; reports the ref asked
  assert_not_contains "$out" "commit	"                    # a bug's report is committed with the fix
  assert_fails "$YAYH" start P-9
  "$YAYH" artifact new plan "Small thing" >/dev/null
  assert_fails "$YAYH" start P-1 --hotfix
  out="$("$YAYH" start P-1 --no-worktree --no-commit)"
  assert_contains "$out" "worktree	$YAY_REPO"
  assert_eq "feat/p-1-small-thing" "$(git -C "$YAY_REPO" branch --show-current)"
  assert_not_contains "$out" "commit	"
}

test_check_runs_each_configured_check() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local out log
  _cmds "$YAY_REPO" '{"lint": "true", "build": "echo built {edition}", "test": "echo boom; false"}'
  out="$("$YAYH" check)"; assert_eq 1 "$?"
  assert_contains "$out" "lint	passed	true"                 # names the command it ran
  assert_contains "$out" "typecheck	skipped	not configured"
  assert_contains "$out" "build free	passed"
  assert_contains "$out" "tests	failed	"
  log="$(printf '%s\n' "$out" | awk -F '\t' '$1 == "tests" {print $3}')"
  assert_contains "$(cat "$log")" "boom"
  assert_contains "$out" "debug markers	passed"
  _cmds "$YAY_REPO" '{"lint": "true", "test": "echo ok"}'
  assert_contains "$("$YAYH" check)" "tests	passed	echo ok"
  out="$("$YAYH" check --quick)"; assert_eq 0 "$?"
  assert_not_contains "$out" "tests"
  printf '<?php error_log( "x" ); // yay:debug\n' > "$YAY_REPO/x.php"
  assert_contains "$("$YAYH" check --quick)" "debug markers	failed"
}

test_plan_done_sets_built_on_last_plan() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local r p q out
  r="$("$YAYH" roadmap add "Gift wrap" sprint=later size=S | grep -Eo 'R-[0-9]+' | head -1)"
  p="$("$YAYH" artifact new plan "Wrap part one" roadmap="$r")"
  q="$("$YAYH" artifact new plan "Wrap part two" roadmap="$r")"
  git -C "$YAY_REPO" switch -q -c feat/p-1-wrap
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -q -m "docs(plan): P-1 start wrap" --no-verify
  out="$("$YAYH" plan done P-1)"
  assert_contains "$out" "set	$p	status done"
  assert_contains "$out" "open	$r	still has P-2"
  assert_eq "docs(plan): P-1 complete" "$(git -C "$YAY_REPO" log -1 --format=%s)"
  out="$("$YAYH" plan done P-2 --no-commit)"
  assert_contains "$out" "set	$r	built $(date +%Y-%m-%d)"
  assert_eq "$(date +%Y-%m-%d)" "$("$YAYH" roadmap get "$r" built)"
  assert_not_contains "$(git -C "$YAY_REPO" log -1 --format=%s)" "P-2"
}

test_debug_clean_and_pr_open_without_remote() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local body out
  assert_ok "$YAYH" debug clean
  "$YAYH" artifact new bug "Something" >/dev/null                   # docs/ may change
  assert_ok "$YAYH" debug clean
  echo "// tweak" >> "$YAY_REPO/fixture-plugin.php"
  out="$("$YAYH" debug clean)"; assert_eq 1 "$?"
  assert_contains "$out" "changed	fixture-plugin.php"
  git -C "$YAY_REPO" checkout -q -- fixture-plugin.php
  body="$(mktemp "${TMPDIR:-/tmp}/body.XXXXXX")"; echo body > "$body"
  assert_fails "$YAYH" pr open B-1 --title="fix: x" --body-file="$body"   # on the base branch
  git -C "$YAY_REPO" switch -q -c fix/b-1-something
  git -C "$YAY_REPO" remote remove origin 2>/dev/null || true
  out="$("$YAYH" pr open B-1 --title="fix(core): B-1 something" --body-file="$body")"; assert_eq 0 "$?"
  assert_contains "$out" "skipped	no origin remote"
  assert_contains "$out" "command	git push -u origin fix/b-1-something"
  assert_contains "$out" "gh pr create --base dev --head fix/b-1-something"
  out="$("$YAYH" pr open - --title="chore: tiny" --body-file="$body")"; assert_eq 0 "$?"   # no artifact
  assert_contains "$out" "skipped	no origin remote"
  rm -f "$body"
}

test_pr_open_names_the_roadmap_item_in_a_hidden_line() {
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local r out d body
  r="$("$YAYH" roadmap add "Gift wrap" sprint=later size=S | grep -Eo 'R-[0-9]+' | head -1)"
  "$YAYH" artifact new plan "Gift wrap" roadmap="$r" >/dev/null
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -q -m "docs: plan" --no-verify
  git -C "$YAY_REPO" switch -q -c feat/p-1-gift-wrap
  git init -q --bare "$T_TMP/origin.git"; git -C "$YAY_REPO" remote remove origin 2>/dev/null; git -C "$YAY_REPO" remote add origin "$T_TMP/origin.git"
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr create") for a in "\$@"; do [ "\$prev" = --body-file ] && cat "\$a" > "$T_TMP/pr-body"; prev="\$a"; done; echo https://github.com/o/r/pull/7 ;;
esac
EOS
  chmod +x "$d/gh"
  body="$T_TMP/body.md"; printf '## What and why\nWraps gifts.\n' > "$body"
  out="$(PATH="$d:$PATH" "$YAYH" pr open P-1 --title="feat: P-1 gift wrap" --body-file="$body")"; assert_eq 0 "$?"
  assert_contains "$out" "pr	7	"
  assert_contains "$(cat "$T_TMP/pr-body")" "Wraps gifts."
  assert_contains "$(cat "$T_TMP/pr-body")" "<!-- yay: $r P-1 -->"
  assert_eq "## What and why" "$(sed -n 1p "$body")" "the body file itself is left as it was"
  assert_not_contains "$(cat "$body")" "yay:"
}

test_pr_open_and_plan_done_for_another_plugins_item() {
  # P-12
  local p h c out d body
  p="$(mktemp -d "$T_TMP/peers.XXXXXX")"; h="$p/home"; c="$p/code"
  for r in "$h" "$c"; do
    mkdir -p "$r/.yay" "$r/docs/plans"; git -C "$r" init -q -b main
    git -C "$r" config user.email t@example.invalid; git -C "$r" config user.name t; git -C "$r" config commit.gpgsign false
    printf '{ "plugin": { "slug": "%s", "name": "%s" }, "editions": ["free"] }\n' "$(basename "$r")" "$(basename "$r")" > "$r/.yay/config.json"
  done
  printf '### R-4 Gradient\n- status: in-progress\n- size: M\n- repo: code\n' > "$h/docs/roadmap.md"
  commit_all "$h"
  export YAY_REPO="$c"
  assert_fails "$YAYH" artifact new plan "Bad" roadmap=nowhere:R-4
  "$YAYH" artifact new plan "Gradient" roadmap=home:R-4 >/dev/null
  commit_all "$c"; git -C "$c" switch -q -c feat/p-1-gradient
  git init -q --bare "$T_TMP/origin.git"; git -C "$c" remote add origin "$T_TMP/origin.git"
  d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "pr create") for a in "\$@"; do [ "\$prev" = --body-file ] && cat "\$a" > "$T_TMP/pr-body"; prev="\$a"; done; echo https://github.com/o/r/pull/9 ;;
esac
EOS
  chmod +x "$d/gh"
  body="$T_TMP/body.md"; printf '## What and why\nGradient text.\n' > "$body"
  PATH="$d:$PATH" "$YAYH" pr open P-1 --title="feat: P-1 gradient" --body-file="$body" >/dev/null
  assert_contains "$(cat "$T_TMP/pr-body")" "<!-- yay: home:R-4 P-1 -->"
  out="$("$YAYH" plan done P-1 --no-commit)"
  assert_contains "$out" "set	R-4	built $(date +%Y-%m-%d)"
  assert_eq "$(date +%Y-%m-%d)" "$(YAY_REPO="$h" "$YAYH" roadmap get R-4 built)" "the item's own roadmap gets the date"
}

test_start_base_is_kept_for_pr_open() { # P-11
  export YAY_REPO; YAY_REPO="$(_frepo)"
  local out body p
  git -C "$YAY_REPO" branch feat/p-0-first
  p="$("$YAYH" artifact new plan "Second")"
  out="$("$YAYH" start P-1 --no-worktree --no-commit --base=feat/p-0-first)"; assert_eq 0 "$?"
  assert_contains "$out" "from	feat/p-0-first"
  assert_contains "$out" "set	$p	base feat/p-0-first"
  assert_eq "feat/p-0-first" "$("$YAYH" fm get "$YAY_REPO/$p" base)"
  git -C "$YAY_REPO" remote remove origin 2>/dev/null || true
  body="$T_TMP/body.md"; echo body > "$body"
  out="$("$YAYH" pr open P-1 --title="feat: P-1 second" --body-file="$body")"; assert_eq 0 "$?"
  assert_contains "$out" "gh pr create --base feat/p-0-first --head feat/p-1-second"
  out="$("$YAYH" pr open P-1 --title="feat: P-1 second" --body-file="$body" --base=dev)"
  assert_contains "$out" "gh pr create --base dev --head feat/p-1-second"
  git init -q --bare "$T_TMP/origin.git"; git -C "$YAY_REPO" remote add origin "$T_TMP/origin.git"
  out="$("$YAYH" pr open P-1 --title="feat: P-1 second" --body-file="$body" 2>&1)"
  assert_contains "$out" "feat/p-0-first is gone from origin: the PR targets dev" "its base merged and was deleted"
}

test_pr_comments_tells_bots_from_people() { # P-13
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  printf '[{"user":{"login":"linh","type":"User"},"created_at":"2026-12-04T10:00:00Z","body":"\\n\\nPlease rename this.\\nThanks"},{"user":{"login":"github-actions[bot]","type":"Bot"},"created_at":"2026-12-04T09:00:00Z","body":"Lint\\tfailed"}]' > "$d/issues.json"
  printf '[{"user":{"login":"coderabbit","type":"Bot"},"created_at":"2026-12-04T11:00:00Z","path":"inc/A.php","line":12,"body":"Escape this."}]' > "$d/pulls.json"
  printf '[{"user":{"login":"an","type":"User"},"submitted_at":"2026-12-04T12:00:00Z","state":"CHANGES_REQUESTED","body":""},{"user":{"login":"an","type":"User"},"submitted_at":"2026-12-04T12:30:00Z","state":"COMMENTED","body":""}]' > "$d/reviews.json"
  cat > "$d/gh" <<EOS
#!/usr/bin/env bash
[ "\$1" = api ] || exit 1
case "\$3" in */issues/*) f=issues ;; */pulls/*/comments) f=pulls ;; */reviews) f=reviews ;; esac
exec jq -r "\$5" "$d/\$f.json"
EOS
  chmod +x "$d/gh"
  local out; out="$(PATH="$d:$PATH" "$YAYH" pr comments 7 --repo="$T_TMP")"
  assert_eq "github-actions[bot]	bot	-	2026-12-04T09:00:00Z	Lint failed
linh	human	-	2026-12-04T10:00:00Z	Please rename this.
coderabbit	bot	inc/A.php:12	2026-12-04T11:00:00Z	Escape this.
an	human	review	2026-12-04T12:00:00Z	changes requested" "$out" "oldest first; an empty review that requests nothing is left out"
  assert_eq "coderabbit an" "$(PATH="$d:$PATH" "$YAYH" pr comments 7 --repo="$T_TMP" --since=2026-12-04T10:30:00Z | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
  assert_exit 1 "$YAYH" pr comments seven
}
