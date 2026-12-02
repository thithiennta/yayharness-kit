#!/usr/bin/env bash
# SessionStart, UserPromptSubmit, Notification, Stop, SessionEnd: record where each
# Claude session in a yay repo works and what it's doing, for `yayh board` and
# `yayh session`. One line per session in $YAY_HOME/sessions/<id>.tsv:
# session repo slug branch cwd item pane state updated. Never blocks: always exits 0.
. "$(dirname "$0")/_hook.sh"
trap 'rm -f "$HOOK_IN"; exit 0' EXIT
sid="$(hook_get session_id)"; ev="$(hook_get hook_event_name)"
case "$sid" in ""|*/*|.*) exit 0 ;; esac
case "$ev" in
  SessionStart|UserPromptSubmit) state=running ;;
  Notification) state=waiting ;;
  Stop) state=idle ;;
  SessionEnd) state=ended ;;
  *) exit 0 ;;
esac
cwd="$(hook_get cwd)"; [ -n "$cwd" ] || cwd="$PWD"
hook_use_repo "$cwd"
dir="${YAY_HOME:-$HOME/.yay}/sessions"; f="$dir/$sid.tsv"
mkdir -p "$dir" 2>/dev/null || exit 0
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
if [ -f "$f" ] && [ "$ev" != SessionStart ]; then
  awk -F '\t' -v OFS='\t' -v s="$state" -v t="$now" 'NR == 1 { $8 = s; $9 = t; print }' "$f" > "$f.$$" && mv "$f.$$" "$f"
  exit 0
fi
common="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
case "$common" in */.git) repo="$(cd "${common%/.git}" && pwd -P)" ;; *) repo="$(cd "$ROOT" && pwd -P)" ;; esac
branch="$(git -C "$ROOT" symbolic-ref --short -q HEAD 2>/dev/null || echo -)"
item="${YAY_ITEM:-}"; [ -n "$item" ] || item="$(yay_branch_id "$branch" 2>/dev/null || echo -)"
slug="${YAY_REPO_SLUG:-}"; [ -n "$slug" ] || slug="$(yay_config_get plugin.slug 2>/dev/null || basename "$repo")"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$sid" "$repo" "$slug" "$branch" "$(cd "$cwd" 2>/dev/null && pwd -P || echo "$cwd")" \
  "$item" "${TMUX_PANE:--}" "$state" "$now" > "$f.$$" && mv "$f.$$" "$f"
