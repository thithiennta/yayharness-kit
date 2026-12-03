# links: the generated block under an artifact's title (yayh links, fm set, artifact new, brief new)

_lrepo() { # merged fixture with a GitHub origin and one roadmap item, R-12
  local d; d="$(fixture_repo bare merged)" || return 1
  git -C "$d" remote remove origin 2>/dev/null || true
  git -C "$d" remote add origin git@github.com:acme/yaycheckout.git
  mkdir -p "$d/docs"; rm -rf "$d/docs/roadmap"
  printf -- '---\nhorizon: 2027-01-01\nsprint_length: 2w\n---\n# Roadmap\n\n## Later\n\n### R-12 Express checkout: buttons (v2)\n- status: todo\n- size: M\n' > "$d/docs/roadmap.md"
  printf '%s\n' "$d"
}

test_new_artifacts_link_their_sources() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local b p
  b="$("$YAYH" artifact new brainstorm "Express checkout" from=R-12)"
  p="$("$YAYH" artifact new plan "Express checkout" from=BS-1 roadmap=R-12)"
  assert_contains "$(cat "$YAY_REPO/$b")" "[R-12](../roadmap.md#r-12-express-checkout-buttons-v2)"
  assert_contains "$(cat "$YAY_REPO/$p")" "[BS-1](../brainstorms/${b##*/}) · [R-12](../roadmap.md#r-12-express-checkout-buttons-v2)"
  # the block sits right under the title, with blank lines around it
  assert_eq "# P-1 Express checkout||<!-- yay:links -->" "$(grep -A2 '^# P-1' "$YAY_REPO/$p" | paste -sd'|' -)"
  assert_eq "<!-- /yay:links -->||## Goal" "$(grep -A2 '^<!-- /yay:links' "$YAY_REPO/$p" | paste -sd'|' -)"
}

test_fm_set_adds_branch_then_pr() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local p; p="$("$YAYH" artifact new plan "Express checkout")"
  assert_not_contains "$(cat "$YAY_REPO/$p")" "yay:links"
  "$YAYH" fm set "$YAY_REPO/$p" branch feat/p-1-express
  assert_contains "$(cat "$YAY_REPO/$p")" "[branch \`feat/p-1-express\`](https://github.com/acme/yaycheckout/tree/feat/p-1-express)"
  "$YAYH" fm set "$YAY_REPO/$p" pr 136
  assert_contains "$(cat "$YAY_REPO/$p")" "[PR #136](https://github.com/acme/yaycheckout/pull/136)"
  assert_not_contains "$(cat "$YAY_REPO/$p")" "/tree/"
  assert_eq 1 "$(grep -c '^<!-- yay:links -->$' "$YAY_REPO/$p")"
  # the front-matter stays plain data
  assert_eq 136 "$("$YAYH" fm get "$YAY_REPO/$p" pr)"
  # other keys don't touch the block; a refresh is idempotent
  cp "$YAY_REPO/$p" "$T_TMP/before"
  "$YAYH" fm set "$YAY_REPO/$p" status ready
  assert_eq "unchanged	$p" "$("$YAYH" links P-1)"
  assert_eq "$(sed '/^status:/d' "$T_TMP/before")" "$(sed '/^status:/d' "$YAY_REPO/$p")"
}

test_brief_links_and_plans_link_the_brief() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local f p; f="$("$YAYH" brief new R-12)"
  assert_contains "$(cat "$YAY_REPO/$f")" "[R-12](../roadmap.md#r-12-express-checkout-buttons-v2)"
  assert_not_contains "$(cat "$YAY_REPO/$f")" "R-12 brief"
  p="$("$YAYH" artifact new plan "Express checkout" roadmap=R-12)"
  assert_contains "$(cat "$YAY_REPO/$p")" "[R-12 brief](../briefs/${f##*/})"
}

test_issue_and_unknown_ids() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local b; b="$("$YAYH" artifact new brainstorm "Coupon" from="#241")"
  assert_contains "$(cat "$YAY_REPO/$b")" "[#241](https://github.com/acme/yaycheckout/issues/241)"
  b="$("$YAYH" artifact new brainstorm "Other" from=R-99)"
  assert_not_contains "$(cat "$YAY_REPO/$b")" "yay:links"
}

test_all_and_check() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local b; b="$("$YAYH" artifact new brainstorm "Express checkout" from=R-12)"
  "$YAYH" links --all --check >/dev/null; assert_eq 0 $?
  # a hand-written file without the block is stale until --all writes it
  printf -- '---\nid: BS-7\ntitle: Old\nstatus: open\nfrom: R-12\n---\n# BS-7 Old\n\nBody.\n' > "$YAY_REPO/docs/brainstorms/old.md"
  cp "$YAY_REPO/docs/brainstorms/old.md" "$T_TMP/old"
  assert_exit 1 "$YAYH" links --all --check
  assert_eq "$(cat "$T_TMP/old")" "$(cat "$YAY_REPO/docs/brainstorms/old.md")"
  assert_contains "$("$YAYH" links --all)" "updated	docs/brainstorms/old.md"
  assert_eq "# BS-7 Old||<!-- yay:links -->|[R-12](../roadmap.md#r-12-express-checkout-buttons-v2)|<!-- /yay:links -->||Body." \
    "$(sed -n '/^# BS-7/,$p' "$YAY_REPO/docs/brainstorms/old.md" | paste -sd'|' -)"
  "$YAYH" links --all --check >/dev/null; assert_eq 0 $?
}

test_no_origin_keeps_local_links_only() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  git -C "$YAY_REPO" remote remove origin
  local p; p="$("$YAYH" artifact new plan "Express checkout" roadmap=R-12)"
  "$YAYH" fm set "$YAY_REPO/$p" pr 5
  assert_not_contains "$(cat "$YAY_REPO/$p")" "PR #5"
  assert_contains "$(cat "$YAY_REPO/$p")" "[R-12](../roadmap.md#"
}

test_checks_warn_on_artifact_paths_in_backticks() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local p out; p="$("$YAYH" artifact new plan "Express checkout")"; : > "$YAY_REPO/docs/plans/other.md"
  cat >> "$YAY_REPO/$p" <<'EOF'
See `docs/brainstorms/2026-11-01-x.md` for the options.
EOF
  # a docs path inside ## Tasks is a file to edit, not a reference
  sed -i.bak 's|^## Tasks$|## Tasks\n- [ ] T1 Update `docs/plans/other.md` (no files)|' "$YAY_REPO/$p" && rm -f "$YAY_REPO/$p.bak"
  out="$("$YAYH" plan check "$p" 2>&1 || true)"
  assert_contains "$out" "warn: \`docs/brainstorms/2026-11-01-x.md\` is a path in backticks"
  assert_not_contains "$out" "docs/plans/other.md"
}

test_a_filled_brief_with_links_passes_check_and_renders() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  local f; f="$("$YAYH" brief new R-12)"
  "$YAYH" fm set "$YAY_REPO/$f" item R-12
  awk '/^## In one line/{exit} {print}' "$YAY_REPO/$f" > "$T_TMP/head"
  cat "$T_TMP/head" - > "$YAY_REPO/$f" <<'EOF'
## In one line
Shoppers can pay with Apple Pay or Google Pay from the product page in one click.

## Problem
- 9 support tickets this year asked for faster checkout

## What the user sees
1. On a product page the shopper sees "Buy with Apple Pay"
2. Paying skips the cart and checkout pages

## Rules and edge cases
- Hidden when the gateway is off

## Out of scope
- Subscriptions

## Done when
- [ ] The button shows on a product page
- [ ] Paying places the order
- [ ] The button is hidden when the gateway is off

## Open questions
None
EOF
  assert_contains "$(cat "$YAY_REPO/$f")" "[R-12](../roadmap.md#"
  assert_eq "" "$("$YAYH" brief check R-12 2>&1)"
  assert_not_contains "$("$YAYH" brief render R-12 --text)" "yay:links"
}

test_version_lists_link_items_and_briefs() {
  export YAY_REPO; YAY_REPO="$(_lrepo)"
  "$YAYH" roadmap set R-12 target 1.5.0 >/dev/null
  "$YAYH" roadmap split >/dev/null
  "$YAYH" brief new R-12 >/dev/null
  assert_contains "$(cat "$YAY_REPO/docs/roadmap/v1.5.0.md")" \
    "| [R-12](later.md#r-12-express-checkout-buttons-v2) · [brief](../briefs/R-12-express-checkout-buttons-v2.md) | Express checkout: buttons (v2) |"
}
