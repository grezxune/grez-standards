# grez here and grez changes. Sourced by bin/grez.
#
# A new rules version reaches a project the next time someone works in it.
# `grez here` is the check an agent runs before its first change in a repo:
# a session hook runs it for the folder a session starts in.

# Seconds since a file changed, or a large number when it's missing.
age_of() {
  local now m
  [ -e "$1" ] || { echo 999999; return; }
  now="$(date +%s)"
  m="$(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo 0)"
  echo $((now - m))
}

# quick_fetch <repo> <seconds>: fetches origin, at most once per <seconds>,
# and gives up within seconds when offline. Returns 1 when the fetch fails.
quick_fetch() {
  local dir="$1" every="$2" head
  head="$(git -C "$dir" rev-parse --git-path FETCH_HEAD 2>/dev/null)" || return 0
  case "$head" in /*) ;; *) head="$dir/$head" ;; esac
  [ "$(age_of "$head")" -ge "$every" ] || return 0
  GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o ConnectTimeout=3 -o BatchMode=yes" \
    git -C "$dir" -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=5 fetch -q origin </dev/null >/dev/null 2>&1
}

# Brings this machine's grez-standards up to date: fetches at most once an
# hour, then fast-forwards main when it is checked out and clean. Prints the
# new rules version when it changed.
update_self() {
  local before after
  git -C "$GREZ_HOME" rev-parse --git-dir >/dev/null 2>&1 || return 0
  [ "$(git -C "$GREZ_HOME" branch --show-current)" = main ] || return 0
  [ -z "$(git -C "$GREZ_HOME" status --porcelain)" ] || return 0
  quick_fetch "$GREZ_HOME" 3600 || return 0
  before="$(rules_version)"
  git -C "$GREZ_HOME" merge -q --ff-only origin/main >/dev/null 2>&1 || return 0
  after="$(rules_version)"
  [ "$before" = "$after" ] || echo "$after"
}

# The folder of a repo's main checkout, which the registry names, when the
# given root is one of its worktrees.
main_checkout() {
  local common
  common="$(git -C "$1" rev-parse --git-common-dir 2>/dev/null)" || { echo "$1"; return; }
  case "$common" in /*) ;; *) common="$1/$common" ;; esac
  abs_dir "$common/.."
}

cmd_here() {
  local hook=0 dir="" root main agents marker have current updated branch="" upstream="" behind cmp name n
  local notes=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --hook) hook=1 ;;
      -*) die "unknown option: $1" ;;
      *) [ -z "$dir" ] || die "name one folder"; dir="$1" ;;
    esac
    shift
  done
  dir="${dir:-$PWD}"
  if ! root="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)"; then
    [ $hook -eq 1 ] && return 0
    die "not in a git repo: $dir"
  fi
  main="$(main_checkout "$root")"
  name="$(basename "$main")"
  agents="$root/AGENTS.md"
  marker=""
  [ -f "$agents" ] && marker="$(marker_line < "$agents")"
  if [ -z "$marker" ] && ! is_registered "$main"; then
    [ $hook -eq 1 ] && return 0
    echo "$name has no shared rules block. The sync-rules skill adds one."
    return 0
  fi

  updated="$(update_self || true)"
  current="$(rules_version)"

  # A branch behind its upstream comes first: after the pull, the block may
  # already be current.
  behind=0
  if has_origin "$root"; then
    quick_fetch "$root" 600 || true
    branch="$(git -C "$root" branch --show-current)"
    if upstream="$(git -C "$root" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
      behind="$(git -C "$root" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo 0)"
    fi
  fi
  if [ "$behind" -gt 0 ]; then
    if [ "$behind" -eq 1 ]; then n="1 commit"; else n="$behind commits"; fi
    notes+=("The branch $branch is $n behind $upstream. Pull it before your first change, then run \`grez here\` again.")
  elif [ -z "$marker" ]; then
    # A tracked repo can be on a branch cut before its first sync.
    notes+=("This branch's AGENTS.md has no shared rules block, though the repo carries the rules. Merge its base branch, or add the block as the sync-rules skill says, before your first change.")
  else
    have="$(marker_version "$marker")"
    if [ "$have" = unversioned ]; then cmp=-1; else cmp="$(compare_versions "$have" "$current")"; fi
    case "$cmp" in
      -1) notes+=("The shared rules here are v$have, and the current rules are v$current. Before your first change, update this repo in the branch you work on, as the sync-rules skill's \"Update a repo on a visit\" says. \`grez changes $have\` lists what changed.") ;;
      1) notes+=("This repo has shared rules v$have, newer than this machine's v$current. Pull $GREZ_HOME before you sync anything.") ;;
    esac
  fi

  if [ ${#notes[@]} -eq 0 ]; then
    [ $hook -eq 1 ] && return 0
    echo "$name: shared rules v$current, current.${updated:+ grez-standards just updated to v$updated.}"
    return 0
  fi
  echo "grez here ($name):"
  [ -z "$updated" ] || echo "- grez-standards just updated to v$updated."
  for n in "${notes[@]}"; do echo "- $n"; done
}

# grez changes <version>: the changelog entries of every version after it.
cmd_changes() {
  local from="${1:-}"
  from="${from#v}"
  [ -n "$from" ] || die "name the version a repo has, such as 2.0.0"
  awk -v from="$from" '
    /^## [0-9]+\.[0-9]+\.[0-9]+/ { if ($2 == from) exit; on = 1; print; next }
    /^## / { on = 0; next }
    on' "$GREZ_HOME/CHANGELOG.md"
}
