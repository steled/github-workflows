#!/usr/bin/env bash
# Determines the next release tag from the Conventional Commits since the last tag.
#
# Environment:
#   SCHEME           semver (vX.Y.Z, default) or v0-minor (v0.N, always the next N)
#   RELEASE_PATHS    one git pathspec per line; only commits touching them release.
#                    Empty means every commit counts.
#   BREAKING_FOOTER  true: a "BREAKING CHANGE:" footer in a commit body is a major bump
#
# Writes skip=true|false and new_tag=<tag> to $GITHUB_OUTPUT (stdout if unset).
set -euo pipefail

scheme=${SCHEME:-semver}
out=${GITHUB_OUTPUT:-/dev/stdout}

paths=()
while IFS= read -r line; do
  line=${line%$'\r'}
  line=${line#"${line%%[![:space:]]*}"}
  if [ -n "$line" ]; then paths+=("$line"); fi
done <<< "${RELEASE_PATHS:-}"

case "$scheme" in
  semver)
    latest=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)
    pattern='^v[0-9]+\.[0-9]+\.[0-9]+$'
    ;;
  v0-minor)
    latest=$(git tag --list 'v0.*' --sort=-version:refname | sed -n 1p)
    pattern='^v0\.[0-9]+$'
    ;;
  *)
    echo "Unknown SCHEME: $scheme" >&2
    exit 1
    ;;
esac

if [ -n "$latest" ] && ! [[ "$latest" =~ $pattern ]]; then
  echo "Latest tag '$latest' does not match scheme $scheme" >&2
  exit 1
fi
echo "Latest tag: ${latest:-<none>}" >&2
range=${latest:+${latest}..}HEAD

subjects=$(git log "$range" --pretty=format:%s -- "${paths[@]}")
if [ -z "$subjects" ]; then
  echo "No relevant commits since ${latest:-the beginning}, no release" >&2
  echo "skip=true" >> "$out"
  exit 0
fi
printf 'Relevant commits:\n%s\n' "$subjects" >&2

if [ "$scheme" = v0-minor ]; then
  minor=${latest#v0.}
  new="v0.$(( ${minor:-0} + 1 ))"
else
  bump='patch'
  while IFS= read -r subject; do
    if [[ "$subject" =~ ^[a-z]+(\(.+\))?!: || "$subject" == *"BREAKING CHANGE"* ]]; then
      bump=major
      break
    fi
    if [[ "$subject" =~ ^feat(\(.+\))?: ]]; then bump=minor; fi
  done <<< "$subjects"

  if [ "${BREAKING_FOOTER:-false}" = true ]; then
    bodies=$(git log "$range" --pretty=format:%B -- "${paths[@]}")
    if grep -qE '^BREAKING[ -]CHANGE:' <<< "$bodies"; then bump=major; fi
  fi

  version=${latest#v}
  IFS=. read -r major minor patch <<< "${version:-0.0.0}"
  case "$bump" in
    major) new="v$((major + 1)).0.0" ;;
    minor) new="v${major}.$((minor + 1)).0" ;;
    patch) new="v${major}.${minor}.$((patch + 1))" ;;
  esac
  echo "Bump: $bump" >&2
fi

if git rev-parse -q --verify "refs/tags/$new" >/dev/null; then
  echo "Tag $new already exists" >&2
  exit 1
fi
echo "New tag: $new" >&2
{
  echo "new_tag=$new"
  echo "skip=false"
} >> "$out"
