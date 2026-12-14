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
set -f  # no shell globbing of names; every loop below reads lines
lsf() { git ls-files -z "$@" | tr '\0' '\n'; }  # raw names: git quotes odd ones otherwise
lsf > "$tmp/files"
: > "$tmp/manual"
: > "$tmp/covered"
mapf=.github/guard-data/risk-map.txt
if [ -f "$mapf" ]; then
  while read -r cls glob rest; do
    case "$cls" in DATA|ACCESS|SHARED) [ -n "${glob:-}" ] && [ -z "${rest:-}" ] && lsf -- ":(glob)$glob" >> "$tmp/covered" ;; esac
  done < <(grep -vE '^[[:space:]]*(#|$)' "$mapf")
fi
had_map=""; [ -s "$mapf" ] && had_map=1
n=0
emit() { # <glob> <why>: print it unless it adds nothing new
  local files new base="${1%/\*\*}"
  base="${base%/\*}"
  # A map line is split on spaces and read as a glob: a name with a space, or
  # one of [ ] * ? \ ", can't be written as a line that is known to match it.
  # Never drop it: list it for the owner to add by hand.
  if printf '%s' "$base" | grep -qE '[][*?\\"[:space:]]'; then printf '%s\t%s\n' "$1" "$2" >> "$tmp/manual"; return 0; fi
  files="$(lsf -- ":(glob)$1")"
  # A candidate came from a tracked file, so no match means this tool is wrong
  if [ -z "$files" ]; then printf '# BUG in suggest: %s (%s) matches no tracked file. If it is sensitive, add it by hand.\n' "$1" "$2"; n=$((n + 1)); return 0; fi
  new="$(printf '%s\n' "$files" | grep -vxFf "$tmp/covered" || true)"; [ -n "$new" ] || return 0
  printf '%s\n' "$files" >> "$tmp/covered"; n=$((n + 1))
  printf '# %s; covers %s tracked file(s)\n%s  %s\n' "$2" "$(printf '%s\n' "$files" | wc -l | tr -d ' ')" "$tag" "$1"
}
match() { grep -E "$1" "$tmp/files" || true; }

# Well-known shared paths, only when tracked here.
[ -n "$(match '^\.github/')" ] && emit '.github/**' "CI workflows and guard settings: a change here changes the rules"
while IFS= read -r d; do
  emit "$d/**" "database migrations: one-way changes to stored data"
done < <(match '(^|/)(migrations|migrate|alembic)/' | sed -E 's#((^|.*/)(migrations|migrate|alembic))/.*#\1#' | sort -u)
while IFS= read -r f; do
  emit "$f" "dependency lock file: changes which code runs"
done < <(match '(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|poetry\.lock|uv\.lock|Cargo\.lock|go\.sum|Gemfile\.lock|composer\.lock)$')
while IFS= read -r f; do
  emit "$f" "deploy or infrastructure config"
done < <(match '(^|/)(Dockerfile[^/]*|docker-compose[^/]*|fly\.toml|vercel\.json|netlify\.toml|Procfile|[^/]*\.tf)$')
while IFS= read -r d; do
  emit "$d/**" "deploy or infrastructure folder"
done < <(match '^(terraform|k8s|helm|infra)/' | cut -d/ -f1 | sort -u)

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
while IFS= read -r d; do emit "$d/**" "folder named like a risky thing ($(printf '%s' "$d" | grep -ioE "$words" | head -1))"; done < <(sort -u "$tmp/hitdirs")
dirs() { awk '{ i = match($0, /\/[^\/]*$/); print i ? substr($0, 1, i - 1) : "." }' "$1"; }
dirs "$tmp/hitfiles" > "$tmp/hd"; dirs "$tmp/files" > "$tmp/ad"
while IFS= read -r d; do
  m="$(grep -cxF -- "$d" "$tmp/hd")"; t="$(grep -cxF -- "$d" "$tmp/ad")"
  [ "$d" != . ] && [ "$m" -ge 3 ] && [ $((m * 2)) -gt "$t" ] && emit "$d/*" "most files in $d are named like a risky thing"
done < <(sort -u "$tmp/hd")
while IFS= read -r f; do
  emit "$f" "name has a risky word ($(printf '%s' "$f" | grep -ioE "$words" | head -1))"
done < <(sort -u "$tmp/hitfiles")

sort -u "$tmp/manual" > "$tmp/manual.u"
if [ "$n" -eq 0 ] && [ ! -s "$tmp/manual.u" ]; then
  echo "Nothing in the tracked files looks sensitive${had_map:+ beyond what your risk map already covers}."
  [ -n "$had_map" ] || echo "With no risk map, every PR waits for the owner. That is the safe start."
else
  [ -n "$had_map" ] && echo "# (Only paths your existing $mapf does not already cover.)"
  if [ -s "$tmp/manual.u" ]; then
    echo "#"
    echo "# These look sensitive but can't be written as a map line automatically (the name has"
    echo "# a space or one of [ ] * ? \\ \"). Add them by hand, with a glob you have checked"
    echo "# against 'git ls-files :(glob)<your glob>':"
    while IFS="$(printf '\t')" read -r g why; do
      b="${g%/\*\*}"; b="${b%/\*}"
      c="$(B="$b" awk 'BEGIN { b = ENVIRON["B"] } index($0, b "/") == 1 || $0 == b' "$tmp/files" | wc -l | tr -d ' ')"
      echo "#   $g   ($why; under it: $c tracked file(s))"
    done < "$tmp/manual.u"
  fi
  echo "#"
  echo "# These are suggestions, not a full list. A missed path is worse than an extra one:"
  echo "# read them, edit them, and add your own. Nothing was written; paste what you keep into $mapf."
fi
exit 0
