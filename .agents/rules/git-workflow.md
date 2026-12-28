---
trigger: model_decision
description: Protect unrelated work during Git operations.
---

# Git Workflow

Check status, staged changes and intended paths. Preserve other edits and
avoid destructive operations. Each completed update has standing authorization
for a scoped commit and immediate push to its GitHub branch after running
the applicable checks. Use the
[scoped workflow](../skills/scoped-commit/SKILL.md) and follow local version
policy. Verify the resulting commit and, after a push, the remote tip.

Every commit subject starts with `MAJOR.MINOR.PATCH: description`, and that
version must match `pubspec.yaml`'s `MAJOR.MINOR.PATCH` in the same commit.
Advance the app version and commit subject together for every commit,
including documentation and checkpoint commits. For this project, `MAJOR` is
`0`, `MINOR` is elapsed calendar days since 2026-05-25 (day 1), and `PATCH` is
the cumulative commit number, starting at 1 and never resetting. Count days
using the commit's local calendar date, including dates with no commits. The
optional pubspec build suffix must equal that cumulative commit number, so the
manifest is written as `0.days.prompts+prompts`.

The current change follows commit `0.217.11` and uses `0.217.12+12` in
`pubspec.yaml` with subject prefix `0.217.12`. The next commit on this local
calendar date uses `0.217.13+13` and subject prefix `0.217.13`. On the next
local calendar date, increment the day component and continue incrementing
the cumulative commit number. Before committing, calculate the next version
once, update the manifest and subject together, and verify both values.
Retries and uncommitted edits do not consume a version.

When a history rewrite is explicitly authorized, inspect the target branch and
upstream first, preserve a local backup, and compare the original and rewritten
commit order and file trees. Preserve authorship, timestamps, descriptions and
message bodies unless the request changes them. Use an explicit
`--force-with-lease` for an authorized push and stop if the remote changed.
Report the rewritten range and old and new tips.
