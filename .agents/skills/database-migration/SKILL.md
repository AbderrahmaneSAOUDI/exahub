---
name: database-migration
description: Implement and verify a persistence schema upgrade.
---

Map old and new fields, defaults, invariants and supported upgrade paths.
Use transactions when supported and plan recovery. Test a disposable old
fixture, counts, IDs, relations, retry after interruption and reopen. Never
run on live data without authorization. Follow [data rules](../../rules/local-data.md).

Exercise each supported upgrade through the normal database opener. Where
supported, update data and schema version atomically. Check defaults and
relationships on a disposable copy, then reopen it and verify rollback and
retry after an interrupted upgrade. Document verified mappings and test paths.
