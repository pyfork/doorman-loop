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
- [BENCHMARK.md](BENCHMARK.md) lists the changes the guards accept, reject and
  escalate: locked tests and plans, guard edits, the risk map, renames, the
  review loop, the agent hook and known limits. Run it with
  `npx github:pyfork/doorman-loop bench`, or `bash guards/tests/bench-test.sh`
  in a clone.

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

## Use one guard, or all of them

Most guards lean on each other, and `verify-install.sh` expects the full
install (it prints PROBLEM for whatever you left out). This is what each
one does alone. **On GitHub** means the setting or check blocks the merge
and nobody on the agent's machine can skip it. **Warning** means it runs
on a machine you don't control from GitHub and can be skipped
([SECURITY.md](SECURITY.md)).

| Guard | Needs | Stops, alone | Does not stop, alone |
|---|---|---|---|
| Ruleset on `main` with `CODEOWNERS` and the risk map | GitHub settings only: the ruleset (no deletion, no force push, pull request with code-owner review, stale approvals dismissed), the owner's login, one `CODEOWNERS` line per map line | On GitHub: a push straight to `main`; a PR on a mapped path merging without the owner's approval (with no map, every PR waits) | A change in an unmapped path: it merges with no review and no check. The owner's bypass |
| `main-tripwire` | Nothing | Nothing. After a push to `main` that came from no merged PR, it opens a `guard-breach` issue | The push itself: it tells you afterwards |
| `daily-sweep`, `scan-locks.py` | Variables `GUARD_OWNER_LOGIN` and `REVIEWER_APP_ID`, and `expected-protection.json`. Runs without the app, but reports the missing `reviewer` environment and unsigned PRs every day | Nothing. A daily issue on rule drift, direct pushes, and vulnerabilities published after a lock merged | Any merge: it reads after the fact |
| `test-lock` (with `pr-lane.sh`) | The reviewer app; the `reviewer` environment with the app's key; a ruleset that requires the check from the app; plans with locked checks | On GitHub: a PR that changes or deletes a locked check; a new file named like `auth` outside the map | Anything not locked. A PR's code is never run or reviewed |
| `slice-review` (with `review-rounds.sh`, `runtime-check.sh`, `text-only.sh`) | All of `test-lock`'s needs, plus the Claude token, `runtime.txt`, the test command, and the private reviewer-rules repository | On GitHub: a PR whose locked checks fail on the production runtime, or that the reviewer fails on a rule; two fix rounds, then the owner | A weakened locked test: that is `test-lock`'s job |
| `owner-review`, `owner-approval` | The reviewer app, and the two checks above. They can't run alone | Nothing. On the owner's approval they turn the two checks green, for a plan PR, a PR of owner-owned files, or one the loop sent to the owner | Alone, only plan and owner-owned PRs get the two checks; every other PR never gets them and can't merge |
| `pre-push` hook | A copy in `.git/hooks/` on each clone, and `.git/info/private-strings` (without it every push is refused) | Warning: a push with `docs/` or `CLAUDE*.md` files, or a private string, in a commit, a file name or the branch name | `git push --no-verify`, or a clone without the hook. It never looks at `main`: that is the ruleset's job |
| `block-merge.sh` with `.claude/settings.json` | Claude Code in the project | Warning: in Claude Code's Bash tool, a `git push` naming `main`, `git merge`, `gh pr merge` without `--auto` or with `--admin`, and shell writes to the hook and its settings | Another agent, a human, Claude Code's own file-edit tools (the hook matches Bash only), or a command shape its patterns miss |
| `agent-identity.sh` (device hook) | Once per device in `~/.claude/settings.json`, and `~/.claude/agent-identity` (missing or empty, it refuses every commit) | Warning: an agent commit under any other identity | The same commit made anywhere else. Nothing on GitHub checks it |
| `screens` (optional) | `acceptance/screens/pages.txt` and Playwright | A red job when a stand-in page differs from its baseline | A merge: it isn't a required check, and it runs the PR's own copy of the workflow, so a PR can edit it |

The smallest set that gives a real guarantee without the reviewer app is
the first row: the ruleset, `CODEOWNERS` and the risk map. GitHub then
blocks a direct push and holds every mapped path for the owner. It leaves
open every unmapped path, locked tests, and any review of the code. Add
`main-tripwire` to be told if someone bypasses it. Don't require
`slice-review` or `test-lock` in that ruleset without the app: only the
app can post them, so no PR would merge.

The risk-map tags `DATA`, `ACCESS` and `SHARED` are labels for the owner.
The guards check that a line starts with one of the three and treat them
alike.

## Remove it

`npx github:pyfork/doorman-loop uninstall`, run in a clone, prints this list
for that checkout: the exact files the install copied, and the commands below
with your `owner/name` filled in. It writes nothing. `uninstall --apply` adds
one thing, `git rm` on those files (no commit, push or PR, and no edit of
`CODEOWNERS` or `settings.json`). It never calls `gh` or changes GitHub: the
settings steps stay commands for the owner to run. Run by Claude Code, it
leaves `.claude/hooks/block-merge.sh` for the owner, as step 2 says.

This undoes the six install steps, in an order that keeps `main` mergeable
at every point. Nothing recorded your settings from before the install, so
the list returns the repository to having no guards, not to its earlier
state. The guard files sit on protected paths, so removing them is a pull
request the owner merges. Delete the workflows before relaxing the ruleset
and `main` is stuck: `slice-review` and `test-lock` are required, and with
the workflows gone nothing posts them. So the ruleset goes first.

1. Owner: in the ruleset on `main`, remove the required checks
   `slice-review` and `test-lock` and keep the pull-request rule. Settings,
   Rules, Rulesets. Rulesets are changed by a repository admin, so the agent
   login can't. To see the ruleset's id and name:
   ```bash
   gh ruleset list -R <owner>/<name>
   ```
2. The agent opens a PR that deletes only what the install copied. Your
   own workflows and scripts stay. `uninstall` lists them: every file of the
   same name in the template folders `.github/workflows` and `.github/scripts`
   (so a file of that name you had before is removed too: restore it from
   history), `.claude/hooks/block-merge.sh`, and the guard files in
   `.github/guard-data/`: `risk-map.txt`, `runtime.txt`,
   `expected-protection.json`, `locks/` and `retro-log.md`. Keep
   `project-rules.md` and your own `plans/` and `acceptance/`. In
   `.github/CODEOWNERS`, remove the lines the install added: `* @<owner>`,
   or the map's lines plus `/.github/guard-data/locks/` and
   `/.github/guard-data/retro-log.md`. Delete the file if nothing of yours
   is left. In `.claude/settings.json`, remove the `block-merge.sh` hook
   and the `gh pr merge * --auto --squash` permission; delete the file if
   nothing of yours is left. The hook refuses the agent's own `rm` of its
   hook and settings, so the owner removes those. The owner approves and
   merges.
3. Owner: on every clone, `rm .git/hooks/pre-push` (and
   `.git/info/private-strings`, if you made it for this). On each device
   with the device hook, delete its entry in `~/.claude/settings.json` and
   the file `~/.claude/agent-identity`.
4. Owner: delete the ruleset. Settings, Rules, Rulesets. `main` now has no
   protection.
5. Owner, if you changed them for this: turn auto-merge off and the other
   merge methods back on, and restore the squash message (the message flag
   works only with `--enable-squash-merge`):
   ```bash
   gh repo edit <owner>/<name> --enable-auto-merge=false
   gh repo edit <owner>/<name> --enable-merge-commit --enable-rebase-merge
   gh repo edit <owner>/<name> --enable-squash-merge --squash-merge-commit-message default
   ```
   Also the Actions policy for `pull_request_target`: Settings, Actions,
   Policies.
6. Owner: empty the `reviewer` environment, then delete it (Settings,
   Environments):
   ```bash
   gh secret delete REVIEWER_APP_PRIVATE_KEY --env reviewer -R <owner>/<name>
   gh secret delete CLAUDE_CODE_OAUTH_TOKEN --env reviewer -R <owner>/<name>
   gh variable delete REVIEWER_APP_CLIENT_ID --env reviewer -R <owner>/<name>
   ```
7. Owner: delete the repository variables (and any `SCREENS_*` you set):
   ```bash
   gh variable delete GUARD_OWNER_LOGIN -R <owner>/<name>
   gh variable delete GUARD_AGENT_LOGIN -R <owner>/<name>
   gh variable delete REVIEWER_APP_ID -R <owner>/<name>
   gh variable delete GUARD_TEST_COMMAND -R <owner>/<name>
   gh variable delete GUARD_KIT_OWNER -R <owner>/<name>
   gh variable delete GUARD_KIT_REPO -R <owner>/<name>
   ```
8. Owner: delete the reviewer GitHub App, after uninstalling it from the
   repository and the reviewer-rules repository. Settings, Developer
   settings, GitHub Apps.
9. Owner: delete the private reviewer-rules repository, or keep it for
   its rules. Deleting it (`gh repo delete`, with its own owner and name)
   can't be undone and needs the `delete_repo` scope.
10. Owner, optional: the labels `needs-owner`, `guard-breach`,
    `daily-sweep` and `waiting-on-owner` stay behind, with their issues:
    ```bash
    gh label delete needs-owner --yes -R <owner>/<name>
    gh label delete guard-breach --yes -R <owner>/<name>
    gh label delete daily-sweep --yes -R <owner>/<name>
    gh label delete waiting-on-owner --yes -R <owner>/<name>
    ```

Check it with `npx github:pyfork/doorman-loop audit`: it should now report the
guards as missing.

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
