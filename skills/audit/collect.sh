#!/usr/bin/env bash
# Collects the mechanical evidence for an audit. Each check writes its output
# to a file in a new folder outside the repo. The summary goes to stdout and
# to collect.txt in that folder. A check that can't run says why, and the
# audit counts it as not verified.
#
# Usage:
#   collect.sh <repo> [--url <address>]...
#
#   --url   A production page to test with curl and Lighthouse. Give the
#           home page and each main route.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
usage() { sed -n '2,11s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; exit 2; }

repo=""
urls=()
while [ $# -gt 0 ]; do
  case "$1" in
    --url) [ $# -ge 2 ] || usage; urls+=("$2"); shift 2 ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) [ -z "$repo" ] || usage; repo="$1"; shift ;;
  esac
done
[ -n "$repo" ] || usage
[ -d "$repo" ] || { echo "no such folder: $repo" >&2; exit 1; }
[ -f "$repo/package.json" ] || { echo "no package.json in $repo" >&2; exit 1; }
repo="$(cd "$repo" && pwd -P)"

tmp="${TMPDIR:-/tmp}"
out="${tmp%/}/audit-$(basename "$repo")-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$out"
summary="$out/collect.txt"
: > "$summary"

note() { echo "$*" | tee -a "$summary"; }
have() { command -v "$1" >/dev/null 2>&1; }

# run <label> <file> <command...>: runs in the repo and saves the output.
run() {
  local label="$1" file="$2"
  shift 2
  if (cd "$repo" && "$@") > "$out/$file" 2>&1; then
    note "PASS  $label"
  else
    note "FAIL  $label (exit $?, see $file)"
  fi
}

# json <file> <expression>: prints a value computed from a JSON file as `d`.
json() {
  JSON_FILE="$1" JSON_EXPR="$2" bun -e '
    const d = JSON.parse(require("fs").readFileSync(process.env.JSON_FILE, "utf8"));
    process.stdout.write(String(eval(process.env.JSON_EXPR)));'
}

note "INFO  commit $(git -C "$repo" rev-parse --short HEAD 2>/dev/null || echo none) on $(git -C "$repo" branch --show-current 2>/dev/null || echo none), $(git -C "$repo" status --porcelain 2>/dev/null | wc -l | tr -d ' ') uncommitted files"

# The project's own checks, cheapest first.
for script in typecheck lint test build; do
  if [ "$(json "$repo/package.json" "(d.scripts||{})['$script'] ? 1 : 0")" = 1 ]; then
    run "$script" "$script.txt" bun run "$script"
    if [ "$script" = build ] && tail -1 "$summary" | grep -q '^FAIL'; then
      find "$repo" -name .env.example -not -path '*/node_modules/*' | while IFS= read -r ex; do
        [ -f "$(dirname "$ex")/.env.local" ] || note "INFO  build: ${ex#"$repo"/} has no .env.local beside it, so the build may have failed for missing env vars"
      done
    fi
  else
    note "SKIP  $script: package.json has no \"$script\" script"
  fi
done

# Known holes in dependencies. bun audit exits 1 when it finds any.
(cd "$repo" && bun audit --json) > "$out/bun-audit.json" 2>/dev/null || true
if json "$out/bun-audit.json" 1 >/dev/null 2>&1; then
  note "INFO  bun audit: $(json "$out/bun-audit.json" '
    (() => { const seen = new Map();
      const walk = (v) => { if (Array.isArray(v)) v.forEach(walk);
        else if (v && typeof v === "object") { if (typeof v.severity === "string") seen.set(v.url || v.id || seen.size, v.severity); else Object.values(v).forEach(walk); } };
      walk(d); const n = (s) => [...seen.values()].filter((x) => x === s).length;
      return `${n("critical")} critical, ${n("high")} high, ${n("moderate")} moderate, ${n("low")} low advisories (bun-audit.json)`; })()')"
else
  note "FAIL  bun audit: no JSON output (see bun-audit.json)"
fi

run "bun outdated" outdated.txt bun outdated -r
run "knip (unused files, exports, dependencies)" knip.txt bunx knip --no-progress

# Secrets in the repo and its history, redacted in the output.
if have gitleaks; then
  if gitleaks git --help >/dev/null 2>&1; then
    run "gitleaks (secrets in git history)" gitleaks.txt gitleaks git --redact --no-banner -v .
  else
    run "gitleaks (secrets in git history)" gitleaks.txt gitleaks detect --source . --redact --no-banner -v
  fi
else
  note "SKIP  gitleaks: not installed, so secrets are not verified. Install it with: brew install gitleaks"
fi

# The shared rules block and the UI lint wiring.
if grep -q -e 'BEGIN:grez-standards' -e 'BEGIN:ai-tools-rules' "$repo/AGENTS.md" 2>/dev/null; then
  run "shared rules current (sync.sh --check)" sync-check.txt "$here/../sync-rules/sync.sh" --check .
else
  echo "AGENTS.md has no grez-standards block" > "$out/sync-check.txt"
  note "FAIL  shared rules: AGENTS.md has no grez-standards block"
fi

# Static checks of each rule the project carries. The rubrics cite conform.txt.
if bash "$here/conform.sh" "$repo" > "$out/conform.txt" 2>&1; then
  note "PASS  rules conformance: $(grep '^SUMMARY' "$out/conform.txt" | tail -1) (conform.txt)"
else
  note "FAIL  rules conformance: $(grep '^SUMMARY' "$out/conform.txt" | tail -1) (conform.txt)"
fi

# Inventories the rubrics walk through one by one.
ls "$repo/.github/workflows" > "$out/workflows.txt" 2>/dev/null || true
note "INFO  $(wc -l < "$out/workflows.txt" | tr -d ' ') GitHub workflow files (workflows.txt)"

find "$repo" -type d -name convex -not -path '*/node_modules/*' -not -path '*/.next/*' -print0 |
  while IFS= read -r -d '' dir; do
    grep -rnE '^export (const [A-Za-z0-9_]+ = |default )[A-Za-z0-9_.]*([Qq]uery|[Mm]utation|[Aa]ction)(\(|<)|\.route\(' "$dir" \
      --include='*.ts' --exclude='*.test.ts' --exclude-dir=_generated || true
  done | sed "s|^$repo/||" > "$out/convex-functions.txt"
note "INFO  $(wc -l < "$out/convex-functions.txt" | tr -d ' ') Convex functions and HTTP routes (convex-functions.txt)"

grep -rlE "^[\"']use client[\"']" "$repo" --include='*.tsx' --include='*.ts' \
  --exclude-dir=node_modules --exclude-dir=.next --exclude-dir=dist 2>/dev/null |
  sed "s|^$repo/||" > "$out/use-client.txt" || true
note "INFO  $(wc -l < "$out/use-client.txt" | tr -d ' ') client component files, $(grep -cE '/(page|layout)\.tsx$' "$out/use-client.txt" || true) of them pages or layouts (use-client.txt)"

# Headers and Lighthouse for each production page.
if [ ${#urls[@]} -eq 0 ]; then
  note "SKIP  headers and Lighthouse: no --url given, so performance budgets, headers, and accessibility are not verified"
fi
i=0
for url in ${urls[@]+"${urls[@]}"}; do
  i=$((i + 1))
  if curl -sSIL --max-time 30 "$url" > "$out/headers-$i.txt" 2>&1; then
    missing=""
    for h in content-security-policy strict-transport-security x-content-type-options referrer-policy; do
      grep -qi "^$h:" "$out/headers-$i.txt" || missing="$missing $h"
    done
    if [ -n "$missing" ]; then
      note "INFO  headers $url (headers-$i.txt): missing$missing"
    else
      note "INFO  headers $url (headers-$i.txt): all four present"
    fi
  else
    note "FAIL  headers $url: request failed (see headers-$i.txt)"
  fi

  lh="$out/lighthouse-$i.json"
  if bunx lighthouse "$url" --quiet --chrome-flags="--headless=new" --form-factor=mobile \
      --only-categories=performance,accessibility,best-practices \
      --output=json --output-path="$lh" > "$out/lighthouse-$i.log" 2>&1; then
    note "INFO  lighthouse $url (lighthouse-$i.json): $(json "$lh" '
      (() => { const a = d.audits, c = d.categories;
        const ms = (id) => Math.round(a[id]?.numericValue ?? NaN);
        const js = (a["network-requests"]?.details?.items || [])
          .filter((r) => r.resourceType === "Script").reduce((s, r) => s + (r.transferSize || 0), 0);
        const failed = c.accessibility.auditRefs.map((r) => a[r.id])
          .filter((x) => x && x.score === 0 && x.scoreDisplayMode === "binary").map((x) => x.id);
        return `performance ${Math.round(c.performance.score * 100)}, LCP ${ms("largest-contentful-paint")} ms, ` +
          `TBT ${ms("total-blocking-time")} ms, CLS ${(a["cumulative-layout-shift"]?.numericValue ?? NaN).toFixed(3)}, ` +
          `JS ${Math.round(js / 1024)} kB, accessibility ${Math.round(c.accessibility.score * 100)}` +
          (failed.length ? ` (failing: ${failed.join(", ")})` : ""); })()')"
  else
    note "FAIL  lighthouse $url: did not run (see lighthouse-$i.log)"
  fi
done

note "INFO  evidence folder: $out"
