# grez sync. Sourced by bin/grez.

# Parts for a sync: --parts wins, else the block's parts plus any --add-part.
sync_parts() {
  local agents="$1" explicit="$2" adds="$3" existing p out
  if [ -n "$explicit" ]; then echo "$explicit"; return; fi
  existing=""
  [ -f "$agents" ] && existing="$(marker_parts "$(marker_line < "$agents")")"
  out="$existing"
  for p in $adds; do
    case " $out " in *" $p "*) ;; *) out="${out:+$out }$p" ;; esac
  done
  echo "$out"
}

# Words in the second list that the first lacks.
added_words() {
  local p out=""
  for p in $2; do case " $1 " in *" $p "*) ;; *) out="${out:+$out, }$p" ;; esac; done
  echo "$out"
}

# Runs sync.sh on a folder. Prints its output and returns its status.
run_sync_sh() {
  local dir="$1" parts="$2"
  if [ -n "$parts" ]; then "$SYNC_SH" --parts "$parts" "$dir"; else "$SYNC_SH" "$dir"; fi
}

# The worktree that has a branch checked out, or nothing.
worktree_with_branch() {
  git -C "$1" worktree list --porcelain | awk -v ref="refs/heads/$2" '
    /^worktree / { wt = substr($0, 10) } $0 == "branch " ref { print wt; exit }'
}

sync_in_place() {
  local dir="$1" parts="$2"
  run_sync_sh "$dir" "$parts"
}

# Syncs on a branch in a temporary worktree, commits, pushes, and opens or
# updates the pull request. Prints one result line: current, updated, opened,
# or a reason it stopped.
sync_pr() {
  local dir="$1" explicit="$2" adds="$3" base_arg="$4" dry="$5" note="$6"
  shift 6
  local trailers=("$@")
  local name version base pr_number="" pr_head="" pr_base="" branch start work tmp before after parts old_parts added commit_body body out
  name="$(project_name "$dir")"
  version="$(rules_version)"

  git -C "$dir" rev-parse --git-dir >/dev/null 2>&1 || { echo "$name: not a git repo"; return 1; }
  has_origin "$dir" || { echo "$name: no origin remote, so there is nothing to push to. Sync it in place instead."; return 1; }
  git -C "$dir" fetch -q --prune origin || { echo "$name: fetch failed"; return 1; }
  read -r pr_number pr_head pr_base <<< "$(open_sync_pr "$dir")" || true
  # An open pull request keeps the base it already has.
  base="${base_arg:-${pr_base:-$(base_branch "$dir")}}"
  git -C "$dir" rev-parse --verify -q "origin/$base" >/dev/null || { echo "$name: origin has no $base branch. Set one with grez add $dir --base <branch>."; return 1; }

  if [ -n "${pr_head:-}" ]; then
    branch="$pr_head"; start="origin/$pr_head"
  else
    branch="$SYNC_BRANCH"; start="origin/$base"
    # A sync branch left on origin by a closed pull request stays as it is.
    if git -C "$dir" rev-parse --verify -q "origin/$branch" >/dev/null; then branch="$SYNC_BRANCH-v$version"; fi
    if git -C "$dir" rev-parse --verify -q "origin/$branch" >/dev/null; then
      echo "$name: origin already has $branch with no open pull request. Delete it or open its pull request first."; return 1
    fi
  fi

  # Never reset a local branch that holds work of its own.
  if git -C "$dir" rev-parse --verify -q "refs/heads/$branch" >/dev/null; then
    out="$(worktree_with_branch "$dir" "$branch")"
    [ -z "$out" ] || { echo "$name: $branch is checked out at $out. Push or remove that worktree first."; return 1; }
    if [ "$(git -C "$dir" rev-list --count "$start..refs/heads/$branch")" -gt 0 ]; then
      echo "$name: local $branch has commits that $start lacks. Push or delete them first."; return 1
    fi
  fi

  tmp="$(mktemp -d "${TMPDIR:-/tmp}/grez-sync.XXXXXX")"
  work="$tmp/$(basename "$dir")"
  cleanup_worktree() {
    git -C "$dir" worktree remove --force "$work" >/dev/null 2>&1 || true
    rm -rf "$tmp"
    git -C "$dir" worktree prune >/dev/null 2>&1 || true
  }
  if ! git -C "$dir" worktree add -q -B "$branch" "$work" "$start" 2>"$tmp.err"; then
    echo "$name: could not make a worktree: $(head -1 "$tmp.err")"; rm -f "$tmp.err"; rm -rf "$tmp"; return 1
  fi
  rm -f "$tmp.err"

  before=""; [ -f "$work/AGENTS.md" ] && before="$(marker_line < "$work/AGENTS.md")"
  old_parts="$(marker_parts "$before")"
  parts="$(sync_parts "$work/AGENTS.md" "$explicit" "$adds")"
  if [ -z "$parts" ]; then
    echo "$name: no rules block on $start. Add it first with --parts, following the sync-rules skill."; cleanup_worktree; return 1
  fi
  if ! out="$(run_sync_sh "$work" "$parts" 2>&1)"; then
    echo "$name: sync.sh failed: $(printf '%s' "$out" | grep -v '^current\|^updated\|^created' | head -2 | tr '\n' ' ')"; cleanup_worktree; return 1
  fi
  # Apps whose lint doesn't use the shared file yet are reported, not fixed.
  printf '%s\n' "$out" | grep '^not wired\|^not linted\|^note' | sed "s|$work/||; s|^|$name: |" || true

  if [ -z "$(git -C "$work" status --porcelain)" ]; then
    echo "$name: current on $branch"; cleanup_worktree
    git -C "$dir" branch -q -D "$branch" 2>/dev/null || true
    return 0
  fi
  if [ "$dry" = 1 ]; then
    echo "$name: would commit to $branch${pr_number:+ (pull request #$pr_number)}:"
    git -C "$work" diff --stat | sed 's/^/    /'
    cleanup_worktree; git -C "$dir" branch -q -D "$branch" 2>/dev/null || true
    return 0
  fi

  after="$(marker_line < "$work/AGENTS.md")"
  added="$(added_words "$old_parts" "$(marker_parts "$after")")"
  commit_body="Rules version $version from grez-standards, with the parts: $(marker_parts "$after")."
  [ -z "$added" ] || commit_body="$commit_body Adds: $added."
  git -C "$work" add -A -- AGENTS.md CLAUDE.md
  [ ! -e "$work/eslint/ui-library.mjs" ] || git -C "$work" add -- eslint/ui-library.mjs
  local trailer_args=() t
  for t in ${trailers[@]+"${trailers[@]}"}; do trailer_args+=(--trailer "$t"); done
  if ! git -C "$work" commit -q -m "$SYNC_TITLE v$version" -m "$commit_body" ${trailer_args[@]+"${trailer_args[@]}"} >"$tmp/commit.log" 2>&1; then
    echo "$name: commit failed (a hook?): $(tail -2 "$tmp/commit.log" | tr '\n' ' ')"; cleanup_worktree; return 1
  fi
  if ! git -C "$work" push -q -u origin "$branch" >"$tmp/push.log" 2>&1; then
    echo "$name: push failed: $(tail -2 "$tmp/push.log" | tr '\n' ' ')"; cleanup_worktree; return 1
  fi

  if [ -n "$pr_number" ]; then
    body="Synced to version $version of the shared rules.${added:+ Adds the $added part.} The changes are in the grez-standards changelog: https://github.com/grezxune/grez-standards/blob/main/CHANGELOG.md"
    [ -z "$note" ] || body="$body"$'\n\n'"$note"
    (cd "$work" && gh pr comment "$pr_number" --body "$body" >/dev/null 2>&1) || true
    echo "$name: updated pull request #$pr_number on $branch"
  else
    body="## Summary"$'\n\n'"\`AGENTS.md\` carries version $version of the shared rules from [grez-standards](https://github.com/grezxune/grez-standards), in the block that \`sync.sh\` rewrites. The grez-standards changelog lists what changed."$'\n\n'"- Parts: $(marker_parts "$after")"
    [ -z "$added" ] || body="$body"$'\n'"- Added: $added"
    body="$body"$'\n\n'"No runtime code changes."
    [ -z "$note" ] || body="$body"$'\n\n'"$note"
    if out="$(cd "$work" && gh pr create --base "$base" --head "$branch" --title "$SYNC_TITLE" --body "$body" 2>&1)"; then
      # gh can print hints after the address, so pick the address out.
      echo "$name: opened $(printf '%s\n' "$out" | grep -Eo 'https://[^ ]+/pull/[0-9]+' | head -1)"
    else
      echo "$name: pushed $branch, but opening the pull request failed: $(printf '%s' "$out" | tail -1)"
      cleanup_worktree; return 1
    fi
  fi
  cleanup_worktree
  git -C "$dir" branch -q -D "$branch" 2>/dev/null || true
}

cmd_sync() {
  local all=0 pr=0 dry=0 explicit="" adds="" base="" note="" args=() trailers=() paths path failed=0 parts
  while [ $# -gt 0 ]; do
    case "$1" in
      --all) all=1 ;;
      --pr) pr=1 ;;
      --dry-run) dry=1 ;;
      --parts) [ $# -ge 2 ] || die "--parts needs a list"; explicit="$2"; shift ;;
      --parts=*) explicit="${1#--parts=}" ;;
      --add-part) [ $# -ge 2 ] || die "--add-part needs a part"; adds="$adds $2"; shift ;;
      --add-part=*) adds="$adds ${1#--add-part=}" ;;
      --base) [ $# -ge 2 ] || die "--base needs a branch"; base="$2"; shift ;;
      --trailer) [ $# -ge 2 ] || die "--trailer needs a line"; trailers+=("$2"); shift ;;
      --note) [ $# -ge 2 ] || die "--note needs text"; note="$2"; shift ;;
      -*) die "unknown option: $1" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  [ $pr -eq 1 ] || [ $dry -eq 0 ] || die "--dry-run works with --pr"
  paths="$(select_projects "$all" ${args[@]+"${args[@]}"})"
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if [ ! -d "$path" ]; then echo "$path: folder missing"; failed=$((failed + 1)); continue; fi
    if [ $pr -eq 1 ]; then
      sync_pr "$path" "$explicit" "$adds" "$base" "$dry" "$note" ${trailers[@]+"${trailers[@]}"} </dev/null || failed=$((failed + 1))
    else
      parts="$(sync_parts "$path/AGENTS.md" "$explicit" "$adds")"
      sync_in_place "$path" "$parts" </dev/null || failed=$((failed + 1))
    fi
  done <<< "$paths"
  [ $failed -eq 0 ] || { echo "$failed project(s) need attention." >&2; return 1; }
}
