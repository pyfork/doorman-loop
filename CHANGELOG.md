# Changelog

## Unreleased

### Fix: the audit no longer says OK for a setting it could not read

`audit` reads the repository once before anything else. If that fails, every
GitHub line says UNKNOWN with the reason, instead of PROBLEM. A failed read
now marks the rest of its section UNKNOWN; before, a later good read cleared
it, so a half-read ruleset list could show the bypass check as OK. A missing
risk map reads OK: with no map, every PR waits for the owner.

### Feat: ten more benchmark cases

`BENCHMARK.md` gains cases for re-sealed lock lines, a locked data file, plans
changed together with code, a one-PR slice with a risky class, review findings
that cite a rule by a plain line or under two section names, and an edited
shared test helper. The README points to it.

### Feat: the benchmark covers the review loop, the agent hook and renames

`BENCHMARK.md` now has the review loop (canned reviewer and judge answers
through `review-rounds.sh`), the agent hook `block-merge.sh`, more known limits,
and renames. `npx github:pyfork/doorman-loop bench`
runs it.

### Feat: an adversarial benchmark

[BENCHMARK.md](BENCHMARK.md) lists changes with the outcome each should get
(accept, reject, escalate, or left to the model review), including the cases
doorman-loop is expected to miss. `guards/tests/bench-test.sh` runs the real
`test-lock.sh` and `pr-lane.sh` on fixture repos, models GitHub's ruleset and
`CODEOWNERS` in one function, and fails if the table in `BENCHMARK.md` or any
actual outcome differs from the expected one. No network, no secrets.

### Fix: test-file PRs get the model review

The chore lane (no model review, passes on a green test command) is now
`CHANGELOG.md` only. Before, PRs that only added lines to test files or added
new test files were also a chore, but added lines in a test file can switch
tests off or patch product code. Projects that installed the kit should
re-copy `pr-lane.sh` and `slice-review.yml`.

### Fix: a rename no longer hides the old file from a guard

`git diff --name-only` lists only the new path of a rename, so renaming a
test file to `CHANGELOG.md` read as a chore, and moving code into `plans/`
or to a risky-sounding name slipped past `test-lock.sh`. `pr-lane.sh` and
`test-lock.sh` now diff with `--no-renames`, and `daily-sweep.sh` lists a
renamed file's old path too. Projects that installed the kit should
re-copy `pr-lane.sh`, `test-lock.sh` and `daily-sweep.sh`.

## 0.2.0 (2026-12-14)

Tag: `v0.2.0`. Everything in this release came after doorman-loop's own
design (tag `v0.1.0`). It includes ideas borrowed from
[mattpocock/skills](https://github.com/mattpocock/skills), and the three
commands that make the guard easier to try and to leave: `audit`, `suggest`
and `uninstall`.

### Feat: `npx github:pyfork/doorman-loop uninstall`

A dry run that prints the removal plan for a checkout and writes nothing:
the tracked files the install copied (a template-named file with other
content is flagged), the `CODEOWNERS` lines and `settings.json` entries to
remove by hand, the local `pre-push` hook, and the README's GitHub settings
steps with `owner/name` filled in from `origin`. `uninstall --apply` adds
one thing: `git rm` on the listed files. It refuses on uncommitted changes
to them, and never commits, pushes, opens a PR, edits `CODEOWNERS` or
`settings.json`, touches `.git/hooks`, or calls `gh`. Run inside Claude Code
it leaves `block-merge.sh` for the owner. The owner's steps are printed
from README "Remove it" (now one command per line), so the two can't drift;
`uninstall-test.sh` checks the file names too. Removal still means no
guards, not the settings from before the install.

### Docs: use one guard, and remove it

README gains "Use one guard, or all of them": a table of what each guard
needs, what it stops alone, and what it leaves open, marking GitHub
blocking against local warnings that can be skipped; the smallest set that
holds without the reviewer app (ruleset, `CODEOWNERS`, risk map); and a
line that `DATA`, `ACCESS` and `SHARED` are labels the guards treat alike.
It also gains "Remove it": the install in reverse, in an order that keeps
`main` mergeable, with who does each step. No code changed.

### Feat: a read-only audit, `npx github:pyfork/doorman-loop audit`

`verify-install.sh --audit` runs the same checks on a repository that may
have nothing installed. Each line is OK, PROBLEM or UNKNOWN (no `gh` login,
no network, or a setting the login can't read), and says what the gap lets
an agent do. It writes nothing and exits 0. New root `package.json`
(private, no dependencies) and `bin/doorman-loop.sh` give the one command.
Normal mode prints what it did before. Header comments no longer cite
files this repository doesn't have. Tests: `verify-audit-test.sh`, and a
saved-output check in `verify-install-test.sh`.

### Feat: `npx github:pyfork/doorman-loop suggest`

Prints risk-map lines for tracked paths that look sensitive: names with a
word from `risky_words` in `test-lock.sh` (read from there, no second
copy), plus `.github/**`, migration folders, dependency lock files and
deploy or infrastructure config when they exist. Each line has a comment
saying why and how many files it covers. Paths an existing map covers are
left out. It prints only; it never writes the map. A sensitive path whose name has a space or one of `[ ] * ? \ "`
(for example a Next.js `app/[tenant]/auth/`) can't be written as a map line
known to match it, so it is listed by name in a comment block to add by
hand; a line that matches no tracked file prints a `BUG` comment. Every line is tagged
`SHARED`: the repository does not say how `DATA`, `ACCESS` and `SHARED`
differ (the guards treat them alike), so it does not guess. No guard
changed. Also: `verify-install.sh --audit` prints a `Gap:` line once for a
run of findings that share it. Normal output is unchanged. Test:
`suggest-test.sh`.

### Docs: what doorman-loop won't do, and a slow start

New folder `.out-of-scope/`, one file per refused idea: intake and triage,
and a third fix round. The README's install gains step 0 (start with no
risk map, so every PR waits for the owner). The PR template's Risk section
asks whether the change is a one-way or a two-way door.

## 0.1.0 (2026-12-14)

doorman-loop's own design. Tag: `v0.1.0`.

### Feat: the example reviewer fails a PR that adds an id form with no glossary row

New rule `8. Id forms are in the glossary` in the example kit, and a
matching line in the reviewer's Step 4. A new id shape (such as a story id
`a01`) needs a row in the glossary's `## IDs` table. The example README now
says eight rules. Test: `K8` in `guards/tests/example-kit-test.sh`.

### Fix: the daily sweep no longer alarms on docs a project tracks on purpose

`daily-sweep.sh` listed every tracked file under `docs/` as a leaked kit
file. Now the `docs/` part lists only tracked files that `.gitignore` says
to ignore (`git ls-files -ci --exclude-standard`), so a project that tracks
public `docs/` folders on purpose gets no false alarm. The `CLAUDE*.md`
part is unchanged. With no ignore rule covering `docs/` (probed with
`git check-ignore`), it lists every tracked `docs/` file, so the check
fails closed. New test: `guards/tests/daily-sweep-leak-test.sh`.

### Docs: what the guards stop moves into SECURITY.md

`THREAT-MODEL.md` is gone from the root. Its "What it stops" table, each
guard with the code or test behind it, now sits in `SECURITY.md`. The
pyfork tree keeps one public security page.

### Chore: the repository follows the pyfork tree

New: `.github/guard-data/risk-map.txt` (the owner merges PRs that touch
`.github/**`) and a PR template (Why, Verified, Risk, signature).
`.gitignore` now ignores `CLAUDE*.md`, as the pre-push guard expects of a
public repository. The example kit's README is now
`examples/reviewer-kit/README-reviewer-kit.md`: only the root README keeps
the bare name. Links to the old file need the new name.

### Docs: where the guards run

The README names the repositories that use these guards: heavy-light
(public, the light install) and the private test repository where the
full loop was proven.

### Docs: an example reviewer kit

`examples/reviewer-kit/` holds a generic reviewer role and seven rules
(tests cover the change, no weakened checks, no secrets, pinned
dependencies, scope matches the title, risky paths flagged, description
matches the code). Copy it into a private repository and point
`GUARD_KIT_OWNER` / `GUARD_KIT_REPO` at it. Before, doorman-loop could not
run as shipped: the reviewer had no role to read. A new test,
`example-kit-test.sh`, checks that every heading in the example is one a
finding can cite and block on.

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
