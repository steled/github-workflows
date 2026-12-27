#!/usr/bin/env bash
# Prints release notes for HEAD (the release commit), grouped by commit type.
#
# Environment: REPO (owner/name), used for pull request links.
set -euo pipefail

previous=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 'HEAD^' 2>/dev/null || true)
range=${previous:+${previous}..}HEAD

breaking="" features="" fixes="" chores=""

# Walk main's direct history (one entry per PR merge or direct push), so commits
# pushed straight to main are captured too, not just PRs.
# tformat ends the last line with a newline, otherwise "read" drops the oldest commit.
while IFS= read -r sha; do
  subject=$(git log -1 --format=%s "$sha")
  if [[ "$subject" =~ ^Merge\ pull\ request\ \#([0-9]+)\ from ]]; then
    number=${BASH_REMATCH[1]}
    title=$(git log -1 --format=%b "$sha" | sed -n 1p)
    line="- ${title} ([#${number}](https://github.com/${REPO}/pull/${number}))"
  else
    title=$subject
    line="- ${title} (${sha:0:7})"
  fi

  if [ -z "$title" ]; then continue; fi
  if [[ "$title" == "chore: update version references"* ]]; then continue; fi

  if [[ "$title" =~ ^[a-z]+(\(.+\))?!:|BREAKING\ CHANGE ]]; then
    breaking+="${line}"$'\n'
  elif [[ "$title" =~ ^feat(\(.+\))?: ]]; then
    features+="${line}"$'\n'
  elif [[ "$title" =~ ^(fix|perf)(\(.+\))?: ]]; then
    fixes+="${line}"$'\n'
  else
    chores+="${line}"$'\n'
  fi
done < <(git log "$range" --first-parent --pretty=tformat:%H)

section() {
  if [ -n "$2" ]; then printf '## %s\n\n%s\n' "$1" "$2"; fi
}
section '⚠️ Breaking Changes' "$breaking"
section '✨ Features' "$features"
section '🐛 Bug Fixes' "$fixes"
section '🔧 Maintenance' "$chores"
