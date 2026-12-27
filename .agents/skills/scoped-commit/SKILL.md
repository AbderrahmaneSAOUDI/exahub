---
name: scoped-commit
description: Commit or push a verified change when authorized.
---

Inspect status and staged and unstaged differences. Isolate intended hunks.
Stage explicit paths and review exactly what will be committed. Preserve other
staged work. Check whitespace, tests, version and message conventions. Verify
the commit tree and remaining changes. For authorized pushes compare the
upstream SHA. Never force push without explicit approval.

Check untracked files before adding them. If a file mixes unrelated work,
isolate only the intended changes. If using `git commit --only`, remember it
commits the working-tree contents of named paths; inspect those contents and
the remaining staged diff afterward. For history rewrites follow the
[Git workflow](../../rules/git-workflow.md).
