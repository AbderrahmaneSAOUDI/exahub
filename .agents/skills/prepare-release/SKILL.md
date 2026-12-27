---
name: prepare-release
description: Prepare an authorized release artifact for the target platform.
---

Read [versioning](../../rules/versioning.md) and the release checklist.
Run required tests, use the documented build tool and inspect the actual
artifact metadata. Verify signing when applicable without exposing credentials.
Report artifact path, remaining checks and publication status. Obtain separate
authorization for distribution if needed.

For an Android APK, compare its manifest version name and code with the
intended build metadata using available Android SDK tools. Record device checks
that have not been performed separately from build verification.
