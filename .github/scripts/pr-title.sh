#!/usr/bin/env bash
# kit-keeper-Opus5.5-agent, 2026-12-03
# pr-title: main squash-merges with the PR title as the commit title, so the
# title must read `type(scope)?: summary` (Conventional Commits).
# Usage: pr-title.sh "<title>". Exit 1 with a hint if it doesn't.
set -uo pipefail
types='feat|fix|refactor|docs|test|ci|chore'
re="^($types)(\([a-z0-9-]+\))?!?: [^ ]"
if [[ "${1:-}" =~ $re ]]; then echo "PR-TITLE: OK"; exit 0; fi
printf "PR-TITLE: '%s' should read 'type(scope): summary', type one of: %s\n" "${1:-}" "${types//|/ }"
exit 1
