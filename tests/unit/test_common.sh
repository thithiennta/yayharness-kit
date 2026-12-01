# slug, version, sha256, CLI dispatch

test_slug_basic() {
  assert_eq "coupon-field-disappears" "$("$YAYH" slug "Coupon Field — disappears!!")"
  assert_eq "a-b" "$("$YAYH" slug "  --A   b--  ")"
}

test_slug_truncates_to_50_without_trailing_dash() {
  local s; s="$("$YAYH" slug "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa bbbbbbb")"
  assert_eq "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" "$s"
}

test_version_matches_plugin_json() {
  local want; want="$(sed -n 's/.*"version": "\(.*\)".*/\1/p' "$KIT/.claude-plugin/plugin.json")"
  assert_eq "$want" "$("$YAYH" version)"
}

test_unknown_command_exits_2() {
  assert_exit 2 "$YAYH" nope
}

test_help_lists_every_group() {
  local h; h="$("$YAYH" help)"
  for g in config slug "id next" "fm get" "manifest status" "git worktree"; do assert_contains "$h" "$g"; done
}

# Under `set -o pipefail`, `producer | head` and `producer | grep -q` can fail
# the whole pipeline when the consumer exits early (SIGPIPE) - this bit the kit
# four times. Use `sed -n '1,Np'` and yay_in_list / case instead.
test_no_early_exit_consumers_in_pipes() {
  local hits
  hits="$(grep -nE '(^|[^|])\|[[:space:]]*head([[:space:]]|$)' "$KIT"/lib/*.sh "$KIT"/hooks/*.sh "$KIT"/bin/yayh || true)"
  assert_eq "" "$hits" "pipes into head"
  hits="$(grep -nE '(^|[^|])\|[[:space:]]*grep[[:space:]]+-[a-zA-Z]*q' "$KIT"/lib/*.sh "$KIT"/hooks/*.sh "$KIT"/bin/yayh | grep -v "printf '%s'" | grep -v "printf ' %s" | grep -vE ':[0-9]+:[[:space:]]*#' || true)"
  assert_eq "" "$hits" "pipes into grep -q (single printf producers are safe)"
}

test_temp_files_stay_in_tmpdir() {
  # A sandbox only allows $TMPDIR; macOS mktemp ignores it without a template.
  local hits d f
  hits="$(grep -nE '(^|[^_a-z])mktemp' "$KIT"/lib/*.sh "$KIT"/hooks/*.sh "$KIT"/bin/yayh | grep -v 'yay_mktemp' | grep -vE ':[0-9]+:[[:space:]]*#' || true)"
  assert_eq "" "$hits" "bare mktemp: use yay_mktemp"
  d="$(mktemp -d "${TMPDIR:-/tmp}/t.XXXXXX")"
  f="$(TMPDIR="$d" bash -c ". '$KIT/lib/common.sh'; yay_mktemp")"
  assert_contains "$f" "$d/yay."
  assert_file "$f"
  f="$(TMPDIR="$d" bash -c ". '$KIT/lib/common.sh'; yay_mktemp -d")"
  assert_ok test -d "$f"
  assert_eq "$d/xcrun_db" "$(TMPDIR="$d" bash -c "unset xcrun_db; . '$KIT/lib/common.sh'; printf %s \"\$xcrun_db\"")"
  rm -rf "$d"
}

test_yay_git_routes_git_calls() {
  local d; d="$(mktemp -d "${TMPDIR:-/tmp}/t.XXXXXX")"
  printf '#!/bin/sh\necho fake-git "$@"\n' > "$d/g"; chmod +x "$d/g"
  assert_eq "fake-git rev-parse" "$(YAY_GIT="$d/g" bash -c ". '$KIT/lib/common.sh'; git rev-parse")"
  assert_eq "file" "$(env -u YAY_GIT bash -c ". '$KIT/lib/common.sh'; type -t git")"
  rm -rf "$d"
}

test_gh_logged_in_ignores_a_broken_inactive_account() {
  local bin; bin="$(mktemp -d "${TMPDIR:-/tmp}/ghbin.XXXXXX")"
  # gh 2.40+: plain `auth status` fails when any account's token is bad; --active passes.
  printf '#!/bin/sh\ncase "$*" in "auth status --active") exit 0 ;; "auth status") exit 1 ;; esac\nexit 3\n' > "$bin/gh"; chmod +x "$bin/gh"
  assert_ok env PATH="$bin:$PATH" bash -c ". '$KIT/lib/common.sh'; yay_gh_logged_in"
  # older gh without --active: falls back to plain `auth status`.
  printf '#!/bin/sh\ncase "$*" in "auth status") exit 0 ;; esac\nexit 1\n' > "$bin/gh"
  assert_ok env PATH="$bin:$PATH" bash -c ". '$KIT/lib/common.sh'; yay_gh_logged_in"
  printf '#!/bin/sh\nexit 1\n' > "$bin/gh"
  assert_fails env PATH="$bin:$PATH" bash -c ". '$KIT/lib/common.sh'; yay_gh_logged_in"
  rm -rf "$bin"
}
