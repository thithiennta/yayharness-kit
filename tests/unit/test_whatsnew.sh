# /yay:whats-new: items, prev, prepare, check, render (P-14)

_wrepo() { # configured fixture, tagged v1.2.3, notes for 1.3.0
  local d; d="$(fixture_repo legacy-rich configured)" || return 1
  git -C "$d" tag v1.2.3 2>/dev/null || true
  mkdir -p "$d/docs/releases"
  cat > "$d/docs/releases/1.3.0.md" <<'EOF'
---
version: 1.3.0
---
Rate from the email.

## New
- Shoppers tap a star in the review email and their rating is saved. <!-- P-4 R-2 -->
- A step-by-step review form. (Pro) <!-- P-5 -->

## Improved
- Reviews load faster.

## Fixed
- The review form shows for every order again. <!-- P-4 B-7 -->
EOF
  printf '%s\n' "$d"
}

test_items_reads_id_comments() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  local out; out="$("$YAYH" whats-new items 1.3.0)"
  assert_contains "$out" "$(printf 'feature\tP-4\tFree & Pro\tShoppers tap a star in the review email and their rating is saved.')"
  assert_contains "$out" "$(printf 'feature\tP-5\tPro\tA step-by-step review form.')"
  assert_contains "$out" "$(printf 'feature\tTODO\tFree & Pro\tReviews load faster.')"
  assert_contains "$out" "$(printf 'fix\tB-7\tFree & Pro\tThe review form shows for every order again.')"
  assert_eq 4 "$(printf '%s\n' "$out" | grep -c .)"
  assert_exit 3 "$YAYH" whats-new items 9.9.9
}

test_prev_is_the_tag_before() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  assert_eq "1.2.3" "$("$YAYH" whats-new prev 1.3.0)"
  commit_all "$YAY_REPO" "feat: x" && git -C "$YAY_REPO" tag v1.3.0
  assert_eq "1.2.3" "$("$YAYH" whats-new prev 1.3.0)"
}

test_zip_uses_the_cache() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  local z; z="$YAY_REPO/release/whats-new/zips/fixture-plugin-$("$YAYH" config get editions | grep -v -x -E 'free|lite' | sed -n 1p)-1.2.3.zip"
  mkdir -p "$(dirname "$z")"; : > "$z"
  assert_eq "$z" "$("$YAYH" whats-new zip 1.2.3)"
  assert_fails "$YAYH" whats-new zip 0.0.1
}

test_prepare_writes_shots_and_draft() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  mkdir -p "$YAY_REPO/docs/plans" "$YAY_REPO/docs/bugs"
  printf -- '---\nid: P-4\ntitle: Stars\n---\n# P-4 Stars\n\n## Verify\n- Open a review email as customer and click the third star\n- The product page shows 3 stars\n' > "$YAY_REPO/docs/plans/stars.md"
  printf -- '---\nid: B-7\ntitle: Form\n---\n# B-7 Form\n\n## Repro steps\n1. Buy twice as customer\n2. Open My Account > Reviews\n' > "$YAY_REPO/docs/bugs/form.md"
  local out d; out="$("$YAYH" whats-new prepare 1.3.0)"; d="$YAY_REPO/release/whats-new/1.3.0"
  assert_contains "$out" "$(printf 'fix\tB-7\tFree & Pro\tbefore+after')"
  assert_contains "$(cat "$d/shots.tsv")" "$(printf 'P-4\tafter\tTODO\tTODO\tTODO\tTODO\tTODO\tOpen a review email as customer and click the third star / The product page shows 3 stars')"
  assert_contains "$(cat "$d/shots.tsv")" "$(printf 'B-7\tbefore\tTODO\tTODO\tTODO\tTODO\tTODO\tBuy twice as customer / Open My Account > Reviews')"
  assert_contains "$(cat "$d/shots.tsv")" "$(printf 'item-3\tafter')"
  assert_contains "$(cat "$d/page.md")" "previous: 1.2.3"
  assert_contains "$(cat "$d/page.md")" "lead: Rate from the email."
  assert_contains "$(cat "$d/page.md")" "## TODO {#p-5} [Pro]"
  assert_contains "$(cat "$d/page.md")" "$(printf 'bug: The review form shows for every order again.\nhow: TODO\nbefore: img/B-7-before.jpg | TODO')"
  echo keep >> "$d/page.md"; "$YAYH" whats-new prepare 1.3.0 >/dev/null
  assert_contains "$(tail -1 "$d/page.md")" keep
}

test_run_refuses_todo_rows() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  "$YAYH" whats-new prepare 1.3.0 >/dev/null
  local s="$YAY_REPO/release/whats-new/1.3.0/shots.tsv" out
  assert_exit 1 "$YAYH" whats-new run 1.3.0
  out="$("$YAYH" whats-new run 1.3.0 2>&1 || true)"
  assert_contains "$out" "P-4-after"; assert_contains "$out" "B-7-before"
  awk -F'\t' -v OFS='\t' '$1 == "B-7" { $3 = "customer"; $4 = "/my-account/"; $5 = "-"; $6 = "-"; $7 = "-" } 1' "$s" > "$s.new" && mv "$s.new" "$s"
  out="$("$YAYH" whats-new run 1.3.0 --only=P-5,B-7 2>&1 || true)"
  assert_contains "$out" "P-5-after"; assert_not_contains "$out" "P-4"; assert_not_contains "$out" "B-7"
  out="$("$YAYH" whats-new run 1.3.0 --only=P-4 2>&1 || true)"
  assert_not_contains "$out" "P-5"; assert_not_contains "$out" "B-7"
}

test_run_skips_without_e2e() {
  export YAY_REPO; YAY_REPO="$(_wrepo)"
  "$YAYH" whats-new prepare 1.3.0 >/dev/null
  local s="$YAY_REPO/release/whats-new/1.3.0/shots.tsv" z
  z="$YAY_REPO/release/whats-new/zips/fixture-plugin-$("$YAYH" config get editions | grep -v -x -E 'free|lite' | sed -n 1p)-1.2.3.zip"
  mkdir -p "$(dirname "$z")"; : > "$z"
  awk -F'\t' -v OFS='\t' '$1 == "B-7" { $3 = "customer"; $4 = "/my-account/"; $5 = "-"; $6 = "-"; $7 = "-" } 1' "$s" > "$s.new" && mv "$s.new" "$s"
  assert_exit 3 "$YAYH" whats-new run 1.3.0 --only=B-7
  assert_contains "$("$YAYH" whats-new run 1.3.0 --only=B-7 || true)" "$(printf 'SKIP\twhats-new')"
}
