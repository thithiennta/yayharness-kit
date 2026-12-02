#!/usr/bin/env bash
# SessionStart: load the kit's code rules into every yay repo session, say where the
# work stands (yayh status), and tell Claude when this repo's harness is older than
# the kit. Stdout becomes context.
. "$(dirname "$0")/_hook.sh"
. "$YAY_LIB_DIR/harness.sh"
cwd="$(hook_get cwd)"; [ -n "$cwd" ] || cwd="$PWD"
hook_use_repo "$cwd"
# Xcode's /usr/bin/git caches xcrun under /var/folders, which a sandbox blocks: point
# the session's Bash commands at their own TMPDIR (expanded when each command runs).
# The /usr/bin/git stub can't find Xcode inside a sandbox, and the sandbox hides the real
# binary from PATH lookup, but runs it by its full path. When git resolves to the stub,
# call that binary (found here, outside the sandbox) through YAY_GIT; lib/common.sh
# does the same for yayh. The stub only forwards to that same binary.
if [ -n "${CLAUDE_ENV_FILE:-}" ] && [ "$(uname -s)" = Darwin ] && ! grep -qs 'xcrun_db' "$CLAUDE_ENV_FILE"; then
  # shellcheck disable=SC2016
  printf '%s\n' 'export xcrun_db="${xcrun_db:-${TMPDIR:-/tmp}/xcrun_db}"' >> "$CLAUDE_ENV_FILE"
  dev="$(xcode-select -p 2>/dev/null || true)"
  # shellcheck disable=SC2016
  [ -z "$dev" ] || [ "$dev" = / ] \
    || printf 'case "$(command -v git)" in /usr/bin/git) export YAY_GIT="%s/usr/bin/git"; git() { "$YAY_GIT" "$@"; } ;; esac\n' "$dev" >> "$CLAUDE_ENV_FILE"
fi
# The rules ship with the plugin rather than as a synced repo file, so every yay repo
# follows the installed kit's rules without waiting for /yay:harness-update.
echo "yay code rules (loaded by the yay plugin for this repo):"
sed -e '1,/^$/d' "$YAY_KIT_ROOT/reference/code-rules.md"
echo
echo "yay asking rules (loaded by the yay plugin for this repo):"
sed -e '1,/^$/d' "$YAY_KIT_ROOT/reference/asking.md"
echo
echo "yay reporting rules (loaded by the yay plugin for this repo):"
sed -e '1,/^$/d' "$YAY_KIT_ROOT/reference/reporting.md"
# Where this session picks up: the branch's own work, else the most urgent work in flight.
work="$("$YAY_KIT_ROOT/bin/yayh" status 2>/dev/null || true)"
if [ -n "$work" ]; then
  printf '%s\n' "$work" | awk -F '\t' '
    NR == 1 && $1 == "here" { printf "yay: this branch is %s \"%s\" (%s). Next: %s\n", $2, $5, $3, $4; exit }
    NR == 1 { print "yay: work in flight (`yayh status` lists all of it, `yayh next` gives the next command):" }
    NR <= 3 { printf "- %s %s (%s, %s): %s\n", $2, $5, $1, $3, $4 }'
fi
# Test sites of finished work (checkout gone, branch merged) fill the disk: remove them
# in the background at most every 12 hours, and say what the last run removed.
if [ "${YAY_CLEANUP_AUTO:-1}" != 0 ]; then
  . "$YAY_LIB_DIR/cleanup.sh"
  last="$(yay_cleanup_state_dir)/cleanup.last"
  if [ -f "$last" ]; then
    IFS="$(printf '\t')" read -r cday cn < "$last" || true
    echo "yay: the automatic cleanup removed ${cn:-some} test site(s) of finished work on ${cday:-a past day} (merged branches, deleted worktrees). \`yayh cleanup\` shows what's left; /yay:cleanup removes stale ones."
    rm -f "$last"
  fi
  if yay_cleanup_due; then
    ( nohup "$YAY_KIT_ROOT/bin/yayh" cleanup --auto >/dev/null 2>&1 & ) >/dev/null 2>&1
  fi
fi
st="$(yay_harness_status)"
case "$st" in
  outdated*) echo "yay: this repo's harness is ${st#outdated } (kit-owned files are older than the installed yay plugin). Suggest running /yay:harness-update before other work." ;;
  no-manifest) echo "yay: .yay/config.json exists but .yay/manifest.json doesn't. Suggest /yay:harness-update to install the kit files." ;;
esac
exit 0
