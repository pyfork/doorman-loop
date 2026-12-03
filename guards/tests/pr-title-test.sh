#!/usr/bin/env bash
# kit-keeper-Opus5.5-agent, 2026-12-03
# Unit test for .github/scripts/pr-title.sh.
set -u
check="$(cd "$(dirname "$0")/../../.github/scripts" && pwd)/pr-title.sh"
pass=0; fail=0
want() { # want <ok|fail> <title>
  local got=ok; bash "$check" "$2" >/dev/null 2>&1 || got=fail
  if [ "$got" = "$1" ]; then pass=$((pass+1)); echo "PASS $1: $2"
  else fail=$((fail+1)); echo "FAIL want $1, got $got: $2"; fi
}
want ok   "fix: grep long lists from here-strings, not pipes"
want ok   "refactor(public-gate): check main after each merge"
want ok   "feat!: drop the old lock format"
want fail "Guards, hooks, tests and CI"
want fail "Screens: screenshot limit 30 s for tall pages"
want fail "Fix: capital type"
want fail "fix:no space"
want fail "fix: "
want fail "fixes: unknown type"
want fail ""
echo "pr-title: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
