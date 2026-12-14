#!/usr/bin/env bash
# kit-reviewer-Opus5.5-agent, 2026-11-01: which lane a PR is in.
# Usage: pr-lane.sh <main-dir> <pr-dir>   (pr-dir: a clone with origin/main)
# Prints one word:
#   PLAN   every changed file is a plan path: red until the owner approves
#   OWNED  every changed file is in main's risk map or a plan path (guards,
#          briefs, the map): the owner owns every line, so their approval
#          decides; the reviewer's "Not a slice" needs no bypass
#   CHORE  CHANGELOG.md only, nothing in main's risk map: no model
#          review, it merges on a green suite
#   OTHER  everything else: the normal review
# With no risk map on main nothing is a chore: every slice is risky.
set -euo pipefail
main="$1"; pr="$2"
# Same list as test-lock.sh and the reviewer's "Plan PRs"
plan_paths='^(specs/|plans/|acceptance/|\.github/guard-data/locks/|\.github/guard-data/retro-log\.md$|README-brief-amended\.md$)'
map="$main/.github/guard-data/risk-map.txt"

# --no-renames: a rename lists only the new path, so the old file's deletion went unseen
files="$(git -C "$pr" diff --no-renames --name-only origin/main...HEAD)"
[ -n "$files" ] || { echo OTHER; exit 0; }
# here-strings, not pipes: grep -q stops early, and under pipefail the
# writer's broken pipe on a long list read as "no match"
if ! grep -qvE "$plan_paths" <<< "$files"; then echo PLAN; exit 0; fi
[ -f "$map" ] || { echo OTHER; exit 0; }
globs="$(grep -vE '^[[:space:]]*(#|$)' "$map" | awk '{print ":(glob)" $2}')"
# shellcheck disable=SC2086
mapped="$(git -C "$pr" diff --no-renames --name-only origin/main...HEAD -- $globs)"
if ! printf '%s\n' "$files" | grep -vE "$plan_paths" | grep -qvxF -- "$mapped"; then echo OWNED; exit 0; fi

# Test files are never a chore: added lines in a test file can switch
# tests off or patch product code, so they get the model review
[ "$files" = CHANGELOG.md ] || { echo OTHER; exit 0; }

# None in main's risk map
[ -z "$mapped" ] || { echo OTHER; exit 0; }
echo CHORE
