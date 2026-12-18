#!/usr/bin/env bash
# Writes the shared rules into a project's AGENTS.md, between
#   <!-- BEGIN:grez-standards v<version> <parts> -->  and  <!-- END:grez-standards -->
# The version is the repo's VERSION file, so a project shows which rules it has.
# A block synced before 2.0.0 carries the old ai-tools-rules marker. A run
# reads it and writes the new marker in its place.
# Each part is a file in ../standards/rules, copied word for word. With the
# ui part it also copies ../standards/lint/ui-library.mjs to eslint/ in the
# repo, and checks that each Next.js app's eslint config imports it.
#
# Usage:
#   sync.sh [--check] [--parts "quality code security git writing ..."] <repo dir or AGENTS.md>...
#
#   --parts   Parts for the block. Required the first time. Later runs read
#             them from the block's marker, and --parts replaces them.
#   --check   Write nothing. Print each file that is missing or stale, and
#             each app whose lint skips ui-library.mjs, and exit 1 if any is.
#
# A folder that only groups projects, such as clients/jacoby, stands for the
# folders inside it. --check skips files other than AGENTS.md. So a glob such
# as ~/code/grez-studios/*/* reaches every repo.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
parts_dir="$here/../standards/rules"
lint_src="$here/../standards/lint/ui-library.mjs"
version="$(tr -d '[:space:]' < "$here/../../VERSION")"
order=(quality next code ui motion install rebuild security authorization deploy git writing prds convex)
begin_tag='<!-- BEGIN:grez-standards'
end_tag='<!-- END:grez-standards -->'
legacy_begin='<!-- BEGIN:ai-tools-rules'
legacy_end='<!-- END:ai-tools-rules -->'
next_begin='<!-- BEGIN:nextjs-agent-rules -->'
next_end='<!-- END:nextjs-agent-rules -->'

usage() {
  sed -n '2,21s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
  exit 2
}

check=0
parts_arg=""
targets=()
while [ $# -gt 0 ]; do
  case "$1" in
    --check) check=1 ;;
    --parts) [ $# -ge 2 ] || usage; parts_arg="$2"; shift ;;
    --parts=*) parts_arg="${1#--parts=}" ;;
    -h|--help) usage ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) targets+=("$1") ;;
  esac
  shift
done
[ ${#targets[@]} -gt 0 ] || usage

# True for a folder that looks like a project: it has .git, AGENTS.md, or
# package.json.
is_project() {
  [ -e "$1/.git" ] || [ -e "$1/AGENTS.md" ] || [ -e "$1/package.json" ]
}

# True for a folder that only groups projects: not a project itself, with a
# project among the folders inside it.
groups_projects() {
  local child
  [ -d "$1" ] && ! is_project "$1" || return 1
  for child in "$1"/*/; do
    is_project "${child%/}" && return 0
  done
  return 1
}

# Adds a target to `expanded`, or the folders inside it when it groups projects.
expand_target() {
  local target="${1%/}" child
  if groups_projects "$target"; then
    for child in "$target"/*/; do expand_target "$child"; done
  else
    expanded+=("$target")
  fi
}

expanded=()
for target in "${targets[@]}"; do expand_target "$target"; done
targets=("${expanded[@]}")

# Prints the named parts in canonical order, failing on an unknown name.
canonical_parts() {
  local name known out=()
  for name in $1; do
    known=0
    for k in "${order[@]}"; do [ "$k" = "$name" ] && known=1; done
    if [ $known -eq 0 ] || [ ! -f "$parts_dir/$name.md" ]; then
      echo "unknown part: $name (known: ${order[*]})" >&2
      return 1
    fi
  done
  for k in "${order[@]}"; do
    for name in $1; do
      if [ "$k" = "$name" ]; then out+=("$k"); break; fi
    done
  done
  echo "${out[*]}"
}

# Prints the block for the given parts. Part headings move down one level,
# under the block's own "## Shared rules" heading.
render() {
  local parts="$1" p
  echo "$begin_tag v$version $parts -->"
  echo
  echo "## Shared rules"
  echo
  echo "This block is copied from version $version of the shared rules at https://github.com/grezxune/grez-standards, and every sync rewrites it, so a change belongs there. A rule elsewhere in this file wins over a rule here."
  for p in $parts; do
    echo
    sed 's/^#/##/' "$parts_dir/$p.md"
  done
  echo
  echo "$end_tag"
}

# Line number of the first line that starts with $2 in file $1, or empty.
line_of() {
  awk -v tag="$2" 'index($0, tag) == 1 { print NR; exit }' "$1"
}

count_of() {
  awk -v tag="$2" 'index($0, tag) == 1 { n++ } END { print n + 0 }' "$1"
}

status=0
for target in "${targets[@]}"; do
  # A glob picks up loose files, such as PRDs, that are not projects.
  if [ $check -eq 1 ] && [ -f "$target" ] && [ "$(basename "$target")" != "AGENTS.md" ]; then continue; fi
  if [ -d "$target" ]; then file="$target/AGENTS.md"; else file="$target"; fi
  dir="$(dirname "$file")"
  if [ ! -d "$dir" ]; then
    echo "no such folder: $dir" >&2
    status=1; continue
  fi

  existing_parts=""
  # The tags this file's block uses: the current ones, or the old ones.
  file_begin="$begin_tag"; file_end="$end_tag"
  if [ -f "$file" ] && [ "$(count_of "$file" "$begin_tag")" -eq 0 ] && [ "$(count_of "$file" "$legacy_begin")" -gt 0 ]; then
    file_begin="$legacy_begin"; file_end="$legacy_end"
  fi
  if [ -f "$file" ]; then
    begins="$(count_of "$file" "$file_begin")"
    ends="$(count_of "$file" "$file_end")"
    if [ "$begins" -gt 1 ] || [ "$begins" != "$ends" ]; then
      echo "broken block: $file has $begins begin and $ends end markers" >&2
      status=1; continue
    fi
    if [ "$begins" -eq 1 ]; then
      if [ "$(line_of "$file" "$file_begin")" -gt "$(line_of "$file" "$file_end")" ]; then
        echo "broken block: $file has its end marker before its begin marker" >&2
        status=1; continue
      fi
      # The marker's words are parts, after an optional version such as v1.0.0.
      existing_parts="$(sed -n "s/^$file_begin \(.*\) -->$/\1/p" "$file" | head -1 | tr ' ' '\n' | { grep -v '^v[0-9]' || true; } | tr '\n' ' ' | sed 's/ *$//')"
    fi
  fi

  wanted="${parts_arg:-$existing_parts}"
  if [ -z "$wanted" ]; then
    if [ $check -eq 1 ]; then echo "missing: $file"; status=1; continue; fi
    echo "no block in $file: pass --parts the first time" >&2
    status=1; continue
  fi
  parts="$(canonical_parts "$wanted")" || { status=1; continue; }

  block="$(mktemp)"; next="$(mktemp)"
  render "$parts" > "$block"

  if [ -n "$existing_parts" ]; then
    # Replace the block in place.
    awk -v begin="$file_begin" -v end="$file_end" -v blockfile="$block" '
      index($0, begin) == 1 { while ((getline line < blockfile) > 0) print line; skip = 1; next }
      skip && index($0, end) == 1 { skip = 0; next }
      !skip { print }
    ' "$file" > "$next"
  elif [ -f "$file" ]; then
    # First sync: before a Next.js block that closes the file, else at the end.
    nb="$(line_of "$file" "$next_begin")"
    ne="$(line_of "$file" "$next_end")"
    last="$(awk 'NF { n = NR } END { print n + 0 }' "$file")"
    if [ -n "$nb" ] && [ "$nb" -gt 1 ] && [ "$ne" = "$last" ]; then
      awk -v at="$nb" -v blockfile="$block" '
        NR == at { while ((getline line < blockfile) > 0) print line; print "" }
        { print }
      ' "$file" > "$next"
    elif [ "$last" -eq 0 ]; then
      cp "$block" "$next"
    else
      { awk -v last="$last" 'NR <= last' "$file"; echo; cat "$block"; } > "$next"
    fi
  else
    cp "$block" "$next"
  fi

  if [ -f "$file" ] && cmp -s "$file" "$next"; then
    [ $check -eq 1 ] || echo "current: $file"
  elif [ $check -eq 1 ]; then
    if [ -f "$file" ] && [ -n "$existing_parts" ]; then echo "stale: $file"; else echo "missing: $file"; fi
    status=1
  else
    cat "$next" > "$file"
    echo "updated: $file"
  fi
  rm -f "$block" "$next"

  # The ui part brings the lint rule that keeps styles in the library.
  case " $parts " in *" ui "*)
    lint_dest="$dir/eslint/ui-library.mjs"
    if [ -f "$lint_dest" ] && cmp -s "$lint_src" "$lint_dest"; then
      [ $check -eq 1 ] || echo "current: $lint_dest"
    elif [ $check -eq 1 ]; then
      if [ -f "$lint_dest" ]; then echo "stale: $lint_dest"; else echo "missing: $lint_dest"; fi
      status=1
    else
      mkdir -p "$dir/eslint"
      cp "$lint_src" "$lint_dest"
      echo "updated: $lint_dest"
    fi
    # Every Next.js app's eslint config has to import it.
    for app in "$dir" "$dir"/apps/*; do
      [ -d "$app/app" ] || [ -d "$app/src/app" ] || continue
      config=""
      for c in "$app"/eslint.config.mjs "$app"/eslint.config.js "$app"/eslint.config.ts; do
        if [ -f "$c" ]; then config="$c"; break; fi
      done
      if [ -z "$config" ]; then
        echo "not linted: $app has no eslint config"
        [ $check -eq 0 ] || status=1
      elif ! grep -Eq '^[[:space:]]*import[^;]*ui-library\.mjs' "$config" || ! grep -q 'uiLibrary(' "$config"; then
        echo "not wired: $config does not use eslint/ui-library.mjs"
        [ $check -eq 0 ] || status=1
      fi
    done
  ;; esac

  # Claude Code reads CLAUDE.md, so it has to import AGENTS.md.
  claude="$dir/CLAUDE.md"
  if [ ! -f "$claude" ]; then
    if [ $check -eq 1 ]; then echo "missing: $claude"; status=1
    else echo "@AGENTS.md" > "$claude"; echo "created: $claude"; fi
  elif ! grep -qx '@AGENTS.md' "$claude"; then
    echo "note: $claude does not import AGENTS.md. Move its content into AGENTS.md and leave the line @AGENTS.md."
    [ $check -eq 0 ] || status=1
  fi
done
exit $status
