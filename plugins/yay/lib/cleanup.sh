#!/usr/bin/env bash
# cleanup: remove the local WordPress test sites a finished checkout leaves behind
# (wp-env sites from `yayh e2e env` and `yayh release ui`, branchpress sites, and the
# Docker containers and volumes of wp-env sites whose folder is already gone).
# Machine-wide: it looks at every site, not only this repo's.
#
# Verdicts: remove (its checkout is gone, or its branch is merged), stale (unused for
# --days), keep. Running sites are only removed when their checkout is gone.

_cleanup_wpenv_home() { printf '%s\n' "${WP_ENV_HOME:-$HOME/.wp-env}"; }
_cleanup_bp_home() { printf '%s\n' "${BRANCHPRESS_HOME:-$HOME/.branchpress}"; }
yay_cleanup_state_dir() { printf '%s\n' "${YAY_CLEANUP_HOME:-$HOME/.yay}"; }

_cleanup_bp_bin() {
  command -v branchpress 2>/dev/null && return
  [ -x "$HOME/.local/bin/branchpress" ] && printf '%s\n' "$HOME/.local/bin/branchpress"
}

_cleanup_docker_ok() { [ "${_CLEANUP_DOCKER:-}" = running ]; }

# Whole days since a file changed.
_cleanup_age() {
  local m now
  m="$(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0)"
  now="$(date +%s)"
  printf '%s\n' "$(( (now - m) / 86400 ))"
}

_cleanup_size() { # human size of a folder, or -
  [ -d "$1" ] || { echo -; return; }
  du -sh "$1" 2>/dev/null | awk '{print $1}'
}

# The checkout a wp-env site mounts as its plugin or theme: the first host path,
# outside the site's own folder, mounted under wp-content/plugins or themes.
_cleanup_wpenv_source() {
  local dir="$1"
  [ -f "$dir/docker-compose.yml" ] || return 0
  sed -nE 's#^[[:space:]-]*(/[^:]*):/var/www/html/wp-content/(plugins|themes)/.*#\1#p' "$dir/docker-compose.yml" 2>/dev/null \
    | { grep -v "^$dir/" || true; } | sed -n 1p
}

# Compose project of a wp-env site folder (compose's default: the folder name).
_cleanup_project() { basename "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]' | LC_ALL=C sed 's/[^a-z0-9_-]//g'; }

_cleanup_running() { # compose project -> 0 when one of its containers runs
  _cleanup_docker_ok || return 1
  [ -n "$(docker ps -q --filter "label=com.docker.compose.project=$1" 2>/dev/null)" ]
}

# "<branch> merged into <base>" when the checkout at $1 sits on a pushed branch
# that is merged into its base branch (yay repos merge with merge commits).
_cleanup_merged() {
  local p="$1" top br base ref
  top="$(git -C "$p" rev-parse --show-toplevel 2>/dev/null)" || return 1
  br="$(git -C "$top" symbolic-ref --quiet --short HEAD 2>/dev/null)" || return 1
  base="$(YAY_REPO="$top" yay_base_branch 2>/dev/null)" || return 1
  [ -n "$base" ] && [ "$br" != "$base" ] || return 1
  git -C "$top" config "branch.$br.remote" >/dev/null 2>&1 || return 1
  for ref in "refs/remotes/origin/$base" "refs/heads/$base"; do
    git -C "$top" show-ref --verify --quiet "$ref" || continue
    git -C "$top" merge-base --is-ancestor "$br" "$ref" 2>/dev/null && { printf '%s merged into %s\n' "$br" "$base"; return 0; }
  done
  return 1
}

# verdict<TAB>reason for a site with a source checkout, age in days and running 0/1.
_cleanup_judge() {
  local src="$1" age="$2" running="$3" days="$4" why
  if [ -z "$src" ]; then printf 'remove\tno mounted checkout\n'; return; fi
  if [ ! -d "$src" ]; then printf 'remove\tcheckout gone\n'; return; fi
  if [ "$running" = 1 ]; then printf 'keep\trunning\n'; return; fi
  if why="$(_cleanup_merged "$src")"; then printf 'remove\t%s\n' "$why"; return; fi
  if [ "$age" -ge "$days" ]; then printf 'stale\tunused %s days\n' "$age"; return; fi
  printf 'keep\tused %s days ago\n' "$age"
}

# Rows: verdict, kind, name, size, age-days, source, reason (TSV).
_cleanup_scan() {
  local days="$1" home d name src age run v line f bp
  home="$(_cleanup_wpenv_home)"
  if [ -d "$home" ]; then
    for d in "$home"/*/; do
      [ -d "$d" ] || continue
      d="${d%/}"; name="$(basename "$d")"
      src="$(_cleanup_wpenv_source "$d")"
      if [ -f "$d/docker-compose.yml" ]; then age="$(_cleanup_age "$d/docker-compose.yml")"; else age="$(_cleanup_age "$d")"; fi
      run=0; _cleanup_running "$(_cleanup_project "$d")" && run=1
      line="$(_cleanup_judge "$src" "$age" "$run" "$days")"
      printf '%s\twp-env\t%s\t%s\t%s\t%s\t%s\n' "${line%%	*}" "$name" "$(_cleanup_size "$d")" "$age" "${src:--}" "${line#*	}"
    done
  fi
  # Docker leftovers of wp-env sites whose folder was deleted by hand: containers
  # whose compose folder was under the wp-env home, or volumes named like wp-env's.
  if _cleanup_docker_ok; then
    local t; t="$(printf '\t')"
    { docker ps -a --format "{{.Label \"com.docker.compose.project\"}}$t{{.Label \"com.docker.compose.project.working_dir\"}}" 2>/dev/null
      docker volume ls --format "{{.Label \"com.docker.compose.project\"}}$t" 2>/dev/null
    } | awk -F'\t' '$1 != ""' | sort -u -t "$t" -k1,1 | while IFS="$t" read -r name f; do
      [ ! -d "$home/$name" ] || continue
      case "$f" in
        "$home"/*) ;;
        "") printf '%s' "$name" | grep -Eq '^(wp-env-.*-[0-9a-f]{8}|[0-9a-f]{32})$' || continue ;;
        *) continue ;;
      esac
      printf 'remove\tdocker\t%s\t-\t-\t%s\twp-env folder gone, containers or volumes left\n' "$name" "$home/$name"
    done
  fi
  bp="$(_cleanup_bp_home)/sites"
  if [ -d "$bp" ]; then
    for f in "$bp"/*.env; do
      [ -f "$f" ] || continue
      name="$(sed -n 's/^S_NAME=//p' "$f" | sed -n 1p)"; [ -n "$name" ] || name="$(basename "$f" .env)"
      src="$(sed -n 's/^S_WORKTREE=//p' "$f" | sed -n 1p)"; src="${src#\'}"; src="${src%\'}"
      age="$(_cleanup_age "$f")"
      run=0
      if _cleanup_docker_ok && [ -n "$(docker ps -q --filter "name=^branchpress-$name\$" 2>/dev/null)" ]; then run=1; fi
      line="$(_cleanup_judge "$src" "$age" "$run" "$days")"
      printf '%s\tbranchpress\t%s\t-\t%s\t%s\t%s\n' "${line%%	*}" "$name" "$age" "${src:--}" "${line#*	}"
    done
  fi
}

# Rows for this repo's .claude/worktrees/* whose branch is pushed and merged:
# remove, or keep when it has changes git would lose or it's the checkout in use.
_cleanup_worktrees() {
  local root here p br why v
  here="$(cd "$(yay_repo_root)" && pwd -P)"
  root="$(cd "$(git -C "$here" rev-parse --git-common-dir)/.." && pwd -P)"
  git -C "$here" worktree list --porcelain 2>/dev/null | awk '/^worktree /{p=substr($0,10)} /^branch refs\/heads\//{print p "\t" substr($0,19)}' \
  | while IFS="$(printf '\t')" read -r p br; do
      case "$p" in "$root"/.claude/worktrees/*) ;; *) continue ;; esac
      [ -d "$p" ] || continue
      why="$(_cleanup_merged "$p")" || continue
      if [ "$(cd "$p" && pwd -P)" = "$here" ]; then why="in use here"
      elif [ -n "$(git -C "$p" status --porcelain 2>/dev/null)" ]; then why="uncommitted or untracked files"
      fi
      case "$why" in *" merged into "*) v=remove ;; *) v=keep ;; esac
      printf '%s\tworktree\t%s\t%s\t-\t%s\t%s\n' "$v" "$br" "$(_cleanup_size "$p")" "$p" "$why"
    done
}

_cleanup_rm_worktree() { # path branch
  local main; main="$(cd "$(git -C "$1" rev-parse --git-common-dir)/.." && pwd -P)"
  git -C "$main" worktree remove "$1" >/dev/null 2>&1 || return 1
  git -C "$main" branch -d "$2" >/dev/null 2>&1 || true
}

_cleanup_rm_wpenv() { # site folder
  local d="$1" p; p="$(_cleanup_project "$d")"
  if [ -f "$d/docker-compose.yml" ]; then
    docker compose -f "$d/docker-compose.yml" -p "$p" down -v --rmi local --remove-orphans >/dev/null 2>&1 || true
  fi
  _cleanup_rm_project "$p"
  rm -rf "$d"
}

_cleanup_rm_project() { # compose project: whatever compose down missed
  local p="$1" ids
  ids="$(docker ps -aq --filter "label=com.docker.compose.project=$p" 2>/dev/null)"
  # shellcheck disable=SC2086
  [ -z "$ids" ] || docker rm -f $ids >/dev/null 2>&1 || true
  ids="$(docker volume ls -q --filter "label=com.docker.compose.project=$p" 2>/dev/null)"
  # shellcheck disable=SC2086
  [ -z "$ids" ] || docker volume rm -f $ids >/dev/null 2>&1 || true
  ids="$(docker network ls -q --filter "label=com.docker.compose.project=$p" 2>/dev/null)"
  # shellcheck disable=SC2086
  [ -z "$ids" ] || docker network rm $ids >/dev/null 2>&1 || true
  ids="$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep "^$p-" || true)"
  # shellcheck disable=SC2086
  [ -z "$ids" ] || docker rmi -f $ids >/dev/null 2>&1 || true
}

_cleanup_rm_branchpress() { # name source
  local bin; bin="$(_cleanup_bp_bin)" || return 1
  [ -n "$bin" ] || return 1
  if [ -d "$2" ]; then (cd "$2" && "$bin" down --purge >/dev/null 2>&1)
  else "$bin" prune >/dev/null 2>&1
  fi
}

# yay_cleanup [--yes] [--stale] [--days=N] [--here] [--worktrees] [--auto] [--docker]
yay_cleanup() {
  local yes=0 stale=0 days="${YAY_CLEANUP_DAYS:-3}" here="" auto=0 dockerp=0 wts=0 a rows wrows="" removed=0 skipped=0
  for a in "$@"; do
    case "$a" in
      --yes) yes=1 ;;
      --stale) stale=1 ;;
      --days=*) days="${a#--days=}" ;;
      --here) here="$(cd "$(yay_repo_root)" && pwd -P)" ;;
      --auto) auto=1; yes=1 ;;
      --docker) dockerp=1 ;;
      --worktrees) wts=1 ;;
      *) yay_die "usage: yayh cleanup [--yes] [--stale] [--days=N] [--here] [--worktrees] [--auto] [--docker]" ;;
    esac
  done
  case "$days" in ''|*[!0-9]*) yay_die "--days takes a whole number" ;; esac
  _CLEANUP_DOCKER="$(yay_docker_state)"
  if [ "$auto" = 1 ]; then
    _cleanup_docker_ok || return 0
    local sd; sd="$(yay_cleanup_state_dir)"; mkdir -p "$sd"
    mkdir "$sd/cleanup.lock" 2>/dev/null || return 0
    trap 'rmdir "'"$sd"'/cleanup.lock" 2>/dev/null' EXIT
    touch "$sd/cleanup.stamp"
  fi
  [ "$wts" = 0 ] || [ "$auto" = 1 ] || wrows="$(_cleanup_worktrees)"
  local v kind name size age src why
  if [ "$yes" = 1 ] && [ -n "$wrows" ]; then
    _cleanup_docker_ok || yay_die "Docker is $_CLEANUP_DOCKER: start Docker, then rerun (a removed worktree's sites go with it)"
    # Worktrees first: their sites then read "checkout gone" in the scan below.
    while IFS="$(printf '\t')" read -r v kind name size age src why; do
      [ "$v" = remove ] || continue
      if _cleanup_rm_worktree "$src" "$name"; then
        removed=$((removed + 1)); printf 'removed\tworktree\t%s\t%s\t-\t%s\t%s\n' "$name" "$size" "$src" "$why"
      else
        skipped=$((skipped + 1)); printf 'skipped\tworktree\t%s\t%s\t-\t%s\tgit worktree remove refused\n' "$name" "$size" "$src"
      fi
    done <<EOF
$wrows
EOF
  fi
  rows="$(_cleanup_scan "$days")"
  if [ -n "$here" ]; then
    # This checkout's own sites go whatever their verdict, unless they're running.
    rows="$(printf '%s\n' "$rows" | awk -F'\t' -v h="$here" 'BEGIN{OFS="\t"} $6==h || index($6, h "/")==1 { if ($7 != "running") $1="remove"; print }')"
  fi
  if [ "$yes" = 0 ]; then
    [ -z "$wrows" ] || printf '%s\n' "$wrows"
    [ -z "$rows" ] || printf '%s\n' "$rows"
    if ! _cleanup_docker_ok; then
      printf 'note\tdocker\t-\t-\t-\t-\tDocker is %s: running sites and leftover volumes are not checked, and removing needs it\n' "$_CLEANUP_DOCKER"
    fi
    return 0
  fi
  _cleanup_docker_ok || yay_die "Docker is $_CLEANUP_DOCKER: start Docker, then rerun (removing a site deletes its containers and volumes)"
  while IFS="$(printf '\t')" read -r v kind name size age src why; do
    [ -n "$v" ] || continue
    case "$v" in remove) ;; stale) [ "$stale" = 1 ] || continue ;; *) continue ;; esac
    case "$kind" in
      wp-env) _cleanup_rm_wpenv "$(_cleanup_wpenv_home)/$name" ;;
      docker) _cleanup_rm_project "$name" ;;
      branchpress) _cleanup_rm_branchpress "$name" "$src" || { skipped=$((skipped + 1)); printf 'skipped\t%s\t%s\t%s\t%s\t%s\t%s\n' "$kind" "$name" "$size" "$age" "$src" "branchpress not found"; continue; } ;;
    esac
    removed=$((removed + 1))
    printf 'removed\t%s\t%s\t%s\t%s\t%s\t%s\n' "$kind" "$name" "$size" "$age" "$src" "$why"
  done <<EOF
$rows
EOF
  if [ "$dockerp" = 1 ]; then
    docker image prune -f >/dev/null 2>&1 || true
    docker builder prune -f >/dev/null 2>&1 || true
    printf 'removed\tdocker\tdangling images and build cache\t-\t-\t-\tdocker image prune, docker builder prune\n'
  fi
  if [ "$auto" = 1 ] && [ "$removed" -gt 0 ]; then
    printf '%s\t%s\n' "$(date +%Y-%m-%d)" "$removed" >"$(yay_cleanup_state_dir)/cleanup.last"
  fi
  [ "$skipped" = 0 ]
}

# 0 when the automatic cleanup hasn't run for 12 hours (or ever).
yay_cleanup_due() {
  local s; s="$(yay_cleanup_state_dir)/cleanup.stamp"
  [ -f "$s" ] || return 0
  [ -n "$(find "$s" -mmin +720 2>/dev/null)" ]
}
