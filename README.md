# doorman-loop

**Let AI write the code. Keep humans in control.**

A bounded delivery loop for AI agents: two fix rounds, then a judge, then the
owner. Risky changes go to the owner; routine ones merge themselves.

## Who did what

| Work | Who |
|---|---|
| Writing the code | AI agents |
| Identifying the business problems | me |
| Translating them into technical solutions | me |
| Delivering those solutions | me |
| Taking ownership of the outcomes | me |

Comments signed `<role>-<model>-agent` name the agent role that wrote them.

## The loop

Each change meets these guards in order. They run on GitHub (rulesets,
Actions, a GitHub App), and none of them trusts the PR it checks.

| Step | Guard | What it stops |
|---|---|---|
| Before work | `pre-push` hook, agent hook `block-merge.sh` | the agent pushing to `main`, merging, or editing its own guards |
| Plan | `test-lock`: a fingerprint of the acceptance tests (the locked checks), set when the plan merges and compared on every PR | weakening a test later: a change to a locked check blocks the merge |
| PR opened | `pr-lane.sh`, the risk map, `CODEOWNERS` | risky paths go to the owner; a new file named like `auth` or `ledger` outside the map fails |
| Checks | `locked-checks`: `main`'s copy of every locked check runs on the PR's code, as an unprivileged user, on the production runtime | a PR rewriting its own checks, forging results, or passing only on the wrong OS |
| Review | `slice-review`: an AI reviewer that runs from `main` and signs its verdict as a GitHub App | a PR rewriting its own judge |
| Fix rounds | `review-rounds.sh`: two fix rounds, a judge on what's left, then the owner; the round count is sealed with an HMAC in the app's own reviews | endless loops, and resetting the count with a force push |
| Merge | ruleset on `main`: the signed checks must be green; routine PRs auto-merge, risky ones need the owner's Approve | merging around the checks |
| After | `main-tripwire`, `daily-sweep`, `scan-locks.py` | a push that skipped a PR, ruleset drift, newly published vulnerabilities in pinned locks |

Every `uses:` in every workflow is pinned by commit hash (`pin-lint.sh`).

PR titles follow Conventional Commits, `type(scope): summary` with type one
of `feat fix refactor docs test ci chore` (`pr-title.sh`). `main` squash-merges
with the PR title as the commit title. Titles before #10 predate the rule.

The reviewer's role and rules are not in this repository. The workflows
fetch them on every run, so a PR can't read them and tune itself to pass.

## Used on

- [heavy-light](https://github.com/pyfork/heavy-light), a design system: the
  light install (`screens`, the risk map, `CODEOWNERS`, a ruleset on `main`).
- The full loop was built and proven on a private test repository: 177 PRs,
  including changes made to fail on purpose.

## Install

In a project on GitHub. Each step is one section of `verify-install.sh`.

Try the audit first. It changes nothing and installs nothing; it reads your
repository's settings and says what an agent could do unchecked. Run it in
a clone (needs bash, git, jq, python3, and `gh` for the GitHub settings):

```sh
npx github:pyfork/doorman-loop audit
```

```
PROBLEM  no .github/CODEOWNERS in this checkout
         Gap: an agent could merge changes to risky paths with no owner review
UNKNOWN  can't read the rules on main (can't tell: no gh login)
         Gap: an agent could change or merge to main without the checks
```

The risk map is the one file you write by hand. To get a start, run
`npx github:pyfork/doorman-loop suggest` in the clone. It reads the tracked
file names, prints map lines for paths that look sensitive, and writes
nothing (so an agent can't loosen its own gate with it):

```
# folder named like a risky thing (auth); covers 2 tracked file(s)
SHARED  app/auth/**
# database migrations: one-way changes to stored data; covers 1 tracked file(s)
SHARED  db/migrations/**
# These are suggestions, not a full list. A missed path is worse than an extra one:
```

Step 0, before the rest: start slow. Leave `risk-map.txt` out at first.
With no map, every PR waits for the owner, so nothing merges itself. Add
the map (step 2) once you have read enough PRs to trust the loop.

1. Copy `guards/templates/.github` and `guards/templates/.claude` into the
   project, and `guards/hooks/pre-push` to `.git/hooks/pre-push`. Fill the
   `<owner-login>` blank in `.github/CODEOWNERS`. `screens.yml` is optional
   (UI screenshots).
2. Add `.github/guard-data/runtime.txt`, the server's OS and language
   version (format in `runtime-check.sh`). Later (step 0), add `risk-map.txt`,
   one `<DATA|ACCESS|SHARED> <path glob>` per line. With no map, every PR
   waits for the owner.
3. Create a GitHub App for the reviewer, and a `reviewer` environment open
   to `main` only, with secrets `REVIEWER_APP_PRIVATE_KEY` and
   `CLAUDE_CODE_OAUTH_TOKEN` and variable `REVIEWER_APP_CLIENT_ID`.
4. Set the repository variables `GUARD_OWNER_LOGIN`, `GUARD_AGENT_LOGIN`,
   `REVIEWER_APP_ID`, `GUARD_TEST_COMMAND`, and `GUARD_KIT_OWNER` /
   `GUARD_KIT_REPO`: the private repository that holds your reviewer's role
   and rules. Start from [`examples/reviewer-kit/`](examples/reviewer-kit/README-reviewer-kit.md):
   copy it into a private repository and install the reviewer app there.
5. Settings: auto-merge on; squash only, with the PR title and description
   as the message. A ruleset on `main`: no deletion or force push; a pull
   request with 0 approvals, code-owner review and stale approvals
   dismissed; required checks `slice-review` and `test-lock` from the
   reviewer app, branches up to date. Save the live rules as
   `.github/guard-data/expected-protection.json`. A public repository also
   needs an Actions policy that allows `pull_request_target`.
6. As the agent login, run until it prints `All guard settings OK.`:
   `GH_REPO=<owner>/<name> bash .github/scripts/verify-install.sh`

Optional, once per device: `guards/templates/device/agent-identity.sh` as a
Claude Code hook, so agent commits carry the agent login.

## Run the tests

```sh
bash guards/tests/run-all.sh
```

Needs bash, git, jq, openssl and python3. No network.

## Layout

| Path | What |
|---|---|
| `guards/templates/` | the workflows, scripts and hooks a project installs |
| `guards/hooks/pre-push` | the local push guard |
| `guards/stacks/` | the new-dependency check |
| `guards/tests/` | unit tests for all of the above |
| `examples/reviewer-kit/` | a generic reviewer role and rules to copy into your private repository |

What the guards stop, and how to report a hole: [SECURITY.md](SECURITY.md).
What doorman-loop won't do, and why: [.out-of-scope/](.out-of-scope/README.md).

MIT licensed.
