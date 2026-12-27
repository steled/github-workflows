#!/usr/bin/env bash
# Says whether anything relevant changed, so that expensive jobs can be skipped.
#
# Environment:
#   PATHS  one git pathspec per line, empty means every file
#   BASE   commit to compare HEAD with (PR base or the previous head of the branch)
#   FORCE  true: always report a change (release pending, manual run)
#
# Writes code=true|false to $GITHUB_OUTPUT (stdout if unset). In doubt it says true.
set -euo pipefail

out=${GITHUB_OUTPUT:-/dev/stdout}

paths=()
while IFS= read -r line; do
  line=${line%$'\r'}
  line=${line#"${line%%[![:space:]]*}"}
  if [ -n "$line" ]; then paths+=("$line"); fi
done <<< "${PATHS:-}"

code=true
if [ "${FORCE:-false}" != true ] && [ -n "${BASE:-}" ] &&
  git cat-file -e "${BASE}^{commit}" 2>/dev/null &&
  git diff --quiet "$BASE" HEAD -- "${paths[@]}"; then
  code=false
fi
echo "Relevant changes: $code" >&2
echo "code=$code" >> "$out"
