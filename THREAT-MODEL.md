# Threat model

What doorman-loop stops, what it trusts, and what it doesn't cover yet.
The attacker in mind is the coding agent itself: wrong, overeager, or fed
hostile text. Every claim links to the code or test that backs it.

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
| Private files or strings go public | Local `pre-push` refuses kit files and private strings; `public-gate` checks every PR's files and text, and all of `main` after each merge | [`pre-push`](guards/hooks/pre-push#L5), [`public-gate.yml`](.github/workflows/public-gate.yml), [`public-gate.sh`](.github/scripts/public-gate.sh) |
| A moved action tag signs a fake PASS | Every `uses:` is pinned by commit hash | [`pin-lint.sh`](.github/scripts/pin-lint.sh) |
| Ruleset drift | `daily-sweep` diffs the live rules on `main` against the recorded copy | [`daily-sweep.sh:19`](guards/templates/.github/scripts/daily-sweep.sh#L19) |
| Vulnerabilities published after a lock merged | `scan-locks.py` re-checks every lock file against OSV each day; a failed scan never reads as clean | [`scan-locks.py`](guards/templates/.github/scripts/scan-locks.py) |

Local hooks (`pre-push`, `block-merge.sh`) are early warnings. They run on
the agent's machine and can be skipped. GitHub does the real blocking: the
ruleset, the required checks, and `CODEOWNERS`.

## What it trusts

- **GitHub.** Rulesets, Actions, check runs and reviews behave as documented.
- **The reviewer App's private key.** It signs the checks and is also the
  HMAC key for the round count ([`slice-review.yml:478`](guards/templates/.github/workflows/slice-review.yml#L478)).
  It lives in the `reviewer` environment, open to `main` only. Whoever holds
  it can post a green check.
- **The owner account.** Its approval turns a plan or risky PR green
  ([`owner-approval.yml`](guards/templates/.github/workflows/owner-approval.yml)).
  The agent login can't approve its own PR.
- **The private rules repository.** The reviewer's role and rules are
  fetched from it on every run ([`slice-review.yml:388`](guards/templates/.github/workflows/slice-review.yml#L388)).
  Whoever can write there can change what the reviewer accepts.

## Known gaps

- **The two-round limit is hardcoded.** `$round >= 2` and `judged >= 2` in
  [`review-rounds.sh:133`](guards/templates/.github/scripts/review-rounds.sh#L133)
  and [`:140`](guards/templates/.github/scripts/review-rounds.sh#L140).
  Changing it means editing the script.
- **Private reviewer rules are defence in depth, not a security boundary.**
  Keeping them out of the repo stops a PR from tuning itself to them. It
  doesn't stop an agent that guesses them, and the guards above don't
  depend on them staying secret.
- **An AI reviewer can be wrong.** It can pass a bad change or fail a good
  one. The locked checks, the round limit and the owner are the backstops,
  not the reviewer.
- **Claude Code only, today.** The reviewer runs on `CLAUDE_CODE_OAUTH_TOKEN`
  ([`slice-review.yml:532`](guards/templates/.github/workflows/slice-review.yml#L532))
  and the agent hook lives in `.claude/`. Other agents get the GitHub-side
  guards but not the local hook.
- **A dismissed approval leaves its green check.** Noted in
  [`owner-approval.yml:14`](guards/templates/.github/workflows/owner-approval.yml#L14):
  auto-merge has usually merged by then, and a new push re-runs both checks.
- **PRs from anyone other than the owner or agent login don't run.** By
  design, `locked-checks` refuses them, and the review treats any error as
  a FAIL, so an outside contributor's PR can't get a green `slice-review`.

Found a way past any of this? See [SECURITY.md](SECURITY.md).
