# Security

Please report a vulnerability privately, through this repository's
**Security → Report a vulnerability** form. Don't open a public issue.

A hole in a guard (a way to merge past it, forge a result, or reset the
review count) counts as a vulnerability.

The attacker in mind is the coding agent itself: wrong, overeager, or fed
hostile text. Each guard below links to the code or test that backs it.

Paths below `guards/templates/` are what a project installs.
`T` = `guards/templates/.github`.

## What it stops

| Threat | Guard | Where |
|---|---|---|
| Agent pushes to `main` | Agent hook refuses `git push` to `main`, `--all`, `--mirror`, or a bare push while `main` is checked out; the `main` ruleset blocks it on GitHub | [`block-merge.sh:19`](guards/templates/.claude/hooks/block-merge.sh#L19) |
| Agent merges | Hook refuses `git merge` and any `gh pr merge` that isn't `--auto` or that uses `--admin` | [`block-merge.sh:43`](guards/templates/.claude/hooks/block-merge.sh#L43), [`:53`](guards/templates/.claude/hooks/block-merge.sh#L53) |
| Agent edits its own hook | Hook refuses writes to `.claude/settings.json` and `block-merge.sh` | [`block-merge.sh:61`](guards/templates/.claude/hooks/block-merge.sh#L61) |
| Change lands on `main` without a PR | `main-tripwire` opens a `guard-breach` issue | [`main-tripwire.yml`](guards/templates/.github/workflows/main-tripwire.yml#L36) |
| Agent weakens or deletes a locked test | `test-lock` compares each locked check with its fingerprint on `main`; a change or deletion blocks the merge | [`test-lock.sh:11`](guards/templates/.github/scripts/test-lock.sh#L11), [`test-lock.yml`](guards/templates/.github/workflows/test-lock.yml) |
| PR rewrites its own checks or judge | Review workflows use `pull_request_target`, so they run as they are on `main`; PR files are data | [`slice-review.yml:1`](guards/templates/.github/workflows/slice-review.yml#L1), [`test-lock.yml:6`](guards/templates/.github/workflows/test-lock.yml#L6) |
| PR code steals secrets or tampers with results | `locked-checks` runs PR code only for the owner or agent login, as a `checker` user with no sudo, no secrets and no write access to the results; result lines come from exit codes | [`slice-review.yml:61`](guards/templates/.github/workflows/slice-review.yml#L61), [`:172`](guards/templates/.github/workflows/slice-review.yml#L172) |
| PR forges a passing check | `slice-review` and `test-lock` are posted by the reviewer GitHub App; the ruleset accepts them only from that app | [`slice-review.yml:830`](guards/templates/.github/workflows/slice-review.yml#L830), [`test-lock.yml:90`](guards/templates/.github/workflows/test-lock.yml#L90) |
| Endless fix loops, or a force push to reset the count | Round count is per PR, kept in the app's own reviews and sealed with an HMAC; a bad seal sends the PR to the owner | [`review-rounds.sh:12`](guards/templates/.github/scripts/review-rounds.sh#L12), tests A2, N2 in [`review-rounds-test.sh`](guards/tests/review-rounds-test.sh#L108) |
| Prompt injection in PR text | A reviewer FAIL that cites no rule still blocks and stays open until a later round clears it | tests F9, L7, L9 in [`review-rounds-test.sh`](guards/tests/review-rounds-test.sh#L74) |
| Risky paths merge unseen | `pr-lane.sh` and `CODEOWNERS` send risk-map paths to the owner; with no map, every PR waits | [`pr-lane.sh`](guards/templates/.github/scripts/pr-lane.sh), [`CODEOWNERS`](guards/templates/.github/CODEOWNERS) |
| Test-file PR skips the model review | Only `CHANGELOG.md` is a chore; any test file, new or added-to, gets the review | tests L1, L2, L17 to L20 in [`pr-lane-test.sh`](guards/tests/pr-lane-test.sh) |
| A rename hides a deleted or moved file from a guard | `pr-lane.sh` and `test-lock.sh` diff with `--no-renames`, so the old path is seen | tests T29 to T32 in [`test-lock-test.sh`](guards/tests/test-lock-test.sh) |
| Private files or strings go public | Local `pre-push` refuses kit files and private strings; `public-gate` checks every PR's files and text, and all of `main` after each merge | [`pre-push`](guards/hooks/pre-push#L5), [`public-gate.yml`](.github/workflows/public-gate.yml), [`public-gate.sh`](.github/scripts/public-gate.sh) |
| A moved action tag signs a fake PASS | Every `uses:` is pinned by commit hash | [`pin-lint.sh`](.github/scripts/pin-lint.sh) |
| Ruleset drift | `daily-sweep` diffs the live rules on `main` against the recorded copy | [`daily-sweep.sh:19`](guards/templates/.github/scripts/daily-sweep.sh#L19) |
| Vulnerabilities published after a lock merged | `scan-locks.py` re-checks every lock file against OSV each day; a failed scan never reads as clean | [`scan-locks.py`](guards/templates/.github/scripts/scan-locks.py) |

Local hooks (`pre-push`, `block-merge.sh`) are early warnings. They run on
the agent's machine and can be skipped. GitHub does the real blocking: the
ruleset, the required checks, and `CODEOWNERS`.
