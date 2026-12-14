#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# Unit test for `doorman-loop suggest` and the grouped Gap lines of
# `verify-install.sh --audit`. No network. Run from the repo root.
set -uo pipefail
root="$(pwd)"; entry="$root/bin/doorman-loop.sh"; script="$root/guards/templates/.github/scripts/verify-install.sh"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fails=0
check() { if ( eval "$2" ); then echo "PASS $1"; else echo "FAIL $1"; fails=1; sed 's/^/  | /' "$work/out" | head -30; fi; }
suggest() { ( cd "$1" && bash "$entry" suggest > "$work/out" 2>&1; echo "exit $?" >> "$work/out" ); }
mkfile() { mkdir -p "$(dirname "$1")"; echo x > "$1"; }

fx="$work/fx"; git init -q "$fx"
( cd "$fx" && for f in app/auth/login.py app/auth/token.py db/migrations/001.sql src/main.py src/util.py README.md pay.py package-lock.json .github/workflows/ci.yml "src/has space.py"; do mkfile "$f"; done; git add -A )

# S1: sensitive paths get lines, ordinary ones do not
suggest "$fx"
check "S1 exit 0" 'grep -qx "exit 0" "$work/out"'
check "S1 folder glob for auth, migrations, .github, lock file, risky file name" 'for l in "SHARED  app/auth/**" "SHARED  db/migrations/**" "SHARED  .github/**" "SHARED  package-lock.json" "SHARED  pay.py"; do grep -qxF "$l" "$work/out" || return 1; done'
check "S1 ordinary files are not suggested" '! grep -E "main.py|util.py|README" "$work/out"'
check "S1 each line has a why and a count above it" 'grep -B1 "^SHARED  app/auth/\*\*" "$work/out" | grep -q "^# .*covers 2 tracked file(s)"'
check "S1 closing note and spaces note" 'grep -q "not a full list" "$work/out" && grep -q "Nothing was written" "$work/out"&& ! grep -q "has space" "$work/out"'

# S2: every printed map line passes the format check verify-install.sh applies
m="$work/chk"; git init -q "$m"; mkdir -p "$m/.github/guard-data"
grep -vE '^(# |#$|exit )' "$work/out" > "$m/.github/guard-data/risk-map.txt"
( cd "$m" && bash "$script" --audit risk-map 2>&1 | grep "risk map" > "$work/out2" )
check "S2 printed lines pass the map format check" 'grep -q "^OK       risk map: 5 path(s)" "$work/out2"'
cp "$work/out" "$work/sugg"; sed -i.bak '/^exit /d' "$work/sugg"; cp "$work/sugg" "$m/.github/guard-data/risk-map.txt"
( cd "$m" && bash "$script" --audit risk-map 2>&1 | grep "risk map" > "$work/out2" )
check "S2 the whole output, notes included, also pastes as a valid map" 'grep -q "^OK       risk map" "$work/out2"'

# S3: an existing map suppresses what it covers
mkdir -p "$fx/.github/guard-data"; printf 'DATA app/auth/**\nSHARED .github/**\n' > "$fx/.github/guard-data/risk-map.txt"; git -C "$fx" add -A
suggest "$fx"
check "S3 covered paths are not repeated" '! grep -qE "^SHARED  (app/auth|\.github)" "$work/out" && grep -qxF "SHARED  pay.py" "$work/out"'
check "S3 says it printed only what the map lacks" 'grep -q "existing .github/guard-data/risk-map.txt does not already cover" "$work/out"'

# S4: nothing sensitive
n="$work/plain"; git init -q "$n"; ( cd "$n" && mkfile src/main.py && mkfile README.md && git add -A )
suggest "$n"
check "S4 plain message, no map lines" 'grep -q "^Nothing in the tracked files looks sensitive" "$work/out" && grep -q "every PR waits for the owner" "$work/out" && ! grep -q "^SHARED" "$work/out"'

# S5: writes nothing, anywhere
( cd "$fx" && git status --porcelain > "$work/s1"; find . -path ./.git -prune -o -print | sort > "$work/l1" )
suggest "$fx"
( cd "$fx" && git status --porcelain > "$work/s2"; find . -path ./.git -prune -o -print | sort > "$work/l2" )
check "S5 git status and file listing unchanged" 'cmp -s "$work/s1" "$work/s2" && cmp -s "$work/l1" "$work/l2"'

# S6: not a git checkout: exit 2
mkdir "$work/nogit"; ( cd "$work/nogit" && GIT_CEILING_DIRECTORIES="$work" bash "$entry" suggest > "$work/out" 2>&1; echo "exit $?" >> "$work/out" )
check "S6 not a git checkout: exit 2" 'grep -qx "exit 2" "$work/out" && grep -q "not a git checkout" "$work/out"'

# S7: the word list is the one test-lock.sh uses
check "S7 no second copy of the word list" '[ "$(grep -c "pay|credit|ledger" bin/suggest-risk-map.sh)" = 0 ]'

# S8: audit prints a Gap once for a run of findings that share it
mkdir -p "$work/bin"; printf '#!/usr/bin/env bash\nexit 4\n' > "$work/bin/gh"; chmod +x "$work/bin/gh"
r="$work/a"; git init -q "$r"
( cd "$r" && PATH="$work/bin:$PATH" bash "$script" --audit > "$work/out" 2>&1 )
check "S8 the files gap appears once" '[ "$(grep -c "Gap: the guards aren.t there" "$work/out")" = 1 ]'
check "S8 each different gap still appears" 'grep -q "Gap: an agent could merge changes to risky paths" "$work/out"'

# S9: the lead's repro: a bracketed folder is never lost; false positives stay
b="$work/br"; git init -q "$b"
( cd "$b" && for f in 'app/[tenant]/auth/login.ts' 'app/[tenant]/home/page.ts' src/payload.ts docs/authors.md; do mkfile "$f"; done; git add -A )
suggest "$b"
check "S9 whole-word matches still get lines" 'grep -qxF "SHARED  src/payload.ts" "$work/out" && grep -qxF "SHARED  docs/authors.md" "$work/out"'
check "S9 bracketed auth folder is listed by name for hand entry" 'grep -qF "#   app/[tenant]/auth/**" "$work/out" && grep -q "add them by hand\|Add them by hand" "$work/out"'
check "S9 the ordinary bracketed folder is not listed" '! grep -qF "home" "$work/out"'
check "S9 no map line that matches nothing" '! grep -E "^SHARED .*\[" "$work/out"'

# S10: spaces, *, ? and backslash in names: sensitive ones listed by name, ordinary ones not
g="$work/odd"; git init -q "$g"
( cd "$g" && for f in 'we ird/pay out.ts' 'src/star*auth.ts' 'src/q?pay.ts' 'src/back\ledger.ts' 'docs/plain notes.txt' 'src/ok.ts'; do mkfile "$f"; done; git add -A )
suggest "$g"
check "S10 each sensitive odd path is named" 'for p in "we ird/pay out.ts" "src/star*auth.ts" "src/q?pay.ts" "src/back\\ledger.ts"; do grep -qF "#   $p " "$work/out" || return 1; done'
check "S10 an ordinary spaced path is not listed, and there is no bare count" '! grep -q "plain notes" "$work/out" && ! grep -q "with spaces were skipped" "$work/out"'
check "S10 every non-comment line still passes the format check" '! grep -vE "^(#|exit |$)" "$work/out" | grep -vE "^SHARED  [^ ]+$"'

# S11: safety net: a glob that matches nothing is reported, never silent
bp="$work/brokenpkg"; mkdir -p "$bp/bin" "$bp/guards/templates/.github/scripts"
cp guards/templates/.github/scripts/test-lock.sh "$bp/guards/templates/.github/scripts/"
sed 's#^  files="$(lsf -- ":(glob)$1")"#  files=""#' bin/suggest-risk-map.sh > "$bp/bin/suggest-risk-map.sh"
( cd "$fx" && bash "$bp/bin/suggest-risk-map.sh" > "$work/out" 2>&1 )
check "S11 an emit that matches no tracked file prints a BUG comment naming it" 'grep -q "^# BUG in suggest: pay.py" "$work/out"'

[ "$fails" -eq 0 ] && echo "suggest-test: all passed" || echo "suggest-test: FAILED"
[ "$fails" -eq 0 ]
