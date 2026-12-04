# board --web: the kanban server answers only locally, only with the token, only checked input

. "$ROOT/tests/unit/test_board.sh"
. "$ROOT/tests/unit/test_session.sh"

_web() { # <repo> [port] -> starts the server, sets PORT and TOK; stop with _web_stop
  PORT=${2:-$(( 30000 + RANDOM % 20000 ))}; TOK="t$RANDOM$RANDOM$RANDOM"
  YAY_BOARD_TOKEN="$TOK" YAY_BOARD_YAYH="$YAYH" YAY_REPO="$1" node "$KIT/board/server.js" --port="$PORT" > "$T_TMP/srv.log" 2>&1 &
  SRV=$!
  local i; for i in $(seq 1 50); do curl -s -o /dev/null "127.0.0.1:$PORT/" && return 0; sleep 0.1; done
  _fail "server did not start: $(cat "$T_TMP/srv.log")"
}
_web_stop() { kill "$SRV" 2>/dev/null; wait "$SRV" 2>/dev/null; }
_code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

test_board_web_guards_every_api_call() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_eq 401 "$(_code "$B/api/board")" "no token"
  assert_eq 401 "$(_code -H "X-Yay-Token: nope" "$B/api/board")" "wrong token"
  assert_eq 403 "$(_code -H "X-Yay-Token: $TOK" -H "Origin: http://evil.example" "$B/api/board")" "foreign origin"
  assert_eq 403 "$(_code -H "X-Yay-Token: $TOK" -H "Host: evil.example:$PORT" "$B/api/board")" "rebound host"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-1;rm"}' "$B/api/session/start")" "bad id"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"../alpha","id":"R-1"}' "$B/api/session/start")" "bad repo"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","pr":"1 --web"}' "$B/api/pr")" "bad PR"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" "$B/api/board?repos=a;b")" "bad repos"
  local out; out="$(curl -s -H "X-Yay-Token: $TOK" -H "Origin: http://127.0.0.1:$PORT" "$B/api/board?repos=beta")"
  assert_contains "$out" '"home":"alpha"'
  assert_contains "$out" '"id":"R-1","stage":"continue"'
  assert_contains "$out" '"repo":"beta"'
  assert_contains "$out" '"slug":"beta"'
  assert_contains "$(curl -s "$B/")" "window.YAY_API=1"
  _web_stop
  assert_exit 1 "$YAYH" board --web --port=99999
  assert_exit 1 "$YAYH" board --web --port=00
}

test_board_web_starts_a_session_through_yayh() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/start")" '"result":"started","attach":"tmux -CC attach -t yay-alpha-R-2"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/jump")" '"result":"jumped"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2","replace":true}' "$B/api/session/start")" '"result":"started"' "the next step replaces the window"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2:brief"}' "$B/api/session/start")"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/stop")" '"result":"stopped"'
  assert_not_contains "$(cat "$T_TMP/tmux.windows")" "alpha/R-2" "the window is gone"
  local root; root="$(cd "$p/alpha" && pwd -P)"; mkdir -p "$YAY_HOME/sessions"
  printf 's9\t%s\talpha\tmain\t%s\tR-2\t%%1\twaiting\t%s\tPick one\n' "$root" "$root" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$YAY_HOME/sessions/s9.tsv"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/sessions")" '{"session":"s9","repo":"'"$root"'","item":"R-2","state":"waiting"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/sessions")" '"note":"Pick one"'
  _web_stop
}

test_board_web_runs_a_sprint_through_yayh() { # P-11
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","mode":"ship","sprint":1}' "$B/api/run")" "bad mode"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","mode":"brainstorm","sprint":"1;x"}' "$B/api/run")" "bad sprint"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","mode":"brainstorm","target":"v1"}' "$B/api/run")" "bad target"
  out="$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","mode":"brainstorm","sprint":1}' "$B/api/run")"
  assert_contains "$out" '{"id":"R-2","title":"Gift wrap"}'
  assert_not_contains "$(cat "$T_TMP/tmux.log" 2>/dev/null)" "session run --loop" "a preview starts nothing"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","mode":"brainstorm","sprint":1,"yes":true}' "$B/api/run")" '"ok":true'
  assert_contains "$(cat "$T_TMP/tmux.log")" "session run --loop"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board?fresh=1")" '"run":{"repo":"alpha","mode":"brainstorm","scope":"sprint=1"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"id":"R-2"}' "$B/api/run/skip")" 'isn'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -X POST "$B/api/run/stop")" '"ok":true'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -X POST "$B/api/run/continue")" '"ok":true'
  # P-13: the run's journal, newest last, at most 50 lines.
  mkdir -p "$YAY_HOME/runs"
  for n in $(seq 1 55); do printf '2026-12-04T10:%02d:00Z\tR-2\tbrainstorm\t-\tfree\tbrainstorm\tauto\tline %s\n' "$((n % 60))" "$n"; done > "$YAY_HOME/runs/alpha.log"
  out="$(curl -s -H "X-Yay-Token: $TOK" "$B/api/run/log")"
  assert_contains "$out" '{"time":"2026-12-04T10:55:00Z","id":"R-2","stage":"brainstorm","pr":"-","session":"free","action":"brainstorm","kind":"auto","reason":"line 55"}'
  assert_not_contains "$out" '"line 5"' "only the last 50"
  assert_eq 401 "$(_code "$B/api/run/log")" "the token is needed"
  _web_stop
}

test_board_web_through_tailscale_only_for_this_machines_user() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B H=mac.tail1.ts.net; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  PORT=$(( 30000 + RANDOM % 20000 )); TOK="t$RANDOM$RANDOM"
  YAY_BOARD_HOST="$H" YAY_BOARD_TS_LOGIN=me@example.com YAY_BOARD_TOKEN="$TOK" YAY_BOARD_YAYH="$YAYH" YAY_REPO="$(cd "$p/alpha" && pwd -P)" \
    node "$KIT/board/server.js" --port="$PORT" > "$T_TMP/srv.log" 2>&1 &
  SRV=$!; local i; for i in $(seq 1 50); do curl -s -o /dev/null "127.0.0.1:$PORT/" && break; sleep 0.1; done
  B="http://127.0.0.1:$PORT"
  assert_contains "$(cat "$T_TMP/srv.log")" "phone	https://$H/#t=$TOK"
  assert_eq 403 "$(_code -H "X-Yay-Token: $TOK" -H "Host: $H" "$B/api/sessions")" "the tailnet name without a Tailscale user"
  assert_eq 403 "$(_code -H "X-Yay-Token: $TOK" -H "Host: $H" -H "Tailscale-User-Login: someone@else.com" "$B/api/sessions")" "another tailnet user"
  assert_eq 200 "$(_code -H "X-Yay-Token: $TOK" -H "Host: $H" -H "Tailscale-User-Login: me@example.com" -H "Origin: https://$H" "$B/api/sessions")"
  assert_eq 401 "$(_code -H "Host: $H" -H "Tailscale-User-Login: me@example.com" "$B/api/sessions")" "still needs the token"
  assert_eq 403 "$(_code -H "X-Yay-Token: $TOK" -H "Host: other.tail1.ts.net" -H "Tailscale-User-Login: me@example.com" "$B/api/sessions")" "another tailnet host"
  assert_eq 200 "$(_code -H "X-Yay-Token: $TOK" "$B/api/sessions")" "local calls work as before"
  _web_stop
}

test_board_phone_serves_through_tailscale_and_stops_it_after() {
  command -v node >/dev/null 2>&1 || { _pass; return; }
  local p d out; p="$(_bpeers)"; d="$(mktemp -d "$T_TMP/ts.XXXXXX")"
  cat > "$d/tailscale" <<EOT
#!/usr/bin/env bash
echo "\$*" >> "$T_TMP/ts.log"
case "\$1 \${2:-}" in
  "status --json") printf '{"BackendState":"Running","Self":{"DNSName":"mac.tail1.ts.net.","UserID":42},"User":{"42":{"LoginName":"me@example.com"}}}' ;;
  "serve status") echo "No serve config" ;;
esac
exit 0
EOT
  chmod +x "$d/tailscale"
  (cd "$p/alpha" && PATH="$d:$(_gh_stub 1):$PATH" exec "$YAYH" board --web --phone --port=$(( 30000 + RANDOM % 20000 ))) > "$T_TMP/phone.out" 2>&1 &
  local pid=$! i; for i in $(seq 1 50); do case "$(cat "$T_TMP/phone.out")" in *"https://mac"*) break ;; esac; sleep 0.1; done
  out="$(cat "$T_TMP/phone.out")"
  assert_contains "$out" "phone	https://mac.tail1.ts.net/#t="
  assert_contains "$(cat "$T_TMP/ts.log")" "serve --bg http://127.0.0.1:"
  kill -TERM "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  assert_contains "$(cat "$T_TMP/ts.log")" "serve --https=443 off" "stopping the board stops serving it"
  printf '#!/usr/bin/env bash\ncase "$1 ${2:-}" in "status --json") echo "{\\"BackendState\\":\\"Stopped\\"}" ;; esac\n' > "$d/tailscale"
  out="$(cd "$p/alpha" && PATH="$d:$PATH" "$YAYH" board --web --phone 2>&1)"; assert_contains "$out" "Tailscale isn't connected"
}

test_board_install_keeps_one_link_and_uninstall_removes_it() {
  command -v node >/dev/null 2>&1 || { _pass; return; }
  local p d out tok; p="$(_bpeers)"; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  printf '#!/usr/bin/env bash\necho "$*" >> "%s/launchctl.log"\n' "$T_TMP" > "$d/launchctl"; chmod +x "$d/launchctl"
  export YAY_LAUNCH_AGENTS="$T_TMP/agents"
  out="$(cd "$p/alpha" && PATH="$d:$PATH" "$YAYH" board --web --install --port=4999)"
  tok="$(cat "$YAY_HOME/board-token")"
  assert_contains "$out" "board	http://127.0.0.1:4999/#t=$tok"
  assert_eq "-rw-------" "$(ls -l "$YAY_HOME/board-token" | cut -c1-10)" "only you can read the token"
  assert_contains "$(cat "$T_TMP/agents/com.yay.board.plist")" "<string>$YAY_HOME/board-run.sh</string>"
  assert_contains "$(cat "$YAY_HOME/board-run.sh")" "board --web --repo=$(cd "$p/alpha" && pwd -P) --port=4999"
  assert_contains "$(cat "$T_TMP/launchctl.log")" "bootstrap gui/"
  (cd "$p/alpha" && PATH="$d:$PATH" "$YAYH" board --web --install --port=4999) >/dev/null
  assert_eq "$tok" "$(cat "$YAY_HOME/board-token")" "a second install keeps the link"
  assert_contains "$(PATH="$d:$PATH" "$YAYH" board --web --uninstall)" "uninstalled	com.yay.board"
  assert_no_file "$T_TMP/agents/com.yay.board.plist"
  assert_no_file "$YAY_HOME/board-token"
  assert_contains "$(cat "$T_TMP/launchctl.log")" "bootout gui/"
}

test_board_web_answers_from_the_last_board_and_keeps_it_across_restarts() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B root out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; root="$(cd "$p/alpha" && pwd -P)"
  _web "$root"; B="http://127.0.0.1:$PORT"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board?repos=all")" '"updated":'
  _web_stop
  printf '\n### R-9 Gift card\n- status: todo\n- size: S\n' >> "$p/alpha/docs/roadmap.md"
  _web "$root" "$PORT"
  out="$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board?repos=all")"
  assert_contains "$out" '"id":"R-1"' "a restart answers with the board it kept"
  assert_not_contains "$out" "Gift card" "before it reads again"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board?repos=all&fresh=1")" "Gift card" "fresh=1 waits for a new read"
  _web_stop
  assert_eq 600 "$(stat -f %Lp "$YAY_HOME/cache/board/web-$PORT.json" 2>/dev/null || stat -c %a "$YAY_HOME/cache/board/web-$PORT.json")"
}

test_board_web_retargets_through_yayh() { # P-11
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","pr":"12 --base x"}' "$B/api/pr/retarget")" "bad PR"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","pr":"12"}' "$B/api/pr/retarget")" "yayh refuses: gh can't read it"
  _web_stop
}

test_board_web_accepts_a_plan_through_yayh() {
  # P-12
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B a; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"; a="$p/alpha"
  printf -- '---\nid: P-9\ntitle: Wrap\nstatus: ready\nroadmap: R-2\naccepted:\ncreated: 2026-12-04\n---\n## Goal\nWrap.\n\n## Tasks\n- [ ] T1 Wrap - `inc/Wrap.php` (new) [size: S]\n\n## Verify\n- Wraps (unit)\n\n## Risks\nRoll back: revert.\n' > "$a/docs/plans/wrap.md"
  _web "$(cd "$a" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"P-9;rm"}' "$B/api/plan/accept")" "bad plan id"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"P-9","item":"x"}' "$B/api/plan/accept")" "bad item id"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"gamma","id":"P-9"}' "$B/api/plan/accept")" "unknown plugin"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"P-9","item":"R-2"}' "$B/api/plan/accept")" '"ok":true'
  assert_contains "$(cat "$a/docs/plans/wrap.md")" "accepted: $(date +%Y-%m-%d)"
  _web_stop
}

test_board_web_pulls_through_yayh() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"../alpha"}' "$B/api/pull")" "bad repo"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha"}' "$B/api/pull")" "yayh refuses: no origin to pull from"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board")" '"behind":{}'
  _web_stop
}
