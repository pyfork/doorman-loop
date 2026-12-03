# Changelog

## Unreleased

### Docs: the README names the `test-lock` guard

The README's "Plan" row now names `test-lock`, the guard that keeps the
acceptance tests from being weakened. Before, the row described that guard
but never named it, while the "Checks" row named a different guard,
`locked-checks`. Readers took the two for one thing.

**In plain words.** Each project's acceptance tests are its answer key.
Two guards protect it:

| Guard | File | Everyday version |
|---|---|---|
| `test-lock` | `guards/templates/.github/workflows/test-lock.yml` | A tamper seal on the answer key. When the plan is approved, each test gets a fingerprint. If a later change edits a test, the fingerprint no longer matches and the change can't merge. |
| `locked-checks` | the `locked-checks` job in `guards/templates/.github/workflows/slice-review.yml` | The exam itself, marked with the official answer key: the approved tests run on the new code, so a change can't swap in an easier copy. |

**How serious.** Wording only. Both guards worked the whole time, and no
code changed.
