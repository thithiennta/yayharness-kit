# session: one tmux session per item, started on its next command in its checkout

. "$ROOT/tests/unit/test_board.sh"

_tmux_stub() { # -> dir with a tmux that keeps "session<TAB>window" lines in $T_TMP/tmux.windows and logs calls
  local d; d="$(mktemp -d "$T_TMP/bin.XXXXXX")"
  cat > "$d/tmux" <<EOT
#!/usr/bin/env bash
W="$T_TMP/tmux.windows"; echo "\$* [repo=\${YAY_REPO:-}]" >> "$T_TMP/tmux.log"
case "\$1" in
  new-session) s=""; n=""; while [ \$# -gt 0 ]; do case "\$1" in -s) s="\$2" ;; -n) n="\$2" ;; esac; shift; done; printf '%s\t%s\n' "\$s" "\$n" >> "\$W" ;;
  list-windows) [ -f "\$W" ] && cat "\$W" ;;
  kill-window) n="\${3#*:=}"; awk -F '\t' -v n="\$n" '\$2 != n' "\$W" > "\$W.t"; mv "\$W.t" "\$W" ;;
  move-window) n="\${3#*:=}"; t="\${5%:}"; awk -F '\t' -v OFS='\t' -v n="\$n" -v t="\$t" '\$2 == n { \$1 = t } { print }' "\$W" > "\$W.t"; mv "\$W.t" "\$W" ;;
  list-panes) printf '%%1\n' ;;
  capture-pane) cat "$T_TMP/pane" 2>/dev/null ;;
  has-session) [ -f "\$W" ] && awk -F '\t' -v s="\${3#=}" '\$1 == s { f = 1 } END { exit !f }' "\$W"; exit ;;
  kill-session) awk -F '\t' -v s="\${3#=}" '\$1 != s' "\$W" > "\$W.t"; mv "\$W.t" "\$W" ;;
esac
exit 0
EOT
  chmod +x "$d/tmux"; printf '%s\n' "$d"
}

test_session_start_opens_one_window_and_jumps_after() {
  local p out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  out="$("$YAYH" session start R-2)"
  assert_contains "$out" "started	alpha/R-2	$(cd "$YAY_REPO" && pwd -P)	/yay:brainstorm --from=R-2"
  assert_contains "$out" "attach	tmux -CC attach -t yay-alpha-R-2" "iTerm2 shows only this item"
  assert_contains "$(cat "$T_TMP/tmux.log")" "select-pane -t yay-alpha-R-2:=alpha/R-2 -T alpha · R-2 Gift wrap · Brainstorm" "its window says what it works on"
  assert_contains "$(cat "$T_TMP/tmux.log")" "set-option -p -t yay-alpha-R-2:=alpha/R-2 allow-set-title off"
  assert_contains "$(cat "$T_TMP/tmux.log")" "-e YAY_ITEM=R-2 -e YAY_REPO_SLUG=alpha env -u YAY_REPO -u YAY_BOARD_TOKEN -u YAY_BOARD_YAYH claude /yay:brainstorm\\ --from=R-2 [repo=]"
  assert_not_contains "$(grep '^new-' "$T_TMP/tmux.log")" "repo=/" "the board's YAY_REPO never reaches tmux"
  assert_contains "$("$YAYH" session start R-2)" "jumped	alpha/R-2"
  assert_eq 1 "$(grep -c '^new-session' "$T_TMP/tmux.log")" "one session per item"
  "$YAYH" session start R-3 >/dev/null
  assert_eq "yay-alpha-R-2	alpha/R-2
yay-alpha-R-3	alpha/R-3" "$(cat "$T_TMP/tmux.windows")" "each item in its own tmux session"
  assert_contains "$("$YAYH" session jump R-2)" "jumped	alpha/R-2"
  assert_exit 1 "$YAYH" session stop R-2
  assert_contains "$("$YAYH" session stop R-2 --yes)" "stopped	alpha/R-2"
  assert_exit 1 "$YAYH" session jump R-2
}

test_session_start_replace_runs_the_next_step_in_a_new_session() {
  local p out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  "$YAYH" session start R-2 >/dev/null
  out="$("$YAYH" session start R-2 --replace)"
  assert_contains "$out" "stopped	alpha/R-2" "the finished step's window closes"
  assert_contains "$out" "started	alpha/R-2" "and the next step starts in a new one"
  assert_eq 2 "$(grep -c '^new-session' "$T_TMP/tmux.log")"
  assert_eq "yay-alpha-R-2	alpha/R-2" "$(cat "$T_TMP/tmux.windows")" "one window per item still"
}

test_session_start_never_runs_another_items_step() {
  local p; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  assert_exit 1 "$YAYH" session start R-4
  assert_contains "$("$YAYH" session start R-4 2>&1)" "nothing left to do for R-4" "a shipped item never borrows another item's next step"
  assert_not_contains "$(cat "$T_TMP/tmux.log" 2>/dev/null)" "new-session"
}

test_session_still_finds_windows_in_the_old_shared_session() {
  local p; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  printf 'yay\tboard\nyay\talpha/R-2\n' > "$T_TMP/tmux.windows"
  assert_contains "$("$YAYH" session slots)" "slots	1	" "a window started before the update counts as working"
  assert_contains "$("$YAYH" session start R-2)" "jumped	alpha/R-2" "and isn't started twice"
  assert_contains "$("$YAYH" session start R-2)" "attach	tmux -CC attach -t yay-alpha-R-2" "opening it moves it to its own session"
  assert_eq "yay	board
yay-alpha-R-2	alpha/R-2" "$(cat "$T_TMP/tmux.windows")" "the window moved, Claude running on"
  assert_contains "$("$YAYH" session stop R-2 --yes)" "stopped	alpha/R-2"
  assert_contains "$(cat "$T_TMP/tmux.log")" "kill-window -t yay-alpha-R-2:=alpha/R-2"
}

test_session_queue_starts_up_to_the_limit_then_drains() {
  local p out root; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha" YAY_MAX_SESSIONS=1; root="$(cd "$YAY_REPO" && pwd -P)"
  out="$("$YAYH" session queue R-1 R-2)"
  assert_contains "$out" "queued	alpha/R-1"
  assert_contains "$out" "started	alpha/R-1"
  assert_not_contains "$out" "started	alpha/R-2" "one slot: R-2 waits"
  assert_contains "$("$YAYH" session slots)" "slots	1	1"
  assert_contains "$("$YAYH" session queue)" "alpha	$root	R-2	"
  assert_eq "" "$("$YAYH" session drain)" "no free slot, nothing starts"
  assert_contains "$("$YAYH" session queue R-1)" "" "already open: not queued again"
  mkdir -p "$YAY_HOME/sessions"
  printf 's1\t%s\talpha\tmain\t%s\tR-1\t%%1\twaiting\t%s\tPick one\t%s\n' "$root" "$root" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$YAY_HOME/sessions/s1.tsv"
  assert_contains "$("$YAYH" session slots)" "slots	0	1" "a session waiting for you leaves its slot"
  assert_contains "$("$YAYH" session drain)" "started	alpha/R-2"
  assert_eq "" "$(cat "$YAY_HOME/queue.tsv")" "the queue is empty"
  "$YAYH" session queue R-3 >/dev/null; "$YAYH" session queue R-1 --repo=beta >/dev/null
  assert_contains "$("$YAYH" session unqueue R-3)" "unqueued	alpha/R-3"
  assert_not_contains "$("$YAYH" session queue)" "	R-3	"
  assert_exit 1 "$YAYH" session start R-1 R-2
}

test_session_max_is_saved_per_machine_and_frees_slots() {
  local p; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX YAY_MAX_SESSIONS
  export YAY_REPO="$p/alpha"
  assert_eq 3 "$("$YAYH" session max)" "3 by default"
  "$YAYH" session max 1 >/dev/null
  assert_eq 1 "$("$YAYH" session max)"
  "$YAYH" session queue R-1 R-2 >/dev/null
  assert_contains "$("$YAYH" session slots)" "slots	1	1"
  assert_contains "$("$YAYH" session max 2)" "started	alpha/R-2" "more room starts what's queued"
  assert_eq 5 "$(YAY_MAX_SESSIONS=5 "$YAYH" session max)" "the env var wins"
  assert_exit 1 "$YAYH" session max 0
  assert_exit 1 "$YAYH" session max abc
  assert_exit 1 "$YAYH" session max 21
}

test_session_start_turns_on_remote_control_when_asked() {
  local p; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  YAY_REMOTE_CONTROL=1 "$YAYH" session start R-2 >/dev/null
  assert_contains "$(cat "$T_TMP/tmux.log")" "claude --remote-control alpha/R-2 /yay:brainstorm\\ --from=R-2"
  YAY_REMOTE_CONTROL=0 "$YAYH" session start R-3 >/dev/null
  assert_not_contains "$(grep 'R-3' "$T_TMP/tmux.log")" "remote-control" "off unless set to 1"
}

test_session_start_uses_the_items_worktree_and_peers() {
  local p wt out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  wt="$p/alpha-wt"; git -C "$YAY_REPO" worktree add -q -b feat/p-1-coupons "$wt"
  out="$("$YAYH" session start R-1)"
  assert_contains "$out" "started	alpha/R-1	$(cd "$wt" && pwd -P)	/yay:implement P-1 --continue"
  assert_contains "$("$YAYH" session start R-1 --repo=beta)" "started	beta/R-1	$(cd "$p/beta" && pwd -P)	/yay:brainstorm --from=R-1"
}

test_session_rejects_bad_ids_and_missing_tmux() {
  local p; p="$(_bpeers)"; export YAY_REPO="$p/alpha"
  assert_exit 1 "$YAYH" session start 'R-1;rm'
  assert_exit 1 env PATH="$(_path_no_tmux)" "$YAYH" session start R-2
  assert_contains "$(env PATH="$(_path_no_tmux)" "$YAYH" session start R-2 2>&1)" "brew install tmux"
}

_path_no_tmux() { # PATH without tmux
  local out="" d; IFS=:; for d in $PATH; do [ -x "$d/tmux" ] || out="$out${out:+:}$d"; done; unset IFS; printf '%s' "$out"
}

test_session_list_marks_gone_panes_ended() {
  local p root; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"
  export YAY_REPO="$p/alpha"; root="$(cd "$YAY_REPO" && pwd -P)"
  mkdir -p "$YAY_HOME/sessions"
  local t1 t2; t1="$(date -u -v-2M +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '2 minutes ago' +%Y-%m-%dT%H:%M:%SZ)"; t2="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 's1\t%s\talpha\tmain\t%s\tR-2\t%%1\trunning\t%s\t-\n' "$root" "$root" "$t1" > "$YAY_HOME/sessions/s1.tsv"
  printf 's2\t%s\talpha\tmain\t%s\tR-3\t%%9\twaiting\t%s\tWhich way?\n' "$root" "$root" "$t2" > "$YAY_HOME/sessions/s2.tsv"
  assert_eq "s2	$root	R-3	ended	%9	$t2	-
s1	$root	R-2	running	%1	$t1	-" "$("$YAYH" session list | cut -f1-7)"
}

test_board_menu_without_fzf_starts_the_picked_item() {
  local p out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  out="$(printf '2\nq\n' | PATH="$(_path_no_fzf)" "$YAYH" board 2>&1)"
  assert_contains "$out" "fzf is not installed"
  assert_contains "$out" "  2  alpha"
  assert_contains "$out" "started	alpha/R-2"
}

test_board_shows_an_open_window_without_a_tracked_session() {
  local p; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha"
  assert_contains "$("$YAYH" session start R-2)" "attach	tmux -CC attach -t yay-alpha-R-2" "no iTerm2 here (YAY_OPEN_TERMINAL=0): the command to see it"
  assert_contains "$("$YAYH" board data --refresh 2>/dev/null)" "Gift wrap	/yay:brainstorm --from=R-2	-	-	-	open"
  assert_contains "$("$YAYH" board lines 2>/dev/null)" "□ open"
}

test_board_runs_from_anywhere_and_remembers_the_plugin() {
  local p out nowhere; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX YAY_REPO
  nowhere="$(mktemp -d "$T_TMP/nowhere.XXXXXX")"
  assert_exit 1 sh -c "cd '$nowhere' && printf 'q\\n' | '$YAYH' board"
  out="$(cd "$nowhere" && printf 'q\n' | PATH="$(_path_no_fzf)" "$YAYH" board --repo="$p/alpha" 2>&1)"
  assert_contains "$out" "  1  alpha"
  out="$(cd "$nowhere" && printf 'q\n' | PATH="$(_path_no_fzf)" "$YAYH" board 2>&1)"
  assert_contains "$out" "  1  alpha" "the last plugin opens from anywhere"
  out="$(cd "$nowhere" && printf 'q\n' | PATH="$(_path_no_fzf)" "$YAYH" board --repo=beta 2>&1)"
  assert_contains "$out" "  1  beta" "a plugin next to the last one, by name"
  assert_eq "$(cd "$p/beta" && pwd -P)" "$(cat "$YAY_HOME/board.last")"
  assert_exit 1 sh -c "cd '$nowhere' && printf 'q\\n' | '$YAYH' board --repo=nope"
  out="$(cd "$p/alpha" && printf 'q\n' | PATH="$(_path_no_fzf)" "$YAYH" board 2>&1)"
  assert_contains "$out" "  1  alpha" "inside a plugin repo, that repo wins"
}

test_board_preview_shows_the_item_and_its_context() {
  local p out; p="$(_bpeers)"; export YAY_REPO="$p/alpha"
  out="$("$YAYH" board preview alpha R-1 2>/dev/null)"
  assert_contains "$out" "R-1  Coupons"
  assert_contains "$out" "target: 1.1.0"
  assert_contains "$out" "next:  /yay:implement P-1 --continue"
  assert_contains "$("$YAYH" board lines 2>/dev/null)" "M  v1.1.0   Coupons"
  assert_contains "$out" "### R-1 Coupons"
}

_path_no_fzf() { local out="" d; IFS=:; for d in $PATH; do [ -x "$d/fzf" ] || out="$out${out:+:}$d"; done; unset IFS; printf '%s' "$out"; }

test_session_start_claims_the_item_for_teammates() {
  local p o out; p="$(_bpeers)"; PATH="$(_tmux_stub):$PATH"; unset TMUX
  export YAY_REPO="$p/alpha" YAY_BOARD_NO_GH=1 YAY_BOARD_ME=me
  o="$T_TMP/origin.git"; git init -q --bare "$o"; git -C "$YAY_REPO" remote add origin "$o"
  git -C "$YAY_REPO" add -A && git -C "$YAY_REPO" commit -qm init
  local before; before="$(git -C "$YAY_REPO" rev-parse HEAD)"
  "$YAYH" session start R-2 >/dev/null
  assert_contains "$(git -C "$YAY_REPO" ls-remote origin)" "refs/heads/yay/claim/R-2/me"
  assert_eq "" "$(git -C "$YAY_REPO" ls-remote origin refs/heads/main)" "no local work is pushed"
  assert_eq "$before" "$(git -C "$YAY_REPO" rev-parse HEAD)" "the checkout is untouched"
  local c; c="$(git -C "$YAY_REPO" ls-remote origin refs/heads/yay/claim/R-2/me | cut -f1)"
  git -C "$YAY_REPO" push -q origin "$c:refs/heads/yay/claim/R-3/bob" "$c:refs/heads/yay/claim/R-99/me"
  out="$("$YAYH" board data --refresh)"
  assert_eq "me	-	yes" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-2" { print $10 "\t" $17 "\t" $18 }')" "your claim"
  assert_eq "bob	bob	-" "$(printf '%s\n' "$out" | awk -F '\t' '$3 == "R-3" { print $10 "\t" $17 "\t" $18 }')" "a teammate's claim"
  assert_not_contains "$(git -C "$YAY_REPO" ls-remote origin)" "R-99/me" "your claim on an item that left the board is released"
  assert_contains "$("$YAYH" board lines)" "@bob"
  out="$("$YAYH" session start R-3 2>&1)"; assert_contains "$out" "R-3 is claimed by @bob"
  assert_not_contains "$(cat "$T_TMP/tmux.windows")" "alpha/R-3" "a teammate's item doesn't start"
  assert_contains "$("$YAYH" session start R-3 --force)" "started	alpha/R-3"
  assert_contains "$("$YAYH" session unclaim R-2)" "unclaimed	alpha/R-2"
  assert_not_contains "$(git -C "$YAY_REPO" ls-remote origin)" "R-2/me"
  YAY_BOARD_CLAIM=0 "$YAYH" session start R-1 >/dev/null
  assert_not_contains "$(git -C "$YAY_REPO" ls-remote origin)" "R-1/" "claims can be turned off"
}
