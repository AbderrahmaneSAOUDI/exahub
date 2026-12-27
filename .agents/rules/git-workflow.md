---
trigger: model_decision
description: Protect unrelated work during Git operations.
---

# Git Workflow

Check status, staged changes and intended paths. Preserve other edits and
avoid destructive operations. Commit or push only as authorized. Use the
[scoped workflow](../skills/scoped-commit/SKILL.md) and follow local version
policy. Verify the resulting commit and, after a push, the remote tip.

Start every commit subject with `0.days.prompts: description`. Count `days`
as elapsed calendar days since the first commit date (2026-05-25), counting
that first date as day 1, including dates with no commits. Use the commit's
local calendar date. Count `prompts` as the cumulative number of commits,
starting at 1 and never resetting between days.
For example, the first two commits on the first active date are `0.1.1` and
`0.1.2`; the next date's first commit is `0.2.3`. This is a Git subject
convention and does not itself change the app version in `pubspec.yaml`.

When a history rewrite is explicitly authorized, inspect the target branch and
upstream first, preserve a local backup, and compare the original and rewritten
commit order and file trees. Preserve authorship, timestamps, descriptions and
message bodies unless the request changes them. Use an explicit
`--force-with-lease` for an authorized push and stop if the remote changed.
Report the rewritten range and old and new tips.
