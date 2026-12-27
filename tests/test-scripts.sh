#!/usr/bin/env bash
# Tests next-version.sh, changelog.sh and renovate-config.sh against throw-away repositories.
set -euo pipefail

scripts=$(cd "$(dirname "$0")/../scripts" && pwd)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
fails=0

check() { # name expected actual
  if [ "$2" = "$3" ]; then
    echo "ok   $1"
  else
    echo "FAIL $1: expected '$2', got '$3'"
    fails=$((fails + 1))
  fi
}

new_repo() {
  repo=$(mktemp -d -p "$root")
  cd "$repo"
  git init -q -b main
  git config user.name test
  git config user.email test@example.invalid
  git config commit.gpgsign false
  git config tag.gpgsign false
}

commit() { # file subject [body]
  mkdir -p "$(dirname "$1")"
  echo "$2 $RANDOM" >> "$1"
  git add "$1"
  git commit -q -m "$2" ${3:+-m "$3"}
}

next() { # prints the new tag, "skip" or "error"
  local out="$root/out"
  : > "$out"
  if ! GITHUB_OUTPUT="$out" bash "$scripts/next-version.sh" 2>/dev/null; then
    echo error
  elif grep -q '^skip=true' "$out"; then
    echo skip
  else
    sed -n 's/^new_tag=//p' "$out"
  fi
}

new_repo
commit a.go "feat: first"
check "no tag yet, feat" v0.1.0 "$(next)"
git tag v0.1.0
check "no new commits" skip "$(next)"
commit a.go "fix: bug"
check "fix is a patch" v0.1.1 "$(next)"
commit a.go "chore(deps): update"
commit a.go "feat(ui): button"
check "feat wins over patch" v0.2.0 "$(next)"
commit a.go "feat!: break"
check "feat! is a major" v1.0.0 "$(next)"
git tag v1.0.0
commit a.go "fix: x" "BREAKING CHANGE: footer"
check "footer ignored by default" v1.0.1 "$(next)"
check "footer counted on request" v2.0.0 "$(BREAKING_FOOTER=true next)"

new_repo
commit internal/a.go "feat: first"
git tag v0.1.0
commit internal/a_test.go "test: only tests"
commit README.md "docs: only docs"
paths=$'internal/\n:(exclude)*_test.go\n'
check "tests and docs do not release" skip "$(RELEASE_PATHS=$paths next)"
commit internal/a.go "fix: code"
check "indented paths with CRLF" v0.1.1 "$(RELEASE_PATHS=$'  internal/\r\n  :(exclude)*_test.go\r\n' next)"

new_repo
commit main.tf "add"
check "v0-minor without tag" v0.1 "$(SCHEME=v0-minor RELEASE_PATHS=':(glob)**/*.tf' next)"
git tag v0.9
commit mod/x/main.tf "change"
git tag v0.10
commit README.md "docs"
check "v0-minor, no .tf change" skip "$(SCHEME=v0-minor RELEASE_PATHS=':(glob)**/*.tf' next)"
commit mod/x/main.tf "change again"
check "v0-minor sorts by version" v0.11 "$(SCHEME=v0-minor RELEASE_PATHS=':(glob)**/*.tf' next)"

new_repo
commit a "feat: first"
git tag v1.0.0-rc1
commit a "fix: x"
check "unexpected tag format is an error" error "$(next)"
check "unknown scheme is an error" error "$(SCHEME=nope next)"

new_repo
commit a "feat: initial"
git tag v0.1.0
commit a "fix: oldest after tag"
# literal backslash and backticks are the point of this test
# shellcheck disable=SC2016
commit a 'docs: keeps \n and `ticks` literally'
commit a "chore: update version references to v0.1.0"
git checkout -q -b topic
commit b "feat: inside the branch"
git checkout -q main
git merge -q --no-ff topic -m "Merge pull request #7 from x/topic" -m "feat(api): merged feature"
git tag v0.2.0
notes=$(REPO=o/r bash "$scripts/changelog.sh")
check "oldest commit is listed" 1 "$(grep -c 'oldest after tag' <<< "$notes")"
check "pull request is linked" 1 "$(grep -c 'merged feature (\[#7\](https://github.com/o/r/pull/7))' <<< "$notes")"
check "branch commits are not repeated" 0 "$(grep -c 'inside the branch' <<< "$notes" || true)"
# shellcheck disable=SC2016
check "backslashes stay literal" 1 "$(grep -cF 'keeps \n and `ticks` literally' <<< "$notes")"
check "version reference commits are hidden" 0 "$(grep -c 'version references' <<< "$notes" || true)"
check "previous release is not listed" 0 "$(grep -c 'initial' <<< "$notes" || true)"

new_repo
commit internal/a.go "feat: first"
base=$(git rev-parse HEAD)
commit README.md "docs: readme"
changed() { BASE=$1 GITHUB_OUTPUT=/dev/stdout bash "$scripts/changed.sh" 2>/dev/null; }
check "docs only" code=false "$(PATHS=internal/ changed "$base")"
check "forced" code=true "$(FORCE=true PATHS=internal/ changed "$base")"
commit internal/a.go "fix: code"
check "code changed" code=true "$(PATHS=internal/ changed "$base")"
check "no base runs everything" code=true "$(PATHS=internal/ changed "")"
check "unknown base runs everything" code=true "$(PATHS=internal/ changed 0000000000000000000000000000000000000000)"

cd "$root"
echo '{"username":"bot","prHourlyLimit":10}' > defaults.json
echo '{"allowedCommands":["x"],"repositories":["other/repo"]}' > own.json
bash "$scripts/renovate-config.sh" defaults.json o/r out.json own.json
check "overrides are merged" x "$(jq -r '.allowedCommands[0]' out.json)"
check "only the calling repository" '["o/r"]' "$(jq -c .repositories out.json)"
bash "$scripts/renovate-config.sh" defaults.json o/r out.json missing.json
check "missing overrides are fine" bot "$(jq -r .username out.json)"

echo "failures: $fails"
[ "$fails" -eq 0 ]
