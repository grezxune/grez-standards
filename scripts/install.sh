#!/usr/bin/env bash
# Links each skill in this repo into the skills folders Claude Code and Codex
# read, one folder at a time, and the grez command into ~/.local/bin.
#
# Safe to re-run. A real file or folder at a destination is moved to
# <dest>.bak.<timestamp> before the link is made. A link this repo made for a
# skill it no longer has is removed.
#
# Each skills folder has to be a real folder, so skills from several repos and
# tools can sit in it side by side. A skills folder that is a link to another
# skills folder this script fills, such as ~/.agents/skills pointing at
# ~/.claude/skills, is left as it is. Any other link stops the script.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SKILL_DIRS=("$HOME/.claude/skills" "$HOME/.agents/skills")

link() {
  local source="$REPO/$1" dest="$2"

  if [ ! -e "$source" ]; then
    echo "skip    $1 (missing in repo)"
    return
  fi

  # Compare the link itself, not where it resolves, so a link that reaches
  # the source through another link gets replaced with a direct one.
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$source" ]; then
    echo "ok      $dest"
    return
  fi

  mkdir -p "$(dirname "$dest")"
  if [ -L "$dest" ]; then
    rm "$dest"
  elif [ -e "$dest" ]; then
    local backup
    backup="$dest.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dest" "$backup"
    echo "backup  $dest -> $backup"
  fi

  ln -s "$source" "$dest"
  echo "linked  $dest -> $source"
}

filled=" "
for dir in "${SKILL_DIRS[@]}"; do
  if [ -L "$dir" ]; then
    real="$(cd "$dir" 2>/dev/null && pwd -P || true)"
    case "$filled" in
      *" $real "*) echo "ok      $dir (a link to $real)"; continue ;;
    esac
    echo "stop: $dir is a link to $(readlink "$dir"). Skills from more than one repo need a real folder there. Replace the link with a folder, then run this again." >&2
    exit 1
  fi
  mkdir -p "$dir"
  real="$(cd "$dir" && pwd -P)"
  filled="$filled$real "

  for skill in "$REPO"/skills/*/; do
    name="$(basename "$skill")"
    link "skills/$name" "$dir/$name"
  done

  # A skill that left this repo leaves a dangling link behind.
  for entry in "$dir"/* "$dir"/.[!.]*; do
    [ -L "$entry" ] || continue
    case "$(readlink "$entry")" in
      "$REPO"/skills/*)
        if [ ! -e "$entry" ]; then
          rm "$entry"
          echo "removed $entry (no such skill here now)"
        fi
        ;;
    esac
  done
done

link "bin/grez" "$HOME/.local/bin/grez"
