#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# Entry point for `npx github:pyfork/doorman-loop audit`: a read-only look at
# the repository in the current directory. It runs verify-install.sh --audit
# from this package, so the checks live in one place.
set -uo pipefail
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do  # npx runs us through a symlink in node_modules/.bin
  d="$(cd -P "$(dirname "$src")" && pwd)"; src="$(readlink "$src")"
  case "$src" in /*) ;; *) src="$d/$src" ;; esac
done
pkg="$(cd -P "$(dirname "$src")/.." && pwd)"
case "${1:-}" in
  audit) shift; exec bash "$pkg/guards/templates/.github/scripts/verify-install.sh" --audit "$@" ;;
  *) echo "Usage: doorman-loop audit [-h]   (read-only; needs bash, git, jq, python3, and gh for the GitHub checks)" >&2; exit 2 ;;
esac
