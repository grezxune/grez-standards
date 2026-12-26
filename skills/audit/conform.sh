#!/usr/bin/env bash
# Checks a project against the shared rules its AGENTS.md block carries.
# Static checks only: no build, no tests, no network, and no writes to the
# project. It finishes in a few seconds on a large repo.
#
# Usage:
#   conform.sh [--parts "<parts>"] <repo>
#
#   --parts   Parts to check, such as "quality code security git writing".
#             By default they come from the grez-standards block in the
#             repo's AGENTS.md. With no block, the always-on parts are
#             checked and the block is reported missing.
#
# Each result is one line, "<STATUS> <check-id>  <detail>", where STATUS is
# PASS, WARN, FAIL or SKIP. A SUMMARY line comes last. The exit status is 0
# with no FAIL, 1 with any FAIL, and 2 on a usage error.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
self="$here/$(basename "${BASH_SOURCE[0]}")"
tools="$(cd "$here/../.." && pwd -P)"
usage() {
  if [ "${1:-2}" = 0 ]; then
    sed -n '2,16s/^# \{0,1\}//p' "$self"
  else
    sed -n '2,16s/^# \{0,1\}//p' "$self" >&2
  fi
  exit "${1:-2}"
}

# The parts sync.sh knows, in its order, and the ones every project carries.
known="quality next code ui motion install rebuild security authorization deploy git writing prds convex"
always="quality code security git writing"

parts_arg=""
have_parts=0
repo=""
while [ $# -gt 0 ]; do
  case "$1" in
    --parts) [ $# -ge 2 ] || usage; parts_arg="$2"; have_parts=1; shift 2 ;;
    --parts=*) parts_arg="${1#--parts=}"; have_parts=1; shift ;;
    -h|--help) usage 0 ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$repo" ] || usage; repo="$1"; shift ;;
  esac
done
[ -n "$repo" ] || usage
[ -d "$repo" ] || { echo "no such folder: $repo" >&2; exit 2; }
repo="$(cd "$repo" && pwd -P)"
cd "$repo"
today="$(date +%F)"

# The block marker names the parts, after an optional version such as v1.0.0.
set -f
# Blocks synced before 2.0.0 carry the old ai-tools-rules marker.
marker="$(awk 'index($0, "<!-- BEGIN:grez-standards") == 1 || index($0, "<!-- BEGIN:ai-tools-rules") == 1 { print; exit }' AGENTS.md 2>/dev/null || true)"
version="none"
block_parts=""
if [ -n "$marker" ]; then
  version="unversioned"
  words="${marker#<!-- BEGIN:grez-standards}"
  words="${words#<!-- BEGIN:ai-tools-rules}"
  words="${words%%-->*}"
  for w in $words; do
    case "$w" in
      v[0-9]*) version="$w" ;;
      *) block_parts="$block_parts $w" ;;
    esac
  done
fi
if [ $have_parts -eq 1 ]; then
  wanted="$parts_arg"
  for w in $wanted; do
    case " $known " in
      *" $w "*) ;;
      *) echo "unknown part: $w (known: $known)" >&2; exit 2 ;;
    esac
  done
elif [ -n "$block_parts" ]; then
  wanted="$block_parts"
else
  wanted="$always"
fi
parts=""
for k in $known; do
  case " $wanted " in *" $k "*) parts="$parts $k" ;; esac
done
parts="${parts# }"
set +f
if [ $have_parts -eq 1 ] && [ -z "$parts" ]; then
  echo "--parts names no part" >&2
  usage
fi
carries() { case " $parts " in *" $1 "*) return 0 ;; esac; return 1; }

npass=0 nwarn=0 nfail=0 nskip=0
# emit <status> <check-id> <detail>
emit() {
  printf '%-4s %s  %s\n' "$1" "$2" "$3"
  case "$1" in
    PASS) npass=$((npass + 1)) ;;
    WARN) nwarn=$((nwarn + 1)) ;;
    FAIL) nfail=$((nfail + 1)) ;;
    SKIP) nskip=$((nskip + 1)) ;;
  esac
}

# Joins the lines on stdin with commas, five at most, then "and N more".
paths() {
  awk 'NF { n++; if (n <= 5) s = s (n > 1 ? ", " : "") $0 }
    END { if (n > 5) s = s ", and " (n - 5) " more"; print s }'
}
count() { awk 'NF { n++ } END { print n + 0 }'; }

# json <file> <expression>: prints a value computed from a JSON file as `d`,
# or nothing when the file is missing or isn't JSON.
json() {
  [ -f "$1" ] || return 0
  JSON_FILE="$1" JSON_EXPR="$2" bun -e '
    let d;
    try { d = JSON.parse(require("fs").readFileSync(process.env.JSON_FILE, "utf8")); } catch { process.exit(0); }
    const v = eval(process.env.JSON_EXPR);
    if (v !== undefined && v !== null) process.stdout.write(String(v));' 2>/dev/null || true
}

# grep_in <list> <grep options...>: greps the files named in a list, one
# path per line, and prints file names with every match.
grep_in() {
  local list="$1"
  shift
  [ -s "$list" ] || return 0
  tr '\n' '\0' < "$list" | xargs -0 grep -H "$@" 2>/dev/null || true
}

# narrow <list> <out> <string>...: writes to <out> the files in a list that
# hold any of the fixed strings. A fixed-string pass is fast, so a slow
# pattern runs only on the files it narrows to.
narrow() {
  local list="$1" out="$2" arg args=()
  shift 2
  for arg in "$@"; do args+=(-e "$arg"); done
  grep_in "$list" -lF "${args[@]}" > "$out"
}

# script_refs <run dir> <file dir> <text>: prints each script file the text
# names that exists, as a path without "..". A name resolves from the folder
# a command runs in, or from the naming file's folder, the way an import does.
script_refs() {
  local run="$1" from="$2" tok f
  set -f
  for tok in $(grep -oE '[A-Za-z0-9_.@/-]+\.(sh|mjs|cjs|js|ts|mts)' <<< "$3" || true); do
    tok="${tok#./}"
    f=""
    if [ -f "$run/$tok" ]; then f="$run/$tok"; elif [ -f "$from/$tok" ]; then f="$from/$tok"; fi
    [ -z "$f" ] || printf '%s/%s\n' "$(cd "$(dirname "$f")" && pwd -P)" "$(basename "$f")"
  done
  set +f
}

# Names a folder for output, with the repo's own root as "the root".
named() { sed 's|^\.$|the root|'; }

# has <path>: true when the file is in the list the checks read, so a file
# that exists but isn't committed doesn't count.
has() { grep -qxF -- "$1" "$tmp/files"; }

# under <dir> <list>: prints the paths in a list that sit inside a folder.
under() {
  if [ "$1" = . ]; then cat "$2"; else awk -v p="$1/" 'index($0, p) == 1' "$2"; fi
}

tmp="$(mktemp -d "${TMPDIR:-/tmp}/conform.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

# Every file the checks read: tracked files in a git repo, otherwise every
# file outside dependency and build folders. Generated and vendored code is
# left out.
skip_re='(^|/)(node_modules|\.next|\.git|_generated|vendor|vendored|third_party)/'
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files -z --deleted | tr '\0' '\n' > "$tmp/deleted"
  git ls-files -z | tr '\0' '\n' |
    awk -v del="$tmp/deleted" 'BEGIN { while ((getline l < del) > 0) gone[l] = 1 } NF && !($0 in gone)' |
    { grep -vE "$skip_re" || true; } > "$tmp/files"
else
  find . \( -name node_modules -o -name .next -o -name .git -o -name _generated -o -name vendor \
    -o -name dist -o -name build -o -name out -o -name .turbo -o -name coverage \) -prune -o -type f -print |
    sed 's|^\./||' | { grep -vE "$skip_re" || true; } > "$tmp/files"
fi

# A local Convex component, a folder inside convex/ with its own
# convex.config.ts, is usually generated by a library. Leave it out too.
{ grep -E '(^|/)convex/.+/convex\.config\.ts$' "$tmp/files" || true; } | sed 's|/convex\.config\.ts$|/|' > "$tmp/components"
if [ -s "$tmp/components" ]; then
  awk -v c="$tmp/components" 'BEGIN { while ((getline l < c) > 0) skip[++n] = l }
    { for (i = 1; i <= n; i++) if (index($0, skip[i]) == 1) next; print }' "$tmp/files" > "$tmp/files-kept"
  mv "$tmp/files-kept" "$tmp/files"
fi

test_re='(^|/)(__tests__|__mocks__|tests?|e2e|playwright|cypress|fixtures?)/|\.(test|spec|e2e)\.[cm]?[jt]sx?$|\.setup\.[cm]?[jt]sx?$'
{ grep -E '\.([cm]?[jt]s|[jt]sx)$' "$tmp/files" || true; } | { grep -vE '\.d\.[cm]?ts$' || true; } > "$tmp/src"
{ grep -vE "$test_re" "$tmp/src" || true; } > "$tmp/code"

# Convex backends hold a tracked convex/schema.ts. Next apps hold a next.config.
{ grep -E '(^|/)convex/schema\.ts$' "$tmp/files" || true; } | sed 's|/schema\.ts$||' > "$tmp/backends"
{ grep -E '(^|/)next\.config\.([cm]?js|[cm]?ts)$' "$tmp/files" || true; } |
  awk '{ d = $0; sub(/\/?next\.config\.[a-z]+$/, "", d); print (d == "" ? "." : d) }' | sort -u > "$tmp/apps"
: > "$tmp/backend-files"
while IFS= read -r b; do under "$b" "$tmp/src" >> "$tmp/backend-files"; done < "$tmp/backends"
napps="$(count < "$tmp/apps")"
root_scripts="$(json package.json 'Object.keys(d.scripts || {}).join(" ")')"

# rules: the block itself and the version it was synced from.
sync_out="$tmp/sync.txt"
if ! has AGENTS.md; then
  emit FAIL rules.block "no AGENTS.md"
elif [ "$version" = none ]; then
  emit FAIL rules.block "AGENTS.md has no grez-standards block"
elif bash "$here/../sync-rules/sync.sh" --check "$repo" > "$sync_out" 2>&1; then
  emit PASS rules.block "AGENTS.md block, lint file and CLAUDE.md are current"
else
  emit FAIL rules.block "$(awk -v p="$repo/" '
    NF { while ((i = index($0, p)) > 0) $0 = substr($0, 1, i - 1) substr($0, i + length(p))
      r = substr(p, 1, length(p) - 1)
      while ((i = index($0, r)) > 0) $0 = substr($0, 1, i - 1) "the root" substr($0, i + length(r))
      sub(/\. .*/, ""); out = out (out == "" ? "" : "; ") $0 }
    END { print out }' "$sync_out")"
fi

current="$(tr -d '[:space:]' < "$tools/VERSION" 2>/dev/null || true)"
if [ "$version" = none ]; then
  emit SKIP rules.version "no grez-standards block"
elif [ -z "$current" ]; then
  emit SKIP rules.version "no VERSION file in grez-standards"
elif [ "$version" = unversioned ]; then
  emit WARN rules.version "unversioned, current is v$current"
elif [ "${version#v}" = "$current" ]; then
  emit PASS rules.version "v$current"
else
  order="$(awk -v a="${version#v}" -v b="$current" 'BEGIN {
    na = split(a, x, "."); nb = split(b, y, "."); n = na > nb ? na : nb
    for (i = 1; i <= n; i++) { if (x[i] + 0 < y[i] + 0) { print "behind"; exit } if (x[i] + 0 > y[i] + 0) { print "ahead of"; exit } }
    print "behind" }')"
  emit WARN rules.version "$version $order v$current"
fi

# quality
if carries quality; then
  newest="$({ grep -E '^audits/[0-9]{4}-[0-9]{2}-[0-9]{2}\.md$' "$tmp/files" || true; } | sort | tail -1)"
  if [ -z "$newest" ]; then
    emit WARN quality.audit-report "no audits/YYYY-MM-DD.md report"
  else
    when="${newest#audits/}"
    when="${when%.md}"
    age="$(awk -v a="$when" -v b="$today" '
      function n(s,  y, m, d) { y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
        if (m < 3) { y--; m += 12 }
        return 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d }
      BEGIN { print n(b) - n(a) }')"
    if [ "$age" -gt 90 ]; then
      emit WARN quality.audit-report "newest report $newest is $age days old"
    else
      emit PASS quality.audit-report "newest report $newest is $age days old"
    fi
  fi

  if ! has audits/accepted.md; then
    emit PASS quality.accepted-expired "no audits/accepted.md"
  else
    expired="$(awk -v today="$today" '
      function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
      BEGIN { FS = "|"; d4 = "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]" }
      /^[ \t]*\|/ {
        rows++
        if (!col) { for (i = 1; i <= NF; i++) if (tolower(trim($i)) == "review by") col = i; next }
        if ($0 ~ /^[ \t]*\|[ \t:|-]+$/) next
        if (match($col, d4) && substr($col, RSTART, 10) < today) {
          f = trim($2); if (length(f) > 40) f = substr(f, 1, 37) "..."
          print f " (review by " substr($col, RSTART, 10) ")"
        }
      }
      END { if (rows && !col) print "NOCOL" }' audits/accepted.md)"
    if [ "$expired" = NOCOL ]; then
      emit FAIL quality.accepted-expired "audits/accepted.md has no Review by column"
    elif [ -n "$expired" ]; then
      emit FAIL quality.accepted-expired "$(printf '%s\n' "$expired" | count) expired: $(printf '%s\n' "$expired" | paths)"
    else
      emit PASS quality.accepted-expired "no review date in audits/accepted.md has passed"
    fi
  fi
fi

# next
if carries next; then
  if [ "$napps" -eq 0 ]; then
    emit SKIP next.pages-dir "no Next app"
  else
    : > "$tmp/pages"
    while IFS= read -r app; do
      under "$app" "$tmp/files" | awk -v p="$([ "$app" = . ] || echo "$app/")" '
        { r = substr($0, length(p) + 1) }
        r ~ /^pages\// { top = 1 }
        r ~ /^src\/pages\// { src = 1 }
        END { if (top) print p "pages"; if (src) print p "src/pages" }' >> "$tmp/pages"
    done < "$tmp/apps"
    if [ -s "$tmp/pages" ]; then
      emit FAIL next.pages-dir "pages directory found: $(paths < "$tmp/pages")"
    else
      emit PASS next.pages-dir "no pages directory in $napps Next app(s)"
    fi
  fi
fi

# code
if carries code; then
  if ! grep -qE '(^|/)package\.json$' "$tmp/files"; then
    emit SKIP code.bun "no package.json"
  else
    others="$({ grep -E '(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml)$' "$tmp/files" || true; } | paths)"
    if ! has bun.lock && ! has bun.lockb; then
      emit FAIL code.bun "no bun.lock at the root${others:+, other lockfiles: $others}"
    elif [ -n "$others" ]; then
      emit FAIL code.bun "other lockfiles tracked: $others"
    else
      emit PASS code.bun "bun.lock and no other lockfile"
    fi
  fi

  narrow "$tmp/src" "$tmp/nocheck-maybe" @ts-nocheck
  grep_in "$tmp/nocheck-maybe" -lE '^[[:space:]]*(//|/\*+)[[:space:]]*@ts-nocheck' > "$tmp/nocheck"
  if [ -s "$tmp/nocheck" ]; then
    emit FAIL code.ts-nocheck "$(count < "$tmp/nocheck") file(s): $(paths < "$tmp/nocheck")"
  else
    emit PASS code.ts-nocheck "no @ts-nocheck in $(count < "$tmp/src") source files"
  fi

  if ! has package.json; then
    emit WARN code.scripts "no root package.json"
  else
    missing=""
    for s in typecheck lint test build; do
      case " $root_scripts " in *" $s "*) ;; *) missing="$missing $s" ;; esac
    done
    if [ -n "$missing" ]; then
      emit WARN code.scripts "package.json has no script for:$missing"
    else
      emit PASS code.scripts "typecheck, lint, test and build scripts present"
    fi
  fi
fi

# ui
if carries ui; then
  if [ "$napps" -eq 0 ]; then
    emit SKIP ui.dev-ui "no Next app"
    emit SKIP ui.themes "no Next app"
  else
    : > "$tmp/no-dev-ui"
    while IFS= read -r app; do
      under "$app" "$tmp/files" | awk -v p="$([ "$app" = . ] || echo "$app/")" -v app="$app" '
        { r = substr($0, length(p) + 1); g = "(\\([^/]+\\)/)*" }
        r ~ ("^(src/)?app/" g "dev/" g "ui/" g "page\\.[jt]sx?$") { found = 1 }
        END { if (!found) print app }' >> "$tmp/no-dev-ui"
    done < "$tmp/apps"
    if [ -s "$tmp/no-dev-ui" ]; then
      emit FAIL ui.dev-ui "no dev/ui/page.tsx in $(named < "$tmp/no-dev-ui" | paths)"
    else
      emit PASS ui.dev-ui "dev/ui page in $napps Next app(s)"
    fi

    { grep -E '(^|/)package\.json$' "$tmp/files" || true; } > "$tmp/pkgs"
    APPS="$tmp/apps" PKGS="$tmp/pkgs" bun -e '
      const fs = require("fs");
      const lines = (f) => fs.readFileSync(f, "utf8").split("\n").filter(Boolean);
      const read = (f) => { try { return JSON.parse(fs.readFileSync(f, "utf8")); } catch { return null; } };
      const deps = (p) => ({ ...(p?.dependencies || {}), ...(p?.devDependencies || {}), ...(p?.peerDependencies || {}) });
      const has = (p) => "next-themes" in deps(p);
      const byName = new Map();
      for (const f of lines(process.env.PKGS)) { const p = read(f); if (p?.name) byName.set(p.name, p); }
      const root = read("package.json");
      for (const app of lines(process.env.APPS)) {
        const p = read(app === "." ? "package.json" : app + "/package.json");
        const ok = has(root) || has(p) || Object.keys(deps(p)).some((n) => byName.has(n) && has(byName.get(n)));
        if (!ok) console.log(app);
      }' > "$tmp/no-themes" 2>/dev/null || true
    grep_in "$tmp/code" -E 'enableSystem' |
      awk '!/enableSystem[ \t]*(=[ \t]*\{[ \t]*false|:[ \t]*false)/ { print substr($0, 1, index($0, ":") - 1) }' |
      sort -u > "$tmp/enable-system"
    problems=""
    [ ! -s "$tmp/no-themes" ] || problems="no next-themes dependency in $(named < "$tmp/no-themes" | paths)"
    [ -s "$tmp/enable-system" ] || problems="${problems:+$problems; }no file passes enableSystem"
    if [ -n "$problems" ]; then
      emit FAIL ui.themes "$problems"
    else
      emit PASS ui.themes "next-themes in $napps Next app(s), enableSystem in $(paths < "$tmp/enable-system")"
    fi
  fi

  # Browser dialogs: alert(, confirm( and prompt( called as globals, in code
  # that runs in a browser. Server code, scripts, tests and lint configs are
  # left out, and so is a call to a local function of the same name, such as
  # the confirm a branded modal's hook returns.
  awk -v backends="$tmp/backends" '
    BEGIN { while ((getline b < backends) > 0) skip[++n] = b "/" }
    { for (i = 1; i <= n; i++) if (index($0, skip[i]) == 1) next }
    /(^|\/)(scripts|bin|cli|eslint)\// || /(^|\/)eslint\.config\.[cm]?[jt]s$/ || /\.min\.js$/ { next }
    { print }' "$tmp/code" > "$tmp/ui-code"
  narrow "$tmp/ui-code" "$tmp/dialog-maybe" 'alert(' 'confirm(' 'prompt('
  grep_in "$tmp/dialog-maybe" -nE '(^|[^A-Za-z0-9_$.])(alert|confirm|prompt)\(|(window|globalThis)\.(alert|confirm|prompt)\(' > "$tmp/dialog-calls"
  : > "$tmp/dialog-bound"
  if [ -s "$tmp/dialog-calls" ]; then
    cut -d: -f1 "$tmp/dialog-calls" | sort -u > "$tmp/dialog-files"
    for name in alert confirm prompt; do
      grep_in "$tmp/dialog-files" -lE "(const|let|var)[[:space:]]+$name[[:space:]]*[=:]|function[[:space:]]*\*?[[:space:]]+$name[[:space:]]*[(<]|[{,][[:space:]]*$name[[:space:]]*[,}]|^[[:space:]]*$name[[:space:]]*,?[[:space:]]*\$|import[[:space:]]+$name[[:space:]]|[(,][[:space:]]*$name[[:space:]]*[,):=]|as[[:space:]]+$name[[:space:]]*[,}]" |
        sed "s/^/$name /" >> "$tmp/dialog-bound"
    done
  fi
  awk -v bound="$tmp/dialog-bound" '
    BEGIN { while ((getline l < bound) > 0) { sp = index(l, " "); isbound[substr(l, sp + 1) SUBSEP substr(l, 1, sp - 1)] = 1 } }
    {
      i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); t = substr(r, index(r, ":") + 1)
      if (t ~ /^[ \t]*(\/\/|\*|\/\*)/) next
      s = t
      while (match(s, /(alert|confirm|prompt)\(/)) {
        pre = substr(s, 1, RSTART - 1); name = substr(s, RSTART, RLENGTH - 1); rest = substr(s, RSTART + RLENGTH)
        s = rest; c = substr(pre, length(pre), 1)
        if (pre ~ /(window|globalThis)\.$/) { hit[f] = 1; continue }
        if (c ~ /[A-Za-z0-9_$.\"\047`]/) continue
        # Inside a string, or prose such as "replaces alert()".
        if (gsub(/"/, "\"", pre) % 2 || gsub(/\047/, "\047", pre) % 2 || gsub(/`/, "`", pre) % 2) continue
        if (rest ~ /^\)/) continue
        if (pre ~ /function[ \t*]*$/ || pre ~ /<script[^>]*>$/) continue
        if (pre ~ /^[ \t]*((async|static|public|private|protected|override)[ \t]+)*$/ && rest ~ /^[^)]*\)[ \t]*[:{]/) continue
        if ((f SUBSEP name) in isbound) continue
        hit[f] = 1
      }
    }
    END { for (f in hit) print f }' "$tmp/dialog-calls" | sort > "$tmp/dialogs"
  if [ -s "$tmp/dialogs" ]; then
    emit FAIL ui.dialogs "browser dialogs in $(count < "$tmp/dialogs") file(s): $(paths < "$tmp/dialogs")"
  else
    emit PASS ui.dialogs "no alert(), confirm() or prompt() in $(count < "$tmp/ui-code") source files"
  fi

  { grep -E '(^|/)word-width\.(test|spec)\.[cm]?[jt]sx?$' "$tmp/files" || true; } > "$tmp/word-test"
  if [ -s "$tmp/word-test" ]; then
    emit PASS ui.words "$(paths < "$tmp/word-test")"
  else
    emit WARN ui.words "no word-width.test.ts, so nothing shows that headings keep words whole"
  fi
fi

# install
if carries install; then
  q="[\"'\`]"
  # The web app manifest: a metadata file in a Next.js app folder, a
  # .webmanifest, or public/manifest.json. Keys match quoted or not, so one
  # pattern reads manifest.ts and manifest.json.
  { grep -E '(^|/)(src/)?app/manifest\.([cm]?[jt]s|json|webmanifest)$|(^|/)[^/]+\.webmanifest$|(^|/)public/manifest\.json$' "$tmp/files" || true; } > "$tmp/manifests"
  if [ ! -s "$tmp/manifests" ]; then
    emit FAIL install.manifest "no app/manifest.ts, .webmanifest or public/manifest.json"
  else
    : > "$tmp/manifest-gaps"
    : > "$tmp/no-related"
    while IFS= read -r m; do
      gaps=""
      grep -qE "(^|[^A-Za-z0-9_\$])$q?id$q?[[:space:]]*:" "$m" || gaps="$gaps, id"
      grep -qE "(^|[^A-Za-z0-9_\$])$q?start_url$q?[[:space:]]*:" "$m" || gaps="$gaps, start_url"
      grep -qE "(^|[^A-Za-z0-9_\$])$q?display$q?[[:space:]]*:[[:space:]]*${q}standalone$q" "$m" || gaps="$gaps, display standalone"
      grep -qF 192x192 "$m" || gaps="$gaps, 192 icon"
      grep -qF 512x512 "$m" || gaps="$gaps, 512 icon"
      grep -qE "purpose$q?[[:space:]]*:[[:space:]]*$q[^\"'\`]*maskable" "$m" || gaps="$gaps, maskable icon"
      if ! grep -qE "related_applications$q?[[:space:]]*:" "$m"; then
        echo "$m" >> "$tmp/no-related"
        [ -z "$gaps" ] || gaps="$gaps, related_applications"
      fi
      [ -z "$gaps" ] || echo "$m has no ${gaps#, }" >> "$tmp/manifest-gaps"
    done < "$tmp/manifests"
    if [ -s "$tmp/manifest-gaps" ]; then
      emit FAIL install.manifest "$(awk 'NF { s = s (s == "" ? "" : "; ") $0 } END { print s }' "$tmp/manifest-gaps")"
    elif [ -s "$tmp/no-related" ]; then
      emit WARN install.manifest "no related_applications in $(paths < "$tmp/no-related"), so Android can't report the app as installed"
    else
      emit PASS install.manifest "id, start_url, standalone, 192, 512 and maskable icons, and related_applications in $(paths < "$tmp/manifests")"
    fi
  fi

  # iOS reads apple-icon.png in an app folder, public/apple-touch-icon.png,
  # or a link tag.
  { grep -E '(^|/)(src/)?app/apple-icon[0-9]*\.(png|jpe?g|[cm]?[jt]sx?)$|(^|/)public/apple-touch-icon[^/]*\.png$' "$tmp/files" || true; } > "$tmp/apple-icons"
  if [ ! -s "$tmp/apple-icons" ]; then
    { cat "$tmp/code"; grep -E '\.html?$' "$tmp/files" || true; } > "$tmp/apple-src"
    grep_in "$tmp/apple-src" -lF apple-touch-icon > "$tmp/apple-icons"
  fi
  if [ -s "$tmp/apple-icons" ]; then
    emit PASS install.apple-icon "$(paths < "$tmp/apple-icons")"
  else
    emit FAIL install.apple-icon "no apple-icon.png in an app folder, and no apple-touch-icon in source"
  fi

  narrow "$tmp/code" "$tmp/install-event" beforeinstallprompt
  grep_in "$tmp/install-event" -lF preventDefault | sort -u > "$tmp/capture"
  if [ -s "$tmp/capture" ]; then
    emit PASS install.capture "beforeinstallprompt kept with preventDefault in $(paths < "$tmp/capture")"
  elif [ -s "$tmp/install-event" ]; then
    emit FAIL install.capture "beforeinstallprompt in $(paths < "$tmp/install-event"), and none of those files calls preventDefault"
  else
    emit FAIL install.capture "no source file listens for beforeinstallprompt"
  fi

  # One listener per Next app. A file outside every app counts with the root.
  grep_in "$tmp/install-event" -lE "addEventListener[[:space:]]*\([[:space:]]*${q}beforeinstallprompt$q|onbeforeinstallprompt[[:space:]]*=" | sort -u > "$tmp/install-listeners"
  awk -v apps="$tmp/apps" '
    BEGIN { while ((getline a < apps) > 0) if (a != ".") app[++n] = a }
    { best = "."; for (i = 1; i <= n; i++) if (index($0, app[i] "/") == 1 && length(app[i]) > length(best)) best = app[i]
      c[best]++; f[best] = f[best] (c[best] > 1 ? "\n" : "") $0 }
    END { for (a in c) if (c[a] > 1) print f[a] }' "$tmp/install-listeners" > "$tmp/extra-listeners"
  if [ -s "$tmp/extra-listeners" ]; then
    emit WARN install.one-offer "more than one beforeinstallprompt listener in an app: $(paths < "$tmp/extra-listeners")"
  elif [ -s "$tmp/install-listeners" ]; then
    emit PASS install.one-offer "one beforeinstallprompt listener per app, in $(paths < "$tmp/install-listeners")"
  else
    emit PASS install.one-offer "no beforeinstallprompt listener"
  fi

  narrow "$tmp/code" "$tmp/display-mode" display-mode
  grep_in "$tmp/display-mode" -lE 'display-mode:[[:space:]]*standalone' | sort -u > "$tmp/standalone"
  if [ -s "$tmp/standalone" ]; then
    emit PASS install.standalone "display-mode: standalone checked in $(paths < "$tmp/standalone")"
  else
    emit FAIL install.standalone "no source file checks display-mode: standalone"
  fi
fi

# motion
if carries motion; then
  # Source that runs in the app. Lint configs name motion's hooks on purpose.
  awk '/(^|\/)eslint\.config\.[cm]?[jt]s$/ || /(^|\/)eslint\// { next } { print }' "$tmp/code" > "$tmp/motion-code"

  { grep -E '(^|/)eslint\.config\.[cm]?[jt]s$' "$tmp/files" || true; } > "$tmp/eslint-configs"
  narrow "$tmp/eslint-configs" "$tmp/ui-lint" 'uiLibrary('
  grep_in "$tmp/ui-lint" -LE 'motion[[:space:]]*:[[:space:]]*true' | sort -u > "$tmp/no-motion-lint"
  if [ ! -s "$tmp/ui-lint" ]; then
    emit FAIL motion.lint "no eslint config spreads uiLibrary()"
  elif [ -s "$tmp/no-motion-lint" ]; then
    emit FAIL motion.lint "uiLibrary() without motion: true in $(paths < "$tmp/no-motion-lint")"
  else
    emit PASS motion.lint "uiLibrary({ motion: true }) in $(paths < "$tmp/ui-lint")"
  fi

  narrow "$tmp/motion-code" "$tmp/transform-maybe" useTransform
  grep_in "$tmp/transform-maybe" -lE 'useTransform[[:space:]]*[(<]' | sort -u > "$tmp/use-transform"
  if [ -s "$tmp/use-transform" ]; then
    emit FAIL motion.scroll-css "useTransform drives an effect on the main thread in $(paths < "$tmp/use-transform")"
  else
    emit PASS motion.scroll-css "no useTransform in $(count < "$tmp/motion-code") source file(s)"
  fi

  # A reveal that waits for a share of its element.
  narrow "$tmp/motion-code" "$tmp/view-files" whileInView useInView viewport
  grep_in "$tmp/view-files" -nE 'amount[[:space:]]*:[[:space:]]*(0?\.[0-9]+|1)([^0-9.]|$)' |
    awk -F: '{ print $1 ":" $2 }' > "$tmp/view-share"
  if [ -s "$tmp/view-share" ]; then
    emit FAIL motion.view-share "a reveal waits for a share of its element at $(paths < "$tmp/view-share")"
  else
    emit PASS motion.view-share "no reveal waits for a share of its element"
  fi

  # Window units in the page's flow. ScreenLock's own probe measures svh.
  narrow "$tmp/motion-code" "$tmp/vh-maybe" vh h-screen
  grep_in "$tmp/vh-maybe" -lE '(min-|max-)?h-(screen|svh|dvh|lvh)([^A-Za-z0-9-]|$)|[0-9.]+(s|d|l)?vh([^A-Za-z]|$)' |
    sort -u > "$tmp/vh-files"
  narrow "$tmp/vh-files" "$tmp/vh-lock" '--screen'
  grep -vxF -f "$tmp/vh-lock" "$tmp/vh-files" > "$tmp/vh-left" || true
  if [ -s "$tmp/vh-left" ]; then
    emit WARN motion.window-units "svh, dvh, or vh in $(paths < "$tmp/vh-left"): each one sizes a fixed or sticky piece, and the page's flow uses --screen"
  else
    emit PASS motion.window-units "no svh, dvh, or vh outside the screen lock"
  fi

  narrow "$tmp/motion-code" "$tmp/screen-lock" '--screen'
  if [ -s "$tmp/screen-lock" ]; then
    emit PASS motion.screen-lock "--screen in $(paths < "$tmp/screen-lock")"
  else
    emit FAIL motion.screen-lock "no source pins --screen on touch screens"
  fi

  { grep -E '(^|/)reveals\.(test|spec)\.[cm]?[jt]sx?$' "$tmp/files" || true; } > "$tmp/reveals-test"
  narrow "$tmp/motion-code" "$tmp/scenes" scroll-scene
  { grep -E '(^|/)scroll-fx\.(test|spec)\.[cm]?[jt]sx?$' "$tmp/files" || true; } > "$tmp/scenes-test"
  narrow "$tmp/motion-code" "$tmp/reduced" 'useReducedMotion('
  { grep -E '(^|/)reduced-motion\.(test|spec)\.[cm]?[jt]sx?$' "$tmp/files" || true; } > "$tmp/reduced-test"
  problems=""
  [ -s "$tmp/reveals-test" ] || problems="no reveals.test.ts"
  if [ -s "$tmp/scenes" ] && [ ! -s "$tmp/scenes-test" ]; then
    problems="${problems:+$problems; }scroll scenes in $(paths < "$tmp/scenes") and no scroll-fx.test.ts"
  fi
  if [ -s "$tmp/reduced" ] && [ ! -s "$tmp/reduced-test" ]; then
    problems="${problems:+$problems; }useReducedMotion in $(paths < "$tmp/reduced") and no reduced-motion.test.ts"
  fi
  if [ -n "$problems" ]; then
    emit FAIL motion.tests "$problems"
  else
    emit PASS motion.tests "$(cat "$tmp/reveals-test" "$tmp/scenes-test" "$tmp/reduced-test" | paths)"
  fi
fi

# rebuild
if carries rebuild; then
  q="[\"'\`]"
  # Source, styles, and public files. Tests and markdown name the old hosts on
  # purpose, so they stay out.
  { cat "$tmp/code"; { grep -E '\.(css|scss|html?|svg|json|txt|xml|mdx|webmanifest)$' "$tmp/files" || true; } | { grep -vE "$test_re" || true; }; } > "$tmp/site-files"
  # Hosts that site builders serve a site's files from. The client's own
  # domain differs per project, so the project's own-assets test checks it.
  narrow "$tmp/site-files" "$tmp/builder-files" wix parastorage filesusr squarespace sqspcdn wsimg weebly editmysite webflow website-files cdn.shopify.com wordpress.com wp.com
  grep_in "$tmp/builder-files" -lE '(^|[^A-Za-z0-9-])(wix|wixstatic|wixsite|parastorage|filesusr|squarespace|squarespace-cdn|sqspcdn|wsimg|weebly|editmysite|webflow|website-files|wordpress|wp)\.com([^A-Za-z0-9-]|$)|cdn\.shopify\.com' | sort -u > "$tmp/builder-hosts"
  if [ -s "$tmp/builder-hosts" ]; then
    emit FAIL rebuild.old-hosts "a site builder's host in $(paths < "$tmp/builder-hosts")"
  else
    emit PASS rebuild.old-hosts "no site builder's host in $(count < "$tmp/site-files") source file(s)"
  fi

  narrow "$tmp/code" "$tmp/origin" VERCEL_PROJECT_PRODUCTION_URL
  narrow "$tmp/code" "$tmp/metadata-base" metadataBase
  grep_in "$tmp/metadata-base" -lE "metadataBase[[:space:]]*:[[:space:]]*new URL\([[:space:]]*${q}https?://[^\$]" | sort -u > "$tmp/fixed-base"
  if [ -s "$tmp/fixed-base" ]; then
    emit FAIL rebuild.origin "metadataBase is a fixed URL in $(paths < "$tmp/fixed-base")"
  elif [ -s "$tmp/origin" ]; then
    emit PASS rebuild.origin "VERCEL_PROJECT_PRODUCTION_URL read in $(paths < "$tmp/origin")"
  else
    emit FAIL rebuild.origin "no source file reads VERCEL_PROJECT_PRODUCTION_URL"
  fi

  { grep -E '(^|/)own-assets\.(test|spec)\.[cm]?[jt]sx?$' "$tmp/files" || true; } > "$tmp/own-assets"
  if [ -s "$tmp/own-assets" ]; then
    emit PASS rebuild.test "$(paths < "$tmp/own-assets")"
  else
    emit FAIL rebuild.test "no own-assets.test.ts"
  fi

  # Each source in img-src, font-src, and media-src, wherever a CSP is built.
  { cat "$tmp/code"; grep -E '(^|/)vercel\.json$' "$tmp/files" || true; } > "$tmp/csp-sources"
  narrow "$tmp/csp-sources" "$tmp/csp-files" img-src
  if [ ! -s "$tmp/csp-files" ]; then
    emit FAIL rebuild.csp "no Content-Security-Policy sets img-src"
  else
    grep_in "$tmp/csp-files" -oE "(img|font|media)-src[^;\"\`]*" | awk -v sq="'" '
      { i = index($0, ":"); f = substr($0, 1, i - 1); n = split(substr($0, i + 1), t, /[[:space:]]+/)
        for (k = 2; k <= n; k++) {
          if (t[k] == "") continue
          ok = t[k] == sq "self" sq
          if (t[1] == "img-src" && (t[k] == "data:" || t[k] == "blob:")) ok = 1
          if (t[1] == "font-src" && t[k] == "data:") ok = 1
          if (!ok) print f ": " t[1] " " t[k] } }' | sort -u > "$tmp/csp-extra"
    if [ -s "$tmp/csp-extra" ]; then
      emit FAIL rebuild.csp "$(awk 'NF { s = s (s == "" ? "" : "; ") $0 } END { print s }' "$tmp/csp-extra")"
    else
      emit PASS rebuild.csp "img-src, font-src, and media-src load nothing from another host in $(paths < "$tmp/csp-files")"
    fi
  fi
fi

# security
if carries security; then
  # Next.js documents committing .env.development, .env.production and
  # .env.test for defaults that aren't secret, so those need a person's look.
  # .env and every .local file hold secrets by convention.
  awk -F/ '$NF ~ /^\.env/ && $NF != ".env.example"' "$tmp/files" > "$tmp/env-all"
  awk -F/ '$NF == ".env.development" || $NF == ".env.production" || $NF == ".env.test"' "$tmp/env-all" > "$tmp/env-shared"
  awk -F/ '!($NF == ".env.development" || $NF == ".env.production" || $NF == ".env.test")' "$tmp/env-all" > "$tmp/env"
  if [ -s "$tmp/env" ]; then
    emit FAIL security.env-files "tracked env files: $(paths < "$tmp/env")"
  elif [ -s "$tmp/env-shared" ]; then
    emit WARN security.env-files "tracked Next.js default env files, which must hold no secrets: $(paths < "$tmp/env-shared")"
  else
    emit PASS security.env-files "no tracked env file other than .env.example"
  fi

  if [ ! -s "$tmp/backends" ]; then
    emit SKIP security.convex-auth "no Convex backend"
  else
    bad="" good=""
    while IFS= read -r b; do
      # A userId field in a table definition is not an argument.
      uses="$(under "$b" "$tmp/code" | awk -F/ '$NF != "schema.ts"' > "$tmp/b-all"
        narrow "$tmp/b-all" "$tmp/b-code" ctx.auth userId actorUserId
        grep_in "$tmp/b-code" -lE 'ctx\.auth([^A-Za-z0-9_]|$)|(^|[^A-Za-z0-9_$])(userId|actorUserId)[[:space:]]*:[[:space:]]*v\.' | count)"
      [ "$uses" -gt 0 ] || continue
      if has "$b/auth.config.ts" || has "$b/auth.config.js"; then
        good="${good:+$good, }$b"
      else
        bad="${bad:+$bad; }no $b/auth.config.ts, and $uses file(s) read ctx.auth or take a user id"
      fi
    done < "$tmp/backends"
    if [ -n "$bad" ]; then
      emit FAIL security.convex-auth "$bad"
    elif [ -n "$good" ]; then
      emit PASS security.convex-auth "auth.config.ts in $good"
    else
      emit PASS security.convex-auth "no backend reads ctx.auth or takes a user id"
    fi
  fi
fi

# authorization
if carries authorization; then
  { grep -E '(^|/)(convex|src)/lib/(.*/)?permissions\.ts$|^packages/[^/]+/src/(.*/)?permissions\.ts$' "$tmp/files" || true; } > "$tmp/catalog"
  if [ -s "$tmp/catalog" ]; then
    emit PASS authorization.catalog "$(paths < "$tmp/catalog")"
  else
    elsewhere="$({ grep -E '(^|/)permissions\.ts$' "$tmp/files" || true; } | paths)"
    emit FAIL authorization.catalog "no permissions.ts under convex/lib, src/lib or packages/*/src${elsewhere:+ (found $elsewhere)}"
  fi

  if [ ! -s "$tmp/backends" ]; then
    emit SKIP authorization.builders "no Convex backend"
  else
    : > "$tmp/raw-builders"
    nofns=""
    while IFS= read -r b; do
      under "$b" "$tmp/src" | { grep -vxF "$b/lib/functions.ts" || true; } > "$tmp/b-src"
      grep_in "$tmp/b-src" -lE '_generated/server' > "$tmp/b-gen"
      [ -s "$tmp/b-gen" ] || continue
      # Reads each import or export-from statement, over several lines when it
      # spans them, and prints the file when it takes query, mutation or
      # action from _generated/server, renamed or not.
      tr '\n' '\0' < "$tmp/b-gen" | xargs -0 awk '
        function check(st,  inner, n, i, sp, a) {
          if (st !~ /from[ \t]*["\047][^"\047]*_generated\/server(\.js)?["\047]/) return
          if (st ~ /^[ \t]*(import|export)[ \t]+type[ \t]/) return
          if (!match(st, /\{[^}]*\}/)) return
          inner = substr(st, RSTART + 1, RLENGTH - 2); n = split(inner, sp, ",")
          for (i = 1; i <= n; i++) {
            gsub(/^[ \t]+|[ \t]+$/, "", sp[i])
            if (sp[i] ~ /^type[ \t]/) continue
            split(sp[i], a, /[ \t]+/)
            if (a[1] == "query" || a[1] == "mutation" || a[1] == "action") { hit[FILENAME] = 1; return }
          }
        }
        FNR == 1 { inimp = 0; st = ""; nl = 0 }
        !inimp && /^[ \t]*(import[ \t{*]|import$|export[ \t]*(type[ \t]*)?\{|export[ \t]*\*)/ { inimp = 1; st = ""; nl = 0 }
        inimp {
          st = st " " $0; nl++
          if ($0 ~ /["\047]/ || $0 ~ /\}[ \t]*;?[ \t]*$/ || nl > 60) { check(st); inimp = 0 }
        }
        END { for (f in hit) print f }' >> "$tmp/raw-builders" || true
      has "$b/lib/functions.ts" || nofns="${nofns:+$nofns, }$b/lib/functions.ts"
    done < "$tmp/backends"
    sort -o "$tmp/raw-builders" "$tmp/raw-builders"
    if [ -s "$tmp/raw-builders" ] || [ -n "$nofns" ]; then
      detail="${nofns:+no $nofns}"
      if [ -s "$tmp/raw-builders" ]; then
        detail="${detail:+$detail; }$(count < "$tmp/raw-builders") file(s) import raw query, mutation or action: $(paths < "$tmp/raw-builders")"
      fi
      emit FAIL authorization.builders "$detail"
    else
      emit PASS authorization.builders "only lib/functions.ts imports the raw builders"
    fi
  fi

  # Compares of a role with a string literal, either way round. Chat message
  # roles such as "assistant" and "system" are not access roles.
  role_id='[A-Za-z0-9_$.?]*[Rr]ole'
  lit="[\"'\`][A-Za-z0-9_ :.-]*[\"'\`]"
  awk -F/ '$NF != "permissions.ts"' "$tmp/code" > "$tmp/role-all"
  narrow "$tmp/role-all" "$tmp/role-code" role Role
  grep_in "$tmp/role-code" -onE "$role_id[[:space:]]*[!=]==?[[:space:]]*$lit|$lit[[:space:]]*[!=]==?[[:space:]]*$role_id([^A-Za-z0-9_\$]|\$)" |
    awk '{ i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); m = substr(r, index(r, ":") + 1)
      if (!match(m, /["\047`][^"\047`]*["\047`]/)) next
      v = substr(m, RSTART + 1, RLENGTH - 2)
      if (v == "" || v ~ /^(assistant|system|tool|function|developer|model)$/) next
      if (v == "user" && m ~ /(^|[^A-Za-z0-9_$])(message|msg|turn|chat|m)\??\.role([^A-Za-z0-9_$]|$)/) next
      if (v ~ /^(string|number|boolean|object|undefined|bigint|symbol)$/) next
      print f "\t" v }' > "$tmp/role-hits"
  # In a file that compares chat roles, "user" is a chat role too.
  grep_in "$tmp/role-code" -lE "$role_id[[:space:]]*[!=]==?[[:space:]]*[\"'\`](assistant|system)[\"'\`]|[\"'\`](assistant|system)[\"'\`][[:space:]]*[!=]==?[[:space:]]*$role_id" > "$tmp/chat-files"
  awk -F'\t' -v chat="$tmp/chat-files" 'BEGIN { while ((getline l < chat) > 0) c[l] = 1 }
    !($2 == "user" && ($1 in c)) { print $1 }' "$tmp/role-hits" > "$tmp/role-lines"
  nroles="$(count < "$tmp/role-lines")"
  if [ "$nroles" -gt 0 ]; then
    sort "$tmp/role-lines" | uniq -c | sort -rn | awk '{ print $2 " (" $1 ")" }' > "$tmp/role-files"
    emit WARN authorization.role-compares "$nroles role compare(s) with a string in $(count < "$tmp/role-files") file(s): $(paths < "$tmp/role-files")"
  else
    emit PASS authorization.role-compares "no role compared with a string outside permissions.ts"
  fi

  if [ ! -s "$tmp/backends" ]; then
    emit SKIP authorization.caller-id-args "no Convex backend"
  else
    # Public function files: not internal*.ts, not schema.ts, and not a file
    # of table definitions.
    awk -F/ '$NF !~ /^internal/ && $NF != "schema.ts"' "$tmp/backend-files" |
      { grep -vE "$test_re" || true; } > "$tmp/fn-files"
    grep_in "$tmp/fn-files" -l 'defineTable(' > "$tmp/table-files"
    awk -v t="$tmp/table-files" 'BEGIN { while ((getline l < t) > 0) skip[l] = 1 } !($0 in skip)' "$tmp/fn-files" > "$tmp/fn-files2"
    # Counts userId and actorUserId validators in the args of exported
    # functions whose builder isn't internal.
    if [ -s "$tmp/fn-files2" ]; then
      tr '\n' '\0' < "$tmp/fn-files2" | xargs -0 awk '
        FNR == 1 { builder = ""; inargs = 0 }
        /^[ \t]*export[ \t]+(const|let)[ \t]+[A-Za-z0-9_$]+[ \t]*(:[^=]*)?=/ {
          s = $0; sub(/^[^=]*=[ \t]*/, "", s); builder = ""; inargs = 0
          if (match(s, /^[A-Za-z0-9_$.]+/)) builder = substr(s, RSTART, RLENGTH)
        }
        /(^|[^A-Za-z0-9_$])args[ \t]*:/ { inargs = 1 }
        /(^|[^A-Za-z0-9_$])(returns|handler)[ \t]*[:(]/ && $0 !~ /(^|[^A-Za-z0-9_$])args[ \t]*:/ { inargs = 0 }
        inargs && builder != "" && builder !~ /[Ii]nternal|^httpAction/ &&
          /(^|[^A-Za-z0-9_$])(userId|actorUserId)[ \t]*:[ \t]*v\./ { print FILENAME }' > "$tmp/id-args" || true
    else
      : > "$tmp/id-args"
    fi
    nids="$(count < "$tmp/id-args")"
    if [ "$nids" -gt 0 ]; then
      sort "$tmp/id-args" | uniq -c | sort -rn | awk '{ print $2 " (" $1 ")" }' > "$tmp/id-files"
      emit WARN authorization.caller-id-args "$nids userId or actorUserId arg(s) in $(count < "$tmp/id-files") public function file(s): $(paths < "$tmp/id-files")"
    else
      emit PASS authorization.caller-id-args "no public function takes userId or actorUserId"
    fi
  fi

  # A name word starts the match, so accessory.test.ts doesn't count.
  { grep -E '(^|/)[^/]*([Rr]bac|RBAC|[Aa]ccess|[Ss]ecurity|[Aa]uthorization|[Pp]ermissions?)([^a-z/][^/]*)?\.test\.ts$' "$tmp/files" || true; } > "$tmp/matrix"
  if [ -s "$tmp/matrix" ]; then
    emit PASS authorization.matrix-test "$(paths < "$tmp/matrix")"
  else
    emit FAIL authorization.matrix-test "no authorization, rbac, access, security or permissions test file"
  fi

  if [ -s "$tmp/backends" ]; then
    narrow "$tmp/backend-files" "$tmp/table-maybe" defineTable
    grep_in "$tmp/table-maybe" -liE "[A-Za-z0-9_]*audit[A-Za-z0-9_]*[\"']?[[:space:]]*:[[:space:]]*defineTable[[:space:]]*\(" > "$tmp/audit-tables"
    if [ -s "$tmp/audit-tables" ]; then
      emit PASS authorization.audit-table "audit table defined in $(paths < "$tmp/audit-tables")"
    else
      emit FAIL authorization.audit-table "no Convex table with audit in its name"
    fi
  else
    { grep -E '\.sql$' "$tmp/files" || true; } > "$tmp/sql"
    grep_in "$tmp/sql" -liE 'create[[:space:]]+table' > "$tmp/sql-tables"
    grep_in "$tmp/sql-tables" -liE "create[[:space:]]+table[[:space:]]+(if[[:space:]]+not[[:space:]]+exists[[:space:]]+)?[^([:space:]]*audit" > "$tmp/audit-tables"
    if [ -s "$tmp/audit-tables" ]; then
      emit PASS authorization.audit-table "audit table created in $(paths < "$tmp/audit-tables")"
    elif [ -s "$tmp/sql-tables" ]; then
      emit FAIL authorization.audit-table "no audit table in $(count < "$tmp/sql-tables") SQL file(s) that create tables"
    else
      emit SKIP authorization.audit-table "no Convex schema or SQL migration"
    fi
  fi

  narrow "$tmp/code" "$tmp/owner-code" wner WNER
  grep_in "$tmp/owner-code" -liE 'last[ _-]?owner|active[ _-]?owners|owner[ _-]?count|remaining[ _-]?owners|sole[ _-]?owner|owners[ _-]?left' > "$tmp/last-owner"
  if [ -s "$tmp/last-owner" ]; then
    emit PASS authorization.last-owner "guard named in $(paths < "$tmp/last-owner")"
  else
    emit WARN authorization.last-owner "no last-owner guard found"
  fi
fi

# deploy
if carries deploy; then
  case " $root_scripts " in
    *" check "*) emit PASS deploy.check-script "package.json has a check script" ;;
    *) emit FAIL deploy.check-script "package.json has no check script" ;;
  esac

  { grep -E '^\.github/workflows/[^/]+\.ya?ml$' "$tmp/files" || true; } > "$tmp/workflows"
  # A public repo may keep workflows. These checks read no network, so they
  # can't tell, and leave it to the reader.
  if [ -s "$tmp/workflows" ]; then
    emit WARN deploy.no-workflows "GitHub workflows, allowed only in a public repo: $(paths < "$tmp/workflows")"
  else
    emit PASS deploy.no-workflows "no GitHub workflows"
  fi

  # The root's vercel.json, or each Next app's when the root has none.
  if has vercel.json || [ "$napps" -eq 0 ]; then echo . > "$tmp/deploy-dirs"; else cp "$tmp/apps" "$tmp/deploy-dirs"; fi
  : > "$tmp/no-vercel"
  : > "$tmp/bad-build"
  : > "$tmp/no-script"
  : > "$tmp/no-checks"
  deploys=0
  while IFS= read -r d; do
    p="$([ "$d" = . ] || echo "$d/")"
    if ! has "${p}vercel.json"; then
      echo "$d" >> "$tmp/no-vercel"
    elif [ "$(json "${p}vercel.json" 'd.buildCommand')" != "bun run build:vercel" ]; then
      echo "$d" >> "$tmp/bad-build"
    fi
    script="$(json "${p}package.json" '(d.scripts || {})["build:vercel"]')"
    if [ -z "$script" ]; then
      echo "$d" >> "$tmp/no-script"
      continue
    fi
    # The script and every script file it reaches, up to 20, have to run the
    # checks and convex deploy.
    text="$script"
    : > "$tmp/seen"
    script_refs "${p:-./}" "${p:-./}" "$script" > "$tmp/queue"
    while [ -s "$tmp/queue" ] && [ "$(count < "$tmp/seen")" -lt 20 ]; do
      f="$(head -n 1 "$tmp/queue")"
      tail -n +2 "$tmp/queue" > "$tmp/queue-rest"
      mv "$tmp/queue-rest" "$tmp/queue"
      ! grep -qxF -- "$f" "$tmp/seen" || continue
      echo "$f" >> "$tmp/seen"
      body="$(cat "$f")"
      text="$text
$body"
      script_refs "${p:-./}" "$(dirname "$f")" "$body" >> "$tmp/queue"
    done
    if grep -qE "convex[[:space:]]+deploy|[\"']convex[\"'],[[:space:]]*[\"']deploy[\"']" <<< "$text"; then
      deploys=$((deploys + 1))
    fi
    missing=""
    # A shell script clears the environment with env -i. A Node script
    # passes a list such as ["PATH", "HOME", "TMPDIR"] to its child.
    grep -qE 'env[[:space:]]+-i' <<< "$text" ||
      { grep -qF '"PATH"' <<< "$text" && grep -qF '"HOME"' <<< "$text" && grep -qF '"TMPDIR"' <<< "$text"; } ||
      missing="clean environment"
    grep -qE 'lint' <<< "$text" || missing="${missing:+$missing, }lint"
    grep -qE 'type-?check|tsc' <<< "$text" || missing="${missing:+$missing, }typecheck"
    # NODE_ENV=test is part of the clean environment, not a test run.
    grep -qE 'test' <<< "${text//NODE_ENV=test/}" || missing="${missing:+$missing, }tests"
    [ -z "$missing" ] || echo "$(echo "$d" | named) ($missing)" >> "$tmp/no-checks"
  done < "$tmp/deploy-dirs"
  problems=""
  [ ! -s "$tmp/no-vercel" ] || problems="no vercel.json in $(named < "$tmp/no-vercel" | paths)"
  [ ! -s "$tmp/bad-build" ] || problems="${problems:+$problems; }buildCommand isn't bun run build:vercel in $(named < "$tmp/bad-build" | paths)"
  [ ! -s "$tmp/no-script" ] || problems="${problems:+$problems; }no build:vercel script in $(named < "$tmp/no-script" | paths)"
  if [ -s "$tmp/backends" ] && [ "$deploys" -eq 0 ]; then
    problems="${problems:+$problems; }no build:vercel runs convex deploy"
  fi
  if [ -n "$problems" ]; then
    emit FAIL deploy.build-command "$problems"
  else
    emit PASS deploy.build-command "bun run build:vercel$([ ! -s "$tmp/backends" ] || echo ", with convex deploy")"
  fi
  if [ -s "$tmp/no-checks" ]; then
    emit FAIL deploy.build-checks "build:vercel is missing checks in $(paths < "$tmp/no-checks")"
  elif [ "$(count < "$tmp/no-script")" -eq "$(count < "$tmp/deploy-dirs")" ]; then
    emit SKIP deploy.build-checks "no build:vercel script"
  else
    emit PASS deploy.build-checks "build:vercel runs lint, typecheck, and tests in a clean environment"
  fi

  { grep -E '(^|/)vercel\.json$' "$tmp/files" || true; } > "$tmp/vercel-files"

  # An Ignored Build Step in vercel.json, and the script it runs, compares
  # with VERCEL_GIT_PREVIOUS_SHA. HEAD^ reads only a push's last commit.
  : > "$tmp/ignore-prev"
  : > "$tmp/ignore-head"
  : > "$tmp/ignore-other"
  while IFS= read -r v; do
    cmd="$(json "$v" 'd.ignoreCommand')"
    [ -n "$cmd" ] || continue
    vdir="$(dirname "$v")"
    text="$cmd"
    set -f
    for tok in $(grep -oE '[A-Za-z0-9_.@/-]+\.(sh|mjs|cjs|js|ts|mts)' <<< "$cmd" || true); do
      tok="${tok#./}"
      [ ! -f "$vdir/$tok" ] || text="$text
$(cat "$vdir/$tok")"
    done
    set +f
    if grep -q 'VERCEL_GIT_PREVIOUS_SHA' <<< "$text"; then
      echo "$v" >> "$tmp/ignore-prev"
    elif grep -qE 'HEAD(\^|~1)' <<< "$text"; then
      echo "$v" >> "$tmp/ignore-head"
    else
      echo "$v" >> "$tmp/ignore-other"
    fi
  done < "$tmp/vercel-files"
  if [ -s "$tmp/ignore-head" ]; then
    emit FAIL deploy.ignore-step "Ignored Build Step compares with HEAD^, not VERCEL_GIT_PREVIOUS_SHA, in $(paths < "$tmp/ignore-head")"
  elif [ -s "$tmp/ignore-other" ]; then
    emit WARN deploy.ignore-step "Ignored Build Step doesn't read VERCEL_GIT_PREVIOUS_SHA in $(paths < "$tmp/ignore-other")"
  elif [ -s "$tmp/ignore-prev" ]; then
    emit PASS deploy.ignore-step "Ignored Build Step compares with VERCEL_GIT_PREVIOUS_SHA in $(paths < "$tmp/ignore-prev")"
  else
    emit SKIP deploy.ignore-step "no ignoreCommand in vercel.json, and a dashboard setting isn't checked"
  fi
  crons=0
  while IFS= read -r v; do
    n="$(json "$v" '(d.crons || []).length')"
    crons=$((crons + ${n:-0}))
  done < "$tmp/vercel-files"
  if [ "$crons" -eq 0 ]; then
    emit SKIP deploy.cron-secret "no crons in vercel.json"
  else
    grep_in "$tmp/code" -l 'CRON_SECRET' > "$tmp/cron-secret"
    if [ -s "$tmp/cron-secret" ]; then
      emit PASS deploy.cron-secret "$crons cron(s), CRON_SECRET read in $(paths < "$tmp/cron-secret")"
    else
      emit FAIL deploy.cron-secret "$crons cron(s) in vercel.json, and no source file reads CRON_SECRET"
    fi
  fi
fi

# git
if carries git; then
  if has CHANGELOG.md; then
    emit PASS git.changelog "CHANGELOG.md"
  else
    emit FAIL git.changelog "no CHANGELOG.md at the root"
  fi

  # The repo's version: the root package.json, or a monorepo app's. 0.0.0 is
  # a workspace package's placeholder, not a version.
  { grep -xE 'package\.json|apps/[^/]+/package\.json' "$tmp/files" || true; } > "$tmp/pkgs"
  : > "$tmp/versions"
  while IFS= read -r f; do
    v="$(json "$f" 'd.version')"
    [ -z "$v" ] || [ "$v" = 0.0.0 ] || printf '%s %s\n' "$v" "$f" >> "$tmp/versions"
  done < "$tmp/pkgs"
  top=""
  if has CHANGELOG.md; then
    top="$(grep -m1 -E '^## ' CHANGELOG.md | sed -E 's/^## +//' || true)"
  fi
  top_version="$(printf '%s' "$top" | grep -oE '^v?[0-9]+\.[0-9]+\.[0-9]+' | sed 's/^v//' || true)"
  if [ ! -s "$tmp/pkgs" ]; then
    emit SKIP git.version "no package.json"
  elif [ ! -s "$tmp/versions" ]; then
    emit FAIL git.version "no package.json sets a version"
  elif ! has CHANGELOG.md; then
    emit FAIL git.version "no CHANGELOG.md to name the version"
  elif [ -z "$top_version" ]; then
    emit FAIL git.version "the top heading of CHANGELOG.md names no version: ${top:-none}"
  elif match="$(awk -v v="$top_version" '$1 == v { print $2; exit }' "$tmp/versions")" && [ -n "$match" ]; then
    emit PASS git.version "$top_version in CHANGELOG.md and $match"
  else
    emit FAIL git.version "CHANGELOG.md's top heading names $top_version, and $(awk '{ print $2 " says " $1 }' "$tmp/versions" | paths)"
  fi
fi

# writing
if carries writing; then
  { grep -E '^[^/]+\.mdx?$|^(docs|prds)/.*\.mdx?$' "$tmp/files" || true; } > "$tmp/md"
  dash="$(printf '\342\200\224')"
  LC_ALL=C grep_in "$tmp/md" -o "$dash" |
    awk '{ i = index($0, ":"); c[substr($0, 1, i - 1)]++ } END { for (f in c) print c[f], f }' |
    sort -rn > "$tmp/dashes"
  if [ -s "$tmp/dashes" ]; then
    total="$(awk '{ n += $1 } END { print n }' "$tmp/dashes")"
    top="$(awk 'NR <= 3 { f = $0; sub(/^[0-9]+ /, "", f); s = s (NR > 1 ? ", " : "") f " (" $1 ")" } END { print s }' "$tmp/dashes")"
    emit WARN writing.em-dash "$total em dash(es) in $(count < "$tmp/dashes") markdown file(s), most in $top"
  else
    emit PASS writing.em-dash "no em dash in $(count < "$tmp/md") markdown file(s)"
  fi
fi

# prds
if carries prds; then
  if has prds/README.md; then
    emit PASS prds.readme "prds/README.md"
  else
    emit FAIL prds.readme "no prds/README.md"
  fi
fi

# convex
if carries convex; then
  if has docs/convex.md; then
    emit PASS convex.docs "docs/convex.md"
  else
    emit FAIL convex.docs "no docs/convex.md"
  fi
fi

echo "SUMMARY pass=$npass warn=$nwarn fail=$nfail skip=$nskip version=$version parts=$parts"
[ "$nfail" -eq 0 ]
