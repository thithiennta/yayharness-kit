# shellcheck shell=bash
# Shared helpers for the yay kit. Bash 3.2 compatible (macOS default):
# no associative arrays, no ${var,,}, no mapfile.

YAY_LIB_DIR="${YAY_LIB_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
YAY_KIT_ROOT="${YAY_KIT_ROOT:-$(cd "$YAY_LIB_DIR/.." && pwd)}"

yay_die()  { printf 'yayh: %s\n' "$*" >&2; exit 1; }
yay_warn() { printf 'yayh: %s\n' "$*" >&2; }

# yay_gh_logged_in: the active gh account works. A broken token on another, inactive
# account makes plain `gh auth status` fail; `--active` (gh 2.40+) checks only the one gh uses.
yay_gh_logged_in() {
  gh auth status --active >/dev/null 2>&1 || gh auth status >/dev/null 2>&1
}

# yay_mktemp [-d]: a temp file (or dir) under $TMPDIR. macOS mktemp ignores TMPDIR
# without a template and writes to the per-user /var/folders dir, which a sandbox
# (claude plugin eval, Claude Code's sandbox) blocks; it only allows $TMPDIR.
yay_mktemp() { mktemp "$@" "${TMPDIR:-/tmp}/yay.XXXXXXXX"; }

# Xcode's /usr/bin/git stub runs xcrun, which caches to the same /var/folders dir and
# fails or hangs in a sandbox. Point its cache at TMPDIR too.
if [ -n "${TMPDIR:-}" ] && [ -z "${xcrun_db:-}" ]; then export xcrun_db="${TMPDIR%/}/xcrun_db"; fi
# In a sandbox the session-start hook sets YAY_GIT to Xcode's real git, which runs by
# its full path when the /usr/bin/git stub can't.
if [ -n "${YAY_GIT:-}" ]; then git() { "$YAY_GIT" "$@"; }; fi

# Kit version from the plugin manifest.
yay_kit_version() {
  sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' \
    "$YAY_KIT_ROOT/.claude-plugin/plugin.json" | sed -n 1p
}

# Root of the plugin repo being worked on. Honours YAY_REPO for tests and
# for running from outside the repo.
yay_repo_root() {
  if [ -n "${YAY_REPO:-}" ]; then printf '%s\n' "$YAY_REPO"; return; fi
  git rev-parse --show-toplevel 2>/dev/null || yay_die "not inside a git repo (set YAY_REPO)"
}

# Lowercase, non-alphanumerics to '-', trimmed, max 50 chars, no trailing '-'.
yay_slugify() {
  local s
  s="$(printf '%s' "$*" \
    | LC_ALL=C tr '[:upper:]' '[:lower:]' \
    | LC_ALL=C sed -e 's/[^a-z0-9]\{1,\}/-/g' -e 's/^-//' -e 's/-$//' \
    | cut -c1-50 \
    | sed -e 's/-$//')"
  printf '%s\n' "$s"
}

yay_today() { date +%Y-%m-%d; }

# yay_timeout <seconds> <cmd...>: run cmd, kill it after <seconds> (exit 124).
# macOS has no timeout(1). The watcher writes nowhere, so $(...) never waits on it.
yay_timeout() {
  local secs="$1" pid w rc; shift
  "$@" & pid=$!
  ( sleep "$secs"; kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 </dev/null & w=$!
  wait "$pid" 2>/dev/null; rc=$?
  kill "$w" 2>/dev/null; wait "$w" 2>/dev/null
  [ "$rc" -eq 137 ] && rc=124
  return "$rc"
}

# yay_docker_state -> running | stopped | unresponsive | missing. A hung daemon
# makes `docker info` block for minutes, so it gets 10 seconds.
yay_docker_state() {
  command -v docker >/dev/null 2>&1 || { echo missing; return; }
  local rc=0
  yay_timeout "${YAY_DOCKER_TIMEOUT:-10}" docker info >/dev/null 2>&1 || rc=$?
  case "$rc" in 0) echo running ;; 124) echo unresponsive ;; *) echo stopped ;; esac
}

# yay_home -> where per-machine state lives (the board's sessions, caches), never a repo.
yay_home() { printf '%s\n' "${YAY_HOME:-$HOME/.yay}"; }

# yay_file_age <file> -> seconds since it changed (very large when it's missing).
yay_file_age() {
  local m
  m="$(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null)" || { echo 999999999; return; }
  echo $(( $(date +%s) - m ))
}

# yay_mkdir_lock <dir> [tries]: take an mkdir lock, 0.2 s per try; after <tries> (default
# 300) the holder is taken as dead and the lock is broken.
yay_mkdir_lock() {
  local d="$1" n="${2:-300}" i=0
  while ! mkdir "$d" 2>/dev/null; do
    i=$((i + 1))
    if [ "$i" -ge "$n" ]; then rmdir "$d" 2>/dev/null; i=0; continue; fi
    sleep 0.2
  done
}

# yay_in_list <item> <newline-separated list>: exact line match, no pipe.
# (`producer | grep -q` can fail under pipefail when grep exits early and the
# producer gets SIGPIPE, so match against a variable instead.)
yay_in_list() {
  local item="$1" line
  while IFS= read -r line; do [ "$line" = "$item" ] && return 0; done <<EOF
$2
EOF
  return 1
}

# sha256 of stdin, portable across macOS (shasum) and Linux (sha256sum).
yay_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1
  else shasum -a 256 | cut -d' ' -f1; fi
}

# Pick a JSON engine once: jq > node > php > python3.
yay_json_engine() {
  if [ -n "${YAY_JSON_ENGINE:-}" ]; then printf '%s\n' "$YAY_JSON_ENGINE"; return; fi
  for e in jq node php python3; do
    if command -v "$e" >/dev/null 2>&1; then printf '%s\n' "$e"; return; fi
  done
  yay_die "need one of jq, node, php or python3 to read JSON"
}

# yay_json_get <file> <dotted.path>
# Prints a scalar as text, an array one item per line (objects inside as JSON),
# an object as compact JSON. Exit 3 when the path is missing or null.
yay_json_get() {
  local file="$1" path="$2" engine
  [ -f "$file" ] || return 3
  engine="$(yay_json_engine)"
  case "$engine" in
    jq)
      jq -r --arg p "$path" '
        ($p | split(".")) as $keys
        | (try getpath($keys) catch null) as $v
        | if $v == null then error("missing")
          elif ($v | type) == "array" then $v[] | (if type == "string" then . else tojson end)
          elif ($v | type) == "object" then $v | tojson
          else $v end
      ' "$file" 2>/dev/null || return 3
      ;;
    node)
      node -e '
        const fs=require("fs");let v;try{v=JSON.parse(fs.readFileSync(process.argv[1],"utf8"))}catch(e){process.exit(3)}
        for (const k of process.argv[2].split(".")) { if (v===null||typeof v!=="object"||!(k in v)) process.exit(3); v=v[k]; }
        if (v===null) process.exit(3);
        const out=x=>typeof x==="string"?x:JSON.stringify(x);
        if (Array.isArray(v)) v.forEach(x=>console.log(out(x))); else console.log(out(v));
      ' "$file" "$path"
      ;;
    php)
      php -r '
        $v=json_decode(file_get_contents($argv[1]),true); if($v===null) exit(3);
        foreach(explode(".",$argv[2]) as $k){ if(!is_array($v)||!array_key_exists($k,$v)) exit(3); $v=$v[$k]; }
        if($v===null) exit(3);
        $o=function($x){ return is_string($x)?$x:(is_bool($x)?($x?"true":"false"):json_encode($x,JSON_UNESCAPED_SLASHES)); };
        if(is_array($v) && ($v===[] || array_keys($v)===range(0,count($v)-1))){ foreach($v as $x) echo $o($x),"\n"; }
        else echo $o($v),"\n";
      ' "$file" "$path"
      ;;
    python3)
      python3 -I -c '
import json,sys
try: v=json.load(open(sys.argv[1]))
except Exception: sys.exit(3)
for k in sys.argv[2].split("."):
    if not isinstance(v,dict) or k not in v: sys.exit(3)
    v=v[k]
if v is None: sys.exit(3)
o=lambda x: x if isinstance(x,str) else json.dumps(x,separators=(",",":"))
if isinstance(v,list): [print(o(x)) for x in v]
elif isinstance(v,bool): print("true" if v else "false")
else: print(o(v))
' "$file" "$path"
      ;;
  esac
}
