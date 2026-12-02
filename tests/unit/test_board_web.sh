# board --web: the kanban server answers only locally, only with the token, only checked input

. "$ROOT/tests/unit/test_board.sh"
. "$ROOT/tests/unit/test_session.sh"

_web() { # <repo> -> starts the server, sets PORT and TOK; stop with _web_stop
  PORT=$(( 30000 + RANDOM % 20000 )); TOK="t$RANDOM$RANDOM$RANDOM"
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
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/start")" '"result":"started","attach":"tmux -CC attach -t yay"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2:brief"}' "$B/api/session/start")" '"result":"started"'
  assert_contains "$(cat "$T_TMP/tmux.log")" "/yay:roadmap\\ --brief=R-2"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2:brief"}' "$B/api/session/jump")" '"result":"jumped"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/stop")" '"result":"stopped"'
  assert_eq "alpha/R-2-brief" "$(grep brief "$T_TMP/tmux.windows")" "stopping R-2 leaves its brief window"
  local root; root="$(cd "$p/alpha" && pwd -P)"; mkdir -p "$YAY_HOME/sessions"
  printf 's9\t%s\talpha\tmain\t%s\tR-2\t%%1\twaiting\t2026-12-02T10:00:00Z\n' "$root" "$root" > "$YAY_HOME/sessions/s9.tsv"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/sessions")" '{"session":"s9","repo":"'"$root"'","item":"R-2","state":"waiting"'
  _web_stop
}
