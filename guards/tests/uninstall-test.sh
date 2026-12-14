#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# Unit test for `doorman-loop uninstall`. No network; a failing `gh` stub is
# first on PATH, so any call to gh is recorded and fails the run. Run from the repo root.
set -uo pipefail
root="$(pwd)"; entry="$root/bin/doorman-loop.sh"; tpl="$root/guards/templates"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fails=0
check() { if ( eval "$2" ); then echo "PASS $1"; else echo "FAIL $1"; fails=1; sed 's/^/  | /' "$work/out" | head -40; fi; }
mkdir "$work/bin"; printf '#!/usr/bin/env bash\necho "gh was called: $*" >> "%s/gh-called"; exit 99\n' "$work" > "$work/bin/gh"; chmod +x "$work/bin/gh"
un() { ( cd "$1" && shift && env -u CLAUDECODE PATH="$work/bin:$PATH" bash "$entry" uninstall "$@" > "$work/out" 2>&1; echo "exit $?" >> "$work/out" ); }
snap() { ( cd "$1" && git status --porcelain; find . -path ./.git -prune -o -type f -exec cksum {} + | sort -k3 ) > "$2"; }
hookf=.claude/hooks/block-merge.sh; setf=.claude/settings.json

fx="$work/fx"; git init -q "$fx"; git -C "$fx" remote add origin https://github.com/acme/widgets.git
cp -R "$tpl/.github" "$tpl/.claude" "$fx/"
printf '* @acme-owner\n/src/pay/** @acme-owner\n/.github/guard-data/locks/\n/.github/guard-data/retro-log.md\n/team/ @acme-team\n' > "$fx/.github/CODEOWNERS"
mkdir -p "$fx/.github/guard-data/locks" "$fx/.github/guard-data/plans"
echo 'SHARED src/pay/**' > "$fx/.github/guard-data/risk-map.txt"
for f in runtime.txt expected-protection.json retro-log.md project-rules.md locks/a.lock plans/p.md; do echo x > "$fx/.github/guard-data/$f"; done
# the project's own files in the same folders, with glob characters and a space
for f in ".github/workflows/ci.yml" ".github/scripts/own.sh" ".github/scripts/b[1].sh" ".github/scripts/has space.sh" ".github/workflows/*.yml" ".claude/hooks/own-hook.sh"; do echo mine > "$fx/$f"; done
mkdir -p "$fx/.git/hooks"; cp "$root/guards/hooks/pre-push" "$fx/.git/hooks/pre-push"
( cd "$fx" && git add -A && git -c user.email=t@t -c user.name=t commit -qm init )
# a template-named file with other content
echo "# my own version" >> "$fx/.github/scripts/text-only.sh"; git -C "$fx" -c user.email=t@t -c user.name=t commit -qam own

expected="$work/expected"
( cd "$tpl" && find .github/workflows .github/scripts .claude/hooks -type f ) > "$expected"
for f in risk-map.txt runtime.txt expected-protection.json retro-log.md locks/a.lock; do echo ".github/guard-data/$f" >> "$expected"; done
sort -o "$expected" "$expected"

# U1: dry run writes nothing and lists exactly the copied files
snap "$fx" "$work/b"; un "$fx"; snap "$fx" "$work/a"
check "U1 exit 0, git status and every file unchanged" 'grep -qx "exit 0" "$work/out" && cmp -s "$work/a" "$work/b"'
sed -n '/^Tracked files/,/^Kept:/p' "$work/out" | grep -E '^  [^ ]' | sed 's/^  //; s/   <-.*//' | sort > "$work/listed"
check "U1 lists exactly the copied files" 'cmp -s "$work/listed" "$expected"'
check "U1 project files, folders and project-rules.md are not listed" '! grep -E "own.sh|b\[1\]|has space|ci.yml|\*\.yml|own-hook|project-rules|plans/p" "$work/listed"'
check "U1 says nothing was changed and how to stage" 'grep -q "^Nothing was changed. To stage the deletion of the $(wc -l < "$expected" | tr -d " ") files" "$work/out" && grep -q "uninstall --apply" "$work/out"'
check "U1 CODEOWNERS and settings lines shown, not the project's" 'grep -q "line 1: \* @acme-owner" "$work/out" && grep -q "line 2: /src/pay/\*\* @acme-owner" "$work/out" && grep -q "line 3: /.github/guard-data/locks/" "$work/out" && grep -q "line 4: /.github/guard-data/retro-log.md" "$work/out" && ! grep -q "acme-team" "$work/out" && grep -q "block-merge.sh" "$work/out" && grep -q "gh pr merge \* --auto --squash" "$work/out"'
check "U1 local hook listed, never removed" 'grep -q "rm -- .*hooks/pre-push" "$work/out" && [ -f "$fx/.git/hooks/pre-push" ]'

# U2: a template-named file with other content is flagged; the unchanged ones are not
check "U2 flagged, once" 'grep -A1 "^  .github/scripts/text-only.sh" "$work/out" | grep -q "differs from the template" && [ "$(grep -c "differs from the template" "$work/out")" = 1 ]'

# U3: the GitHub part is the README's commands for this repository, never run
check "U3 owner/name from origin, marked the owner's" 'grep -q "gh variable delete GUARD_OWNER_LOGIN -R acme/widgets" "$work/out" && grep -q "Repository: acme/widgets" "$work/out" && grep -q "for the owner" "$work/out" && ! grep -q "<owner>" "$work/out"'
check "U3 gh never called" '[ ! -e "$work/gh-called" ]'

# U4: one source. The command prints README "Remove it" for the GitHub part; this checks that
# every gh command and every file path there is in the output, and the reverse.
sec="$work/section"; awk '/^## Remove it/ { f = 1; next } /^## / { f = 0 } f' README.md > "$sec"
awk '/^ *```bash/ { f = 1; next } /^ *```/ { f = 0 } f' "$sec" | sed 's/^ *//; s#<owner>/<name>#acme/widgets#' | grep '^gh ' | sort > "$work/readme-gh"
grep '^ *gh ' "$work/out" | sed 's/^ *//' | sort > "$work/out-gh"
un "$fx"
grep '^ *gh ' "$work/out" | sed 's/^ *//' | sort > "$work/out-gh"
check "U4 gh commands: README and output identical" '[ -s "$work/readme-gh" ] && cmp -s "$work/readme-gh" "$work/out-gh"'
awk '/^2\. / { f = 1 } /^3\. / { f = 0 } f' "$sec" | grep -o '`[A-Za-z0-9._/@<>-]*`' | tr -d '`' | grep -E '\.(txt|json|md|sh|yml)$|/$' | sort -u > "$work/readme-paths"
check "U4 README step 2 names found" '[ "$(wc -l < "$work/readme-paths")" -ge 8 ]'
check "U4 every README step-2 path is in the plan" 'while read -r p; do grep -qF -- "$p" "$work/out" || { echo "missing from output: $p"; exit 1; }; done < "$work/readme-paths"'
check "U4 every guard-data name and the hook in the plan is in README step 2" 'for p in $(grep -o "guard-data/[A-Za-z0-9._/-]*" "$expected" | sed "s#guard-data/##; s#locks/.*#locks/#" | sort -u) block-merge.sh; do grep -qxF -- "$p" "$work/readme-paths" || { echo "missing from README: $p"; exit 1; }; done'

# U5: --apply stages exactly those deletions
snap "$fx" "$work/b"; un "$fx" --apply
check "U5 exit 0, says before and after, reminds about the required checks" 'grep -qx "exit 0" "$work/out" && grep -q "^About to run .git rm." "$work/out" && grep -q "^Done: staged the deletion" "$work/out" && grep -q "slice-review and test-lock" "$work/out"'
git -C "$fx" diff --cached --name-status > "$work/staged"
check "U5 staged = exactly the expected deletions, nothing else changed" '[ "$(grep -vc "^D	" "$work/staged")" = 0 ] && cut -f2 "$work/staged" | sort | cmp -s - "$expected" && [ -z "$(git -C "$fx" diff --name-only)" ] && [ -z "$(git -C "$fx" status --porcelain | grep -v "^D ")" ]'
check "U5 project files, CODEOWNERS, settings, hook and HEAD untouched" 'for f in .github/scripts/own.sh ".github/scripts/b[1].sh" ".github/scripts/has space.sh" ".github/workflows/*.yml" .github/workflows/ci.yml .github/guard-data/project-rules.md .github/guard-data/plans/p.md .claude/hooks/own-hook.sh; do [ -f "$fx/$f" ] || { echo "gone: $f"; exit 1; }; done; grep -q acme-team "$fx/.github/CODEOWNERS" && grep -q block-merge.sh "$fx/$setf" && [ -f "$fx/.git/hooks/pre-push" ] && [ "$(git -C "$fx" log --oneline | wc -l | tr -d " ")" = 2 ]'
check "U5 gh never called" '[ ! -e "$work/gh-called" ]'
un "$fx" --apply
check "U5 a second run has nothing to stage and exits 0" 'grep -qx "exit 0" "$work/out" && grep -q "^Nothing to stage" "$work/out"'

# U6: --apply refuses on a modified copied file, and changes nothing
git -C "$fx" reset -q --hard
echo more >> "$fx/.github/workflows/test-lock.yml"; git -C "$fx" status --porcelain > "$work/b"
un "$fx" --apply
git -C "$fx" status --porcelain > "$work/a"
check "U6 refuses, exit 1, names the file, stages nothing" 'grep -qx "exit 1" "$work/out" && grep -q "test-lock.yml" "$work/out" && grep -q "^Refusing" "$work/out" && cmp -s "$work/a" "$work/b"'
git -C "$fx" checkout -q -- .

# U7: inside Claude Code the hook file is left for the owner (block-merge.sh protects its own files)
( cd "$fx" && CLAUDECODE=1 PATH="$work/bin:$PATH" bash "$entry" uninstall --apply > "$work/out" 2>&1; echo "exit $?" >> "$work/out" )
check "U7 hook file stays, the rest is staged, the output says so" '[ -f "$fx/$hookf" ] && ! git -C "$fx" diff --cached --name-only | grep -q block-merge.sh && git -C "$fx" diff --cached --name-only | grep -q "workflows/test-lock.yml" && grep -q "^Left for the owner" "$work/out"'
git -C "$fx" reset -q --hard

# U8: nothing installed: says so, exit 0, in both modes
n="$work/plain"; git init -q "$n"; ( cd "$n" && echo x > a.txt && git add -A )
un "$n"
check "U8 dry run: says nothing found, exit 0" 'grep -qx "exit 0" "$work/out" && grep -q "^Nothing the install adds was found" "$work/out" && grep -q "there is nothing to stage" "$work/out"'
un "$n" --apply
check "U8 apply: nothing to stage, exit 0" 'grep -qx "exit 0" "$work/out" && grep -q "^Nothing to stage" "$work/out"'
check "U8 gh never called" '[ ! -e "$work/gh-called" ]'

# U9: bad args, and not a git checkout
un "$n" --nope; check "U9 unknown option: usage, exit 2" 'grep -qx "exit 2" "$work/out" && grep -q "Usage: doorman-loop uninstall" "$work/out"'
mkdir "$work/nogit"; ( cd "$work/nogit" && GIT_CEILING_DIRECTORIES="$work" bash "$entry" uninstall > "$work/out" 2>&1; echo "exit $?" >> "$work/out" )
check "U9 not a git checkout: exit 2" 'grep -qx "exit 2" "$work/out" && grep -q "not a git checkout" "$work/out"'
exit "$fails"
