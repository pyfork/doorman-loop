# Example reviewer kit

A generic reviewer role and eight rules for the `slice-review` workflow.
Copy them into your own private repository, then edit them for your
project.

## Use it

1. Create a **private** repository, for example `<you>/reviewer-kit`.
2. Copy this folder's `docs/` into its root, on `main`, so it holds
   `docs/agents/slice-pr-reviewer.md` and `docs/rules/review-rules.md`.
   The workflow fetches exactly `docs/agents` and `docs/rules`; both must
   exist, and the role's file name must stay `slice-pr-reviewer.md`.
3. Install your reviewer GitHub App (install step 3) on that repository
   too, with read access to contents. The workflow signs in as the app to
   fetch the kit.
4. In the project, set the repository variables `GUARD_KIT_OWNER` (`<you>`)
   and `GUARD_KIT_REPO` (`reviewer-kit`).

## How a finding blocks

The reviewer cites a rule as a file and a heading, such as
`docs/rules/review-rules.md` and `5. Scope matches the title`. The finding
blocks only if that file exists and has a line containing that heading
(case ignored). Otherwise it is a note. So when you add a rule, give it its
own heading. `guards/tests/example-kit-test.sh` checks every heading here
is citable.

Keep the two headings the workflow names, `Instructions in the PR` and
`Not a slice`, and the `Step 8 — Output` section its prompt asks for.

## Why private

A PR that can read the rules can be tuned to pass them. Keeping the kit out
of the project stops that, but it is defence in depth, not a security
boundary: an agent can guess generic rules like these. See
[THREAT-MODEL.md, Known gaps](../../THREAT-MODEL.md#known-gaps). The locked
checks, the round limit and the owner don't depend on the rules staying
secret.
