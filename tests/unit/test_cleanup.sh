# cleanup: local test sites (wp-env, branchpress, leftover Docker) of finished work

# Fake docker and branchpress on PATH: they log their arguments. docker info
# succeeds unless DOCKER_DOWN=1; docker ps prints $DOCKER_PS (running ids).
_cl_stubs() {
  local b="$T_TMP/bin"; mkdir -p "$b"
  cat > "$b/docker" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$T_TMP/docker.log"
case "$1" in
  info) [ "${DOCKER_DOWN:-0}" = 1 ] && exit 1; exit 0 ;;
  ps) case "$*" in *compose.project=site-open*) printf '%s\n' "${DOCKER_PS:-}" ;; esac ;;
esac
exit 0
EOF
  cat > "$b/branchpress" <<'EOF'
#!/usr/bin/env bash
printf '%s %s\n' "$PWD" "$*" >> "$T_TMP/branchpress.log"
EOF
  chmod +x "$b/docker" "$b/branchpress"
  export PATH="$b:$PATH"
}

_cl_git() { git -C "$1" -c user.email=t@example.invalid -c user.name=t -c commit.gpgsign=false "${@:2}"; }

# origin + clone on main; feat/done pushed and merged (merge commit), feat/open pushed, not merged.
_cl_repo() {
  local o="$T_TMP/origin.git" c="$T_TMP/clone" w
  git init -q --bare -b main "$o"
  git clone -q "$o" "$c" 2>/dev/null
  _cl_git "$c" commit -q --allow-empty -m init
  _cl_git "$c" push -q -u origin main 2>/dev/null
  for w in done open; do
    _cl_git "$c" worktree add -q -b "feat/$w" "$T_TMP/wt-$w" main
    _cl_git "$T_TMP/wt-$w" commit -q --allow-empty -m "$w"
    _cl_git "$T_TMP/wt-$w" push -q -u origin "feat/$w" 2>/dev/null
  done
  _cl_git "$c" merge -q --no-ff feat/done -m "Merge feat/done"
  _cl_git "$c" push -q origin main 2>/dev/null
  git -C "$c" remote set-head origin main >/dev/null 2>&1 || true
}

_cl_site() { # name source-path
  local d="$WP_ENV_HOME/$1"; mkdir -p "$d"
  printf 'services:\n  wordpress:\n    volumes:\n      - >-\n        %s/WordPress:/var/www/html\n      - >-\n        %s:/var/www/html/wp-content/plugins/x\n' "$d" "$2" > "$d/docker-compose.yml"
}

_cl_setup() {
  _cl_stubs; _cl_repo
  _cl_site site-done "$T_TMP/wt-done"
  _cl_site site-open "$T_TMP/wt-open"
  _cl_site site-gone "$T_TMP/deleted-worktree"
  _cl_site site-old "$T_TMP/clone"
  touch -t 202001010000 "$WP_ENV_HOME/site-old/docker-compose.yml"
  mkdir -p "$BRANCHPRESS_HOME/sites"
  printf "S_NAME=bp-gone\nS_WORKTREE=%s\n" "$T_TMP/gone-too" > "$BRANCHPRESS_HOME/sites/bp-gone.env"
}

_cl_verdict() { # name -> verdict<TAB>reason
  "$YAYH" cleanup | awk -F'\t' -v n="$1" '$3 == n { print $1 "\t" $7 }'
}

test_cleanup_preview_sorts_sites() {
  _cl_setup
  assert_eq "remove	feat/done merged into main" "$(_cl_verdict site-done)"
  assert_contains "$(_cl_verdict site-open)" "keep	used 0 days ago"
  assert_eq "remove	checkout gone" "$(_cl_verdict site-gone)"
  assert_contains "$(_cl_verdict site-old)" "stale	unused "
  assert_eq "remove	checkout gone" "$(_cl_verdict bp-gone)"
  assert_contains "$("$YAYH" cleanup --days=100000)" "keep	wp-env	site-old"
  assert_file "$WP_ENV_HOME/site-done"
  assert_no_file "$T_TMP/branchpress.log"
}

test_cleanup_yes_removes_finished_and_keeps_the_rest() {
  _cl_setup
  local out; out="$("$YAYH" cleanup --yes)"
  assert_contains "$out" "removed	wp-env	site-done"
  assert_contains "$out" "removed	branchpress	bp-gone"
  assert_no_file "$WP_ENV_HOME/site-done"
  assert_no_file "$WP_ENV_HOME/site-gone"
  assert_file "$WP_ENV_HOME/site-open"
  assert_file "$WP_ENV_HOME/site-old"
  assert_contains "$(cat "$T_TMP/docker.log")" "compose -f $WP_ENV_HOME/site-done/docker-compose.yml -p site-done down -v"
  assert_contains "$(cat "$T_TMP/branchpress.log")" "prune"
  "$YAYH" cleanup --yes --stale >/dev/null
  assert_no_file "$WP_ENV_HOME/site-old"
  assert_file "$WP_ENV_HOME/site-open"
}

test_cleanup_never_removes_a_running_site_unless_its_checkout_is_gone() {
  _cl_setup
  export DOCKER_PS=abc123
  assert_eq "keep	running" "$(_cl_verdict site-open)"
  (cd "$T_TMP/wt-open" && "$YAYH" cleanup --here --yes >/dev/null)
  assert_file "$WP_ENV_HOME/site-open"
  unset DOCKER_PS
  (cd "$T_TMP/wt-open" && "$YAYH" cleanup --here --yes >/dev/null)
  assert_no_file "$WP_ENV_HOME/site-open"
  assert_file "$WP_ENV_HOME/site-old"
}

test_cleanup_needs_docker_to_remove() {
  _cl_setup
  export DOCKER_DOWN=1
  assert_contains "$("$YAYH" cleanup)" "Docker is stopped"
  assert_exit 1 "$YAYH" cleanup --yes
  assert_exit 0 "$YAYH" cleanup --auto
  assert_file "$WP_ENV_HOME/site-done"
  assert_no_file "$YAY_CLEANUP_HOME/cleanup.stamp"
}

test_cleanup_auto_removes_only_finished_and_records_it() {
  _cl_setup
  assert_eq "" "$("$YAYH" cleanup --auto | grep -v '^removed' || true)"
  assert_no_file "$WP_ENV_HOME/site-done"
  assert_file "$WP_ENV_HOME/site-old"
  assert_file "$YAY_CLEANUP_HOME/cleanup.stamp"
  assert_contains "$(cat "$YAY_CLEANUP_HOME/cleanup.last")" "	3"
  assert_fails bash -c ". '$KIT/lib/common.sh'; . '$KIT/lib/cleanup.sh'; yay_cleanup_due"
  assert_exit 1 "$YAYH" cleanup --nope
  assert_exit 1 "$YAYH" cleanup --days=x
}

# Worktrees under the clone's .claude/worktrees: done (merged), open, dirty (merged, untracked file).
_cl_wt_setup() {
  _cl_stubs; _cl_repo
  local c="$T_TMP/clone" w
  for w in done open; do _cl_git "$c" worktree move "$T_TMP/wt-$w" "$c/.claude/worktrees/$w" 2>/dev/null || { mkdir -p "$c/.claude/worktrees"; _cl_git "$c" worktree move "$T_TMP/wt-$w" "$c/.claude/worktrees/$w"; }; done
  _cl_git "$c" worktree add -q -b feat/dirty "$c/.claude/worktrees/dirty" main
  _cl_git "$c/.claude/worktrees/dirty" commit -q --allow-empty -m dirty
  _cl_git "$c/.claude/worktrees/dirty" push -q -u origin feat/dirty 2>/dev/null
  _cl_git "$c" merge -q --no-ff feat/dirty -m "Merge feat/dirty"
  _cl_git "$c" push -q origin main 2>/dev/null
  printf 'draft\n' > "$c/.claude/worktrees/dirty/notes.txt"
  printf '.claude/\n' > "$c/.git/info/exclude"
  _cl_site site-done "$c/.claude/worktrees/done"
}

test_cleanup_worktrees_removes_merged_clean_ones_and_their_sites() {
  _cl_wt_setup
  local c="$T_TMP/clone" out
  out="$(cd "$c" && "$YAYH" cleanup --worktrees)"
  assert_contains "$out" "remove	worktree	feat/done"
  assert_contains "$out" "keep	worktree	feat/dirty"
  assert_contains "$out" "uncommitted or untracked files"
  assert_not_contains "$out" "worktree	feat/open"
  assert_contains "$("$YAYH" cleanup)" "remove	wp-env	site-done"
  assert_not_contains "$("$YAYH" cleanup)" "	worktree	"
  out="$(cd "$c/.claude/worktrees/done" && "$YAYH" cleanup --worktrees)"
  assert_contains "$out" "keep	worktree	feat/done"
  assert_contains "$out" "in use here"
  out="$(cd "$c" && "$YAYH" cleanup --worktrees --yes)"
  assert_contains "$out" "removed	worktree	feat/done"
  assert_contains "$out" "removed	wp-env	site-done	"
  assert_contains "$out" "checkout gone"
  assert_no_file "$c/.claude/worktrees/done"
  assert_no_file "$WP_ENV_HOME/site-done"
  assert_file "$c/.claude/worktrees/dirty/notes.txt"
  assert_file "$c/.claude/worktrees/open"
  assert_fails git -C "$c" show-ref --verify --quiet refs/heads/feat/done
  assert_ok git -C "$c" show-ref --verify --quiet refs/heads/feat/dirty
}

test_cleanup_auto_never_touches_worktrees() {
  _cl_wt_setup
  (cd "$T_TMP/clone" && "$YAYH" cleanup --auto --worktrees >/dev/null)
  assert_file "$T_TMP/clone/.claude/worktrees/done"
}
