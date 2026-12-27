#!/usr/bin/env bash
# Builds the config of the self-hosted Renovate run: shared defaults, plus the
# optional settings of the calling repository, limited to that repository.
#
# Usage: renovate-config.sh <defaults.json> <owner/repo> <output.json> [overrides.json]
set -euo pipefail

defaults=$1 repo=$2 output=$3 overrides=${4:-}

files=("$defaults")
if [ -n "$overrides" ] && [ -f "$overrides" ]; then files+=("$overrides"); fi

jq -s --arg repo "$repo" 'reduce .[] as $c ({}; . * $c) | .repositories = [$repo]' \
  "${files[@]}" > "$output"
