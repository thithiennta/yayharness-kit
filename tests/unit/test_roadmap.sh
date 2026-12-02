# roadmap: parse/list/get/set/add/move, sprint calendar, check, status, peers

_rrepo() { # repo with a two-sprint roadmap
  local r; r="$(mk_repo)"
  mkdir -p "$r/docs"
  cat > "$r/docs/roadmap.md" <<'EOF'
---
horizon: 2026-12-07
sprint_length: 2w
updated: 2026-11-01
---
# Roadmap: Fixture

## Sprint 1 (2026-11-10 → 2026-11-23)

Goal: checkout speed before BFCM.

### R-1 Express checkout buttons
- status: in-progress
- size: M
- why: fewer steps to pay

### R-2 Faster cart fragments
- status: shipped:1.4.0
- size: S

## Sprint 2 (2026-11-24 → 2026-12-07)

### R-3 Coupon UX
- status: todo
- size: L
- why: support tickets
- acceptance: a coupon applies in one click on cart and checkout

```markdown
### R-0 Example inside a fence
- status: nonsense
```

## Later

### R-4 Import from URL
- status: planned-in:P-2
- size: M
EOF
  printf '%s\n' "$r"
}

test_sprints_calendar_truncates_at_until() {
  assert_eq "1	2026-11-10	2026-11-23
2	2026-11-24	2026-12-07
3	2026-12-08	2026-12-21
4	2026-12-22	2026-12-31" "$("$YAYH" roadmap sprints start=2026-11-10 length=2w until=2026-12-31)"
}

test_sprints_count_crosses_year_and_md() {
  assert_eq "## Sprint 5 (2026-12-28 → 2027-01-06)
## Sprint 6 (2027-01-07 → 2027-01-16)" "$("$YAYH" roadmap sprints start=2026-12-28 length=10d count=2 first=5 --md)"
  assert_exit 1 "$YAYH" roadmap sprints start=2026-11-10 length=2x count=1
  assert_exit 1 "$YAYH" roadmap sprints start=2026-11-10 length=2w
}

test_list_sections_and_filters() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  assert_eq "R-1	in-progress	M	1	Express checkout buttons
R-2	shipped:1.4.0	S	1	Faster cart fragments
R-3	todo	L	2	Coupon UX
R-4	planned-in:P-2	M	later	Import from URL" "$("$YAYH" roadmap list)"
  assert_eq "R-2" "$("$YAYH" roadmap list --status=shipped | cut -f1)"
  assert_eq "R-4" "$("$YAYH" roadmap list --sprint=later | cut -f1)"
}

test_get_and_set() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  assert_eq "support tickets" "$("$YAYH" roadmap get R-3 why)"
  assert_exit 3 "$YAYH" roadmap get R-2 why
  "$YAYH" roadmap set R-3 status in-progress >/dev/null
  "$YAYH" roadmap set R-2 why "cart loads faster" >/dev/null
  assert_eq "in-progress" "$("$YAYH" roadmap get R-3 status)"
  assert_eq "cart loads faster" "$("$YAYH" roadmap get R-2 why)"
  # the new bullet lands inside R-2, before R-3's heading
  assert_contains "$(cat "$YAY_REPO/docs/roadmap.md")" "- size: S
- why: cart loads faster

## Sprint 2"
  assert_eq "$(date +%Y-%m-%d)" "$("$YAYH" fm get "$YAY_REPO/docs/roadmap.md" updated)"
  assert_exit 1 "$YAYH" roadmap set R-3 status maybe
  assert_exit 1 "$YAYH" roadmap set R-3 status shipped:soon
  assert_exit 1 "$YAYH" roadmap set R-42 status todo
}

test_add_takes_next_id_and_lands_in_section() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  assert_eq "R-5" "$("$YAYH" roadmap add "Gift messages" sprint=2 size=S "why=merchants asked")"
  assert_eq "R-6" "$("$YAYH" roadmap add "Dark mode")"
  assert_eq "R-1 R-2 R-3 R-5 R-4 R-6" "$("$YAYH" roadmap list | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
  assert_eq "2	todo	S" "$("$YAYH" roadmap list | awk -F '\t' '$1=="R-5"{print $4"\t"$2"\t"$3}')"
  assert_exit 1 "$YAYH" roadmap add "Bad" size=XL
}

test_move_between_sections() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  "$YAYH" roadmap move R-3 later >/dev/null
  "$YAYH" roadmap move R-4 1 >/dev/null
  assert_eq "R-1 1
R-2 1
R-4 1
R-3 later" "$("$YAYH" roadmap list | awk -F '\t' '{print $1, $4}')"
  assert_exit 1 "$YAYH" roadmap move R-1 9
  assert_ok "$YAYH" roadmap check --today=2026-11-12
  # the fenced example stays where it was
  assert_contains "$(cat "$YAY_REPO/docs/roadmap.md")" '### R-0 Example inside a fence'
}

test_move_creates_later_when_missing() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  "$YAYH" roadmap move R-4 1 >/dev/null
  sed -i.bak '/^## Later/d' "$YAY_REPO/docs/roadmap.md"
  "$YAYH" roadmap move R-3 later >/dev/null
  assert_eq "later" "$("$YAYH" roadmap list | awk -F '\t' '$1=="R-3"{print $4}')"
  assert_contains "$(cat "$YAY_REPO/docs/roadmap.md")" "## Later

### R-3 Coupon UX"
}

test_current_sprint() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  assert_eq "2	2026-11-24	2026-12-07" "$("$YAYH" roadmap current 2026-11-24)"
  assert_exit 3 "$YAYH" roadmap current 2027-01-01
}

test_check_ok_then_warnings_for_slipped_and_horizon() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  mkdir -p "$YAY_REPO/docs/plans"; printf -- '---\nid: P-2\n---\n' > "$YAY_REPO/docs/plans/import.md"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12)"
  local out; out="$("$YAYH" roadmap check --today=2026-12-10)"
  assert_contains "$out" "warn: R-1 slipped: Sprint 1 ended 2026-11-23 and it is still 'in-progress'"
  assert_contains "$out" "warn: R-3 slipped"
  assert_contains "$out" "warn: horizon 2026-12-07 has passed"
  case "$out" in *R-2*) _fail "shipped item reported as slipped" ;; *) _pass ;; esac
}

test_check_acceptance_and_pace_dates() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  mkdir -p "$YAY_REPO/docs/plans"; printf -- '---\nid: P-2\n---\n' > "$YAY_REPO/docs/plans/import.md"
  "$YAYH" roadmap add "Gift messages" sprint=2 size=S >/dev/null
  "$YAYH" roadmap add "Dark mode" size=M >/dev/null
  local out; out="$("$YAYH" roadmap check --today=2026-11-12)"
  assert_contains "$out" "warn: R-5 is in Sprint 2 with no '- acceptance:' line"
  # Later items, items already in progress and sprints that ended aren't asked for one
  case "$out" in *"R-6 is in"*|*"R-1 is in"*) _fail "acceptance asked of the wrong item: $out" ;; *) _pass ;; esac
  case "$("$YAYH" roadmap check --today=2026-12-10)" in *"R-5 is in"*) _fail "acceptance asked after the sprint ended" ;; *) _pass ;; esac
  "$YAYH" roadmap set R-5 acceptance "a message prints on the packing slip" >/dev/null
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12)"
  "$YAYH" roadmap set R-5 started soon >/dev/null
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12 || true)" "error: R-5 started 'soon' must be YYYY-MM-DD"
}

test_check_errors() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  cat >> "$YAY_REPO/docs/roadmap.md" <<'EOF'

## Sprint 3 (2026-12-01 → 2026-12-14)

### R-3 Duplicate
- status: someday
- size: XL

## Sprint 4

### R-7 No status
EOF
  local out; out="$("$YAYH" roadmap check --today=2026-11-12 || true)"
  assert_contains "$out" "error: R-3 appears twice"
  assert_contains "$out" "error: R-3 status 'someday'"
  assert_contains "$out" "error: R-3 size 'XL'"
  assert_contains "$out" "overlaps the previous sprint"
  assert_contains "$out" "sprint heading must be '## Sprint 4 (YYYY-MM-DD → YYYY-MM-DD)'"
  assert_contains "$out" "error: R-7 (line"
  assert_contains "$out" "warn: R-4 points at P-2"
  assert_exit 1 "$YAYH" roadmap check --today=2026-11-12
}

test_status_summary_with_bugs_and_plans() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  mkdir -p "$YAY_REPO/docs/bugs" "$YAY_REPO/docs/plans"
  printf -- '---\nid: B-1\ntitle: Coupon vanishes\nstatus: open\nseverity: high\n---\n' > "$YAY_REPO/docs/bugs/a.md"
  printf -- '---\nid: B-2\ntitle: Typo\nstatus: fixed\nseverity: critical\n---\n' > "$YAY_REPO/docs/bugs/b.md"
  printf -- '---\nid: B-3\ntitle: Crash\nstatus: root-caused\nseverity: critical\n---\n' > "$YAY_REPO/docs/bugs/c.md"
  printf -- '---\nid: P-2\ntitle: Import\nstatus: in-progress\n---\n' > "$YAY_REPO/docs/plans/import.md"
  local out; out="$("$YAYH" roadmap status --today=2026-11-30)"
  assert_contains "$out" "current	Sprint 2	2026-11-24 → 2026-12-07"
  assert_contains "$out" "Sprint 1	0	1	1	0"
  assert_contains "$out" "Sprint 2	1	0	0	0"
  assert_contains "$out" "later	1	0	0	0"
  assert_contains "$out" "slipped	R-1 slipped"
  assert_contains "$out" "bug	B-3	critical	root-caused	Crash
bug	B-1	high	open	Coupon vanishes"
  assert_contains "$out" "plan	P-2	in-progress	Import"
  case "$out" in *B-2*) _fail "fixed bug listed" ;; *) _pass ;; esac
}

test_peers_lists_sibling_plugins() {
  local parent="$T_TMP/plugins.$RANDOM"; mkdir -p "$parent/yayone/.yay" "$parent/other" "$parent/notaplugin"
  printf '{"plugin":{"name":"YayOne","slug":"yayone"}}\n' > "$parent/yayone/.yay/config.json"
  printf '<?php\n/**\n * Plugin Name: Other Thing\n */\n' > "$parent/other/other.php"
  printf 'hello\n' > "$parent/notaplugin/readme.txt"
  export YAY_REPO="$parent/yayone"
  local out; out="$("$YAYH" roadmap peers)"
  assert_contains "$out" "other	Other Thing	other	no	$parent/other"
  assert_contains "$out" "yayone	YayOne	yayone	yes	$parent/yayone"
  case "$out" in *notaplugin*) _fail "non-plugin folder listed" ;; *) _pass ;; esac
}

test_roadmap_scope_always_allowed() {
  export YAY_REPO; YAY_REPO="$(mk_repo)"
  mkdir -p "$YAY_REPO/.yay"; printf '{"git":{"scopes":["core"]}}\n' > "$YAY_REPO/.yay/config.json"
  assert_ok "$YAYH" git commit-check "docs(roadmap): plan to 2026-12-31"
  assert_exit 1 "$YAYH" git commit-check "docs(admin): x"
}

test_links_suggest_status_from_brainstorms_and_plans() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  mkdir -p "$YAY_REPO/docs/plans" "$YAY_REPO/docs/brainstorms"
  printf -- '---\nid: BS-1\nstatus: decided\nfrom: R-3\n---\n' > "$YAY_REPO/docs/brainstorms/a.md"
  printf -- '---\nid: P-2\nstatus: ready\nfrom: BS-1\nroadmap: R-3\n---\n' > "$YAY_REPO/docs/plans/c.md"
  printf -- '---\nid: BS-2\nstatus: open\nfrom: R-4\n---\n' > "$YAY_REPO/docs/brainstorms/b.md"
  printf -- '---\nid: P-3\nstatus: done\nroadmap: R-2\n---\n' > "$YAY_REPO/docs/plans/d.md"
  assert_eq "R-2	shipped:1.4.0	shipped:1.4.0	P-3
R-3	todo	planned-in:P-2	P-2
R-4	planned-in:P-2	brainstorming:BS-2	BS-2" "$("$YAYH" roadmap links)"
}

_qrepo() { # roadmap with dependencies, a brainstorm and plans
  local r; r="$(mk_repo)"
  mkdir -p "$r/docs/plans" "$r/docs/brainstorms"
  cat > "$r/docs/roadmap.md" <<'EOT'
---
horizon: 2026-12-07
---
# Roadmap

## Sprint 1 (2026-11-10 → 2026-11-23)

### R-1 Express checkout
- status: todo
- size: M
- depends: R-3

### R-2 Cart speed
- status: shipped:1.4.0
- size: S

### R-3 Coupon UX
- status: todo
- size: L
- depends: R-2, yayreturns:R-9

### R-4 Import
- status: todo
- size: M
- depends: R-7

### R-5 Gift wrap
- status: todo
- size: S

## Later

### R-6 Wishlist
- status: planned-in:P-3
- size: M
EOT
  printf -- '---\nid: BS-1\ntitle: Coupons\nstatus: open\nfrom: R-3\n---\n' > "$r/docs/brainstorms/2026-11-01-coupons.md"
  printf -- '---\nid: P-1\ntitle: Gift wrap\nstatus: ready\nroadmap: R-5\nfrom: BS-9\n---\n' > "$r/docs/plans/gift-wrap.md"
  printf -- '---\nid: P-2\ntitle: Loose plan\nstatus: ready\nroadmap:\n---\n' > "$r/docs/plans/loose-plan.md"
  printf -- '---\nid: P-3\ntitle: Wishlist\nstatus: in-progress\nroadmap: R-6\n---\n' > "$r/docs/plans/wishlist.md"
  commit_all "$r"
  printf '%s\n' "$r"
}

test_queue_orders_by_depends_and_sets_stages() {
  export YAY_REPO; YAY_REPO="$(_qrepo)"
  assert_eq "R-2	done	-	-	-	Cart speed
R-3	decide	BS-1	-	yayreturns:R-9	Coupon UX
R-1	brainstorm	-	R-3	-	Express checkout
R-4	brainstorm	-	-	R-7	Import
R-5	implement	P-1	-	-	Gift wrap" "$("$YAYH" roadmap queue R-1 R-2 R-3 R-4 R-5)"
}

test_queue_plans_and_continue() {
  export YAY_REPO; YAY_REPO="$(_qrepo)"
  assert_eq "R-5	implement	P-1	-	-	Gift wrap
P-2	implement	P-2	-	-	Loose plan" "$("$YAYH" roadmap queue P-1 P-2)"
  assert_eq "R-6	continue	P-3	-	-	Wishlist" "$("$YAYH" roadmap queue P-3)"
  assert_exit 1 "$YAYH" roadmap queue P-99
  assert_exit 1 "$YAYH" roadmap queue
}

test_queue_sees_plans_carried_into_worktrees_and_cycles_fail() {
  export YAY_REPO; YAY_REPO="$(_qrepo)"
  git -C "$YAY_REPO" worktree add -q "$YAY_REPO/.claude/worktrees/gift" -b feat/gift-wrap
  git -C "$YAY_REPO" rm -q docs/plans/gift-wrap.md
  assert_eq "R-5	implement	P-1	-	-	Gift wrap" "$("$YAYH" roadmap queue R-5)"
  "$YAYH" roadmap set R-3 depends R-1 >/dev/null
  assert_exit 1 "$YAYH" roadmap queue R-1 R-3
}

test_target_add_list_set_and_queue() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  assert_eq "R-5" "$("$YAYH" roadmap add "Gift messages" sprint=2 size=S target=1.5.0 "why=merchants asked")"
  assert_eq "R-6" "$("$YAYH" roadmap add "Dark mode" target=1.6.0)"
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  assert_eq "1.5.0" "$("$YAYH" roadmap get R-5 target)"
  assert_eq "R-3 R-5" "$("$YAYH" roadmap list --target=1.5.0 | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
  assert_eq "R-6" "$("$YAYH" roadmap list --target=1.6.0 --sprint=later | cut -f1)"
  assert_eq "" "$("$YAYH" roadmap list --target=9.9.9)"
  # bad targets are refused; none clears
  assert_exit 1 "$YAYH" roadmap add "Bad" target=soon
  assert_exit 1 "$YAYH" roadmap set R-3 target v1.5
  assert_eq "R-3	target	none" "$("$YAYH" roadmap set R-3 target none)"
  assert_exit 3 "$YAYH" roadmap get R-3 target
  assert_not_contains "$(cat "$YAY_REPO/docs/roadmap.md")" "- target: 
"
  assert_ok "$YAYH" roadmap check --today=2026-11-12
}

test_target_status_counts_and_check_warns_on_released() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  mkdir -p "$YAY_REPO/.yay" "$YAY_REPO/docs/plans"
  printf -- '---\nid: P-2\n---\n' > "$YAY_REPO/docs/plans/import.md"
  printf '{ "schemaVersion": 1, "versionFiles": [ { "file": "p.php", "pattern": "Version: *(.+)" } ] }\n' > "$YAY_REPO/.yay/config.json"
  printf '<?php\n/*\n * Version: 1.5.0\n */\n' > "$YAY_REPO/p.php"
  "$YAYH" roadmap set R-1 target 1.10.0 >/dev/null
  "$YAYH" roadmap set R-2 target 1.5.0 >/dev/null
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  local out; out="$("$YAYH" roadmap status --today=2026-11-12)"
  # versions sort numerically: 1.5.0 before 1.10.0
  assert_contains "$out" "target	open	in-progress	shipped	dropped	done
1.5.0	1	0	1	0	0
1.10.0	0	1	0	0	0"
  out="$("$YAYH" roadmap check --today=2026-11-12)"
  assert_contains "$out" "warn: R-3 targets 1.5.0, but 1.5.0 is already out and it is still 'todo'"
  assert_not_contains "$out" "R-2 targets"
  assert_not_contains "$out" "R-1 targets"
  printf '\n### R-9 Broken\n- status: todo\n- size: S\n- target: next\n' >> "$YAY_REPO/docs/roadmap.md"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12 || true)" "error: R-9 target 'next' must be a version"
}

# ---------- split layout: docs/roadmap/ ----------

_rsplit() { # the fixture roadmap, split into docs/roadmap/ (items in version files)
  local r; r="$(_rrepo)"
  YAY_REPO="$r" "$YAYH" roadmap split >/dev/null
  printf '%s\n' "$r"
}

_rsplit_old() { # the fixture roadmap in the older store: one file per sprint
  local r; r="$(_rrepo)"
  YAY_REPO="$r" YAY_ROADMAP_STORE=sprints "$YAYH" roadmap split >/dev/null
  printf '%s\n' "$r"
}

test_split_keeps_every_item_in_version_files_and_a_sprint_calendar() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  local before; before="$("$YAYH" roadmap list)"
  assert_contains "$("$YAYH" roadmap split)" "removed	docs/roadmap.md"
  assert_eq "split" "$("$YAYH" roadmap layout)"
  assert_eq "docs/roadmap/README.md" "$("$YAYH" roadmap file)"
  assert_eq "$before" "$("$YAYH" roadmap list)"
  local d="$YAY_REPO/docs/roadmap"
  assert_eq "README.md sprints.md unversioned.md" "$(ls "$d" | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
  # the calendar: headings, goals and the order of each section's items, no items
  assert_contains "$(cat "$d/sprints.md")" "## Sprint 1 (2026-11-10 → 2026-11-23)

Goal: checkout speed before BFCM.

<!-- items: R-1 R-2 -->"
  assert_not_contains "$(cat "$d/sprints.md")" "### R-"
  # the items, each with its sprint; a fenced example stays with its item
  assert_contains "$(cat "$d/unversioned.md")" "### R-3 Coupon UX
- status: todo
- sprint: 2
- size: L"
  assert_contains "$(cat "$d/unversioned.md")" "- sprint: later"
  assert_contains "$(cat "$d/unversioned.md")" '### R-0 Example inside a fence'
  assert_contains "$(cat "$d/README.md")" "| [Sprint 1](sprints.md#sprint-1-2026-11-10--2026-11-23) | 2026-11-10 → 2026-11-23 | checkout speed before BFCM. | 2 (1 shipped) | 2.5 |"
  assert_eq "R-5" "$("$YAYH" id next R)"
  assert_eq "docs/roadmap/unversioned.md" "$("$YAYH" artifact resolve R-3)"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' || true)"
  assert_ok "$YAYH" roadmap render --check
  assert_exit 1 "$YAYH" roadmap split
}

test_sprints_store_keeps_every_item_and_writes_one_file_per_section() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  local before; before="$("$YAYH" roadmap list)"
  assert_eq "single" "$("$YAYH" roadmap layout)"
  assert_contains "$(YAY_ROADMAP_STORE=sprints "$YAYH" roadmap split)" "removed	docs/roadmap.md"
  assert_eq "split" "$("$YAYH" roadmap layout)"
  assert_eq "docs/roadmap/README.md" "$("$YAYH" roadmap file)"
  assert_eq "$before" "$("$YAYH" roadmap list)"
  assert_exit 1 test -f "$YAY_REPO/docs/roadmap.md"
  local d="$YAY_REPO/docs/roadmap"
  assert_eq "README.md later.md sprint-1.md sprint-2.md" "$(ls "$d" | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
  assert_eq "## Sprint 1 (2026-11-10 → 2026-11-23)" "$(sed -n 1p "$d/sprint-1.md")"
  assert_contains "$(cat "$d/sprint-2.md")" '### R-0 Example inside a fence'
  assert_eq "2026-12-07" "$("$YAYH" fm get "$d/README.md" horizon)"
  assert_contains "$(cat "$d/README.md")" "| [Sprint 1](sprint-1.md) | 2026-11-10 → 2026-11-23 | checkout speed before BFCM. | 2 (1 shipped) | 2.5 |"
  # ids: the sprint files still hold the headings, the index never claims one
  assert_eq "R-5" "$("$YAYH" id next R)"
  assert_eq "docs/roadmap/sprint-2.md" "$("$YAYH" artifact resolve R-3)"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12)" "warn: docs/roadmap/ keeps items in sprint files: run yayh roadmap migrate"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' | grep -v 'run yayh roadmap migrate' || true)"
  assert_exit 1 "$YAYH" roadmap split
}

test_vision_paragraph_survives_split_add_and_render() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  local v='**Vision** (2026-11-12): the go-to gift plugin for B2B stores.
For: wholesale merchants, pro. Must-have: bulk gift orders by 1.6.0. Out of scope: marketplaces.'
  V="$v" perl -0 -i -pe 's/^(# Roadmap: Fixture\n)/$1\n$ENV{V}\n/m' "$YAY_REPO/docs/roadmap.md"
  local before; before="$("$YAYH" roadmap list)"
  "$YAYH" roadmap split >/dev/null
  "$YAYH" roadmap add "Bulk gift orders" sprint=later size=M "why=vision 2026-11-12: B2B" >/dev/null
  "$YAYH" roadmap render >/dev/null
  local readme; readme="$(cat "$YAY_REPO/docs/roadmap/README.md")"
  assert_contains "$readme" "$v"
  assert_eq "$before" "$("$YAYH" roadmap list | grep -v 'Bulk gift orders')"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' || true)"
}

test_split_writes_go_to_the_version_file_and_keep_the_calendar() {
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  local d="$YAY_REPO/docs/roadmap"
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  assert_contains "$(cat "$d/v1.5.0.md")" "### R-3 Coupon UX"
  assert_not_contains "$(cat "$d/unversioned.md")" "R-3"
  assert_eq "R-5" "$("$YAYH" roadmap add "Gift | wrap" sprint=1 size=S target=1.5.0 "acceptance=wrap shows at checkout")"
  assert_contains "$(cat "$d/v1.5.0.md")" "### R-5 Gift | wrap
- status: todo
- sprint: 1"
  assert_contains "$(cat "$d/v1.5.0.md")" "2 items: 2 open, 0 in progress, 0 shipped, 0 dropped."
  assert_contains "$(cat "$d/v1.5.0.md")" "| [R-5](#r-5-gift--wrap) | Gift \| wrap | todo | S | [Sprint 1](sprints.md#sprint-1-2026-11-10--2026-11-23) |"
  assert_contains "$(cat "$d/v1.5.0.md")" "The last open item is in [Sprint 2](sprints.md#sprint-2-2026-11-24--2026-12-07), ends 2026-12-07"
  assert_contains "$(cat "$d/README.md")" "| [1.5.0](v1.5.0.md) | 2 items:"
  assert_contains "$(cat "$d/sprints.md")" "<!-- items: R-1 R-2 R-5 -->"
  # moving changes the item's sprint, and nothing in the calendar but the order line
  "$YAYH" roadmap move R-4 1 >/dev/null
  assert_contains "$(cat "$d/unversioned.md")" "### R-4 Import from URL
- status: planned-in:P-2
- sprint: 1"
  assert_eq "R-1 R-2 R-5 R-4" "$("$YAYH" roadmap list --sprint=1 | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
  assert_contains "$("$YAYH" roadmap set R-4 sprint later)" "R-4	sprint	later"
  assert_eq "later" "$("$YAYH" roadmap list | awk -F '\t' '$1 == "R-4" { print $4 }')"
  "$YAYH" roadmap set R-3 status shipped:1.5.0 >/dev/null
  assert_contains "$(cat "$d/v1.5.0.md")" "| ✅ shipped:1.5.0 |"
  "$YAYH" roadmap set R-5 status done >/dev/null
  assert_contains "$(cat "$d/v1.5.0.md")" "| [R-5](#r-5-gift--wrap) | Gift \| wrap | ✅ done | S |"
  assert_ok "$YAYH" roadmap render --check
  # a version nobody targets any more loses its file; hand-written files stay
  printf 'notes\n' > "$d/notes.md"
  "$YAYH" roadmap set R-3 target none >/dev/null
  "$YAYH" roadmap set R-5 target 1.6.0 >/dev/null
  assert_exit 1 test -f "$d/v1.5.0.md"
  assert_contains "$(cat "$d/v1.6.0.md")" "### R-5 Gift | wrap"
  assert_contains "$(cat "$d/unversioned.md")" "### R-3 Coupon UX"
  assert_ok test -f "$d/notes.md"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' || true)"
}

test_sprints_store_writes_go_to_the_right_file_and_regenerate_versions() {
  export YAY_REPO; YAY_REPO="$(_rsplit_old)"
  local d="$YAY_REPO/docs/roadmap"
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  assert_contains "$(cat "$d/sprint-2.md")" "- target: 1.5.0"
  assert_eq "R-5" "$("$YAYH" roadmap add "Gift | wrap" sprint=1 size=S target=1.5.0 "acceptance=wrap shows at checkout")"
  assert_contains "$(cat "$d/sprint-1.md")" "### R-5 Gift | wrap"
  assert_contains "$(cat "$d/v1.5.0.md")" "2 items: 2 open, 0 in progress, 0 shipped, 0 dropped."
  assert_contains "$(cat "$d/v1.5.0.md")" "| [R-5](sprint-1.md#r-5-gift--wrap) | Gift \| wrap | todo | S | [Sprint 1](sprint-1.md) |"
  assert_contains "$(cat "$d/v1.5.0.md")" "The last open item is in [Sprint 2](sprint-2.md), ends 2026-12-07"
  assert_contains "$(cat "$d/README.md")" "| [1.5.0](v1.5.0.md) | 2 items:"
  "$YAYH" roadmap move R-4 1 >/dev/null
  assert_contains "$(cat "$d/sprint-1.md")" "### R-4 Import from URL"
  assert_not_contains "$(cat "$d/later.md")" "R-4"
  "$YAYH" roadmap set R-3 status shipped:1.5.0 >/dev/null
  assert_contains "$(cat "$d/v1.5.0.md")" "| ✅ shipped:1.5.0 |"
  assert_contains "$(cat "$d/v1.5.0.md")" "| [R-5](sprint-1.md#r-5-gift--wrap) | Gift \| wrap | todo | S |"
  assert_contains "$(cat "$d/v1.5.0.md")" "1 open, 0 in progress, 1 shipped"
  "$YAYH" roadmap set R-5 status done >/dev/null
  assert_contains "$(cat "$d/v1.5.0.md")" "| [R-5](sprint-1.md#r-5-gift--wrap) | Gift \| wrap | ✅ done | S |"
  assert_not_contains "$(cat "$d/sprint-1.md")" "✅"
  assert_ok "$YAYH" roadmap render --check
  # a version nobody targets any more loses its file; hand-written files stay
  printf 'notes\n' > "$d/notes.md"
  "$YAYH" roadmap set R-3 target none >/dev/null
  "$YAYH" roadmap set R-5 target 1.6.0 >/dev/null
  assert_exit 1 test -f "$d/v1.5.0.md"
  assert_ok test -f "$d/v1.6.0.md"
  assert_ok test -f "$d/notes.md"
  assert_eq "$(date +%Y-%m-%d)" "$("$YAYH" fm get "$d/README.md" updated)"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12)" "warn: docs/roadmap/ keeps items in sprint files: run yayh roadmap migrate"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' | grep -v 'run yayh roadmap migrate' || true)"
}

test_split_reads_hand_edits_and_render_refreshes_the_index() {
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  local d="$YAY_REPO/docs/roadmap"
  printf '<!-- yay:roadmap-version:start -->\n<!-- yay:roadmap-version:end -->\n\n## Items\n\n### R-9 Hand added\n- status: todo\n- sprint: later\n- size: S\n- target: 2.0.0\n' > "$d/v2.0.0.md"
  assert_eq "R-9	todo	S	later	Hand added" "$("$YAYH" roadmap list | tail -1)"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12)" "warn: docs/roadmap/ index or version lists are out of date"
  assert_exit 1 "$YAYH" roadmap render --check
  assert_contains "$("$YAYH" roadmap render)" "write	docs/roadmap/v2.0.0.md"
  assert_contains "$(cat "$d/v2.0.0.md")" "| [R-9](#r-9-hand-added) | Hand added | todo | S | [Later](sprints.md#later) |"
  assert_ok "$YAYH" roadmap render --check
  assert_eq "unchanged	docs/roadmap/" "$("$YAYH" roadmap render)"
  # a goal edited in the calendar shows in the index
  sed -i.bak 's/^Goal: checkout speed before BFCM\./Goal: faster checkout./' "$d/sprints.md"; rm -f "$d/sprints.md.bak"
  "$YAYH" roadmap render >/dev/null
  assert_contains "$(cat "$d/README.md")" "| faster checkout. |"
  # errors name the file and its line
  printf '\n## Sprint 3 (2026-12-01 → 2026-12-14)\n' >> "$d/sprints.md"
  printf '\n### R-10 Bad\n- status: nope\n- sprint: 3\n- size: S\n' >> "$d/unversioned.md"
  local out; out="$("$YAYH" roadmap check --today=2026-11-12 || true)"
  assert_contains "$out" "error: docs/roadmap/sprints.md:$(grep -n '^## Sprint 3' "$d/sprints.md" | cut -d: -f1): Sprint 3 overlaps the previous sprint"
  assert_contains "$out" "error: R-10 status 'nope'"
  # an item whose sprint isn't in the calendar still shows, under a heading of its own
  printf '\n### R-11 Lost\n- status: todo\n- sprint: 7\n- size: S\n' >> "$d/unversioned.md"
  assert_eq "R-11	todo	S	7	Lost" "$("$YAYH" roadmap list | grep R-11)"
  # a leftover single file is reported, not read
  printf -- '---\n---\n## Later\n\n### R-20 Ghost\n- status: todo\n- size: S\n' > "$YAY_REPO/docs/roadmap.md"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12 || true)" "warn: docs/roadmap.md is ignored while docs/roadmap/ exists"
  assert_not_contains "$("$YAYH" roadmap list)" "R-20"
}

test_sprints_store_reads_hand_edits_and_render_refreshes_the_index() {
  export YAY_REPO; YAY_REPO="$(_rsplit_old)"
  local d="$YAY_REPO/docs/roadmap"
  printf '\n### R-9 Hand added\n- status: todo\n- size: S\n- target: 2.0.0\n' >> "$d/later.md"
  assert_eq "R-9	todo	S	later	Hand added" "$("$YAYH" roadmap list | tail -1)"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12)" "warn: docs/roadmap/ index or version lists are out of date"
  assert_exit 1 "$YAYH" roadmap render --check
  assert_contains "$("$YAYH" roadmap render)" "write	docs/roadmap/v2.0.0.md"
  assert_ok "$YAYH" roadmap render --check
  assert_eq "unchanged	docs/roadmap/" "$("$YAYH" roadmap render)"
  # errors name the sprint file and its line
  printf '## Sprint 3 (2026-12-01 → 2026-12-14)\n\n### R-10 Bad\n- status: nope\n- size: S\n' > "$d/sprint-3.md"
  local out; out="$("$YAYH" roadmap check --today=2026-11-12 || true)"
  assert_contains "$out" "error: docs/roadmap/sprint-3.md:1: Sprint 3 overlaps the previous sprint"
  assert_contains "$out" "error: R-10 status 'nope'"
  # a leftover single file is reported, not read
  printf -- '---\n---\n## Later\n\n### R-20 Ghost\n- status: todo\n- size: S\n' > "$YAY_REPO/docs/roadmap.md"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12 || true)" "warn: docs/roadmap.md is ignored while docs/roadmap/ exists"
  assert_not_contains "$("$YAYH" roadmap list)" "R-20"
}

test_split_status_and_queue_work() {
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  assert_contains "$("$YAYH" roadmap status --today=2026-11-12)" "roadmap	docs/roadmap/README.md	horizon=2026-12-07"
  assert_eq "R-3" "$("$YAYH" roadmap queue R-3 | cut -f1)"
  assert_contains "$("$YAYH" status --today=2026-11-12)" "R-1"
}

test_release_brief_created_linked_and_checked() {
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  local d="$YAY_REPO/docs/roadmap"
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  assert_exit 3 "$YAYH" roadmap brief 1.5.0 --check
  assert_eq "created	docs/roadmap/release-1.5.0.md" "$("$YAYH" roadmap brief 1.5.0)"
  assert_eq "exists	docs/roadmap/release-1.5.0.md" "$("$YAYH" roadmap brief 1.5.0)"
  assert_eq "# Release 1.5.0" "$(sed -n 1p "$d/release-1.5.0.md")"
  assert_contains "$(cat "$d/v1.5.0.md")" "[Roadmap](README.md) · [Release brief](release-1.5.0.md)"
  assert_contains "$(cat "$d/README.md")" "| [1.5.0](v1.5.0.md) · [brief](release-1.5.0.md) |"
  # the brief is no section: no items, never rewritten or removed by a save
  "$YAYH" roadmap set R-3 target none >/dev/null
  assert_ok test -f "$d/release-1.5.0.md"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' || true)"
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  cat >> "$d/release-1.5.0.md" <<'B'
| 1 | Cart tracking on by default? | Off | |
| 2 | Wait in minutes? | Yes | Yes (lead, Nov 12) |
B
  python3 -I - "$d/release-1.5.0.md" <<'X'
import sys; p=sys.argv[1]; s=open(p).read()
s=s.replace("- [ ] Every item", "- [x] Unsubscribe stops every email\n- [ ] Every item", 1); open(p,"w").write(s)
X
  local out; out="$("$YAYH" roadmap brief 1.5.0 --check)"; assert_eq 1 $?
  assert_contains "$out" "done	criterion	Unsubscribe stops every email"
  assert_contains "$out" "open	criterion	Every item in this version works end to end"
  assert_contains "$out" "open	question	Cart tracking on by default? (proposal: Off)"
  case "$out" in *"Wait in minutes"*) _fail "answered question listed as open" ;; *) _pass ;; esac
  assert_fails "$YAYH" roadmap brief soon
}

test_pace_started_on_in_progress_and_suggested_capacity() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  "$YAYH" roadmap set R-3 status in-progress >/dev/null
  assert_eq "$(date +%Y-%m-%d)" "$("$YAYH" roadmap get R-3 started)"
  "$YAYH" roadmap set R-3 started 2026-11-02 >/dev/null
  "$YAYH" roadmap set R-3 status todo >/dev/null
  "$YAYH" roadmap set R-3 status in-progress >/dev/null
  assert_eq "2026-11-02" "$("$YAYH" roadmap get R-3 started)"   # kept, not restamped
  assert_eq "total	0	0	0	-" "$("$YAYH" roadmap pace)"
  # L = 2.5 dev-days, Mon 2026-11-02 .. Fri 2026-11-13 = 10 working days
  "$YAYH" roadmap set R-3 built 2026-11-13 >/dev/null
  assert_eq "item	R-3	L	2.5	10	2026-11-02	2026-11-13
total	1	2.5	10	0.25" "$("$YAYH" roadmap pace)"
  # S = 1 over Mon..Tue (2), M = 1.5 over Wed..Wed across a weekend (5)
  "$YAYH" roadmap set R-2 started 2026-11-16 >/dev/null; "$YAYH" roadmap set R-2 built 2026-11-17 >/dev/null
  "$YAYH" roadmap set R-4 started 2026-11-18 >/dev/null; "$YAYH" roadmap set R-4 built 2026-11-24 >/dev/null
  local out; out="$("$YAYH" roadmap pace)"
  assert_contains "$out" "total	3	5	17	0.29"
  # 2w sprint = 10 working days x 5/17, to the half day; no capacity in front-matter -> 8
  assert_contains "$out" "capacity	8	3"
  assert_not_contains "$out" "size	"   # one item per size
  assert_contains "$("$YAYH" roadmap status --today=2026-11-12)" "pace	3 items	planned 5 dev-days, took 17 working days (0.29)	suggested capacity 3 (now 8)"
  # a second M (R-1, Thu..Thu = 1): the M row shows its mean, (5 + 1) / 2
  "$YAYH" roadmap set R-1 started 2026-11-26 >/dev/null; "$YAYH" roadmap set R-1 built 2026-11-26 >/dev/null
  out="$("$YAYH" roadmap pace)"
  assert_contains "$out" "size	M	1.5	3.0"
  assert_not_contains "$out" "size	S"
}

test_queue_builds_every_plan_of_a_split_item_in_order() {
  export YAY_REPO; YAY_REPO="$(_qrepo)"
  # R-5 split into P-1 (ready) and P-7 (draft); R-1 depends on R-5 too
  printf -- '---\nid: P-7\ntitle: Gift wrap, part 2\nstatus: draft\nroadmap: R-5\n---\n' > "$YAY_REPO/docs/plans/gift-wrap-2.md"
  "$YAYH" roadmap set R-1 depends "R-5" >/dev/null
  local out; out="$("$YAYH" roadmap queue R-5 R-1)"
  assert_eq "R-5/P-1	implement	P-1	-	-	Gift wrap (P-1, plan 1 of 2)
R-5/P-7	implement	P-7	R-5/P-1	-	Gift wrap (P-7, plan 2 of 2)" "$(printf '%s\n' "$out" | sed -n 1,2p)"
  assert_contains "$out" "R-1	brainstorm	-	R-5/P-1,R-5/P-7	-	Express checkout"
  # once P-1 is done, P-7 no longer waits for it, and R-1 waits only for P-7
  python3 -I - "$YAY_REPO/docs/plans/gift-wrap.md" <<'PY'
import sys; p=sys.argv[1]; s=open(p).read().replace("status: ready","status: done"); open(p,"w").write(s)
PY
  out="$("$YAYH" roadmap queue R-5 R-1)"
  assert_contains "$out" "R-5/P-1	done	P-1	-	-"
  assert_contains "$out" "R-5/P-7	implement	P-7	-	-"
  assert_contains "$out" "R-1	brainstorm	-	R-5/P-7	-"
  # a plan id asked for directly still expands its whole item
  assert_contains "$("$YAYH" roadmap queue P-7)" "R-5/P-1	done"
}

test_roadmap_branch_capacity_evidence() {
  export YAY_REPO; YAY_REPO="$(fixture_repo bare merged)"
  local out wt src
  out="$("$YAYH" roadmap branch)"
  assert_contains "$out" "branch	docs/roadmap-$(date +%Y-%m-%d)"
  wt="$(printf '%s\n' "$out" | awk -F '\t' '$1 == "worktree" {print $2}')"
  assert_ok test -d "$wt/docs"
  assert_eq "$out" "$("$YAYH" roadmap branch)"                     # reused
  git -C "$YAY_REPO" switch -q -c docs/my-edit
  assert_contains "$("$YAYH" roadmap branch)" "branch	docs/my-edit"
  src="$YAY_REPO/$("$YAYH" roadmap source 2>/dev/null || echo docs/roadmap/README.md)"
  [ -f "$src" ] || src="$YAY_REPO/docs/roadmap.md"
  "$YAYH" fm set "$src" capacity 8 >/dev/null
  assert_contains "$("$YAYH" roadmap capacity)" "capacity	8	current"
  "$YAYH" fm set "$src" velocity "[3, 4, 3]" >/dev/null
  out="$("$YAYH" roadmap capacity --write)"
  assert_contains "$out" "capacity	3.5	velocity"
  assert_eq "3.5" "$("$YAYH" fm get "$src" capacity)"
  "$YAYH" fm set "$src" velocity "[7, 7]" >/dev/null; "$YAYH" fm set "$src" capacity 8 >/dev/null
  assert_contains "$("$YAYH" roadmap capacity)" "capacity	8	current	velocity 7 is within 2"
  out="$("$YAYH" roadmap evidence)"
  assert_contains "$out" "== roadmap status"
  assert_contains "$out" "== git log, last 90 days"
  assert_contains "$out" "== GitHub"
}

test_roadmap_branch_falls_back_in_place() {
  export YAY_REPO; YAY_REPO="$(_rrepo)"
  local out
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -qm init
  mkdir -p "$YAY_REPO/.claude/worktrees"
  : > "$YAY_REPO/.claude/worktrees/roadmap-$(date +%Y-%m-%d)"   # a file where the worktree would go
  out="$("$YAYH" roadmap branch)"
  assert_contains "$out" "fallback	no worktree here"
  assert_contains "$out" "worktree	$(cd "$YAY_REPO" && pwd -P)"
  assert_eq "docs/roadmap-$(date +%Y-%m-%d)" "$(git -C "$YAY_REPO" branch --show-current)"
  assert_contains "$out" "split	docs/roadmap.md -> docs/roadmap/"
  assert_ok test -d "$YAY_REPO/docs/roadmap"
}

# ---------- versions store: migrate, re-plan, sprint numbers ----------

_rcmds() { # every read command, paths in output dropped
  local c
  for c in "list" "status --today=2026-11-26" "check --today=2026-11-26" "current 2026-11-12" "queue R-1 R-3" \
           velocity pace capacity "close 2 --dry-run --today=2026-12-01" links "sync --dry-run"; do
    printf '== %s\n' "$c"
    # shellcheck disable=SC2086
    "$YAYH" roadmap $c 2>&1 | grep -v 'run yayh roadmap migrate' | sed 's|docs/roadmap/[a-z0-9.-]*\.md|<file>|g'
  done
}

test_migrate_keeps_every_command_and_relinks_items() {
  export YAY_REPO; YAY_REPO="$(_rsplit_old)"
  local d="$YAY_REPO/docs/roadmap" before
  "$YAYH" roadmap set R-3 target 1.5.0 >/dev/null
  "$YAYH" roadmap close 1 --today=2026-11-25 >/dev/null
  mkdir -p "$YAY_REPO/docs/plans"
  printf -- '---\nid: P-2\nstatus: ready\nroadmap: R-3\n---\n# P-2 Coupons\n\nFor [R-3](../roadmap/sprint-2.md#r-3-coupon-ux) and [R-4](../roadmap/later.md#r-4-import-from-url); see [Sprint 2](../roadmap/sprint-2.md).\n' > "$YAY_REPO/docs/plans/coupons.md"
  printf '| ID | Title | Status | Archived | File | Commit |\n|---|---|---|---|---|---|\n| R-0 | Old | shipped:1.0.0 | 2026-11-01 | docs/roadmap/sprint-1.md | abc |\n' > "$YAY_REPO/docs/archive.md"
  before="$(_rcmds)"
  local out; out="$("$YAYH" roadmap migrate)"
  assert_contains "$out" "write	docs/roadmap/sprints.md"
  assert_contains "$out" "remove	docs/roadmap/sprint-1.md"
  assert_contains "$out" "relinked	docs/plans/coupons.md"
  assert_eq "README.md sprints.md unversioned.md v1.5.0.md" "$(ls "$d" | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
  assert_eq "$before" "$(_rcmds)"
  local plan; plan="$(cat "$YAY_REPO/docs/plans/coupons.md")"
  assert_contains "$plan" "[R-3](../roadmap/v1.5.0.md#r-3-coupon-ux)"
  assert_contains "$plan" "[R-4](../roadmap/unversioned.md#r-4-import-from-url)"
  assert_contains "$plan" "[Sprint 2](../roadmap/sprints.md)"
  assert_contains "$(cat "$YAY_REPO/docs/archive.md")" "docs/roadmap/sprint-1.md"     # history keeps its paths
  assert_contains "$(cat "$d/sprints.md")" "Closed: 2026-11-25"
  assert_ok "$YAYH" roadmap render --check
  assert_not_contains "$("$YAYH" roadmap check --today=2026-11-26)" "run yayh roadmap migrate"
  assert_contains "$("$YAYH" roadmap migrate)" "unchanged	docs/roadmap/ already keeps items in version files"
}

test_migrate_rewrites_the_template_files_line() {
  export YAY_REPO; YAY_REPO="$(_rsplit_old)"
  local f="$YAY_REPO/docs/roadmap/README.md"
  perl -0 -i -pe 's/^(# Roadmap: Fixture\n)/$1\nOne file per sprint (`sprint-<n>.md`), `later.md` for unscheduled work, and a generated `v<x.y.z>.md` per target version. Plan with `\/yay:roadmap`; the list below is generated.\n/m' "$f"
  "$YAYH" roadmap migrate >/dev/null
  assert_not_contains "$(cat "$f")" "One file per sprint"
  assert_contains "$(cat "$f")" "Items live in one file per target version"
  assert_ok "$YAYH" roadmap render --check
}

test_replan_into_the_same_weeks_leaves_the_shipped_version_alone() {
  # 1.0.0 was planned over three sprints and shipped early; 1.1.0 is planned into the same weeks
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  local d="$YAY_REPO/docs/roadmap" v1 id
  for id in R-1 R-2 R-3; do "$YAYH" roadmap set "$id" target 1.0.0 >/dev/null; "$YAYH" roadmap set "$id" status shipped:1.0.0 >/dev/null; done
  "$YAYH" roadmap render >/dev/null
  v1="$(cat "$d/v1.0.0.md")"
  assert_eq "R-5" "$("$YAYH" roadmap add "Quote-only products" sprint=2 size=M target=1.1.0 "acceptance=x")"
  assert_eq "R-6" "$("$YAYH" roadmap add "Mini quote list" sprint=2 size=S target=1.1.0 "acceptance=y")"
  assert_eq "$v1" "$(cat "$d/v1.0.0.md")"
  assert_eq "R-3 R-5 R-6" "$("$YAYH" roadmap list --sprint=2 | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
  assert_contains "$(cat "$d/v1.1.0.md")" "### R-5 Quote-only products
- status: todo
- sprint: 2"
  assert_eq "" "$("$YAYH" roadmap check --today=2026-11-12 | grep -v 'points at P-2' | grep '^error' || true)"
}

test_sprints_numbers_follow_the_last_sprint() {
  export YAY_REPO; YAY_REPO="$(_rsplit)"
  assert_eq "3	2026-12-08	2026-12-21
4	2026-12-22	2027-01-04" "$("$YAYH" roadmap sprints start=2026-12-08 length=2w count=2)"
  assert_eq "## Sprint 9 (2026-12-08 → 2026-12-21)" "$("$YAYH" roadmap sprints start=2026-12-08 length=2w count=1 first=9 --md)"
  # a repeated number is an error
  printf '\n## Sprint 2 (2026-12-08 → 2026-12-21)\n' >> "$YAY_REPO/docs/roadmap/sprints.md"
  assert_contains "$("$YAYH" roadmap check --today=2026-11-12 || true)" "Sprint 2 is out of order"
}

test_roadmap_branch_migrates_the_sprints_store() {
  export YAY_REPO; YAY_REPO="$(_rsplit_old)"
  local out
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -qm init
  git -C "$YAY_REPO" switch -q -c docs/roadmap-test
  out="$("$YAYH" roadmap branch)"
  assert_contains "$out" "migrate	docs/roadmap/ sprint files -> version files"
  assert_ok test -f "$YAY_REPO/docs/roadmap/sprints.md"
  assert_exit 1 test -f "$YAY_REPO/docs/roadmap/sprint-1.md"
  assert_not_contains "$("$YAYH" roadmap branch)" "migrate"
}
