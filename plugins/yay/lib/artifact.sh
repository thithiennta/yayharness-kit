# shellcheck shell=bash
# Workflow artifacts: brainstorms, plans, bugs, backlog. See reference/artifacts.md.

_art_prefix() {
  case "$1" in
    brainstorm) echo BS ;; plan) echo P ;; bug) echo B ;; backlog) echo BL ;; design) echo UX ;;
    *) yay_die "unknown artifact type '$1' (brainstorm, plan, bug, backlog, design)" ;;
  esac
}

# Relative path for a new artifact of <type> with <slug>.
_art_path() {
  case "$1" in
    brainstorm) printf 'docs/brainstorms/%s-%s.md\n' "$(yay_today)" "$2" ;;
    plan)       printf 'docs/plans/%s.md\n' "$2" ;;
    bug)        printf 'docs/bugs/%s-%s.md\n' "$(yay_today)" "$2" ;;
    backlog)    printf 'docs/backlog/%s.md\n' "$2" ;;
    design)     printf 'docs/designs/%s.md\n' "$2" ;;
  esac
}

# yay_render_vars <template-file> k=v... : substitute {{k}} first, then config keys.
yay_render_vars() {
  local tpl="$1"; shift
  local tmp kv k v; tmp="$(yay_mktemp)"; cp "$tpl" "$tmp"
  for kv in "$@"; do
    k="${kv%%=*}"; v="${kv#*=}"
    awk -v k="{{$k}}" -v v="$v" 'BEGIN{gsub(/\\/,"\\\\",v)} { while ((i = index($0, k)) > 0) $0 = substr($0, 1, i-1) v substr($0, i+length(k)); print }' "$tmp" > "$tmp.n" && mv "$tmp.n" "$tmp"
  done
  yay_render "$tmp"; rm -f "$tmp"
}

# yay_artifact_new <type> "<title>" [key=value...] -> path of the new file.
# Known keys: from, roadmap, type (plan branch type), lane (plan: standard|small, ignored),
# severity, editions; for backlog: kind (idea|decision|deferred), affects, default.
yay_artifact_new() {
  local type="$1" title="$2"; shift 2 || yay_die "usage: yayh artifact new <type> \"<title>\" [key=value...]"
  [ -n "$title" ] || yay_die "a title is required"
  case "$title" in -*) yay_die "title '$title' looks like an option; give the title first: yayh artifact new $type \"<title>\" [key=value...]";; esac
  case "$title" in *$'\n'*) yay_die "title must be one line";; esac
  local prefix id slug rel root from="" roadmap="" ptype="feat" severity="medium" editions kv
  local bl_kind=idea affects="" default="" lane="" tpl found_in=""
  prefix="$(_art_prefix "$type")"
  editions="$({ yay_config_get editions 2>/dev/null || true; } | paste -sd, - | sed 's/,/, /g')"
  for kv in "$@"; do
    case "$kv" in
      from=*) from="${kv#from=}" ;; roadmap=*) roadmap="${kv#roadmap=}" ;;
      type=*) ptype="${kv#type=}" ;; severity=*) severity="${kv#severity=}" ;;
      editions=*) editions="${kv#editions=}" ;; lane=*) lane="${kv#lane=}" ;;
      kind=*) bl_kind="${kv#kind=}" ;; affects=*) affects="${kv#affects=}" ;; default=*) default="${kv#default=}" ;;
      found_in=*) found_in="${kv#found_in=}" ;;
      *) yay_die "unknown key '${kv%%=*}' (from, roadmap, type, lane, severity, editions, kind, affects, default, found_in)" ;;
    esac
  done
  case "$ptype" in feat|fix|chore|refactor|perf|docs|test) ;; *) yay_die "plan type must be feat, fix, chore, refactor, perf, docs or test";; esac
  case "$lane" in ''|standard|small) ;; *) yay_die "lane must be standard or small (a tiny change has no plan file)";; esac
  [ -z "$lane" ] || [ "$type" = plan ] || yay_die "lane is for plans only"
  [ -z "$found_in" ] || [ "$type" = bug ] || yay_die "found_in is for bugs only"
  tpl="$YAY_TEMPLATES/artifacts/$type.md"
  case "$severity" in critical|high|medium|low) ;; *) yay_die "severity must be critical, high, medium or low";; esac
  case "$bl_kind" in idea|decision|deferred) ;; *) yay_die "backlog kind must be idea, decision or deferred";; esac
  case "$default$affects" in *$'\n'*) yay_die "default and affects must be one line";; esac
  case "$default" in *' #'*) yay_die "default can't contain ' #' (front-matter reads it as a comment)";; esac
  [ "$type" = backlog ] || [ "$bl_kind$affects$default" = idea ] || yay_die "kind, affects and default are for backlog notes only"
  [ "$bl_kind" != decision ] || [ -n "$default" ] || yay_die "a decision note needs default=\"<what the work does until it's decided>\""
  affects="$(_bl_list "$affects" | paste -sd, - | sed 's/,/, /g')"
  root="$(yay_repo_root)"
  slug="$(yay_slugify "$title")"
  [ -n "$slug" ] || yay_die "title gives an empty slug"
  rel="$(_art_path "$type" "$slug")"
  [ -e "$root/$rel" ] && yay_die "$rel already exists; pick a different title or open that file"
  mkdir -p "$(dirname "$root/$rel")"
  yay_id_lock
  trap yay_id_unlock EXIT
  id="$(yay_id_next "$prefix")"
  yay_render_vars "$tpl" \
    "id=$id" "title=$title" "slug=$slug" "from=$from" "roadmap=$roadmap" "ptype=$ptype" \
    "severity=$severity" "artifact_editions=$editions" "bl_kind=$bl_kind" \
    "bl_status=$([ "$bl_kind" = idea ] && echo idea || echo open)" "affects=$affects" "default=$default" > "$root/$rel"
  yay_id_unlock; trap - EXIT
  [ -z "$found_in" ] || yay_fm_set "$root/$rel" found_in "$found_in" >/dev/null
  yay_links_refresh "$root/$rel" >/dev/null 2>&1 || true
  printf '%s\n' "$rel"
}

# yay_artifact_resolve <ID|path|slug> -> repo-relative path (exit 3 if none/ambiguous).
yay_artifact_resolve() {
  local q="$1" root hits n
  root="$(yay_repo_root)"
  if [ -f "$root/$q" ]; then printf '%s\n' "$q"; return 0; fi
  if [ -f "$q" ]; then printf '%s\n' "${q#"$root"/}"; return 0; fi
  if printf '%s' "$q" | grep -Eq '^(BS|BL|UX|P|B|R)-[0-9]+$'; then
    hits="$(yay_id_find "$q" 2>/dev/null | sed "s|^$root/||")" || hits=""
  else
    hits="$(cd "$root" && find docs -type f -name "*$(yay_slugify "$q")*.md" 2>/dev/null)" || hits=""
  fi
  n="$(printf '%s' "$hits" | grep -c . || true)"
  if [ "$n" = 1 ]; then printf '%s\n' "$hits"; return 0; fi
  if [ "$n" -gt 1 ]; then printf 'yayh: "%s" matches several artifacts:\n%s\n' "$q" "$hits" >&2; return 3; fi
  local row
  if row="$(yay_archive_find "$q" 2>/dev/null)"; then
    printf 'yayh: %s is archived (%s): git show %s:%s\n' "$q" "$(printf '%s' "$row" | cut -f3)" "$(printf '%s' "$row" | cut -f6)" "$(printf '%s' "$row" | cut -f5)" >&2
  fi
  return 3
}

# yay_artifact_list [type] [--status=s] -> TSV: id status title path
yay_artifact_list() {
  local type="" status="" a root dirs d f id st ti
  for a in "$@"; do case "$a" in --status=*) status="${a#--status=}";; *) type="$a";; esac; done
  root="$(yay_repo_root)"
  case "$type" in
    "") dirs="brainstorms plans bugs backlog designs" ;; brainstorm) dirs=brainstorms ;; plan) dirs=plans ;;
    bug) dirs=bugs ;; backlog) dirs=backlog ;; design) dirs=designs ;; *) yay_die "unknown type $type" ;;
  esac
  for d in $dirs; do
    for f in "$root/docs/$d"/*.md; do
      [ -f "$f" ] || continue
      id="$(yay_fm_get "$f" id 2>/dev/null || true)"; [ -n "$id" ] || continue
      st="$(yay_fm_get "$f" status 2>/dev/null || true)"
      [ -z "$status" ] || [ "$st" = "$status" ] || continue
      ti="$(yay_fm_get "$f" title 2>/dev/null || true)"
      printf '%s\t%s\t%s\t%s\n' "$id" "$st" "$ti" "${f#"$root"/}"
    done
  done
}

# ---------- plans ----------

# yay_plan_tasks <plan> -> TSV: T<n> done|open text
yay_plan_tasks() {
  local f; f="$(yay_repo_root)/$(yay_artifact_resolve "$1")" || yay_die "no plan '$1'"
  awk '/^## /{intasks=($0 ~ /^## Tasks/)} intasks && match($0, /^- \[[ xX]\] T[0-9]+/) {
    done=(substr($0,4,1) != " "); rest=substr($0,7); split(rest, a, " "); t=a[1]; sub(/^T[0-9]+[[:space:]]*/, "", rest)
    printf "%s\t%s\t%s\n", t, (done?"done":"open"), rest }' "$f"
}

# yay_plan_risk <plan> [T<n>] -> TSV: T<n> risk (1, 2 or 3; untagged tasks are 2).
# A task's [risk: N] tag says how hard it is to undo: 1 = copy, UI or docs; 2 = new
# logic; 3 = stores or deletes data, runs in the background, emails customers, touches
# money, personal data or permissions. /yay:implement reviews risk-3 tasks before
# their commit.
yay_plan_risk() {
  local plan="$1" want="${2:-}"
  [ -z "$want" ] || printf '%s' "$want" | grep -Eq '^T[0-9]+$' || yay_die "task must look like T3"
  yay_plan_tasks "$plan" | awk -F '\t' -v want="$want" '
    want != "" && $1 != want { next }
    { r = 2; if (match($3, /\[risk:[[:space:]]*[0-9]+[[:space:]]*\]/)) { r = substr($3, RSTART, RLENGTH); gsub(/[^0-9]/, "", r) }
      print $1 "\t" r; hit = 1 }
    END { if (want != "" && !hit) exit 3 }' || yay_die "$plan has no task $want"
}

# yay_plan_tick <plan> <T<n>> [--undo]
yay_plan_tick() {
  local plan="$1" task="$2" undo="${3:-}" rel f tmp from to
  rel="$(yay_artifact_resolve "$plan")" || yay_die "no plan '$plan'"
  f="$(yay_repo_root)/$rel"
  printf '%s' "$task" | grep -Eq '^T[0-9]+$' || yay_die "task must look like T3"
  if [ "$undo" = --undo ]; then from='x'; to=' '; else from=' '; to='x'; fi
  grep -Eq "^- \[[ xX]\] $task([^0-9]|\$)" "$f" || yay_die "$rel has no task $task"
  tmp="$(yay_mktemp)"
  awk -v t="$task" -v to="$to" '
    !d && $0 ~ ("^- \\[[ xX]\\] " t "([^0-9]|$)") { $0 = "- [" to "]" substr($0, 6); d=1 }
    { print }' "$f" > "$tmp"
  cat "$tmp" > "$f"; rm -f "$tmp"
  printf '%s\t%s\n' "$task" "$([ "$to" = x ] && echo done || echo open)"
}

# _yay_picture_msg <file> -> one message when the file's `picture:` is wrong, else nothing.
# The field is optional (older artifacts have none): empty, "confirmed <YYYY-MM-DD>" with a
# filled ## Picture section, or "skipped <reason>" (reference/preview.md).
_yay_picture_msg() {
  local v; v="$(yay_fm_get "$1" picture 2>/dev/null || true)"
  case "$v" in
    "") ;;
    confirmed\ [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
      [ -n "$(_yay_md_sections "$1" Picture | grep -v '^## ' | grep '[^[:space:]-]')" ] \
        || echo "picture is confirmed but '## Picture' is empty: keep the picture as last shown" ;;
    skipped\ ?*) ;;
    *) echo "picture '$v' is not empty, 'confirmed <YYYY-MM-DD>' or 'skipped <reason>'" ;;
  esac
}

# _yay_plan_cited <plan file> -> TSV: T<n> path line, one per path a task cites in backticks.
# The task line gives every path (line empty when it has none); the indented lines under it
# give only `path:line` cites. A path followed by "(new)" is skipped.
_yay_plan_cited() {
  awk '/^## /{intasks=($0 ~ /^## Tasks/); t=""} !intasks { next }
    /^- \[[ xX]\] T[0-9]+/ { match($0, /T[0-9]+/); t = substr($0, RSTART, RLENGTH); sub_line = 0 }
    !/^- \[[ xX]\] T[0-9]+/ { if (/^[[:space:]]+[^[:space:]]/) sub_line = 1; else { if (/[^[:space:]]/) t = ""; next } }
    t == "" { next }
    { rest = $0
      while (match(rest, /`[^`]+`/)) {
        p = substr(rest, RSTART + 1, RLENGTH - 2); rest = substr(rest, RSTART + RLENGTH)
        if (p !~ /^[A-Za-z0-9._\/-]+(:[0-9]+(-[0-9]+)?)?$/ || p !~ /\// || p ~ /^\/|^\.\.?\/|^https?:/ || rest ~ /^[[:space:]]*\(new\)/) continue
        ln = ""; if (match(p, /:[0-9-]+$/)) { ln = substr(p, RSTART + 1); sub(/^.*-/, "", ln); p = substr(p, 1, RSTART - 1) }
        if (sub_line && ln == "") continue
        print t "\t" p "\t" ln
      }
    }' "$1"
}

# yay_plan_check <plan> -> "error: …" / "warn: …" lines; exit 1 on any error.
yay_plan_check() {
  local rel f root errs=0 st k n
  root="$(yay_repo_root)"
  rel="$(yay_artifact_resolve "$1")" || yay_die "no plan '$1'"
  f="$root/$rel"
  _pe() { echo "error: $*"; errs=$((errs+1)); }
  _pw() { echo "warn: $*"; }
  for k in id title status created; do yay_fm_get "$f" "$k" >/dev/null 2>&1 || _pe "front-matter is missing '$k'"; done
  st="$(yay_fm_get "$f" status 2>/dev/null || true)"
  case "$st" in draft|ready|in-progress|done|dropped) ;; *) _pe "status '$st' is not draft|ready|in-progress|done|dropped";; esac
  grep -q '^## Goal' "$f" || _pe "no '## Goal' section"
  grep -q '^## Tasks' "$f" || _pe "no '## Tasks' section"
  k="$(_yay_picture_msg "$f")"; [ -z "$k" ] || _pe "$k"
  local tasks; tasks="$(yay_plan_tasks "$rel")"
  n="$(printf '%s' "$tasks" | grep -c . || true)"
  [ "$n" -gt 0 ] || _pe "no tasks: write them as '- [ ] T1 …' under ## Tasks"
  local i=1 t
  while IFS="$(printf '\t')" read -r t _ _; do
    [ -n "$t" ] || continue
    [ "$t" = "T$i" ] || _pw "task $t is out of order (expected T$i)"
    i=$((i+1))
  done <<EOF
$tasks
EOF
  # Every task names files (backticked) unless it says (no files).
  awk '/^## /{intasks=($0 ~ /^## Tasks/)} intasks && /^- \[[ xX]\] T[0-9]+/ { if ($0 !~ /`/ && $0 !~ /\(no files\)/) { match($0, /T[0-9]+/); print substr($0, RSTART, RLENGTH) } }' "$f" \
    | while read -r t; do [ -n "$t" ] && echo "warn: task $t names no files (backtick the paths, or write '(no files)')"; done
  # A path a task names must exist, unless the task marks it "(new)": plans that name made-up files fail late.
  # A cited line must be inside its file, and a task says what and where in 120 words, not the edit steps.
  case "$st" in draft|ready)
    _yay_plan_cited "$f" | while IFS="$(printf '\t')" read -r t k n; do
      if [ ! -e "$root/$k" ]; then echo "warn: \`$k\` ($t) doesn't exist: fix the path, or mark a file the task creates \"(new)\""
      elif [ -n "$n" ] && [ -f "$root/$k" ] && [ "$n" -gt "$(awk 'END{print NR}' "$root/$k")" ]; then
        echo "warn: \`$k:$n\` ($t) is past the end of the file ($(awk 'END{print NR}' "$root/$k") lines): look it up again"
      fi
    done
    awk '/^## /{intasks=($0 ~ /^## Tasks/)} !intasks { next }
      function flush() { if (t != "" && w > 120) print t "\t" w; t = ""; w = 0 }
      /^- \[[ xX]\] T[0-9]+/ { flush(); match($0, /T[0-9]+/); t = substr($0, RSTART, RLENGTH); w = NF; next }
      /^[[:space:]]+[^[:space:]]/ { if (t != "") w += NF; next }
      /[^[:space:]]/ { flush() }
      END { flush() }' "$f" | while IFS="$(printf '\t')" read -r t n; do
      echo "warn: task $t is $n words (limit 120): say what changes and where, not the edit steps"
    done ;;
  esac
  # A [size: S|M|L] tag estimates a task; an [after: T<n>] tag names an earlier task it needs.
  local seen="" tag
  while IFS="$(printf '\t')" read -r t _ k; do
    [ -n "$t" ] || continue
    tag="$(printf '%s' "$k" | sed -nE 's/.*\[size:[[:space:]]*([^]]*)\].*/\1/p' | sed -E 's/[[:space:]]+$//')"
    case "$tag" in ''|S|M|L) ;; *) _pw "task $t has size '$tag'; use S, M or L" ;; esac
    set -f
    for k in $(printf '%s' "$k" | sed -nE 's/.*\[after:[[:space:]]*([^]]*)\].*/\1/p' | tr ',' ' '); do
      case " $seen " in *" $k "*) ;; *) _pw "task $t is after '$k', which isn't an earlier task" ;; esac
    done
    set +f
    seen="$seen $t"
  done <<EOF
$tasks
EOF
  # A [tier: <name>] tag sends the task to a subagent on that tier (reference/models.md).
  while IFS="$(printf '\t')" read -r t _ k; do
    tag="$(printf '%s' "$k" | sed -nE 's/.*\[tier:[[:space:]]*([^]]*)\].*/\1/p' | sed -E 's/[[:space:]]+$//')"
    [ -z "$tag" ] || _yay_model_tier_known "$tag" || _pw "task $t has unknown tier '$tag'; it will run as $YAY_MODEL_FALLBACK (one of: $YAY_MODEL_ORDER, or a models.tiers key)"
  done <<EOF
$tasks
EOF
  # A [risk: N] tag is 1, 2 or 3; a risk-3 task needs a test or a command check that proves it.
  local risky=""
  while IFS="$(printf '\t')" read -r t _ k; do
    tag="$(printf '%s' "$k" | sed -nE 's/.*\[risk:[[:space:]]*([^]]*)\].*/\1/p' | sed -E 's/[[:space:]]+$//')"
    case "$tag" in '') ;; 1|2) ;; 3) risky="$risky $t" ;; *) _pw "task $t has risk '$tag'; use 1, 2 or 3 (untagged is 2)" ;; esac
  done <<EOF
$tasks
EOF
  # A Verify item proven by a test ends with its layer: (unit), (integration), (js) or (e2e).
  # An older plan's Tests line with a [layer] item proves it too.
  if [ -n "$risky" ] && ! grep -Eq '^[*][*]Tests:[*][*][[:space:]]*\[(unit|integration|js)\]' "$f"; then
    if ! awk '/^## Verify/{on=1; next} /^## /{on=0} on && !/^<!--/ && (/`[^`]+`[[:space:]]*(→|->)/ || /\((unit|integration|js|e2e)\)/){found=1} END{exit !found}' "$f"; then
      _pw "risk-3 task(s)$risky but no Verify item proves them: add a \`command\` → expected check, or an item a test proves, ending in (unit), (integration), (js) or (e2e)"
    elif ! awk '/^## Verify/{on=1; next} /^## /{on=0} on && !/^<!--/ && /\((unit|integration|js)\)/{found=1} END{exit !found}' "$f" \
      && [ -n "$(yay_config_get commands.test-unit 2>/dev/null)$(yay_config_get commands.test-integration 2>/dev/null)" ]; then
      _pw "risk-3 task(s)$risky are proven only by Verify command checks, which stop running once the plan is done. This repo has tests, so end one Verify item in (unit), (integration) or (js) to keep guarding the risky part (reference/testing.md, \"Verify checks\")"
    fi
  fi
  # Notes left for this plan (lib/backlog.sh): settle them or keep their default on purpose.
  case "$st" in draft|ready|in-progress)
    yay_backlog_open --for="$(yay_fm_get "$f" id 2>/dev/null || echo -)" 2>/dev/null | while IFS="$(printf '\t')" read -r k kind _ _ def ti _; do
      # already answered in the plan: /yay:implement settles it on the branch
      grep -Eq "^[[:space:]]*([-*][[:space:]]*)?((Settles|Open):[[:space:]]*|(\*\*)?D[0-9]+(\*\*)?:?[[:space:]]+open[[:space:]]*\\()$k([^0-9]|\$)" "$f" && continue
      case "$kind" in
        decision) echo "warn: open decision $k ($ti) affects this plan; it follows the default \"$def\" until settled (yayh backlog settle $k decided …)" ;;
        deferred) echo "warn: deferred work $k ($ti) affects this plan: take it as a task (yayh backlog settle $k planned <P-n>) or leave it for later" ;;
      esac
    done ;;
  esac
  # ## Decisions rows (reference/artifacts.md, Plan): an open row waits for its note, a task names rows that exist.
  local rows; rows="$(_yay_md_sections "$f" Decisions | sed -nE 's/^[[:space:]]*[-*][[:space:]]+(\*\*)?(D[0-9]+)(\*\*)?:?[[:space:]]+(open[[:space:]]*\((BL-[0-9]+)\))?.*/\2 \5/p')"
  case "$st" in draft|ready|in-progress)
    printf '%s\n' "$rows" | while read -r k n; do
      [ -n "$n" ] && t="$(yay_artifact_resolve "$n" 2>/dev/null)" || continue
      t="$(yay_fm_get "$root/$t" status 2>/dev/null || true)"
      [ -z "$t" ] || [ "$t" = open ] || _pw "$k is still open but $n is settled ($t): write its answer into the row"
    done ;;
  esac
  case "$st" in draft|ready)
    printf '%s\n' "$tasks" | while IFS="$(printf '\t')" read -r t _ k; do
      for k in $(printf '%s' "$k" | sed -E 's/`[^`]*`//g' | grep -oE '(^|[^A-Za-z0-9_-])D[0-9]+([^A-Za-z0-9_-]|$)' | grep -oE 'D[0-9]+' | sort -u); do
        printf '%s\n' "$rows" | grep -q "^$k " || _pw "task $t names $k, which isn't a row in ## Decisions"
      done
    done ;;
  esac
  # The item's brief (reference/briefs.md): every Done when check should become a Verify check.
  local item want have
  item="$(yay_fm_get "$f" roadmap 2>/dev/null || true)"
  case "$st:$item" in draft:R-*|ready:R-*|in-progress:R-*)
    if yay_brief_path "$item" >/dev/null 2>&1; then
      want="$(yay_brief_checks "$item")"
      have="$(awk '/^## Verify/{on=1; next} /^## /{on=0} on && /^[[:space:]]*([-*]|[0-9]+\.)[[:space:]]+[^[:space:]]/{n++} END{print n+0}' "$f")"
      [ "$have" -ge "$want" ] || _pw "the brief for $item has $want Done when checks but Verify has $have: add a check for each ($(yay_brief_path "$item"))"
    fi ;;
  esac
  if ! awk '/^## Verify/{on=1; next} /^## /{on=0} on && /[^[:space:]]/ && !/^<!--/ && !/^[[:space:]]*([-*]|[0-9]+\.)[[:space:]]*$/{found=1} END{exit !found}' "$f"; then
    _pe "'## Verify' is missing or empty: write exact manual checks"
  fi
  # A command check is run by yayh verify; a test layer at its end makes it look like a test item.
  awk '/^## Verify/{on=1; next} /^## /{on=0} on && /`[^`]+`[[:space:]]*(→|->)/ && /\((unit|integration|js|e2e)\)[[:space:]]*$/{print}' "$f" \
    | while IFS= read -r k; do echo "warn: a command check ends in a test layer; drop the layer, or write a test item instead: $k"; done
  if ! grep -q '^## Risks' "$f"; then _pw "no '## Risks' section: what could break, for whom, and how to roll back"
  elif ! awk '/^## Risks/{on=1; next} /^## /{on=0} on && !/^<!--/ && tolower($0) ~ /roll[ -]?back|revert|undo/{found=1} END{exit !found}' "$f"; then
    _pw "'## Risks' doesn't say how to roll back"
  fi
  yay_links_path_warns "$f"
  [ "$errs" -eq 0 ]
}

# yay_plan_ready <plan> -> plan check's lines, then status ready unless it found an error
# (then exit 1, status unchanged). Warnings don't block: fix them, or keep one on purpose.
# It records the commit the plan was checked against (`checked:`).
yay_plan_ready() {
  local rel root out
  root="$(yay_repo_root)"
  rel="$(yay_artifact_resolve "$1")" || yay_die "no plan '$1'"
  case "$(yay_fm_get "$root/$rel" status 2>/dev/null)" in draft|ready) ;; *) yay_die "$rel is not draft or ready" ;; esac
  if ! out="$(yay_plan_check "$rel" 2>&1)"; then printf '%s\n' "$out"; return 1; fi
  [ -z "$out" ] || printf '%s\n' "$out"
  yay_fm_set "$root/$rel" status ready >/dev/null
  out="$(git -C "$root" rev-parse --short HEAD 2>/dev/null || true)"
  [ -z "$out" ] || yay_fm_set "$root/$rel" checked "$out" >/dev/null
  printf 'ready\t%s\n' "$rel"
}

# ---------- context, decide, brainstorm check ----------

# _yay_md_sections <file> <heading>... -> those "## <heading>" sections, HTML comments dropped.
_yay_md_sections() {
  local f="$1"; shift
  awk -v want="$(printf '%s|' "$@")" '
    BEGIN { n = split(want, w, "|"); for (i = 1; i <= n; i++) if (w[i] != "") keep["## " w[i]] = 1 }
    /^## / { on = ($0 in keep) }
    !on { next }
    /<!--/ && /-->/ { sub(/<!--.*-->/, ""); if ($0 ~ /^[[:space:]]*$/) next }
    /<!--/ { com = 1; next }
    com { if (/-->/) com = 0; next }
    { print }' "$f"
}

# _yay_artifacts_from <ID> -> TSV (id status title path) of artifacts whose from or roadmap is ID.
_yay_artifacts_from() {
  local id="$1" root aid st ti p refs
  root="$(yay_repo_root)"
  yay_artifact_list | while IFS="$(printf '\t')" read -r aid st ti p; do
    [ "$aid" = "$id" ] && continue
    refs=" $(yay_fm_get "$root/$p" from 2>/dev/null || true) $(yay_fm_get "$root/$p" roadmap 2>/dev/null || true) "
    case "$refs" in *" $id "*) printf '%s\t%s\t%s\t%s\n' "$aid" "$st" "$ti" "$p" ;; esac
  done
}

# yay_artifact_context <ID> -> everything a skill reads before it starts on ID, in one go:
# the source itself, the roadmap item's brief (the parts that bind), artifacts that come
# from it, open notes for it, its screenshots and the editions.
yay_artifact_context() {
  local id="$1" root rel item f
  root="$(yay_repo_root)"
  case "$id" in
    R-[0-9]*)
      f="$(_yay_roadmap_need)"
      local r; r="$(_yay_item_range "$f" "$id")"; [ -n "$r" ] || yay_die "no roadmap item $id"
      printf '== %s (roadmap item)\n' "$id"
      # Its version is the file it's in; its mission line is for the people reading the roadmap.
      sed -n "${r% *},${r#* }p" "$f" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' | awk '/^```/ { fenced = 1 } !fenced && /^- mission:/ { next } { print }'
      local tv; tv="$(yay_roadmap_get "$id" target 2>/dev/null || true)"
      printf -- '- version: %s\n' "${tv:-none yet (Later)}"
      item="$id" ;;
    *)
      rel="$(yay_artifact_resolve "$id")" || yay_die "no artifact matches '$id'"
      printf '== %s %s\n' "$id" "$rel"
      awk 'NR == 1 && /^---$/ { fm = 1 } { print } fm && NR > 1 && /^---$/ { fm = 0 }' "$root/$rel" | sed '/^<!--.*-->$/d'
      item="$(yay_fm_get "$root/$rel" roadmap 2>/dev/null || true)"
      case "$item" in R-[0-9]*) ;; *) item="$(yay_fm_get "$root/$rel" from 2>/dev/null || true)" ;; esac
      case "$item" in R-[0-9]*) ;; *) item="" ;; esac ;;
  esac
  if [ -n "$item" ] && f="$(yay_brief_path "$item" 2>/dev/null)"; then
    printf '\n== brief %s (binds: rules, out of scope, done when)\n' "$f"
    _yay_md_sections "$root/$f" "In one line" "Rules and edge cases" "Out of scope" "Done when" "Open questions"
  fi
  local rows; rows="$(_yay_artifacts_from "$id")"
  [ -z "$rows" ] || printf '\n== from %s (id, status, title, path)\n%s\n' "$id" "$rows"
  rows="$(yay_backlog_open --for="$id" 2>/dev/null || true)"
  [ -z "$rows" ] || printf '\n== open notes (id, kind, from, affects, default, title, path)\n%s\n' "$rows"
  rows="$(yay_asset_list "$id" 2>/dev/null || true)"
  [ -z "$rows" ] || printf '\n== screenshots\n%s\n' "$rows"
  printf '\n== editions: %s\n' "$({ yay_config_get editions 2>/dev/null || true; } | paste -sd, - | sed 's/,/, /g')"
}

# yay_artifact_decide <BS-n> "<direction>" -> records the pick: decision + status decided.
yay_artifact_decide() {
  local rel root
  case "$1" in BS-[0-9]*|*brainstorms/*) ;; *) yay_die "decide takes a brainstorm (BS-<n>)" ;; esac
  [ -n "${2:-}" ] || yay_die "usage: yayh artifact decide <BS-n> \"<direction>\""
  root="$(yay_repo_root)"
  rel="$(yay_artifact_resolve "$1")" || yay_die "no brainstorm '$1'"
  yay_fm_set "$root/$rel" decision "$2" >/dev/null
  yay_fm_set "$root/$rel" status decided >/dev/null
  printf 'decided\t%s\t%s\n' "$rel" "$2"
}

# yay_brainstorm_check <BS> -> "error: …" / "warn: …" lines; exit 1 on any error.
yay_brainstorm_check() {
  local rel f root errs=0 st k
  root="$(yay_repo_root)"
  rel="$(yay_artifact_resolve "$1")" || yay_die "no brainstorm '$1'"
  f="$root/$rel"
  _be() { echo "error: $*"; errs=$((errs+1)); }
  _bw() { echo "warn: $*"; }
  for k in id title status created; do yay_fm_get "$f" "$k" >/dev/null 2>&1 || _be "front-matter is missing '$k'"; done
  st="$(yay_fm_get "$f" status 2>/dev/null || true)"
  case "$st" in open|decided|dropped) ;; *) _be "status '$st' is not open|decided|dropped" ;; esac
  [ "$st" != decided ] || [ -n "$(yay_fm_get "$f" decision 2>/dev/null)" ] || _be "status is decided but 'decision' is empty (yayh artifact decide)"
  k="$(_yay_picture_msg "$f")"; [ -z "$k" ] || _be "$k"
  # Older brainstorms (Constraints, Options, Recommendation) still read.
  if ! grep -q '^## Direction' "$f" && grep -q '^## Recommendation' "$f"; then [ "$errs" -eq 0 ]; return; fi
  for k in "Problem" "Direction" "Discarded" "Risks and edge cases" "Open questions"; do
    grep -q "^## $k" "$f" || _be "no '## $k' section"
  done
  [ -n "$(_yay_md_sections "$f" Direction | grep -v '^## ' | grep '[^[:space:]-]')" ] || _be "'## Direction' is empty: the direction you'd build, its size and why"
  [ -n "$(_yay_md_sections "$f" Discarded | grep -E '^[[:space:]]*[-*][[:space:]]+[^[:space:]]')" ] || _bw "nothing under '## Discarded': one line each for the directions you threw away, and why"
  [ -n "$(_yay_md_sections "$f" "Risks and edge cases" | grep -v '^## ' | grep '[^[:space:]-]')" ] || _bw "'## Risks and edge cases' is empty"
  grep -Eq '^[[:space:]]*[-*][[:space:]]+\[[ xX]\][[:space:]]+T[0-9]+' "$f" && _be "it has a task list (T1…): tasks belong in the plan (/yay:plan)"
  yay_links_path_warns "$f"
  [ "$errs" -eq 0 ]
}

# ---------- designs ----------

# _yay_statechart_check <file>: warn lines for the optional ## Statechart section:
# no stateDiagram, no transitions, or a state with no way out (not an end state).
_yay_statechart_check() {
  awk '
    $0 == "## Statechart" { on = 1; next }
    /^## / { on = 0 }
    !on { next }
    /^[[:space:]]*```mermaid/ { fence = 1; next }
    fence && /^[[:space:]]*```/ { fence = 0; next }
    !fence { next }
    /stateDiagram/ { diagram = 1; next }
    /-->/ {
      line = $0; sub(/:.*/, "", line); split(line, p, /-->/)
      a = p[1]; b = p[2]; gsub(/[[:space:]]/, "", a); gsub(/[[:space:]]/, "", b)
      n++
      if (a != "[*]") { seen[a] = 1; out[a] = 1 }
      if (b != "[*]") seen[b] = 1
    }
    END {
      if (!diagram) { print "warn: '\''## Statechart'\'' has no ```mermaid stateDiagram-v2 block"; exit }
      if (!n) { print "warn: '\''## Statechart'\'' has no transitions (A --> B: event)"; exit }
      for (s in seen) if (!(s in out)) printf "warn: statechart state '\''%s'\'' has no way out: add its transitions or '\''%s --> [*]'\''\n", s, s
    }' "$1" | sort
}

# yay_design_check <design> -> "error: …" / "warn: …" lines; exit 1 on any error.
yay_design_check() {
  local rel f errs=0 st k sec n
  rel="$(yay_artifact_resolve "$1")" || yay_die "no design '$1'"
  f="$(yay_repo_root)/$rel"
  for k in id title status created; do yay_fm_get "$f" "$k" >/dev/null 2>&1 || { echo "error: front-matter is missing '$k'"; errs=$((errs+1)); }; done
  st="$(yay_fm_get "$f" status 2>/dev/null || true)"
  case "$st" in draft|ready|dropped) ;; *) echo "error: status '$st' is not draft|ready|dropped"; errs=$((errs+1)) ;; esac
  # A section counts as written when it has a line that isn't a comment, a bare bullet or a bare "Label:".
  _ux_filled() { awk -v h="## $1" '$0 == h { on = 1; next } /^## / { on = 0 }
    on && /[^[:space:]]/ && !/^<!--/ && !/-->$/ && !/^[[:space:]]*([-*]|[0-9]+\.)[[:space:]]*([A-Za-z ]+:)?[[:space:]]*$/ { found = 1 }
    END { exit !found }' "$f"; }
  for sec in Job Flow Screens States Copy Acceptance; do
    if ! grep -qx "## $sec" "$f"; then echo "error: no '## $sec' section"; errs=$((errs+1))
    elif ! _ux_filled "$sec"; then echo "error: '## $sec' is empty"; errs=$((errs+1)); fi
  done
  for sec in "Where it lives" Accessibility; do
    grep -qx "## $sec" "$f" && _ux_filled "$sec" || echo "warn: '## $sec' is missing or empty"
  done
  n="$(awk '/^## Screens/{on=1; next} /^## /{on=0} on && /^### /{n++} END{print n+0}' "$f")"
  awk '/^## Screens/{on=1; next} /^## /{on=0} on && /^```/{found=1} END{exit !found}' "$f" \
    || echo "warn: '## Screens' has no wireframe: draw each screen in a \`\`\` block"
  [ "$n" -le 4 ] || echo "warn: $n screens: a simple design rarely needs more than 4; merge or cut some"
  awk '/^## States/{on=1; next} /^## /{on=0} on && !/^<!--/' "$f" | grep -iE 'error|fail' >/dev/null \
    || echo "warn: '## States' says nothing about errors"
  grep -qx "## Statechart" "$f" && _ux_filled Statechart && _yay_statechart_check "$f"
  yay_links_path_warns "$f"
  [ "$errs" -eq 0 ]
}

# ---------- carrying artifacts into a worktree ----------

# yay_artifact_carry <worktree> <path>... : move untracked artifact files from
# the main checkout into the same path in the worktree. A path may be a folder
# (docs/assets/R-5). An artifact's untracked screenshots (docs/assets/<its id>/)
# go with it.
yay_artifact_carry() {
  local wt="$1"; shift
  local root p id a
  root="$(yay_repo_root)"
  [ -d "$wt" ] || yay_die "no worktree at $wt"
  for p in "$@"; do
    p="${p#"$root"/}"; p="${p%/}"
    if [ -d "$root/$p" ]; then
      while IFS= read -r a; do [ -n "$a" ] && _yay_carry_one "$root" "$wt" "$a"; done <<EOF
$(cd "$root" && find "$p" -type f | sort)
EOF
      rmdir "$root/$p" 2>/dev/null || true
      continue
    fi
    _yay_carry_one "$root" "$wt" "$p"
    case "$p" in *.md) ;; *) continue ;; esac
    id="$(yay_fm_get "$wt/$p" id 2>/dev/null || yay_fm_get "$root/$p" id 2>/dev/null || true)"
    [ -n "$id" ] || continue
    a="$(yay_asset_dir "$id")"
    [ -d "$root/$a" ] || continue
    while IFS= read -r a; do
      [ -n "$a" ] || continue
      git -C "$root" ls-files --error-unmatch -- "$a" >/dev/null 2>&1 && continue
      _yay_carry_one "$root" "$wt" "$a"
    done <<EOF
$(cd "$root" && find "$(yay_asset_dir "$id")" -type f | sort)
EOF
    rmdir "$root/$(yay_asset_dir "$id")" 2>/dev/null || true
  done
}

_yay_carry_one() { # <root> <worktree> <rel path>
  local root="$1" wt="$2" p="$3"
  [ -f "$root/$p" ] || yay_die "no such file: $p"
  if git -C "$root" ls-files --error-unmatch -- "$p" >/dev/null 2>&1; then
    if git -C "$root" diff --quiet -- "$p"; then printf 'tracked\t%s\n' "$p"; return 0; fi
    yay_die "$p is tracked and modified in the main checkout; commit it on its own branch or move the change by hand"
  fi
  if [ -e "$wt/$p" ] && ! cmp -s "$root/$p" "$wt/$p"; then yay_die "$wt/$p already exists and differs"; fi
  mkdir -p "$(dirname "$wt/$p")"
  cp "$root/$p" "$wt/$p" && rm -f "$root/$p"
  printf 'carried\t%s\n' "$p"
}

# ---------- id conflicts with the base branch ----------

# yay_id_conflicts [base] -> TSV: conflict<TAB>ID<TAB>our-file<TAB>base-file ; exit 1 if any.
yay_id_conflicts() {
  local base="${1:-}" root ours f id theirs rc=0
  [ -n "$base" ] || base="$(yay_base_branch)"
  root="$(yay_repo_root)"
  ours="$( { git -C "$root" diff --name-only --diff-filter=A "$base"...HEAD -- docs/ 2>/dev/null; git -C "$root" ls-files --others --exclude-standard -- docs/; } | grep '\.md$' | sort -u || true)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    id="$(yay_fm_get "$root/$f" id 2>/dev/null || true)"; [ -n "$id" ] || continue
    theirs="$(git -C "$root" grep -l -E "^(id: |### )${id}( |\$)" "$base" -- docs/ 2>/dev/null | sed "s|^$base:||" | grep -vx "$f" | sed -n 1p || true)"
    if [ -n "$theirs" ]; then printf 'conflict\t%s\t%s\t%s\n' "$id" "$f" "$theirs"; rc=1; fi
  done <<EOF
$ours
EOF
  return $rc
}

# ---------- running configured commands ----------

# yay_run <command-name> [k=v...] : run commands.<name> from the repo root.
yay_run() {
  local name="$1"; shift
  local cmd root
  cmd="$(yay_config_get "commands.$name" 2>/dev/null)" || yay_die "no commands.$name in .yay/config.json (this step doesn't apply here)"
  cmd="$(yay_fill "$cmd" "slug=$(yay_config_get plugin.slug)" "$@")"
  case "$cmd" in *'{'*'}'*) yay_die "commands.$name still has a placeholder after filling: $cmd (pass k=v)";; esac
  # YAY_RUN_APPEND: already shell-quoted extra arguments (yayh e2e run passes Playwright's).
  [ -z "${YAY_RUN_APPEND:-}" ] || cmd="$cmd $YAY_RUN_APPEND"
  root="$(yay_repo_root)"
  # Honour .nvmrc / .node-version through nvm when the active Node differs.
  local pre="" want nvm_sh="${NVM_DIR:-$HOME/.nvm}/nvm.sh"
  want="$(cat "$root/.nvmrc" 2>/dev/null || cat "$root/.node-version" 2>/dev/null || true)"
  want="$(printf '%s' "$want" | tr -d 'v[:space:]')"
  if [ -n "$want" ] && [ -s "$nvm_sh" ]; then
    case "$(node -v 2>/dev/null | tr -d v)" in
      "$want"|"$want".*) ;;
      *) pre=". \"$nvm_sh\" >/dev/null 2>&1 && nvm use \"$want\" >/dev/null && " ;;
    esac
  fi
  printf 'yayh run %s: %s%s\n' "$name" "${pre:+(nvm use $want) }" "$cmd" >&2
  (cd "$root" && bash -c "$pre$cmd")
}

# ---------- debug instrumentation ----------

# yay_debug_markers -> path:line:text for every yay:debug comment marker in
# tracked and untracked (non-ignored) non-markdown files.
yay_debug_markers() {
  local root; root="$(yay_repo_root)"
  ( cd "$root" && { git ls-files; git ls-files --others --exclude-standard; } \
      | grep -vE '\.(md|mdx)$' \
      | while IFS= read -r f; do [ -f "$f" ] && printf '%s\0' "$f"; done \
      | xargs -0 grep -nE '(//|#|/\*|<!--)[[:space:]]*yay:debug' 2>/dev/null ) || true
}

# ---------- where artifacts live (all worktrees) ----------

# yay_artifact_where <ID> -> TSV: worktree branch state(tracked|untracked|modified) path
# Every copy of the artifact that declares ID, in this checkout and every other worktree.
yay_artifact_where() {
  local id="$1" wt f br st rel
  [ -n "$id" ] || yay_die "usage: yayh artifact where <ID>"
  while IFS= read -r wt; do
    br="$(git -C "$wt" symbolic-ref --short -q HEAD 2>/dev/null || echo detached)"
    for f in "$wt"/docs/*/*.md; do
      [ -f "$f" ] || continue
      [ "$(yay_fm_get "$f" id 2>/dev/null || true)" = "$id" ] || continue
      rel="${f#"$wt"/}"
      if ! git -C "$wt" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1; then st=untracked
      elif git -C "$wt" diff --quiet HEAD -- "$rel" 2>/dev/null; then st=tracked
      else st=modified; fi
      printf '%s\t%s\t%s\t%s\n' "$wt" "$br" "$st" "$rel"
    done
  done <<EOT
$(yay_worktree_roots)
EOT
}

# yay_artifact_tidy [--yes] -> TSV: removed|would-remove <path> <worktree that has it committed>
# Untracked artifacts in this checkout whose exact copy is committed in another
# worktree: leftovers of a carry that didn't finish. Only byte-identical copies
# count, so nothing that holds unsaved work is ever removed. Without --yes, list only.
yay_artifact_tidy() {
  local yes=0 root f rel wt other
  [ "${1:-}" != --yes ] || yes=1
  root="$(cd "$(yay_repo_root)" && pwd -P)"
  git -C "$root" ls-files --others --exclude-standard -- docs/brainstorms docs/plans docs/bugs docs/backlog docs/designs 2>/dev/null \
  | while IFS= read -r rel; do
      case "$rel" in *.md) ;; *) continue ;; esac
      f="$root/$rel"; other=""
      while IFS= read -r wt; do
        [ "$wt" != "$root" ] || continue
        [ -f "$wt/$rel" ] && cmp -s "$f" "$wt/$rel" && git -C "$wt" ls-files --error-unmatch -- "$rel" >/dev/null 2>&1 \
          && git -C "$wt" diff --quiet HEAD -- "$rel" 2>/dev/null && { other="$wt"; break; }
      done <<EOT
$(yay_worktree_roots)
EOT
      [ -n "$other" ] || continue
      if [ "$yes" = 1 ]; then rm -f "$f"; printf 'removed\t%s\t%s\n' "$rel" "$other"
      else printf 'would-remove\t%s\t%s\n' "$rel" "$other"; fi
    done
}
