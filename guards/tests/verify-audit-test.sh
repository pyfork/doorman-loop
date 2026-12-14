#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# Unit test for `verify-install.sh --audit` and bin/doorman-loop.sh. A stub
# `gh` plays "no login"; no network. Run from the repo root.
set -uo pipefail
root="$(pwd)"; script="$root/guards/templates/.github/scripts/verify-install.sh"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fails=0
check() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=1; sed 's/^/  | /' "$work/out" | head -20; fi; }

mkdir -p "$work/bin"
printf '#!/usr/bin/env bash\necho "To get started with GitHub CLI, please run:  gh auth login" >&2\nexit 4\n' > "$work/bin/gh"
chmod +x "$work/bin/gh"

# A1: no gh login, origin on GitHub, the guard files copied in: file checks
# run and may be OK; no GitHub setting may be OK; each says why it can't tell
r="$work/a1"; git init -q "$r"; git -C "$r" remote add origin https://github.com/o/r.git
cp -R guards/templates/.github "$r/.github"
( cd "$r" && PATH="$work/bin:$PATH" bash "$script" --audit > "$work/out" 2>&1; echo "exit $?" >> "$work/out" )
check "A1 no login: exit 0" 'grep -qx "exit 0" "$work/out"'
check "A1 no login: GitHub settings are UNKNOWN with the reason" '[ "$(grep -c "^UNKNOWN.*no gh login" "$work/out")" -ge 10 ]'
check "A1 no login: no OK line for a GitHub setting" '! grep -E "^OK .*(rule on main|bypass|environment|repository variable|secret|auto-merge|required check|pull_request_target|squash)" "$work/out"'
check "A1 no login: file checks still run" 'grep -q "^OK       in this checkout: .github/workflows/slice-review.yml" "$work/out"'
check "A1 summary and Install pointer" 'grep -q "^Audit: [0-9]* OK, [0-9]* PROBLEM, [0-9]* UNKNOWN" "$work/out" && grep -q "Install section" "$work/out"'

# A2: a repository with nothing installed and no origin: exit 0, lists gaps, writes nothing
r="$work/a2"; git init -q "$r"
( cd "$r" && PATH="$work/bin:$PATH" bash "$script" --audit > "$work/out" 2>&1; echo "exit $?" >> "$work/out"; find . -path ./.git -prune -o -type f -print > "$work/files" )
check "A2 bare repo: exit 0" 'grep -qx "exit 0" "$work/out"'
check "A2 bare repo: gaps listed with what they allow" 'grep -q "^PROBLEM  no .github/CODEOWNERS" "$work/out" && grep -q "Gap: an agent could" "$work/out"'
check "A2 bare repo: no OK for anything" '! grep -q "^OK" "$work/out"'
check "A2 bare repo: nothing written" '[ ! -s "$work/files" ]'

# A3: the npx-style entry, through a symlink
ln -s "$root/bin/doorman-loop.sh" "$work/shim"
( cd "$r" && PATH="$work/bin:$PATH" bash "$work/shim" audit > "$work/out" 2>&1 )
check "A3 entry script via symlink runs the audit" 'grep -q "^Audit: " "$work/out"'
bash "$root/bin/doorman-loop.sh" > "$work/out" 2>&1; rc=$?
check "A3 entry script without a command: usage, exit 2" '[ "$rc" -eq 2 ] && grep -q Usage "$work/out"'
check "A3 usage lists bench" 'grep -q "doorman-loop bench" "$work/out"'
# A4: `bench` runs the benchmark script of the package, with the arguments
mkdir -p "$work/pkg/bin" "$work/pkg/guards/tests"; cp "$root/bin/doorman-loop.sh" "$work/pkg/bin/"
printf '#!/usr/bin/env bash\necho "bench ran $*"\n' > "$work/pkg/guards/tests/bench-test.sh"
bash "$work/pkg/bin/doorman-loop.sh" bench --write > "$work/out" 2>&1
check "A4 bench runs guards/tests/bench-test.sh with its arguments" 'grep -qx "bench ran --write" "$work/out"'

[ "$fails" -eq 0 ] && echo "verify-audit-test: all passed" || echo "verify-audit-test: FAILED"
[ "$fails" -eq 0 ]
