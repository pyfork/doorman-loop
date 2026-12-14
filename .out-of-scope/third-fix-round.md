# A third fix round

**What:** let the agent try a third (or Nth) fix after review, or make the
number of rounds a setting.

**Why not:** the bound is the point. Two rounds, a judge on what's left,
then the owner (`review-rounds.sh`). A PR still failing after two fixes is
usually a wrong plan, not a near miss, and another round spends tokens on
the same mistake. A setting would also give a PR something to raise.

**Prior asks:** none yet.
