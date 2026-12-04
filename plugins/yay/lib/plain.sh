# shellcheck shell=bash
# Plain-language pages (roadmap item briefs, lib/brief.sh): the checker that keeps the words
# plain and the one page or paste-ready text they render to. The agent writes markdown only;
# render owns the look, check owns the words.

YAY_PLAIN_LANGS="en vi"

_plain_lang_ok() { yay_in_list "$1" "$(printf '%s\n' $YAY_PLAIN_LANGS)" || yay_die "unknown language '$1' ($YAY_PLAIN_LANGS)"; }

# _plain_dev <lang>: the optional, last, folded section for technical detail.
_plain_dev() { case "$1" in vi) echo "Dành cho lập trình viên" ;; *) echo "For developers" ;; esac; }

# _plain_lang_of <file>: the page's language (front-matter lang, default en).
_plain_lang_of() { local l; l="$(yay_fm_get "$1" lang 2>/dev/null || true)"; printf '%s\n' "${l:-en}"; }

# _plain_slug "<title>": yay_slugify after folding Vietnamese letters to ASCII.
_plain_slug() {
  local t="$1" from to
  t="$(printf '%s' "$t" | LC_ALL=C sed -E "s/$(printf '\314[\200-\277]|\315[\200-\257]')//g")"   # combining marks (NFD)
  for from in "a:à|á|ạ|ả|ã|â|ầ|ấ|ậ|ẩ|ẫ|ă|ằ|ắ|ặ|ẳ|ẵ|À|Á|Ạ|Ả|Ã|Â|Ầ|Ấ|Ậ|Ẩ|Ẫ|Ă|Ằ|Ắ|Ặ|Ẳ|Ẵ" \
              "e:è|é|ẹ|ẻ|ẽ|ê|ề|ế|ệ|ể|ễ|È|É|Ẹ|Ẻ|Ẽ|Ê|Ề|Ế|Ệ|Ể|Ễ" "i:ì|í|ị|ỉ|ĩ|Ì|Í|Ị|Ỉ|Ĩ" \
              "o:ò|ó|ọ|ỏ|õ|ô|ồ|ố|ộ|ổ|ỗ|ơ|ờ|ớ|ợ|ở|ỡ|Ò|Ó|Ọ|Ỏ|Õ|Ô|Ồ|Ố|Ộ|Ổ|Ỗ|Ơ|Ờ|Ớ|Ợ|Ở|Ỡ" \
              "u:ù|ú|ụ|ủ|ũ|ư|ừ|ứ|ự|ử|ữ|Ù|Ú|Ụ|Ủ|Ũ|Ư|Ừ|Ứ|Ự|Ử|Ữ" "y:ỳ|ý|ỵ|ỷ|ỹ|Ỳ|Ý|Ỵ|Ỷ|Ỹ" "d:đ|Đ"; do
    to="${from%%:*}"; t="$(printf '%s' "$t" | LC_ALL=C sed -E "s/${from#*:}/$to/g")"
  done
  yay_slugify "$t"
}

# _plain_check <file> <label> <max words> "<limits>" <dev heading> <devs 0|1> <steps heading> <steps max>
#   <bullets max> <checklist heading> <out-of-scope heading>, the required ## sections on stdin (the first
#   is the one-line summary) -> "error: …" / "warn: …" lines; exit 1 on any error. Used by
#   item briefs: plain words, no code outside the developer section (or in backticks when devs is 1).
_plain_check() {
  local f="$1" label="$2" max="$3" lim="$4" devh="$5" devs="$6" stepsh="$7" stepsmax="$8" bulletsmax="$9" checkh="${10}" outh="${11}" emoji out rc
  # Emoji and pictographs: the symbol blocks (U+2600-27BF, U+2B00-2BFF), U+1F000+, and the emoji variation selector.
  emoji="$(LC_ALL=C grep -nE "$(printf '\360\237|\342[\230-\236]|\342[\254\255]|\357\270\217')" "$f" | cut -d: -f1 | paste -sd, - || true)"
  # shellcheck disable=SC2086
  set -- $lim
  out="$(awk -v max="$max" -v leadmax="$2" -v sentmax="$3" -v paramax="$4" \
    -v title="$(yay_fm_get "$f" title 2>/dev/null || true)" -v emoji="$emoji" -v label="$label" -v devh="$devh" \
    -v devs="$devs" -v stepsh="$stepsh" -v stepsmax="$stepsmax" -v bulletsmax="$bulletsmax" -v checkh="$checkh" -v outh="$outh" '
    function err(m) { print "error: " m; errs++ }
    function warn(m) { if (!(m in seenw)) { print "warn: " m; seenw[m] = 1 } }
    function words(s,   n, t) { t = s; gsub(/\*\*|\[|\]\([^)]*\)/, " ", t); n = split(t, _w, /[ \t]+/); if (_w[1] == "") n--; if (n > 0 && _w[n] == "") n--; return n }
    function sentences(s, where,   n, i, parts) {
      n = split(s, parts, /[.!?]+( |$)/)
      for (i = 1; i <= n; i++) if (words(parts[i]) > sentmax) warn("a sentence in " where " has " words(parts[i]) " words: split it")
    }
    function endpara() { if (para != "") { if (words(para) > paramax) warn("a paragraph in " where() " has " words(para) " words: use 2-4 bullets"); para = "" } }
    function bmax(s) { return (s == stepsh && stepsh != "") ? stepsmax : bulletsmax }
    function where() { return sec == "" ? "the top" : "'\''## " sec "'\''" }
    function plain(s, n,   t, w, k) {
      t = s
      gsub(/\]\([^)]*\)/, "]", t); gsub(/https?:\/\/[^ )]*/, "", t)
      if (t ~ /`/) err("code in " where() " (line " n "): say it in words, or move it to ## " devh)
      hint = devs ? "put it in backticks so it reads as code" : "readers do not know the code; move it to ## " devh
      if (t ~ /[A-Za-z0-9_-]+\.(php|js|jsx|ts|tsx|css|scss|json|md|sh|py|html|ya?ml|xml|sql|lock)([^A-Za-z0-9]|$)/ || t ~ /[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]/)
        err("file or folder name in " where() " (line " n "): " hint)
      if (t ~ /[A-Za-z_][A-Za-z0-9_]*\(\)/ || t ~ /::/ || t ~ /\$[A-Za-z_]/)
        err("code name in " where() " (line " n "): " (devs ? hint : "describe what it does instead"))
      if (!devs && (t ~ /(^|[^A-Za-z0-9])[a-z][a-z0-9]*_[a-z0-9_]+/ || t ~ /(^|[^A-Za-z])[a-z]+[A-Z][A-Za-z]*/))
        warn("line " n " looks like a code name (snake_case or camelCase): use plain words")
      if (t ~ /(^|[^A-Za-z])(R|P|B|BS|BL|UX)-[0-9]+/ || t ~ /(^|[ (])#[0-9]+/)
        warn("an internal id or PR number on line " n ": readers do not know it; say what it is, or move it to ## " devh)
      if (t ~ /->/) warn("'\''->'\'' on line " n ": write it as a sentence")
      k = tolower(" " t " "); gsub(/[^a-z0-9]+/, " ", k)
      hit = ""; for (i = 1; i in J; i++) if (index(k, " " J[i] " ")) hit = hit (hit == "" ? "" : ", ") J[i]
      if (hit != "" && !devs) warn("jargon on line " n " (" hit "): say what it means for the user")
      bold += gsub(/\*\*[^*]+\*\*/, "&", t)
    }
    BEGIN {
      split("api endpoint endpoints hook hooks callback callbacks payload schema refactor refactored refactoring nonce ajax regex cron transient transients middleware singleton namespace async repo commit commits merged rebase deploy deployed pr ci pipeline backend frontend hpos sdk dto orm push debug database server", J, " ")
    }
    NR == FNR { need[$0] = 1; needs[++nneed] = $0; if (nneed == 1) leadh = $0; next }
    FNR == 1 && $0 == "---" { infm = 1; next }
    infm { if ($0 == "---") infm = 0; next }
    $0 == "<!-- yay:links -->" { inlinks = 1; next }
    inlinks { if ($0 == "<!-- /yay:links -->") inlinks = 0; next }
    /<!--/ { err("template hint left on line " FNR ": write the section and delete the hint") ; next }
    /^[ \t]*```/ {
      if (!dev && !fence && !(devs && sec != "" && sec != leadh)) err("code block in " where() ": " (devs ? "code goes in the steps, not the summary" : "move it to ## " devh))
      fence = !fence; next
    }
    fence { if (dev) devwords += words($0); next }
    /^# / { h1++; if (h1 > 1) err("a second # title on line " FNR ": one title only"); next }
    /^###/ { err("sub-heading on line " FNR ": use only the ## sections of the template"); next }
    /^## / {
      endpara(); if (sec != "" && bullets[sec] > bmax(sec)) warn("'\''## " sec "'\'' has " bullets[sec] " items (limit " bmax(sec) "): cut or merge some")
      sec = substr($0, 4); sub(/[ \t]+$/, "", sec)
      if (dev) err("'\''## " sec "'\'' comes after ## " devh ": that section must be last")
      if (sec == devh) { dev = 1; next }
      if (sec in have) err("'\''## " sec "'\'' appears twice")
      have[sec] = 1; order[++nsec] = sec
      if (!(sec in need)) warn("'\''## " sec "'\'' is not a " label " section: fold it into one or drop it")
      next
    }
    /^[ \t]*$/ { endpara(); next }
    /^[ \t]*([-*+]|[0-9]+[.)])([ \t]+\[[ xX]\])?[ \t]*$/ { next }
    dev { devwords += words($0); next }
    {
      line = $0
      if (line ~ /<[A-Za-z\/!]/) err("HTML on line " FNR ": plain text only, the page has its own look")
      if (line ~ /!\[/) err("image on line " FNR ": share screenshots separately")
      if (line ~ /^[ \t]*\|/) err("table on line " FNR ": use a short list")
      filled[sec] = 1
      total += words(line)
      if (sec == checkh && checkh != "") { if (line ~ /^[ \t]*[-*] \[[ xX]\][ \t]/) checks++; else warn("line " FNR " in '\''## " checkh "'\'': write each check as - [ ] so a tester can tick it") }
      if (sec == outh && outh != "") { o = tolower(line); sub(/^[ \t]*[-*][ \t]*/, "", o); sub(/[ \t.]+$/, "", o); if (o !~ /^(none|n\/a|nothing|không|không có)$/) outreal = 1 }
      if (sec == leadh) lead += words(line)
      pl = line; if (devs && sec != leadh) gsub(/`[^`]*`/, " ", pl)
      plain(pl, FNR)
      if (line ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/) {
        endpara(); if (line !~ /^[ \t][ \t]/) bullets[sec]++; else warn("nested list on line " FNR ": keep lists flat")
        t = line; sub(/^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/, "", t); sentences(t, where())
      } else { para = para " " line; sentences(line, where()) }
    }
    END {
      endpara(); if (sec != "" && bullets[sec] > bmax(sec)) warn("'\''## " sec "'\'' has " bullets[sec] " items (limit " bmax(sec) "): cut or merge some")
      if (title == "") err("front-matter has no title")
      else if (words(title) > 10) warn("the title has " words(title) " words: aim for under 8")
      if (h1 == 0) err("no # title line")
      for (i = 1; i <= nneed; i++) { s = needs[i]
        if (!(s in have)) err("no '\''## " s "'\'' section")
        else if (!(s in filled)) err("'\''## " s "'\'' is empty")
      }
      if (lead > leadmax) err("'\''## " leadh "'\'' has " lead " words: say what this is and what you want from the reader in under " leadmax)
      if (order[1] != "" && order[1] != leadh) warn("start with ## " leadh ", so the reader knows the point first")
      if (total > max) err("the " label " is " total " words (limit " max ", ## " devh " not counted): cut it down")
      if (devwords > 200) warn("## " devh " has " devwords " words: keep it under 200, link the PR or plan for the rest")
      if (bold > 4) warn(bold " bold phrases: bold only the one thing the reader must not miss")
      if (checkh != "" && (checkh in have)) {
        if (checks < 3) err("'\''## " checkh "'\'' has " checks + 0 " checks: write 3-7 things a tester can tick")
        else if (checks > 7) warn("'\''## " checkh "'\'' has " checks " checks: keep the 7 that matter, or split the item")
      }
      if (outh != "" && (outh in filled) && !outreal) warn("'\''## " outh "'\'' says nothing is out of scope: name at least one thing this does not do")
      if (emoji != "") err("emoji or symbols on line " emoji ": plain words only")
      exit errs > 0
    }' - "$f")" && rc=0 || rc=$?
  [ -z "$out" ] || printf '%s\n' "$out"
  return "$rc"
}

# _plain_md2html <file>: the plain markdown subset check allows, as HTML.
_plain_md2html() {
  awk -v leadh="$2" -v devh="$3" '
    function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); return s }
    function inl(s,   out, m, a, b, url, txt) {
      s = esc(s); out = ""
      while (match(s, /\[[^]]+\]\(https?:\/\/[^) ]+\)/)) {
        m = substr(s, RSTART, RLENGTH); a = index(m, "](")
        txt = substr(m, 2, a - 2); url = substr(m, a + 2, length(m) - a - 2); gsub(/"/, "%22", url)
        out = out substr(s, 1, RSTART - 1) "<a href=\"" url "\">" txt "</a>"; s = substr(s, RSTART + RLENGTH)
      }
      s = out s; out = ""
      while (match(s, /\*\*[^*]+\*\*/)) { out = out substr(s, 1, RSTART - 1) "<strong>" substr(s, RSTART + 2, RLENGTH - 4) "</strong>"; s = substr(s, RSTART + RLENGTH) }
      s = out s; out = ""
      while (match(s, /`[^`]+`/)) { out = out substr(s, 1, RSTART - 1) "<code>" substr(s, RSTART + 1, RLENGTH - 2) "</code>"; s = substr(s, RSTART + RLENGTH) }
      return out s
    }
    function close_list() { if (list != "") { if (li) print "</li>"; print "</" list ">"; list = ""; li = 0 } }
    function close_block() { if (para != "") { print "<p>" inl(para) "</p>"; para = "" } close_list() }
    function close_sec() { close_block(); if (lead) { print "</div>"; lead = 0 } }
    FNR == 1 && $0 == "---" { infm = 1; next }
    infm { if ($0 == "---") infm = 0; next }
    $0 == "<!-- yay:links -->" { inlinks = 1; next }
    inlinks { if ($0 == "<!-- /yay:links -->") inlinks = 0; next }
    /<!--/ { next }
    /^[ \t]*```/ { if (!fence && (list == "" || $0 !~ /^[ \t]/)) close_block(); if (fence) print (fstart ? "<pre><code>" : "") "</code></pre>"; else fi = match($0, /[^ \t]/) - 1
      fence = !fence; fstart = 1; next }
    fence { l = $0; if (fi > 0 && substr(l, 1, fi) ~ /^[ \t]*$/) l = substr(l, fi + 1)
      printf (fstart ? "<pre><code>%s" : "\n%s"), esc(l); fstart = 0; next }
    /^# / { next }
    /^## / {
      close_sec(); h = substr($0, 4); sub(/[ \t]+$/, "", h)
      if (h == devh) { print "<details>\n<summary>" esc(devh) "</summary>"; dev = 1 }
      else if (h == leadh) { print "<div class=\"lead\">"; lead = 1 }
      else print "<h2>" esc(h) "</h2>"
      next
    }
    /^[ \t]*$/ { if (list == "") close_block(); next }
    /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/ {
      if (para != "") { print "<p>" inl(para) "</p>"; para = "" }
      want = ($0 ~ /^[ \t]*[0-9]/) ? "ol" : "ul"
      if (list != want) { close_list(); n = $0; sub(/^[ \t]*/, "", n); n = n + 0
        print "<" want (want == "ol" && n > 1 ? " start=\"" n "\"" : "") ">"; list = want }
      else if (li) print "</li>"
      t = $0; sub(/^[ \t]*([-*+]|[0-9]+[.)])[ \t]+/, "", t); box = ""
      if (t ~ /^\[[ xX]\][ \t]/) { box = "<input type=\"checkbox\" disabled" (t ~ /^\[ \]/ ? "" : " checked") "> "; sub(/^\[[ xX]\][ \t]+/, "", t) }
      printf "<li>%s%s", box, inl(t); li = 1; next
    }
    list != "" && /^[ \t]/ { t = $0; sub(/^[ \t]+/, "", t); print ""; print "<p>" inl(t) "</p>"; next }
    { close_list(); t = $0; sub(/^[ \t]+/, "", t); para = (para == "" ? t : para " " t) }
    END { close_sec(); if (fence) print "</code></pre>"; if (dev) print "</details>" }' "$1"
}

# _plain_md2text <file>: plain text to paste into chat.
_plain_md2text() {
  awk -v title="$2" -v by="$3" -v leadh="$4" -v devh="$5" '
    function inl(s,   out, m, a) {
      out = ""
      while (match(s, /\[[^]]+\]\([^)]+\)/)) { m = substr(s, RSTART, RLENGTH); a = index(m, "](")
        out = out substr(s, 1, RSTART - 1) substr(m, 2, a - 2) " (" substr(m, a + 2, length(m) - a - 2) ")"; s = substr(s, RSTART + RLENGTH) }
      s = out s; gsub(/\*\*/, "", s); return s
    }
    BEGIN { print title; if (by != "") print by }
    FNR == 1 && $0 == "---" { infm = 1; next }
    infm { if ($0 == "---") infm = 0; next }
    /^[ \t]*```/ { print; fence = !fence; next }
    fence { print; next }
    $0 == "<!-- yay:links -->" { inlinks = 1; next }
    inlinks { if ($0 == "<!-- /yay:links -->") inlinks = 0; next }
    /<!--/ || /^# / { next }
    /^## / { h = substr($0, 4); sub(/[ \t]+$/, "", h); print ""; if (h != leadh) print (h == devh ? "---\n" devh : h); next }
    /^[ \t]*$/ { next }
    /^[ \t]*[*+-][ \t]/ { t = $0; sub(/^[ \t]*[*+-][ \t]+/, "", t); print "- " inl(t); next }
    { t = $0; ind = ($0 ~ /^[ \t]/) ? "   " : ""; sub(/^[ \t]+/, "", t); print ind inl(t) }' "$1"
}

# _plain_render <file> <lang> <summary heading> <dev heading> [<html out>]: the kit's one plain
# page at <html out>, or paste-ready text on stdout. Used by item briefs.
_plain_render() {
  local f="$1" lang="$2" leadh="$3" devh="$4" html="${5:-}" title author date by body
  title="$(yay_fm_get "$f" title)"; author="$(yay_fm_get "$f" author 2>/dev/null || true)"
  date="$(yay_fm_get "$f" date 2>/dev/null || yay_fm_get "$f" created 2>/dev/null || true)"
  by="$author${author:+${date:+ · }}$date"
  if [ -z "$html" ]; then _plain_md2text "$f" "$title" "$by" "$leadh" "$devh"; return; fi
  body="$(yay_mktemp)"; mkdir -p "$(dirname "$html")"
  _plain_md2html "$f" "$leadh" "$devh" > "$body"
  T="$title" BY="$by" L="$lang" awk -v body="$body" '
    function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); gsub(/"/, "\\&quot;", s); return s }
    BEGIN { t = esc(ENVIRON["T"]); b = esc(ENVIRON["BY"]); lg = ENVIRON["L"] }
    $0 == "{{body}}" { while ((getline bl < body) > 0) print bl; next }
    { while ((i = index($0, "{{title}}")) > 0)  $0 = substr($0, 1, i-1) t substr($0, i+9)
      while ((i = index($0, "{{byline}}")) > 0) $0 = substr($0, 1, i-1) b substr($0, i+10)
      while ((i = index($0, "{{lang}}")) > 0)   $0 = substr($0, 1, i-1) lg substr($0, i+8)
      print }' "$YAY_TEMPLATES/plain-page.html" > "$html"
  rm -f "$body"
}
