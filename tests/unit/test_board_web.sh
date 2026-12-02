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
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/jump")" '"result":"jumped"'
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2:brief"}' "$B/api/session/start")"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","id":"R-2"}' "$B/api/session/stop")" '"result":"stopped"'
  assert_not_contains "$(cat "$T_TMP/tmux.windows")" "alpha/R-2" "the window is gone"
  local root; root="$(cd "$p/alpha" && pwd -P)"; mkdir -p "$YAY_HOME/sessions"
  printf 's9\t%s\talpha\tmain\t%s\tR-2\t%%1\twaiting\t%s\tPick one\n' "$root" "$root" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$YAY_HOME/sessions/s9.tsv"
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/sessions")" '{"session":"s9","repo":"'"$root"'","item":"R-2","state":"waiting"'
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/sessions")" '"note":"Pick one"'
  _web_stop
}

test_board_web_roadmap_edits_overlay_and_save() {
  command -v node >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || { _pass; return; }
  local p B out; p="$(_bpeers)"; PATH="$(_gh_stub 1):$PATH"
  _web "$(cd "$p/alpha" && pwd -P)"; B="http://127.0.0.1:$PORT"
  _post() { curl -s -H "X-Yay-Token: $TOK" -d "$2" "$B$1"; }
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","op":"retarget","id":"R-1","target":"1.0; rm"}' "$B/api/roadmap")"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","op":"add","title":"a\nb","sprint":"1","size":"S"}' "$B/api/roadmap")"
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","op":"move","id":"R-99","sprint":"later"}' "$B/api/roadmap")" "a failing edit"
  assert_contains "$(_post /api/roadmap '{"repo":"alpha","op":"move","id":"R-2","sprint":"later"}')" '"ok":true'
  assert_contains "$(_post /api/roadmap '{"repo":"alpha","op":"add","title":"Gift box","sprint":"1","size":"S","why":"","acceptance":""}')" '"id":"R-5"'
  out="$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board")"
  assert_contains "$out" '"sprint":"later","id":"R-2"'
  assert_contains "$out" '"dirty":true'
  assert_contains "$out" '"id":"R-5","stage":"todo"'
  assert_contains "$out" '"label":"R-2 to Later"'
  assert_eq 400 "$(_code -H "X-Yay-Token: $TOK" -d '{"repo":"alpha","op":"drop","id":"R-3","note":"a\\n- status: done"}' "$B/api/roadmap")" "backslashes"
  YAY_REPO="$p/alpha" "$YAYH" board edit alpha retarget R-1 1.3.0 >/dev/null
  assert_contains "$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board")" '"label":"R-1 targets 1.3.0"' "a CLI edit shows on the page"
  out="$(_post /api/roadmap/save '{"repo":"alpha"}')"
  assert_contains "$out" '"skipped":"no origin remote"'
  out="$(curl -s -H "X-Yay-Token: $TOK" "$B/api/board")"
  assert_contains "$out" '"pending":[]'
  assert_contains "$out" '"tags":["Saved on docs branch"]'
  assert_contains "$(_post /api/roadmap/save '{"repo":"alpha"}')" '"skipped":"no origin remote"' "an unpushed save is retried"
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
