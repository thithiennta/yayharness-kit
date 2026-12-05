# shellcheck shell=bash
# Clickable links under an artifact's title, built from its front-matter (pr, branch,
# from, roadmap, design, item, affects). The front-matter stays plain data for yayh;
# the links live in a generated block in the body:
#   <!-- yay:links -->
#   [PR #136](https://github.com/o/r/pull/136) · [R-12](../roadmap/mission-<key>.md#r-12-…) · [BS-3](../brainstorms/…)
#   <!-- /yay:links -->

YAY_LINKS_START='<!-- yay:links -->'
YAY_LINKS_END='<!-- /yay:links -->'
YAY_LINKS_KEYS='pr branch from roadmap design item affects'
YAY_LINKS_DIRS='brainstorms plans bugs backlog designs briefs'

# _links_repo_url -> https://github.com/<owner>/<repo> from origin, or nothing.
_links_repo_url() {
  local u; u="$(git -C "$(yay_repo_root)" remote get-url origin 2>/dev/null)" || return 0
  case "$u" in
    git@*:*) u="${u#git@}"; u="https://${u/://}" ;;
    ssh://git@*) u="https://${u#ssh://git@}" ;;
    https://*@*) u="https://${u#https://*@}" ;;
    http*://*) ;;
    *) return 0 ;;
  esac
  printf '%s\n' "${u%.git}"
}

# _links_rel <from-dir> <to-path>: relative path between two repo-relative paths.
_links_rel() {
  local from="$1" to="$2" up=""
  while [ -n "$from" ] && [ "$from" != . ]; do
    case "$to" in "$from"/*) printf '%s%s\n' "$up" "${to#"$from"/}"; return ;; esac
    from="$(dirname "$from")"; [ "$from" = . ] && from=""
    up="../$up"
  done
  printf '%s%s\n' "$up" "$to"
}

# _links_anchor "<heading text>" -> GitHub's anchor: lowercase, punctuation dropped, spaces to -.
_links_anchor() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | LC_ALL=C sed -E 's/[]!"#$%&'"'"'()*+,./:;<=>?@[\\^`{|}~]//g; s/ /-/g'
}

# _links_item <R-n> -> repo-relative "file#anchor" of the roadmap item, or nothing.
_links_item() {
  local root f h; root="$(yay_repo_root)"
  for f in "$root"/docs/roadmap/*.md "$root"/docs/roadmap.md; do
    [ -f "$f" ] || continue
    h="$(grep -m1 -E "^### $1([[:space:]]|$)" "$f" 2>/dev/null)" || continue
    printf '%s#%s\n' "${f#"$root"/}" "$(_links_anchor "${h#\#\#\# }")"; return 0
  done
}

# yay_links_line <file> -> the links line for an artifact (empty when nothing links).
yay_links_line() {
  local f="$1" root rel dir repo k v tok self seen=" " out="" t pr="" br="" bp
  root="$(yay_repo_root)"
  case "$f" in /*) rel="${f#"$root"/}" ;; *) rel="$f"; f="$root/$f" ;; esac
  dir="$(dirname "$rel")"; repo="$(_links_repo_url)"
  self="$(yay_fm_get "$f" id 2>/dev/null || true)"
  _add() { out="$out${out:+ · }$1"; }
  pr="$(yay_fm_get "$f" pr 2>/dev/null || true)"; br="$(yay_fm_get "$f" branch 2>/dev/null || true)"
  case "$pr" in
    http*://*) _add "[PR]($pr)" ;;
    ''|*[!0-9]*) ;;
    *) [ -z "$repo" ] || _add "[PR #$pr]($repo/pull/$pr)" ;;
  esac
  # The PR page links its branch; name the branch only until there is a PR.
  [ -n "$pr" ] || [ -z "$br" ] || [ -z "$repo" ] || _add "[branch \`$br\`]($repo/tree/$br)"
  for k in from roadmap design item affects; do
    v="$(yay_fm_get "$f" "$k" 2>/dev/null || true)"
    # one token per line, so a value never expands as a glob
    while IFS= read -r tok; do
      [ -n "$tok" ] || continue
      case "$seen" in *" $tok "*) continue ;; esac
      [ "$tok" != "$self" ] || continue
      seen="$seen$tok "
      case "$tok" in
        R-[0-9]*)
          t="$(_links_item "$tok")"
          [ -z "$t" ] || _add "[$tok]($(_links_rel "$dir" "${t%%#*}")#${t#*#})"
          if [ "$k" != item ] && bp="$(yay_brief_path "$tok" 2>/dev/null)" && [ "$bp" != "$rel" ]; then
            _add "[$tok brief]($(_links_rel "$dir" "$bp"))"
          fi ;;
        BS-[0-9]*|BL-[0-9]*|UX-[0-9]*|P-[0-9]*|B-[0-9]*)
          t="$(yay_artifact_resolve "$tok" 2>/dev/null)" && _add "[$tok]($(_links_rel "$dir" "$t"))" ;;
        '#'[0-9]*) [ -z "$repo" ] || _add "[$tok]($repo/issues/${tok#\#})" ;;
      esac
    done <<EOF
$(printf '%s' "$v" | tr '[], \t' '\n\n\n\n\n')
EOF
  done
  printf '%s\n' "$out"
}

# yay_links_refresh <file> -> "updated|unchanged<TAB>path": rewrite the links block under
# the title (removed when nothing links). Idempotent.
yay_links_refresh() {
  local f="$1" root rel line tmp
  root="$(yay_repo_root)"
  case "$f" in /*) rel="${f#"$root"/}" ;; *) rel="$f"; f="$root/$f" ;; esac
  [ -f "$f" ] || yay_die "no such file: $rel"
  line="$(yay_links_line "$f")"
  tmp="$(yay_mktemp)"
  awk -v s="$YAY_LINKS_START" -v e="$YAY_LINKS_END" -v l="$line" '
    { L[++n] = $0 }
    END {
      # drop an old block and the blank line written before it
      m = 0
      for (i = 1; i <= n; i++) {
        if (L[i] == s) { if (m && K[m] == "") m--; while (i <= n && L[i] != e) i++; continue }
        K[++m] = L[i]
      }
      # after the front-matter, under the first # title (or at the top of the body)
      at = 0; i = 1
      if (K[1] == "---") { for (i = 2; i <= m && K[i] != "---"; i++); at = i; i++ }
      for (j = i; j <= m; j++) if (K[j] ~ /^# /) { at = j; break }
      for (j = 1; j <= m; j++) {
        print K[j]
        if (j == at && l != "") {
          print ""; print s; print l; print e
          if (j < m && K[j + 1] != "") print ""
        }
      }
      if (at == 0 && l != "" && m == 0) { print s; print l; print e }
    }' "$f" > "$tmp"
  if cmp -s "$tmp" "$f"; then rm -f "$tmp"; printf 'unchanged\t%s\n' "$rel"
  else cat "$tmp" > "$f"; rm -f "$tmp"; printf 'updated\t%s\n' "$rel"; fi
}

# yay_links_auto <file> <key>: refresh quietly after a front-matter write, when the key
# feeds the links and the file is an artifact or brief. Never fails the write.
yay_links_auto() {
  local f="$1" k="$2" d
  case " $YAY_LINKS_KEYS " in *" $k "*) ;; *) return 0 ;; esac
  for d in $YAY_LINKS_DIRS; do
    case "$f" in */docs/"$d"/*.md|docs/"$d"/*.md) yay_links_refresh "$f" >/dev/null 2>&1 || true; return 0 ;; esac
  done
}

# yay_links_all [--check] -> one "updated|unchanged<TAB>path" line per artifact and brief.
# --check changes nothing and exits 1 when a block is missing or out of date.
yay_links_all() {
  local check="" a root d f line out stale=0 tmp
  for a in "$@"; do case "$a" in --check) check=1 ;; *) yay_die "usage: yayh links --all [--check]" ;; esac; done
  root="$(yay_repo_root)"
  for d in $YAY_LINKS_DIRS; do
    for f in "$root/docs/$d"/*.md; do
      [ -f "$f" ] || continue
      if [ -n "$check" ]; then
        tmp="$(yay_mktemp)"; cp "$f" "$tmp"
        out="$(yay_links_refresh "$f")"
        cmp -s "$tmp" "$f" || { cat "$tmp" > "$f"; stale=1; out="stale	${f#"$root"/}"; }
        rm -f "$tmp"; printf '%s\n' "$out"
      else
        yay_links_refresh "$f"
      fi
    done
  done
  [ "$stale" = 0 ]
}

# yay_links_path_warns <file> -> "warn: …" for each backticked path to another artifact
# (docs/plans/x.md, docs/roadmap/…) in the body, outside ## Tasks (where paths are files to
# edit): name it with a link ([P-4](../plans/x.md)) so it opens in one click.
yay_links_path_warns() {
  awk '
    NR == 1 && $0 == "---" { fm = 1; next }
    fm { if ($0 == "---") fm = 0; next }
    /^```/ { fence = !fence; next }
    fence { next }
    /^## / { tasks = ($0 ~ /^## Tasks/) }
    tasks { next }
    { s = $0
      while (match(s, /`docs\/(brainstorms|plans|bugs|backlog|designs|briefs|roadmap)\/[^` ]*\.md`/)) {
        p = substr(s, RSTART + 1, RLENGTH - 2)
        if (!(p in seen)) { seen[p] = 1; printf "warn: `%s` is a path in backticks; write it as a link ([text](%s), relative to this file)\n", p, p }
        s = substr(s, RSTART + RLENGTH)
      } }' "$1"
}
