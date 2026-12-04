#!/usr/bin/env bash
# SessionStart, UserPromptSubmit, Notification, PreToolUse (AskUserQuestion), PostToolUse,
# Stop, SessionEnd: record where each Claude session in a yay repo works and what it's doing,
# for `yayh board` and `yayh session`. One line per session in $YAY_HOME/sessions/<id>.tsv:
# session repo slug branch cwd item pane state updated note since: note is what a waiting session
# asks, since is when it entered its state, and the file's mtime is its last activity.
# Never blocks: always exits 0.
. "$(dirname "$0")/_hook.sh"
trap 'rm -f "$HOOK_IN"; exit 0' EXIT
sid="$(hook_get session_id)"; ev="$(hook_get hook_event_name)"
case "$sid" in ""|*/*|.*) exit 0 ;; esac
f="$(yay_home)/sessions/$sid.tsv"
# _ask -> the first question and its options on one line: "Which way? A / B (+1 more)".
_ask() {
  local q n
  q="$(hook_get tool_input.questions)"; n="$(printf '%s\n' "$q" | grep -c . || true)"
  q="$(printf '%s\n' "$q" | sed -n 1p)"
  printf '%s%s%s\n' "$(printf '%s' "$q" | sed -nE 's/.*"question":[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p')" \
    "$(printf '%s' "$q" | grep -oE '"label":[[:space:]]*"([^"\\]|\\.)*"' | sed -E 's/^"label":[[:space:]]*"//; s/"$//' | awk 'NR == 1 { printf " %s", $0; next } { printf " / %s", $0 }')" \
    "$([ "${n:-0}" -gt 1 ] && printf ' (+%s more)' "$((n - 1))")"
}
note=-
case "$ev" in
  SessionStart|UserPromptSubmit) state=running ;;
  # A tool ran: the session is active. Only one that was waiting on a permission changes state.
  PostToolUse)
    [ -f "$f" ] || exit 0
    [ "$(cut -f8 "$f")" = waiting ] || { touch "$f"; exit 0; }
    state=running ;;
  PreToolUse) [ "$(hook_get tool_name)" = AskUserQuestion ] || exit 0; state=waiting; note="$(_ask)" ;;
  # A turn that ended and sits idle also notifies ("waiting for your input"): that's idle.
  Notification)
    case "$(hook_get notification_type)|$(hook_get message)" in
      idle_prompt*|*"waiting for your input"*) state=idle ;;
      *) state=waiting; note="$(hook_get message)"
         # A question already says what it asks: the permission notice it raises doesn't replace it.
         [ ! -f "$f" ] || [ "$(cut -f8 "$f")" != waiting ] || [ "$(cut -f10 "$f")" = - ] || note="$(cut -f10 "$f")" ;;
    esac ;;
  Stop) state=idle ;;
  SessionEnd) state=ended ;;
  *) exit 0 ;;
esac
# A board session's window title shows its state: ● working, ? needs you, ✓ your turn.
if [ -n "${TMUX_PANE:-}" ] && command -v tmux >/dev/null 2>&1; then
  t="$(tmux show-options -p -t "$TMUX_PANE" -qv @yay_title 2>/dev/null || true)"
  case "$state" in running) i="●" ;; waiting) i="?" ;; idle) i="✓" ;; *) i="" ;; esac
  [ -z "$t" ] || tmux select-pane -t "$TMUX_PANE" -T "${i:+$i }$t" 2>/dev/null || true
fi
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
note="$(printf '%s' "$note" | tr '\t\r\n' '   ' | sed 's/\\"/"/g')"; [ -n "$note" ] || note=-
if [ -f "$f" ] && [ "$ev" != SessionStart ]; then
  awk -F '\t' -v OFS='\t' -v s="$state" -v t="$now" -v n="$note" 'NR == 1 { if ($8 != s || $11 == "") $11 = t; $8 = s; $9 = t; $10 = n; print }' "$f" > "$f.$$" && mv "$f.$$" "$f"
  exit 0
fi
[ "$ev" != PostToolUse ] || exit 0
cwd="$(hook_get cwd)"; [ -n "$cwd" ] || cwd="$PWD"
hook_use_repo "$cwd"
mkdir -p "$(dirname "$f")" 2>/dev/null || exit 0
repo="$(yay_main_checkout "$ROOT" 2>/dev/null || (cd "$ROOT" && pwd -P))"
branch="$(git -C "$ROOT" symbolic-ref --short -q HEAD 2>/dev/null || echo -)"
item="${YAY_ITEM:-}"; [ -n "$item" ] || item="$(yay_branch_id "$branch" 2>/dev/null || echo -)"
slug="${YAY_REPO_SLUG:-}"; [ -n "$slug" ] || slug="$(yay_plugin_slug "$repo")"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$sid" "$repo" "$slug" "$branch" "$(cd "$cwd" 2>/dev/null && pwd -P || echo "$cwd")" \
  "$item" "${TMUX_PANE:--}" "$state" "$now" "$note" "$now" > "$f.$$" && mv "$f.$$" "$f"
# Files of sessions silent for a week go when a new one starts, board or not (as `session list` does).
[ "$ev" != SessionStart ] || find "$(dirname "$f")" -name '*.tsv' -type f -mtime +7 -delete 2>/dev/null
