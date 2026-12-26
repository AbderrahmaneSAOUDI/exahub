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
as distinct active commit dates in chronological history, starting at 1;
dates with no commits do not count. Count `prompts` as the cumulative number
of commits, starting at 1 and never resetting between active days. For a new
commit, use its local commit date to determine whether to increment `days`.
For example, the first two commits on the first active date are `0.1.1` and
`0.1.2`; the next date's first commit is `0.2.3`. This is a Git subject
convention and does not itself change the app version in `pubspec.yaml`.
