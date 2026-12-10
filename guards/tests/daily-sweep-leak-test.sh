#!/usr/bin/env bash
# builder-Sonnet5.5-agent, 2026-12-10
# daily-sweep.sh's "private kit files are public" check alarms on tracked files
# that .gitignore says to ignore (docs/) and on tracked CLAUDE*.md, never on
# docs/ files a project tracks on purpose. Runs the script's own `leaked=` line.
# Run from the repo root: bash guards/tests/daily-sweep-leak-test.sh
set -uo pipefail
script="$(pwd)/guards/templates/.github/scripts/daily-sweep.sh"
line="$(grep -E '^leaked=' "$script")"
w="$(mktemp -d)"; trap 'rm -rf "$w"' EXIT
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); echo "PASS $1"; else fail=$((fail+1)); echo "FAIL $1"; fi; }
[ -n "$line" ] || { echo "FAIL no leaked= line in daily-sweep.sh"; exit 1; }
leaked_in() { ( cd "$w" && eval "$line" && printf '%s' "$leaked" ); }

# staged files are "tracked" for ls-files, so no commit (and no git identity) is needed
cd "$w" && git init -q .
mkdir -p docs/adr docs/owner
printf 'docs/*\n!docs/adr/\n' > .gitignore
echo x > docs/adr/README-adr.md
git add .gitignore docs/adr
ok "S1 a docs/ folder tracked on purpose (re-included) does not alarm" "[ -z \"\$(leaked_in)\" ]"

echo x > docs/owner/x.md; git add -f docs/owner/x.md
ok "S2 a force-added ignored docs/ file alarms" "[ \"\$(leaked_in)\" = docs/owner/x.md ]"

git rm -qf --cached docs/owner/x.md; mkdir sub; echo x > CLAUDE.md; echo x > sub/CLAUDE-extra.md
git add -f CLAUDE.md sub/CLAUDE-extra.md
ok "S3 tracked CLAUDE*.md files alarm, root or nested" "[ \"\$(leaked_in | sort | tr '\n' ' ')\" = 'CLAUDE.md sub/CLAUDE-extra.md ' ]"

# no rule covers docs/ (or only a narrow one, docs/owner/): fail closed, every tracked docs/ file alarms
printf 'docs/owner/\n' > .gitignore; git rm -qf --cached CLAUDE.md sub/CLAUDE-extra.md
ok "S4 no docs/ rule: a tracked docs/ file alarms" "[ \"\$(leaked_in)\" = docs/adr/README-adr.md ]"
: > .gitignore
ok "S5 an empty .gitignore: a tracked docs/ file alarms" "[ \"\$(leaked_in)\" = docs/adr/README-adr.md ]"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
