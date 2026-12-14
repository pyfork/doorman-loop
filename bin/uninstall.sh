#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# `doorman-loop uninstall [--apply]`: the removal plan for the checkout in the
# current directory. Default: print it, write nothing. --apply: stage the
# deletion of the copied files (git rm) and nothing else. It never calls gh or
# touches GitHub: a tool that switched guards off would be the one an agent
# misuses, so the GitHub half is the README's commands, printed for the owner.
# The owner's steps are read from README.md ("Remove it"), so the two can't drift.
usage() { echo "Usage: doorman-loop uninstall [--apply]   print the removal plan (writes nothing); --apply stages the deletion of the copied files, no commit" >&2; exit 2; }
apply=""; case "${1:-}" in "") ;; --apply) apply=1 ;; *) usage ;; esac; [ $# -le 1 ] || usage
pkg="$(cd -P "$(dirname "$0")/.." && pwd)"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "uninstall: not a git checkout (run it inside a clone)" >&2; exit 2; }
cd "$root" || exit 2
export GIT_LITERAL_PATHSPECS=1  # a name with [ ] * ? is a name, never a pattern
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
tpl="$pkg/guards/templates"; gd=.github/guard-data; hook=.claude/hooks/block-merge.sh
git ls-files -z | tr '\0' '\n' > "$tmp/tracked"
has() { grep -qxF -- "$1" "$tmp/tracked"; }
# candidates: "<path>" and, when a template has that name, "<path>\t<template file>"
{ ( cd "$tpl" && find .github/workflows .github/scripts .claude/hooks -type f | LC_ALL=C sort ) | while IFS= read -r f; do printf '%s\t%s\n' "$f" "$tpl/$f"; done
  for n in risk-map.txt runtime.txt expected-protection.json retro-log.md; do printf '%s/%s\t\n' "$gd" "$n"; done
  grep -F -- "$gd/locks/" "$tmp/tracked" | awk -v p="$gd/locks/" 'index($0, p) == 1 { printf "%s\t\n", $0 }'
} > "$tmp/cands"
files=(); owner_files=(); : > "$tmp/differs"
while IFS=$'\t' read -r f src; do
  has "$f" || continue
  [ -n "$src" ] && ! cmp -s "$f" "$src" && echo "$f" >> "$tmp/differs"
  if [ "$f" = "$hook" ] && [ -n "${CLAUDECODE:-}" ]; then owner_files+=("$f"); else files+=("$f"); fi
done < "$tmp/cands"
remote="$(git remote get-url origin 2>/dev/null || true)"
slug="$(printf '%s' "$remote" | sed -nE 's#^(https://|ssh://git@|git@)github\.com[:/]([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)$#\2#p' | sed -E 's#\.git$##')"
dirty() { [ "$#" -gt 0 ] && git status --porcelain -z --untracked-files=no -- "$@" | tr '\0' '\n'; }
mark() { grep -qxF -- "$1" "$tmp/differs" && echo "   <- differs from the template: your own file overwritten, or edited since the install. Check it; restore from history if it is yours."; }

if [ -n "$apply" ]; then
  [ "${#files[@]}" -gt 0 ] || { echo "Nothing to stage: no file the install copied is tracked here. Nothing was changed."; exit 0; }
  d="$(dirty "${files[@]}")"
  if [ -n "$d" ]; then printf 'Refusing: these files have uncommitted changes. Commit or restore them, then run --apply again. Nothing was changed.\n%s\n' "$d" >&2; exit 1; fi
  printf 'About to run `git rm` on these %s tracked files, and nothing else (no commit, no push, no PR, no edit of CODEOWNERS or settings.json, nothing under .git/hooks, nothing on GitHub):\n' "${#files[@]}"
  printf '  %s\n' "${files[@]}"
  git rm -q -- "${files[@]}" || { echo "git rm failed; run git status to see what is staged." >&2; exit 1; }
  printf '\nDone: staged the deletion of %s files in the working tree. Not committed.\n' "${#files[@]}"
  if [ "${#owner_files[@]}" -gt 0 ]; then printf 'Left for the owner (Claude Code is running this, and block-merge.sh makes its own files the owner'"'"'s to remove): %s\n' "${owner_files[*]}"; fi
  printf 'Next: remove the CODEOWNERS lines and settings.json entries listed by the dry run, commit on a branch, open the PR.\n'
  printf 'Before that PR merges, the owner must remove the required checks slice-review and test-lock from the ruleset on main (README "Remove it", step 1). With the workflows deleted nothing posts those checks, so while they are required the PR can never merge and main is stuck.\n'
  exit 0
fi

echo "doorman-loop uninstall: removal plan for $root (dry run: nothing is written)"
echo; echo "== In this repository =="
found=0
if [ "$(( ${#files[@]} + ${#owner_files[@]} ))" -gt 0 ]; then
  found=1; echo "Tracked files the install copied (--apply stages their deletion with git rm):"
  for f in ${files[@]+"${files[@]}"}; do printf '  %s\n' "$f"; mark "$f"; done
  for f in ${owner_files[@]+"${owner_files[@]}"}; do printf '  %s   <- Claude Code detected: --apply leaves this one for the owner (block-merge.sh protects its own files)\n' "$f"; mark "$f"; done
  d="$(dirty ${files[@]+"${files[@]}"})"; [ -z "$d" ] || printf 'Uncommitted changes in these (--apply would refuse until they are committed or restored):\n%s\n' "$d" | sed 's/^\([^U]\)/  \1/'
  echo "Kept: project-rules.md, plans/, acceptance/, and every file here of yours that is not listed."
fi
if [ -f .github/CODEOWNERS ]; then
  grep -vE '^[[:space:]]*(#|$)' "$gd/risk-map.txt" 2>/dev/null | while read -r _ g _; do printf '/%s\n' "$g"; done > "$tmp/globs"
  c="$(awk -v mf="$tmp/globs" -v gd="$gd" 'BEGIN { while ((getline g < mf) > 0) m[g] = 1; m["/" gd "/locks/"] = 1; m["/" gd "/retro-log.md"] = 1 }
    /^[[:space:]]*#/ { next } ($1 == "*" && $2 ~ /^@/) || ($1 in m) { printf "  line %d: %s\n", NR, $0 }' .github/CODEOWNERS)"
  [ -z "$c" ] || { found=1; printf 'Lines to remove by hand from .github/CODEOWNERS (the install'"'"'s; check each is not yours; delete the file if nothing of yours is left):\n%s\n' "$c"; }
fi
if [ -f .claude/settings.json ]; then
  s="$(grep -nF -e block-merge.sh -e 'gh pr merge * --auto --squash' .claude/settings.json | sed 's/^/  line /')"
  [ -z "$s" ] || { found=1; printf 'Entries to remove by hand from .claude/settings.json (the hook and the permission; delete the file if nothing of yours is left):\n%s\n' "$s"; }
fi
ph="$(git rev-parse --git-path hooks/pre-push)"
if [ -f "$ph" ]; then
  found=1; printf 'Local hook, per clone (--apply never touches .git/hooks; the owner runs it): rm -- %q\n' "$ph"
  cmp -s "$ph" "$pkg/guards/hooks/pre-push" || echo "   <- differs from guards/hooks/pre-push: it may be your own hook."
fi
[ "$found" = 1 ] || echo "Nothing the install adds was found in this checkout."

echo; echo "== On GitHub, for the owner (this command never runs these; each is the owner's to run) =="
if [ -n "$slug" ]; then echo "Repository: $slug (from the origin remote)"; else echo "No github.com origin remote found: replace <owner>/<name> by hand."; fi
echo "Order: step 1 first, then this repository's PR (README step 2) merges, then the rest."
awk '/^## Remove it/ { f = 1; next } /^## / { f = 0 } f' "$pkg/README.md" | awk '
  /^[0-9]+\. / { on = 1; skip = ($1 == "2.") } !on || skip { next } /^[[:space:]]*```/ { next } { sub(/[[:space:]]+$/, ""); print }' |
  cat -s | { if [ -n "$slug" ]; then sed "s#<owner>/<name>#$slug#g"; else cat; fi; }
echo
if [ "${#files[@]}" -gt 0 ]; then n="stage the deletion of the ${#files[@]} files above (git rm, nothing else): npx github:pyfork/doorman-loop uninstall --apply"; else n="there is nothing to stage"; fi
echo "Nothing was changed. To $n"
