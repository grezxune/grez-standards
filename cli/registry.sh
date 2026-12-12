# ai-tools add, remove, and discover. Sourced by bin/ai-tools.

cmd_add() {
  local base="" set_base=0 dirs=() d path
  while [ $# -gt 0 ]; do
    case "$1" in
      --base) [ $# -ge 2 ] || die "--base needs a branch"; base="$2"; set_base=1; shift ;;
      --base=*) base="${1#--base=}"; set_base=1 ;;
      -*) die "unknown option: $1" ;;
      *) dirs+=("$1") ;;
    esac
    shift
  done
  [ ${#dirs[@]} -gt 0 ] || die "usage: ai-tools add <folder>... [--base <branch>]"
  ensure_registry
  for d in "${dirs[@]}"; do
    # A tracked project's name works too, to change its base.
    if [ ! -d "$d" ] && path="$(resolve_project "$d" 2>/dev/null)" && [ -n "$path" ]; then :
    elif ! path="$(abs_dir "$d")" || [ -z "$path" ]; then warn "no such folder: $d"; continue; fi
    if [ "$(git -C "$path" rev-parse --show-toplevel 2>/dev/null || true)" != "$path" ]; then
      warn "$path is not the root of a git repo; tracking it anyway"
    fi
    if is_registered "$path"; then
      if [ $set_base -eq 1 ]; then
        awk -F'\t' -v OFS='\t' -v p="$path" -v b="$base" '$1 == p { $2 = b } { print }' "$REGISTRY" > "$REGISTRY.tmp"
        mv "$REGISTRY.tmp" "$REGISTRY"
        echo "base set: $(project_name "$path") -> ${base:-the default branch}"
      else
        echo "already tracked: $(project_name "$path")"
      fi
      continue
    fi
    printf '%s\t%s\t%s\n' "$path" "$base" "$(date +%F)" >> "$REGISTRY"
    echo "tracking: $(project_name "$path")  $path"
  done
}

cmd_remove() {
  [ $# -gt 0 ] || die "usage: ai-tools remove <project>..."
  local arg path
  for arg in "$@"; do
    path="$(resolve_project "$arg")"
    if ! is_registered "$path"; then warn "not tracked: $arg"; continue; fi
    awk -F'\t' -v p="$path" '$1 != p' "$REGISTRY" > "$REGISTRY.tmp"
    mv "$REGISTRY.tmp" "$REGISTRY"
    rm -f "$STATE_DIR/$(state_key "$path")".*
    echo "removed: $path"
  done
}

cmd_discover() {
  local add=0 roots=() root gitpaths gitpath dir marker version kind tracked rows branch pending
  while [ $# -gt 0 ]; do
    case "$1" in
      --add) add=1 ;;
      -*) die "unknown option: $1" ;;
      *) roots+=("$1") ;;
    esac
    shift
  done
  [ ${#roots[@]} -gt 0 ] || roots=(.)
  ensure_registry
  rows="$(mktemp "${TMPDIR:-/tmp}/ai-tools-discover.XXXXXX")"
  printf 'TRACKED\tRULES\tSYNC BRANCH\tKIND\tPATH\n' > "$rows"
  for root in "${roots[@]}"; do
    root="$(abs_dir "$root")" || die "no such folder: $root"
    gitpaths="$(find "$root" -maxdepth 5 -name node_modules -prune -o -name .next -prune -o -name .git -print -prune 2>/dev/null | sort)"
    while IFS= read -r gitpath; do
      [ -n "$gitpath" ] || continue
      dir="$(dirname "$gitpath")"
      kind=repo
      [ -f "$gitpath" ] && kind=worktree
      marker=""
      [ -f "$dir/AGENTS.md" ] && marker="$(marker_line < "$dir/AGENTS.md")"
      version=none
      [ -z "$marker" ] || version="$(marker_version "$marker")"
      case "$version" in none|unversioned) ;; *) version="v$version" ;; esac
      # A sync waiting in review lives on a remote feature/shared-rules branch.
      pending="-"
      branch="$(git -C "$dir" for-each-ref --format='%(refname:short)' 'refs/remotes/origin/feature/shared-rules*' 2>/dev/null | tail -1)"
      if [ -n "$branch" ]; then
        pending="$(git -C "$dir" show "$branch:AGENTS.md" 2>/dev/null | marker_line)"
        if [ -n "$pending" ]; then pending="${branch#origin/} $(marker_version "$pending")"; else pending="${branch#origin/} none"; fi
      fi
      tracked=no
      if is_registered "$dir"; then
        tracked=yes
      elif [ $add -eq 1 ] && [ "$kind" = repo ] && { [ -n "$marker" ] || { [ "$pending" != "-" ] && [ "${pending% none}" = "$pending" ]; }; }; then
        printf '%s\t\t%s\n' "$dir" "$(date +%F)" >> "$REGISTRY"
        tracked=added
      fi
      printf '%s\t%s\t%s\t%s\t%s\n' "$tracked" "$version" "$pending" "$kind" "$dir" >> "$rows"
    done <<< "$gitpaths"
  done
  column -t -s "$TAB" < "$rows"
  rm -f "$rows"
  if [ $add -eq 1 ]; then
    echo
    echo "Added the repos that carry the rules block, here or on a sync branch. A repo without it needs its first sync, by the sync-rules skill, then: ai-tools add <folder>"
  fi
}
