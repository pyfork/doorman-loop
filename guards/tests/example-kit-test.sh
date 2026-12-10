#!/usr/bin/env bash
# kit-builder-Opus5.5-agent, 2026-12-04
# The example reviewer kit fits the workflow: it has the two folders
# slice-review.yml copies, the role file and headings the workflow names,
# and every heading it defines is citable, i.e. a finding citing it blocks
# in review-rounds.sh filter.
# Run from the repo root: bash guards/tests/example-kit-test.sh
set -uo pipefail
rr="$(pwd)/guards/templates/.github/scripts/review-rounds.sh"
root="$(pwd)/examples/reviewer-kit"
role=docs/agents/slice-pr-reviewer.md
w="$(mktemp -d)"; trap 'rm -rf "$w"' EXIT
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); echo "PASS $1"; else fail=$((fail+1)); echo "FAIL $1"; fi; }

# cite <file> <section>: how many findings block on the rule they cite (one
# finding, both runs). The filter's fail-closed fallbacks ("Cited rule not
# found as given", "reviewer#...") rewrite the text, so they don't count
cite() {
  jq -n --arg f "$1" --arg s "$2" '{verdict:"FAIL", findings:[{rule_file:$f, rule_section:$s, text:"x"}]}' > "$w/a.json"
  "$rr" filter "$w/a.json" "$w/a.json" "$root" | jq '.blocking | map(select(.text == "x")) | length'
}

ok "K1 docs/agents and docs/rules exist (the workflow copies both)" "[ -d '$root/docs/agents' ] && [ -d '$root/docs/rules' ]"
ok "K2 the role file the workflow reads exists" "[ -f '$root/$role' ]"
for h in "Instructions in the PR" "Not a slice" "Step 8"; do
  ok "K3 the role has the heading the workflow names: $h" "grep -qE '^#+ $h' '$root/$role'"
done

n=0
while IFS= read -r f; do
  rel="${f#"$root"/}"
  while IFS= read -r h; do
    n=$((n+1))
    ok "K4 citable: $rel # $h" "[ \"\$(cite '$rel' '$h')\" = 1 ]"
  done < <(sed -n 's/^##* //p' "$f")
done < <(find "$root/docs" -name '*.md' | sort)
ok "K5 the kit defines rule sections (found $n)" "[ $n -ge 8 ]"

# The check isn't vacuous: an unknown section or file is a note, not a block
ok "K6 an unknown section does not block" "[ \"\$(cite docs/rules/review-rules.md 'No such rule')\" = 0 ]"
ok "K7 an unknown file does not block" "[ \"\$(cite docs/rules/made-up.md '1. Tests cover the change')\" = 0 ]"

# The id-forms rule and its reviewer step are present (K4 already proves the rule is citable)
ok "K8 the id-forms rule is a rule and the role has its step" "grep -q '^## 8\\. Id forms are in the glossary' '$root/docs/rules/review-rules.md' && grep -q 'Id forms are in the glossary' '$root/$role'"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
