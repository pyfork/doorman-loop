#!/usr/bin/env bash
# Builder-Sonnet5.5-agent, 2026-12-14
# `doorman-loop suggest`: print risk-map lines for tracked paths that look
# sensitive. Prints only; it never writes a map (a tool that wrote the map
# would let an agent loosen its own gate). Needs bash and git; no network.
set -uo pipefail
pkg="$(cd -P "$(dirname "$0")/.." && pwd)"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "suggest: not a git checkout (run it inside a clone)" >&2; exit 2; }
cd "$root" || exit 2
# One word list: the one test-lock.sh uses for "a new file named like auth or ledger".
words="$(sed -n "s/^risky_words='\(.*\)'\$/\1/p" "$pkg/guards/templates/.github/scripts/test-lock.sh")"
[ -n "$words" ] || { echo "suggest: cannot read risky_words from test-lock.sh" >&2; exit 2; }
# The repo does not say how DATA, ACCESS and SHARED differ (every tag makes a
# path risky the same way), so every suggestion is SHARED, as the seed map's is.
tag=SHARED
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
git ls-files > "$tmp/all"
# Paths a map line cannot hold (whitespace) are left out and counted.
grep -E '[[:space:]]' "$tmp/all" > "$tmp/odd" || true
grep -vE '[[:space:]]' "$tmp/all" > "$tmp/files" || true
: > "$tmp/covered"
mapf=.github/guard-data/risk-map.txt
if [ -f "$mapf" ]; then
  while read -r cls glob rest; do
    case "$cls" in DATA|ACCESS|SHARED) [ -n "${glob:-}" ] && [ -z "${rest:-}" ] && git ls-files -- ":(glob)$glob" >> "$tmp/covered" ;; esac
  done < <(grep -vE '^[[:space:]]*(#|$)' "$mapf")
fi
had_map=""; [ -s "$mapf" ] && had_map=1
n=0
emit() { # <glob> <why>: print it unless it adds nothing new
  local files new
  files="$(git ls-files -- ":(glob)$1" | grep -vE '[[:space:]]')"; [ -n "$files" ] || return 0
  new="$(printf '%s\n' "$files" | grep -vxFf "$tmp/covered" || true)"; [ -n "$new" ] || return 0
  printf '%s\n' "$files" >> "$tmp/covered"; n=$((n + 1))
  printf '# %s; covers %s tracked file(s)\n%s  %s\n' "$2" "$(printf '%s\n' "$files" | wc -l | tr -d ' ')" "$tag" "$1"
}
match() { grep -E "$1" "$tmp/files" || true; }

# Well-known shared paths, only when tracked here.
emit '.github/**' "CI workflows and guard settings: a change here changes the rules"
for d in $(match '(^|/)(migrations|migrate|alembic)/' | sed -E 's#((^|.*/)(migrations|migrate|alembic))/.*#\1#' | sort -u); do
  emit "$d/**" "database migrations: one-way changes to stored data"
done
for f in $(match '(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|poetry\.lock|uv\.lock|Cargo\.lock|go\.sum|Gemfile\.lock|composer\.lock)$'); do
  emit "$f" "dependency lock file: changes which code runs"
done
for f in $(match '(^|/)(Dockerfile[^/]*|docker-compose[^/]*|fly\.toml|vercel\.json|netlify\.toml|Procfile|[^/]*\.tf)$'); do
  emit "$f" "deploy or infrastructure config"
done
for d in $(match '^(terraform|k8s|helm|infra)/' | cut -d/ -f1 | sort -u); do
  emit "$d/**" "deploy or infrastructure folder"
done

# Paths whose name has a word the guards already treat as risky. A folder
# whose name has the word, or where over half the files directly in it do,
# becomes one folder glob; otherwise one line per file.
grep -iE "$words" "$tmp/files" > "$tmp/hits" || true
: > "$tmp/hitdirs"; : > "$tmp/hitfiles"
while IFS= read -r f; do
  d="$(dirname "$f")"; hit=""
  while [ "$d" != . ]; do printf '%s\n' "$d" | grep -qiE "(^|/)[^/]*($words)[^/]*$" && hit="$d"; d="$(dirname "$d")"; done
  if [ -n "$hit" ]; then printf '%s\n' "$hit" >> "$tmp/hitdirs"; else printf '%s\n' "$f" >> "$tmp/hitfiles"; fi
done < "$tmp/hits"
for d in $(sort -u "$tmp/hitdirs"); do emit "$d/**" "folder named like a risky thing ($(printf '%s' "$d" | grep -ioE "$words" | head -1))"; done
dirs() { awk '{ i = match($0, /\/[^\/]*$/); print i ? substr($0, 1, i - 1) : "." }' "$1"; }
dirs "$tmp/hitfiles" > "$tmp/hd"; dirs "$tmp/files" > "$tmp/ad"
for d in $(sort -u "$tmp/hd"); do
  m="$(grep -cxF -- "$d" "$tmp/hd")"; t="$(grep -cxF -- "$d" "$tmp/ad")"
  [ "$d" != . ] && [ "$m" -ge 3 ] && [ $((m * 2)) -gt "$t" ] && emit "$d/*" "most files in $d are named like a risky thing"
done
while IFS= read -r f; do
  emit "$f" "name has a risky word ($(printf '%s' "$f" | grep -ioE "$words" | head -1))"
done < <(sort -u "$tmp/hitfiles")

if [ "$n" -eq 0 ]; then
  echo "Nothing in the tracked files looks sensitive${had_map:+ beyond what your risk map already covers}."
  [ -n "$had_map" ] || echo "With no risk map, every PR waits for the owner. That is the safe start."
else
  [ -n "$had_map" ] && echo "# (Only paths your existing $mapf does not already cover.)"
  echo "#"
  echo "# These are suggestions, not a full list. A missed path is worse than an extra one:"
  echo "# read them, edit them, and add your own. Nothing was written; paste what you keep into $mapf."
fi
[ -s "$tmp/odd" ] && echo "# $(wc -l < "$tmp/odd" | tr -d ' ') tracked path(s) with spaces were skipped: a map line cannot hold them."
exit 0
