# Review rules (example)

Each section is one rule. A blocking finding cites this file and one
heading below, as written. Add, cut and reword to fit your project; keep
one rule per heading so a finding can name it.

## 1. Tests cover the change

New or changed behaviour has a test that would fail without the change. A
bug fix has a test that reproduces the bug. Tests that only assert the code
runs, or that mock the thing under test, don't count.

## 2. No weakened checks

The PR does not make a check easier to pass: no deleted or skipped tests,
no loosened assertions, no raised thresholds, no lint or type rules turned
off, no CI step removed or set to continue on error. If a check is wrong,
the fix is its own PR that says so in the title.

## 3. No secrets

No keys, tokens, passwords, private URLs or real personal data in code,
tests, fixtures, logs or the description. Secrets come from the
environment or the CI secret store.

## 4. Pinned dependencies

A new or bumped dependency is pinned to an exact version (and, for GitHub
Actions, to a full commit SHA), is needed by the change, and has a lockfile
update in the same PR. No dependency added for a few lines of code.

## 5. Scope matches the title

The title says what the PR does, in Conventional Commit form. Every change
in the diff serves that title. Drive-by fixes, renames and reformatting go
in their own PR.

## 6. Risky paths flagged

A PR that touches a path in the risk map, or auth, payments, data deletion,
database migrations or CI, says so in its description and says how it was
tested. A migration says how to undo it.

## 7. Description matches the code

What the description claims (files changed, behaviour, test results, size)
is true of the diff. A claim the diff doesn't support is a finding even if
the code is fine.

## 8. Id forms are in the glossary

A PR that introduces a new shape of id (a story id such as `a01`, a ticket
or slice id, any new prefix-plus-number form) adds a row for it to the `## IDs`
table in the project glossary (form, meaning, where defined, example). An
id shape with no row there is blocking. A form the glossary lists under "not
an id" is not an id. Reusing a listed form needs no new row.
