---
name: verify-changes
description: Verify a change and report evidence for its actual scope.
---

Identify the test runner from manifests, CI or local instructions.
Run focused regression tests first, then relevant lint, type, build and
integration gates. Report skipped tests and unavailable environments. Keep
device checks distinct from simulations. Preserve personal data and network
connectivity. Avoid stopping personal apps without permission.

For affected Flutter screens, check directional layout, long labels and larger
text at a narrow viewport where relevant. For physical-device checks, record
the actual device and artifact; keep simulation and unperformed checks
separate. Never disable shared Wi-Fi or hotspot or enable airplane mode; use
app-scoped network simulation when available.
