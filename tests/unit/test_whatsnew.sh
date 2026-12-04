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
