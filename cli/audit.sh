# ai-tools audit. Sourced by bin/ai-tools.
#
# Each run of conform.sh is saved as state/<key>.conform: a first line of
#   <date>	<pass>	<warn>	<fail>	<skip>	<version>
# then the script's full output, so `ai-tools status` can show it.

# Runs conform.sh on one project, saves the result, and prints it. Returns 1
# when any check fails.
conform_one() {
  local dir="$1" verbose="$2" local_only="$3" out rc=0 summary pass warn fail skip version file target="$1" tmp="" base="" where
  # By default the check reads the base branch as merged on origin, in a
  # temporary worktree, so a checkout on another branch doesn't skew it.
  where="working tree"
  if [ "$local_only" = 0 ] && has_origin "$dir"; then
    base="$(base_branch "$dir")"
    git -C "$dir" fetch -q origin "$base" 2>/dev/null || true
    if git -C "$dir" rev-parse --verify -q "origin/$base" >/dev/null; then
      tmp="$(mktemp -d "${TMPDIR:-/tmp}/ai-tools-audit.XXXXXX")"
      if git -C "$dir" worktree add -q --detach "$tmp/tree" "origin/$base" 2>/dev/null; then
        target="$tmp/tree"; where="origin/$base"
      else
        rm -rf "$tmp"; tmp=""
      fi
    fi
  fi
  out="$(bash "$CONFORM_SH" "$target" 2>&1)" || rc=$?
  if [ -n "$tmp" ]; then
    git -C "$dir" worktree remove --force "$tmp/tree" >/dev/null 2>&1 || true
    rm -rf "$tmp"
  fi
  [ $rc -le 1 ] || { echo "$(project_name "$dir"): conform.sh failed: $(printf '%s' "$out" | tail -1)"; return 1; }
  summary="$(printf '%s\n' "$out" | grep '^SUMMARY ' | tail -1)"
  pass="$(printf '%s' "$summary" | sed -n 's/.*pass=\([0-9]*\).*/\1/p')"
  warn="$(printf '%s' "$summary" | sed -n 's/.*warn=\([0-9]*\).*/\1/p')"
  fail="$(printf '%s' "$summary" | sed -n 's/.*fail=\([0-9]*\).*/\1/p')"
  skip="$(printf '%s' "$summary" | sed -n 's/.*skip=\([0-9]*\).*/\1/p')"
  version="$(printf '%s' "$summary" | sed -n 's/.*version=\([^ ]*\).*/\1/p')"
  if is_registered "$dir"; then
    file="$STATE_DIR/$(state_key "$dir").conform"
    { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%F)" "${pass:-0}" "${warn:-0}" "${fail:-0}" "${skip:-0}" "${version:-none}"; printf '%s\n' "$out"; } > "$file"
  fi
  if [ "$verbose" = 1 ]; then
    echo "== $(project_name "$dir")  ($where)"
    printf '%s\n' "$out" | grep -v '^PASS\|^SKIP' || true
    echo
  fi
  printf '%s\t%s\t%s\t%s\t%s\n' "$(project_name "$dir")" "${pass:-0}" "${warn:-0}" "${fail:-0}" "${version:-none}" >> "$AUDIT_TABLE"
  return $rc
}

# Runs the full audit skill through Claude Code, read-only, and saves the
# report outside the repo.
deep_one() {
  local dir="$1" name report prompt
  name="$(project_name "$dir")"
  command -v claude >/dev/null 2>&1 || { echo "$name: claude is not installed, so --deep can't run"; return 1; }
  mkdir -p "$STATE_DIR/reports"
  report="$STATE_DIR/reports/$(state_key "$dir")-$(date +%F).md"
  prompt="Run a full audit of this repository with the audit skill at $AI_TOOLS_HOME/skills/audit/SKILL.md. This run is read-only: change no file in the repository, and stop after step 4, writing nothing to audits/. Run $CONFORM_SH on the repo as well, and count each FAIL it prints as a finding in its area. Print the finished report, in the skill's report format, as your final message, and nothing after it."
  echo "$name: running the full audit. This takes several minutes."
  if (cd "$dir" && claude -p "$prompt" --allowedTools "Read Grep Glob Bash" --disallowedTools "Edit Write NotebookEdit") > "$report" 2>"$report.err" </dev/null; then
    rm -f "$report.err"
    echo "$name: report saved to $report"
    grep -m1 '^| \*\*Overall\*\* |' "$report" | sed "s/^/$name: /" || true
  else
    echo "$name: the audit run failed. See $report.err"; return 1
  fi
}

cmd_audit() {
  local all=0 deep=0 local_only=0 args=() paths path failed=0 count
  while [ $# -gt 0 ]; do
    case "$1" in
      --all) all=1 ;;
      --deep) deep=1 ;;
      --local) local_only=1 ;;
      -*) die "unknown option: $1" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  [ -x "$CONFORM_SH" ] || [ -f "$CONFORM_SH" ] || die "missing $CONFORM_SH"
  paths="$(select_projects "$all" ${args[@]+"${args[@]}"})"
  count="$(printf '%s\n' "$paths" | grep -c .)"
  AUDIT_TABLE="$(mktemp "${TMPDIR:-/tmp}/ai-tools-audit.XXXXXX")"
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if [ ! -d "$path" ]; then echo "$path: folder missing"; failed=$((failed + 1)); continue; fi
    conform_one "$path" 1 "$local_only" </dev/null || failed=$((failed + 1))
    [ $deep -eq 0 ] || deep_one "$path" || failed=$((failed + 1))
  done <<< "$paths"
  if [ "$count" -gt 1 ]; then
    { printf 'PROJECT\tPASS\tWARN\tFAIL\tRULES\n'; sort -t "$TAB" -k4,4nr -k3,3nr "$AUDIT_TABLE"; } | column -t -s "$TAB"
  fi
  rm -f "$AUDIT_TABLE"
  [ $failed -eq 0 ] || return 1
}
