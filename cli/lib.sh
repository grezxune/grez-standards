# Shared helpers for bin/ai-tools. Sourced, never run.
#
# The registry is a local file, kept outside this repo because it holds this
# machine's paths: one line per project, tab-separated:
#   <absolute path>	<base branch, or empty for the remote's default>	<date added>
# Results of `ai-tools audit` go in state/, one file per project.

AI_TOOLS_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SYNC_SH="$AI_TOOLS_HOME/skills/sync-rules/sync.sh"
CONFORM_SH="$AI_TOOLS_HOME/skills/audit/conform.sh"
CONFIG_DIR="${AI_TOOLS_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/ai-tools}"
REGISTRY="$CONFIG_DIR/projects.tsv"
STATE_DIR="$CONFIG_DIR/state"
BEGIN_TAG='<!-- BEGIN:ai-tools-rules'
TAB=$'\t'
SYNC_TITLE="chore: sync shared rules"
SYNC_BRANCH="feature/shared-rules"

die() { echo "ai-tools: $*" >&2; exit 1; }
warn() { echo "ai-tools: $*" >&2; }

rules_version() { tr -d '[:space:]' < "$AI_TOOLS_HOME/VERSION"; }

ensure_registry() {
  mkdir -p "$CONFIG_DIR" "$STATE_DIR"
  [ -f "$REGISTRY" ] || : > "$REGISTRY"
}

# Prints every registered path, one per line.
registered_paths() {
  ensure_registry
  cut -f1 "$REGISTRY"
}

is_registered() {
  ensure_registry
  awk -F'\t' -v p="$1" '$1 == p { found = 1 } END { exit !found }' "$REGISTRY"
}

# The base branch saved for a project, or empty.
registered_base() {
  ensure_registry
  awk -F'\t' -v p="$1" '$1 == p { print $2; exit }' "$REGISTRY"
}

# Absolute, symlink-free path of a folder.
abs_dir() { (cd "$1" 2>/dev/null && pwd -P); }

# Short name: the folder's name, or parent/name when two projects share one.
project_name() {
  local path="$1" base
  base="$(basename "$path")"
  if [ "$(registered_paths | awk -F/ -v b="$base" '$NF == b' | wc -l)" -gt 1 ]; then
    echo "$(basename "$(dirname "$path")")/$base"
  else
    echo "$base"
  fi
}

# Turns a project name or folder into a registered path. A folder that isn't
# registered still resolves, so commands work on any repo.
resolve_project() {
  local arg="$1" dir match
  if [ -d "$arg" ]; then abs_dir "$arg"; return; fi
  match="$(registered_paths | awk -v a="$arg" '{ n = split($0, p, "/") } p[n] == a || (p[n-1] "/" p[n]) == a')"
  case "$(printf '%s' "$match" | grep -c .)" in
    1) echo "$match" ;;
    0) die "no project named $arg (see ai-tools status, or pass a folder)" ;;
    *) die "$arg matches more than one project; use parent/name or the folder" ;;
  esac
}

# Prints the marker line of AGENTS.md content read from stdin, or nothing.
marker_line() { grep -m1 "^$BEGIN_TAG" || true; }

# From a marker line: its version without the v, or "unversioned".
marker_version() {
  local v
  v="$(printf '%s' "$1" | sed -n "s/^$BEGIN_TAG \(.*\) -->$/\1/p" | tr ' ' '\n' | { grep -m1 '^v[0-9]' || true; })"
  if [ -n "$v" ]; then echo "${v#v}"; else echo "unversioned"; fi
}

# From a marker line: its parts, space-separated.
marker_parts() {
  printf '%s' "$1" | sed -n "s/^$BEGIN_TAG \(.*\) -->$/\1/p" | tr ' ' '\n' | { grep -v '^v[0-9]' || true; } | tr '\n' ' ' | sed 's/ *$//'
}

# The remote's default branch, from origin/HEAD, else main.
default_branch() {
  local ref
  ref="$(git -C "$1" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
  if [ -n "$ref" ]; then echo "${ref#origin/}"; else echo main; fi
}

base_branch() {
  local b
  b="$(registered_base "$1")"
  if [ -n "$b" ]; then echo "$b"; else default_branch "$1"; fi
}

has_origin() { git -C "$1" remote get-url origin >/dev/null 2>&1; }

# Key for a project's state files.
state_key() { printf '%s' "$1" | shasum | cut -c1-12; }

# Compares two x.y.z versions: prints -1, 0, or 1.
compare_versions() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= 3; i++) { if (x[i] + 0 < y[i] + 0) { print -1; exit } if (x[i] + 0 > y[i] + 0) { print 1; exit } }
    print 0 }'
}

# The projects a command acts on: the arguments resolved, or every registered
# project with --all.
select_projects() {
  local all="$1"; shift
  if [ "$all" = 1 ]; then registered_paths; return; fi
  [ $# -gt 0 ] || die "name a project, or pass --all"
  local arg
  for arg in "$@"; do resolve_project "$arg"; done
}
