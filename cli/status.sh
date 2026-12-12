# ai-tools status and version. Sourced by bin/ai-tools.

# The open sync pull request in a repo, as "<number> <head branch> <base
# branch>", or nothing.
open_sync_pr() {
  (cd "$1" && gh pr list --state open --search "\"$SYNC_TITLE\" in:title" --json number,headRefName,baseRefName \
    --jq '[.[] | select(.headRefName | startswith("feature/shared-rules"))][0] | select(.) | "\(.number) \(.headRefName) \(.baseRefName)"' 2>/dev/null) || true
}

# The rules version in AGENTS.md on a remote branch, "none" without a block,
# or empty when the branch or file can't be read.
version_on() {
  local content marker
  git -C "$1" rev-parse --verify -q "origin/$2" >/dev/null || return 0
  content="$(git -C "$1" show "origin/$2:AGENTS.md" 2>/dev/null)" || { echo none; return 0; }
  marker="$(printf '%s\n' "$content" | marker_line)"
  if [ -n "$marker" ]; then marker_version "$marker"; else echo none; fi
}

# "pass/checks date" from the last `ai-tools audit`, or "-".
last_conform() {
  local file="$STATE_DIR/$(state_key "$1").conform"
  [ -f "$file" ] || { echo "-"; return; }
  awk -F'\t' 'NR == 1 { printf "%d/%d %s", $2, $2 + $3 + $4, substr($1, 6); if ($4 > 0) printf " (%d fail)", $4; print "" }' "$file"
}

# "<overall score> <date>" from the newest report in audits/, or "-".
last_audit() {
  local report score
  report="$(ls "$1"/audits/20[0-9][0-9]-[0-9][0-9]-[0-9][0-9].md 2>/dev/null | tail -1)"
  [ -n "$report" ] || { echo "-"; return; }
  score="$(grep -m1 '^| \*\*Overall\*\* |' "$report" | awk -F'|' '{ gsub(/[ *]/, "", $3); print $3 }')"
  echo "${score:-?} $(basename "$report" .md | cut -c6-)"
}

cmd_status() {
  local fetch=0 prs=0 behind_only=0 args=() current path name has_remote base default local_v marker pr pr_number pr_branch pr_base pr_v state
  while [ $# -gt 0 ]; do
    case "$1" in
      --fetch) fetch=1 ;;
      --prs) prs=1 ;;
      --behind) behind_only=1 ;;
      -*) die "unknown option: $1" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  current="$(rules_version)"
  local paths
  if [ ${#args[@]} -gt 0 ]; then paths="$(select_projects 0 "${args[@]}")"; else paths="$(registered_paths)"; fi
  if [ -z "$paths" ]; then
    echo "No projects tracked yet. Find them with: ai-tools discover <code folder> --add"
    return 0
  fi

  echo "Rules version $current"
  echo
  {
    printf 'PROJECT\tBASE BRANCH\tLOCAL\tSTATE\tPR\tCONFORM\tAUDIT\n'
    while IFS= read -r path; do
      name="$(project_name "$path")"
      if [ ! -d "$path" ]; then
        printf '%s\t-\t-\tfolder missing\t-\t-\t-\n' "$name"; behind=$((behind + 1)); continue
      fi
      marker=""
      [ -f "$path/AGENTS.md" ] && marker="$(marker_line < "$path/AGENTS.md")"
      if [ -n "$marker" ]; then local_v="$(marker_version "$marker")"; else local_v=none; fi

      has_remote=0; default="-"; base=""
      if has_origin "$path"; then
        has_remote=1
        [ $fetch -eq 0 ] || git -C "$path" fetch -q origin </dev/null 2>/dev/null || warn "fetch failed: $name"
        base="$(base_branch "$path")"
        default="$(version_on "$path" "$base")"
        [ -n "$default" ] || default="?"
      fi

      pr="-"; pr_v=""
      if [ $prs -eq 1 ] && [ $has_remote -eq 1 ]; then
        read -r pr_number pr_branch pr_base <<< "$(open_sync_pr "$path" </dev/null)" || true
        if [ -n "${pr_number:-}" ]; then
          pr_v="$(version_on "$path" "$pr_branch")"
          case "$pr_v" in none|unversioned|"") pr="#$pr_number ${pr_v:-?}" ;; *) pr="#$pr_number v$pr_v" ;; esac
          [ "$pr_base" = "$base" ] || pr="$pr to $pr_base"
        fi
        pr_number=""; pr_branch=""; pr_base=""
      fi

      local truth="$local_v"
      [ $has_remote -eq 0 ] || truth="$default"
      if [ "$truth" = "$current" ]; then state=current
      elif [ "$pr_v" = "$current" ]; then state="in review"
      elif [ "$truth" = "?" ]; then state="no $base branch"
      elif [ "$truth" = none ] && { [ -z "$pr_v" ] || [ "$pr_v" = none ]; }; then state="no rules"
      else state=behind
      fi
      if [ $behind_only -eq 1 ] && [ "$state" = current ]; then continue; fi

      [ "$default" = unversioned ] || [ "$default" = none ] || [ "$default" = "-" ] || [ "$default" = "?" ] || default="v$default"
      [ "$local_v" = unversioned ] || [ "$local_v" = none ] || local_v="v$local_v"
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "${default}${base:+ ($base)}" "$local_v" "$state" "$pr" "$(last_conform "$path")" "$(last_audit "$path")"
    done <<< "$paths"
  } | column -t -s "$TAB"
  [ $prs -eq 1 ] || echo $'\nAdd --prs to see open sync pull requests on GitHub.'

  # The table runs in a subshell, so count again for the exit code.
  if [ $behind_only -eq 1 ]; then
    local n=0
    while IFS= read -r path; do
      [ -d "$path" ] || { n=$((n + 1)); continue; }
      if has_origin "$path"; then
        [ "$(version_on "$path" "$(base_branch "$path")")" = "$current" ] || n=$((n + 1))
      else
        [ -f "$path/AGENTS.md" ] && [ "$(marker_version "$(marker_line < "$path/AGENTS.md")")" = "$current" ] || n=$((n + 1))
      fi
    done <<< "$paths"
    [ $n -eq 0 ] || return 1
  fi
}

cmd_version() {
  local v changed bumped dirty
  v="$(rules_version)"
  echo "$v"
  changed="$(git -C "$AI_TOOLS_HOME" log -1 --format=%ct -- skills/standards/rules skills/standards/lint 2>/dev/null || true)"
  bumped="$(git -C "$AI_TOOLS_HOME" log -1 --format=%ct -- VERSION 2>/dev/null || true)"
  if [ -n "$changed" ] && [ -n "$bumped" ] && [ "$changed" -gt "$bumped" ]; then
    warn "the shared rules changed after VERSION was last bumped. Bump it so projects show as behind."
  fi
  dirty="$(git -C "$AI_TOOLS_HOME" status --porcelain -- skills/standards/rules skills/standards/lint 2>/dev/null || true)"
  if [ -n "$dirty" ] && [ -z "$(git -C "$AI_TOOLS_HOME" status --porcelain -- VERSION 2>/dev/null || true)" ]; then
    warn "the shared rules have uncommitted changes and VERSION does not. Bump it with them."
  fi
}
