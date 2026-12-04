# shellcheck shell=bash
# /yay:whats-new: a release page for merchants. The items come from the release notes'
# hidden id comments, every shot is taken by one `run` on the release UI site (lib/bundle.sh),
# and the page is rendered from page.md. The agent only fills what a script can't know.

_wn_dir() { printf '%s/release/whats-new/%s\n' "$(yay_repo_root)" "$1"; }

# _wn_edition [edition]: the given one, else the first that isn't free/lite, else the first.
_wn_edition() {
  local e list; [ -z "${1:-}" ] || { printf '%s\n' "$1"; return; }
  list="$(yay_config_get editions 2>/dev/null || true)"
  e="$(printf '%s\n' "$list" | { grep -v -x -E 'free|lite' || true; } | sed -n 1p)"
  printf '%s\n' "${e:-$(printf '%s\n' "$list" | sed -n 1p)}"
}

# yay_whatsnew_items <v>: kind<TAB>id<TAB>tier<TAB>title, one row per New/Improved/Fixed bullet
# of docs/releases/<v>.md. The id is the bullet's id comment (<!-- P-4 -->), else TODO.
yay_whatsnew_items() {
  local v="${1:?usage: yayh whats-new items <version>}" notes
  notes="$(yay_repo_root)/docs/releases/$v.md"
  [ -f "$notes" ] || { printf 'yayh: no release notes for %s: run /yay:changelog %s first\n' "$v" "$v" >&2; return 3; }
  awk '
    /^#+[ \t]|^\*\*[^*]+\*\*[ \t]*$/ {
      h = $0; gsub(/[#*:]/, "", h); gsub(/^[ \t]+|[ \t]+$/, "", h); h = tolower(h)
      kind = (h == "new" || h == "improved") ? "feature" : (h == "fixed" ? "fix" : ""); next }
    kind != "" && /^[ \t]*[-*][ \t]/ {
      t = $0; sub(/^[ \t]*[-*][ \t]+/, "", t); ids = ""
      if (match(t, /<!--[^>]*-->/)) { ids = substr(t, RSTART + 4, RLENGTH - 7); t = substr(t, 1, RSTART - 1) substr(t, RSTART + RLENGTH) }
      n = split(ids, a, /[ \t,]+/); id = ""; want = (kind == "fix") ? "^B-[0-9]+$" : "^P-[0-9]+$"
      for (i = 1; i <= n; i++) if (a[i] ~ want) { id = a[i]; break }
      if (id == "") for (i = 1; i <= n; i++) if (a[i] ~ /^[A-Z]+-[0-9]+$/) { id = a[i]; break }
      tier = (t ~ /\(Pro\)/) ? "Pro" : "Free & Pro"
      gsub(/[ \t]*\(Pro\)[ \t]*/, " ", t); gsub(/^[ \t]+|[ \t]+$/, "", t)
      printf "%s\t%s\t%s\t%s\n", kind, (id == "" ? "TODO" : id), tier, t }' "$notes"
}

# yay_whatsnew_prev <v>: the release before <v> (a version, not a tag).
yay_whatsnew_prev() {
  local v="${1:?usage: yayh whats-new prev <version>}" tag t
  tag="$(yay_tag_for "$v")"
  if yay_git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    t="$(yay_git describe --tags --abbrev=0 --match "$(yay_fill "$(yay_config_get git.tagFormat)" 'version=[0-9]*')" "$tag^" 2>/dev/null || true)"
  else t="$(yay_last_tag)"; fi
  [ -n "$t" ] || yay_die "no release tag before $v"
  yay_version_of_tag "$t"
}

# yay_whatsnew_zip <v> [edition=e]: the bundle's zip, the built one, or one built from the tag.
yay_whatsnew_zip() {
  local v="" e="" a root slug z cache wt tag step
  for a in "$@"; do case "$a" in edition=*) e="${a#edition=}" ;; *) v="$a" ;; esac; done
  [ -n "$v" ] || yay_die "usage: yayh whats-new zip <version> [edition=e]"
  root="$(yay_repo_root)"; slug="$(yay_config_get plugin.slug)"; e="$(_wn_edition "$e")"
  z="$(awk -F'\t' -v e="$e" '$1 == e { print $2 }' "$(_yay_bundle_root)/$slug-$v/MANIFEST.txt" 2>/dev/null || true)"
  [ -z "$z" ] || { printf '%s\n' "$(_yay_bundle_root)/$slug-$v/$z"; return; }
  z="$( (yay_zip_path edition="$e" version="$v") 2>/dev/null || true)"
  case "$z" in *"$v"*) printf '%s/%s\n' "$root" "$z"; return ;; esac
  cache="$root/release/whats-new/zips/$slug${e:+-$e}-$v.zip"
  [ ! -f "$cache" ] || { printf '%s\n' "$cache"; return; }
  tag="$(yay_tag_for "$v")"
  yay_git rev-parse -q --verify "refs/tags/$tag" >/dev/null || yay_die "no zip for $v and no tag $tag to build one from"
  wt="$(yay_mktemp -d)"; rmdir "$wt"
  yay_git worktree add -q --detach "$wt" "$tag" >&2 || yay_die "cannot check out $tag"
  for step in "run install" "run build edition=$e" "run package version=$v edition=$e"; do
    # shellcheck disable=SC2086
    if ! (cd "$wt" && YAY_REPO="$wt" "$YAY_KIT_ROOT/bin/yayh" $step >&2); then
      yay_git worktree remove --force "$wt" >/dev/null 2>&1
      yay_die "building $v from $tag failed at: yayh $step"
    fi
  done
  z="$(cd "$wt" && YAY_REPO="$wt" "$YAY_KIT_ROOT/bin/yayh" build zip edition="$e" version="$v" 2>/dev/null || true)"
  if [ -n "$z" ]; then mkdir -p "$(dirname "$cache")"; cp "$wt/$z" "$cache"; fi
  yay_git worktree remove --force "$wt" >/dev/null 2>&1
  [ -n "$z" ] || yay_die "building $v from $tag made no zip (package.output)"
  printf '%s\n' "$cache"
}

# _wn_site_up <zip> <out> [--fresh]: the release site with <zip> active, the showcase theme
# and the seed. Sets the caller's site, wpenv, url, folder and main. Returns like _yay_ui_site_up.
_wn_site_up() {
  local zip="$1" out="$2" fresh="${3:-}" t p ps=""
  t="$(yay_config_get release.showcaseTheme 2>/dev/null || echo brandy)"
  if [ "$(yay_kind)" != theme ]; then
    export YAY_UI_THEMES="https://downloads.wordpress.org/theme/$t.zip"
    p="$(yay_config_get release.showcasePlugins 2>/dev/null || { [ "$t" != brandy ] || echo brandy-blocks; })"
    for p in $p; do ps="$ps${ps:+,}https://downloads.wordpress.org/plugin/$p.zip"; done
    export YAY_UI_PLUGINS="$ps"
  fi
  _yay_ui_site_up "$zip" "$out" whats-new --playwright "$([ -n "$fresh" ] || echo --keep-active)" || return $?
  if [ -n "$fresh" ]; then (cd "$site" && "$wpenv" clean development >"$out/wp-env-clean.log" 2>&1) || true; fi
  if [ "$(yay_kind)" = theme ]; then _yay_ui_cli wp theme activate "$folder" >/dev/null || true
  else
    _yay_ui_cli wp plugin activate "$folder/$main" >/dev/null || { printf 'FAIL\twhats-new\t%s does not activate\n' "$folder"; return 1; }
    if ! _yay_ui_cli wp theme activate "$t" >/dev/null; then
      printf 'WARN\ttheme\t%s could not be downloaded, using twentytwentyfive\n' "$t"
      _yay_ui_cli wp theme activate twentytwentyfive >/dev/null || true
    fi
  fi
  ( wp() { _yay_ui_cli wp "$@"; }
    # shellcheck source=../templates/whats-new/seed.sh
    . "$YAY_KIT_ROOT/templates/whats-new/seed.sh"
    # shellcheck disable=SC1090
    [ ! -f "${YAY_WN_SETUP:-}" ] || . "$YAY_WN_SETUP" ) >"$out/seed.log" 2>&1 \
    || printf 'WARN\tseed\tthe seed or setup.sh did not finish (see %s)\n' "$out/seed.log"
  return 0
}

# yay_whatsnew_site <zip> [--fresh] [--setup=<file>]: start the site for a look around; prints its url.
yay_whatsnew_site() {
  local zip="" fresh="" a site wpenv url folder main out
  for a in "$@"; do case "$a" in --fresh) fresh=1 ;; --setup=*) export YAY_WN_SETUP="${a#--setup=}" ;; -*) yay_die "usage: yayh whats-new site <zip> [--fresh] [--setup=<file>]" ;; *) zip="$a" ;; esac; done
  [ -f "$zip" ] || yay_die "usage: yayh whats-new site <zip> [--fresh]"
  out="$(_wn_dir site)"; mkdir -p "$out"
  _wn_site_up "$zip" "$out" "$fresh" || return $?
  printf 'url\t%s\n' "$url"
}

# _wn_text <ID>: an artifact's text, from docs/ or, once archived, from git.
_wn_text() {
  local p row
  if p="$(yay_artifact_resolve "$1" 2>/dev/null)"; then cat "$(yay_repo_root)/$p"; return; fi
  row="$(yay_archive_find "$1" 2>/dev/null)" || return 0
  yay_git show "$(printf '%s' "$row" | cut -f6):$(printf '%s' "$row" | cut -f5)" 2>/dev/null || true
}

# _wn_note <ID> <fallback>: what the agent needs to set up a shot, one line, at most 300 chars:
# a plan's Verify, a bug's Repro steps, else the fallback.
_wn_note() {
  local h n
  case "$1" in P-*) h=Verify ;; B-*) h="Repro steps" ;; *) h="" ;; esac
  n=""; [ -z "$h" ] || n="$(_wn_text "$1" | _yay_md_sections /dev/stdin "$h" | awk '
      /^## / || !/[^[:space:]]/ { next } { sub(/^[ \t]*([-*]|[0-9]+\.)[ \t]+/, ""); printf "%s%s", (k++ ? " / " : ""), $0 }')"
  [ -n "$n" ] || n="$2"
  printf '%s' "$n" | tr '\t\n' '  ' | cut -c1-300
}

# yay_whatsnew_prepare <v> [--lang=en|vi]: shots.tsv and the draft page.md in
# release/whats-new/<v>/ (kept when they exist), then the item table.
yay_whatsnew_prepare() {
  local v="" lang=en a dir items prev theme lead i=0 kind id tier title key seen=" " shots page
  for a in "$@"; do case "$a" in --lang=*) lang="${a#--lang=}" ;; -*) yay_die "usage: yayh whats-new prepare <version> [--lang=en|vi]" ;; *) v="$a" ;; esac; done
  [ -n "$v" ] || yay_die "usage: yayh whats-new prepare <version> [--lang=en|vi]"
  case "$lang" in en|vi) ;; *) yay_die "--lang is en or vi" ;; esac
  items="$(yay_whatsnew_items "$v")" || return $?
  [ -n "$items" ] || { printf 'yayh: no New, Improved or Fixed bullets in docs/releases/%s.md\n' "$v" >&2; return 3; }
  dir="$(_wn_dir "$v")"; mkdir -p "$dir/img"
  if [ ! -f "$dir/shots.tsv" ] || [ ! -f "$dir/page.md" ]; then
    prev="$(yay_whatsnew_prev "$v" 2>/dev/null || true)"
    theme="$(yay_config_get release.showcaseTheme 2>/dev/null || echo brandy)"
    lead="$(awk 'NR == 1 && /^---$/ { fm = 1; next } fm { if (/^---$/) fm = 0; next }
      /^#/ || /^\*\*/ || /^[ \t]*[-*][ \t]/ { exit } /[^[:space:]]/ { print; exit }' "$(yay_repo_root)/docs/releases/$v.md")"
    shots="$(yay_mktemp)"; page="$(yay_mktemp)"
    printf 'id\tphase\tas\tpath\tcrop\tmark\tsteps\tnote\n' > "$shots"
    { printf -- '---\ntitle: %s %s\nversion: %s\nprevious: %s\nlang: %s\ntheme: %s\nlead: %s\n---\n' \
        "$(yay_config_get plugin.name)" "$v" "$v" "${prev:-TODO}" "$lang" "$theme" "${lead:-TODO}"; } > "$page"
    local fixes=""
    while IFS=$'\t' read -r kind id tier title; do
      i=$((i + 1)); key="$id"; [ "$id" != TODO ] || key="item-$i"
      case "$seen" in *" $key "*) key="$key-$i" ;; esac; seen="$seen$key "
      if [ "$kind" = fix ]; then
        printf '%s\tbefore\tTODO\tTODO\tTODO\tTODO\tTODO\t%s\n%s\tafter\tTODO\tTODO\tTODO\tTODO\tTODO\t%s\n' \
          "$key" "$(_wn_note "$id" "$title")" "$key" "$(_wn_note "$id" "$title")" >> "$shots"
        fixes="$fixes$(printf '\n### TODO {#%s}\nbug: %s\nhow: TODO\nbefore: img/%s-before.jpg | TODO\nafter: img/%s-after.jpg | TODO\n' \
          "$(yay_slugify "$key")" "$title" "$key" "$key")"
      else
        printf '%s\tafter\tTODO\tTODO\tTODO\tTODO\tTODO\t%s\n%s\tsetting\tadmin\tTODO\tTODO\tTODO\tTODO\t%s\n' \
          "$key" "$(_wn_note "$id" "$title")" "$key" "$(_wn_note "$id" "$title")" >> "$shots"
        printf '\n## TODO {#%s} [%s]\n%s\nresult: img/%s-after.jpg | TODO\nsetting: TODO | img/%s-setting.jpg | TODO\n' \
          "$(yay_slugify "$key")" "$tier" "$title" "$key" "$key" >> "$page"
      fi
    done <<<"$items"
    [ -z "$fixes" ] || printf '\n## Fixed\n%s\n' "$fixes" >> "$page"
    [ -f "$dir/shots.tsv" ] || mv "$shots" "$dir/shots.tsv"
    [ -f "$dir/page.md" ] || mv "$page" "$dir/page.md"
    [ -f "$dir/setup.sh" ] || printf '%s\n' '# The sample data and settings these shots need, as wp commands (wp = WP-CLI on the site).' \
      '# Runs after the seed on both versions, so keep it safe to repeat.' > "$dir/setup.sh"
    rm -f "$shots" "$page"
  fi
  printf 'kind\tid\ttier\tshots\ttitle\n'
  while IFS=$'\t' read -r kind id tier title; do
    printf '%s\t%s\t%s\t%s\t%s\n' "$kind" "$id" "$tier" "$([ "$kind" = fix ] && echo "before+after" || echo "result+setting")" "$title"
  done <<<"$items"
  printf 'files\t%s/shots.tsv\t%s/page.md\n' "$dir" "$dir"
}

# _wn_shoot <args...>: templates/whats-new/shoot.mjs from the e2e folder (for its Playwright);
# stdout is its FAIL/WARN lines, stderr goes to $log. Returns its exit code.
_wn_shoot() {
  local e2e tmp rc=0
  e2e="$(yay_repo_root)/$(yay_e2e_dir)"; tmp="$e2e/.yay-release/whats-new"
  rm -rf "$tmp"; mkdir -p "$tmp"; cp "$YAY_KIT_ROOT/templates/whats-new/shoot.mjs" "$tmp/"
  (cd "$e2e" && node "$tmp/shoot.mjs" "$@" 2>>"$log") || rc=$?
  rm -rf "$tmp"; rmdir "$e2e/.yay-release" 2>/dev/null || true
  return $rc
}

# yay_whatsnew_run <v> [--only=<id,…>] [--no-before] [--keep-site]: every shot of shots.tsv on the
# release site (the previous zip for the before rows, then <v> in place), the log scan and sheet.jpg.
# Prints only FAIL/WARN lines and a summary. Exit 1 on a FAIL, 3 when the site can't run.
yay_whatsnew_run() {
  local v="" only="" nobefore="" keep="" a dir out log rows bad prev zip phase res rc
  local site wpenv url folder main n=0 f fails="" fatal=0
  for a in "$@"; do
    case "$a" in
      --only=*) only="${a#--only=}" ;; --no-before) nobefore=1 ;; --keep-site) keep=1 ;;
      -*) yay_die "usage: yayh whats-new run <version> [--only=<id,…>] [--no-before] [--keep-site]" ;;
      *) v="$a" ;;
    esac
  done
  [ -n "$v" ] || yay_die "usage: yayh whats-new run <version> [--only=<id,…>] [--no-before] [--keep-site]"
  dir="$(_wn_dir "$v")"
  [ -f "$dir/shots.tsv" ] && [ -f "$dir/page.md" ] || yay_die "no shots.tsv and page.md in $dir: run yayh whats-new prepare $v first"
  rows="$(awk -F'\t' -v only=",$only," 'NR > 1 && NF && (only == ",," || index(only, "," $1 ","))' "$dir/shots.tsv")"
  [ -n "$rows" ] || yay_die "no rows in shots.tsv${only:+ for $only}"
  bad="$(printf '%s\n' "$rows" | awk -F'\t' '{ for (i = 1; i <= 7; i++) if (index($i, "TODO")) { printf "%s%s-%s", (k++ ? ", " : ""), $1, $2; break } }')"
  [ -z "$bad" ] || yay_die "shots.tsv still has TODO in: $bad"
  bad="$(printf '%s\n' "$rows" | awk -F'\t' '$2 !~ /^(before|after|setting)$/ || $3 !~ /^(admin|customer|guest)$/ { printf "%s%s-%s", (k++ ? ", " : ""), $1, $2 }')"
  [ -z "$bad" ] || yay_die "shots.tsv has a phase other than before|after|setting or an as other than admin|customer|guest in: $bad"
  [ -z "$nobefore" ] || rows="$(printf '%s\n' "$rows" | awk -F'\t' '$2 != "before"')"
  [ -n "$rows" ] || yay_die "no rows to shoot without the before rows"
  out="$dir/site"; log="$out/shoot.log"; mkdir -p "$out" "$dir/img"; : > "$log"
  export YAY_WN_SETUP="$dir/setup.sh"

  for phase in before after; do
    if [ "$phase" = before ]; then
      printf '%s\n' "$rows" | awk -F'\t' '$2 == "before"' > "$out/rows.tsv"
      [ -s "$out/rows.tsv" ] || continue
      prev="$(yay_fm_get "$dir/page.md" previous 2>/dev/null || true)"
      case "$prev" in ""|TODO) yay_die "page.md has no previous: version for the before rows (or use --no-before)" ;; esac
      zip="$(yay_whatsnew_zip "$prev")" || { printf 'FAIL\tzip\tno zip for %s (--no-before shows the fixes as text)\n' "$prev"; return 1; }
      _wn_site_up "$zip" "$out" --fresh || return $?
    else
      printf '%s\n' "$rows" | awk -F'\t' '$2 != "before"' > "$out/rows.tsv"
      [ -s "$out/rows.tsv" ] || continue
      zip="$(yay_whatsnew_zip "$v")" || { printf 'FAIL\tzip\tno zip for %s\n' "$v"; return 1; }
      _wn_site_up "$zip" "$out" || return $?
    fi
    rc=0; res="$(_wn_shoot "$url" "$out/rows.tsv" "$dir/img")" || rc=$?
    [ -z "$res" ] || printf '%s\n' "$res"
    if [ "$rc" -ne 0 ] && ! grep -q '^FAIL' <<<"$res"; then
      res="$(printf 'FAIL\tshoot\tshoot.mjs stopped (see %s)' "$log")"; printf '%s\n' "$res"
    fi
    fails="$fails$(printf '%s\n' "$res" | awk -F'\t' '$1 == "FAIL" { print $2 }')"$'\n'
    n=$((n + $(awk -F'\t' -v d="$dir/img" '{ f = d "/" $1 "-" $2 ".jpg"; if ((getline x < f) >= 0) { k++; close(f) } } END { print k + 0 }' "$out/rows.tsv")))
  done
  rm -f "$out/rows.tsv"
  f="$(printf '%s' "$fails" | sort -u | grep -c . || true)"

  res="$(_yay_ui_log_scan "$out" "$folder")" || fatal=1
  grep -E '^(FAIL|WARN)' <<<"$res" || true
  _wn_shoot --sheet "$dir/img" "$dir/sheet.jpg" || printf 'WARN\tsheet\tno contact sheet (see %s)\n' "$log"
  [ -n "$keep" ] || (cd "$site" && "$wpenv" stop >/dev/null 2>&1) || true
  printf 'shots\t%s taken, %s failed\t%s/sheet.jpg\n' "$n" "$f" "$dir"
  [ "$f" -eq 0 ] && [ "$fatal" -eq 0 ]
}

# yay_whatsnew_page check|render <version|dir>: templates/whats-new/render.mjs on <dir>/page.md.
yay_whatsnew_page() {
  local mode="$1" d="${2:-}"
  [ -n "$d" ] || yay_die "usage: yayh whats-new $mode <version|dir>"
  [ -d "$d" ] || d="$(_wn_dir "$d")"
  node "$YAY_KIT_ROOT/templates/whats-new/render.mjs" "$mode" "$d"
}
