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
    t="$(yay_git describe --tags --abbrev=0 "$tag^" 2>/dev/null || true)"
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
  [ -z "$z" ] || { printf '%s/%s\n' "$root" "$z"; return; }
  cache="$root/release/whats-new/zips/$slug-$e-$v.zip"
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
  local zip="$1" out="$2" fresh="${3:-}" t
  _yay_ui_site_up "$zip" "$out" whats-new --playwright || return $?
  if [ -n "$fresh" ]; then (cd "$site" && "$wpenv" clean development >"$out/wp-env-clean.log" 2>&1) || true; fi
  if [ "$(yay_kind)" = theme ]; then _yay_ui_cli wp theme activate "$folder" >/dev/null || true
  else
    _yay_ui_cli wp plugin activate "$folder/$main" >/dev/null || { printf 'FAIL\twhats-new\t%s does not activate\n' "$folder"; return 1; }
    t="$(yay_config_get release.showcaseTheme 2>/dev/null || echo brandy)"
    if ! _yay_ui_cli wp theme install "$t" --activate >/dev/null; then
      printf 'WARN\ttheme\t%s could not be installed, using twentytwentyfive\n' "$t"
      _yay_ui_cli wp theme activate twentytwentyfive >/dev/null || true
    fi
  fi
  ( wp() { _yay_ui_cli wp "$@"; }
    # shellcheck source=../templates/whats-new/seed.sh
    . "$YAY_KIT_ROOT/templates/whats-new/seed.sh" ) >"$out/seed.log" 2>&1 \
    || printf 'WARN\tseed\tthe seed did not finish (see %s)\n' "$out/seed.log"
  return 0
}

# yay_whatsnew_site <zip> [--fresh]: start the site for a look around; prints its url.
yay_whatsnew_site() {
  local zip="" fresh="" a site wpenv url folder main out
  for a in "$@"; do case "$a" in --fresh) fresh=1 ;; -*) yay_die "usage: yayh whats-new site <zip> [--fresh]" ;; *) zip="$a" ;; esac; done
  [ -f "$zip" ] || yay_die "usage: yayh whats-new site <zip> [--fresh]"
  out="$(_wn_dir site)"; mkdir -p "$out"
  _wn_site_up "$zip" "$out" "$fresh" || return $?
  printf 'url\t%s\n' "$url"
}
