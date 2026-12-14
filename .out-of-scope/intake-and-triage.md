# Intake and triage

**What:** have doorman-loop take in requests, rank them, split them into
tasks and hand them to agents: the front half of a software factory.

**Why not:** doorman-loop is the gate, and a gate is only worth trusting
if it is small enough to read. Its guards hold because none of them trusts
the PR they check. Intake and triage are a different job with a different
risk: they choose the work, they don't stop bad work. A tool that does both
does the gate worse. Use a factory for the front half (for example the
`software-factory` skill in
[mattpocock/skills](https://github.com/mattpocock/skills)) and put
doorman-loop behind it.

**Prior asks:** none yet.
