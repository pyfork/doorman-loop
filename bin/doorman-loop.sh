#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# Entry point for `npx github:pyfork/doorman-loop audit`: a read-only look at
# the repository in the current directory. It runs verify-install.sh --audit
# from this package, so the checks live in one place. `suggest` prints risk-map
# lines for the same checkout (bin/suggest-risk-map.sh) and writes nothing.
set -uo pipefail
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do  # npx runs us through a symlink in node_modules/.bin
  d="$(cd -P "$(dirname "$src")" && pwd)"; src="$(readlink "$src")"
  case "$src" in /*) ;; *) src="$d/$src" ;; esac
done
pkg="$(cd -P "$(dirname "$src")/.." && pwd)"
case "${1:-}" in
  audit) shift; exec bash "$pkg/guards/templates/.github/scripts/verify-install.sh" --audit "$@" ;;
  suggest) shift; exec bash "$pkg/bin/suggest-risk-map.sh" "$@" ;;
  uninstall) shift; exec bash "$pkg/bin/uninstall.sh" "$@" ;;
  bench) shift; exec bash "$pkg/guards/tests/bench-test.sh" "$@" ;;
  *) printf '%s\n' "Usage: doorman-loop audit [-h]   check the guard setup (read-only; needs bash, git, jq, python3, and gh for the GitHub checks)" "       doorman-loop suggest      print risk-map lines for sensitive-looking paths (read-only; needs bash and git)" "       doorman-loop uninstall [--apply]   print the removal plan (writes nothing; never calls gh); --apply stages the deletion of the copied files with git rm, no commit (needs bash and git)" "       doorman-loop bench        run the adversarial benchmark on fixture repos and check BENCHMARK.md (needs bash, git, jq, openssl and python3; no network)" >&2; exit 2 ;;
esac
