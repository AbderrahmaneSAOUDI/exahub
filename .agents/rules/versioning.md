---
trigger: model_decision
description: Apply the target project’s release and manifest conventions.
---

# Versioning

Find the authoritative manifest and release policy. Respect its format,
lockfiles and supported tooling. Update versions only when required. Verify
that packaged metadata agrees with the intended release. Avoid automatic
bumps on retries and never infer a version from another repository.

For this project, `pubspec.yaml` is the source of truth for the app version,
and its `MAJOR.MINOR.PATCH` must match the version prefix on the corresponding
Git commit subject. Advance both together for every commit, including
documentation and checkpoint commits. Keep the Android build suffix equal to
the cumulative commit number (`+prompts`) so `versionCode` also increases.
The aligned version for the current change is `0.217.12+12`, following the
existing `0.217.11` commit. The next commit on this local calendar date uses
`0.217.13+13`. On the next local calendar date, advance the date component
and keep incrementing the cumulative commit number. Do not bump the manifest
for retries or uncommitted edits.
