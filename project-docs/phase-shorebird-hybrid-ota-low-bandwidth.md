# Phase — Shorebird Hybrid OTA, Low-Bandwidth CI/CD & Production Readiness Report

**Date:** 2026-12-30  
**Repository:** `AbderrahmaneSAOUDI/exahub` (PUBLIC)  
**Branch:** `main` (QA patch history preserved on `ota-qa/0.220.48`)  
**QA Base Release Commit:** `d899fedac4dc5f70e342bab9912161ab7d9b6a18` (`0.220.48+48`, ID `1121629`, isolated `--dart-define=SHOREBIRD_TRACK=staging`)  
**Latest Verified Code Commit (Production Candidate Source):** `d7c0543a93a8612435cf2ab43fa290d18ca91fd1` (`0.220.52+52` → `versionCode=2052`, default `stable`, also published to QA `0.220.48+48` as `Patch 4`)  
**Executive Verdict:** **`READY WITH KNOWN LIMITATIONS`**

> Why `READY WITH KNOWN LIMITATIONS` (and NOT `READY FOR CONTROLLED PRODUCTION PROMOTION`):
> 1. Core hybrid OTA, cloud-first CI/CD (`0` local binary upload), real manual OTA (`Patch 1`), clean-install patch skip (`Patch 2`), real server-side rollback (`Patch 2 → Base release`), TCP reachability + orphan-isolate lock + `lastCheckedAt` fix (`Patch 4`), real PDF persistence + offline PDF opening across OTA (`Patch 3 → Patch 4`), `versionCode = 2000 + flutter.versionCode` downgrade protection, GitHub environment protection (`required_reviewers: AbderrahmaneSAOUDI`, `main`-only), and `68/68` tests are **verified**.
> 2. However, native `auto_update: true` on the public `stable` track, production-configured base release execution (`0.220.52+52`, awaiting owner approval on `arm64-v8a`-only vs adding `armeabi-v7a` and environment gate), interactive GitHub OAuth login inside Admin, slow-network/proxy mid-download interruption, and deliberate crashing-patch auto-recovery have **not** been executed on hardware.

---

## 1. Shorebird & Signing Configuration

| Field | Verified value |
| --- | --- |
| Shorebird App ID | `4b872693-d467-439a-8e17-0ca46a537883` (`ExaHub`, reused — no duplicate app) |
| Organization / Plan | `55794` / `free` (`0 of 5,000` patch installs reported by `shorebird usage`) |
| Service Account (CI) | `github-actions[bot]` (ID `68357`, role `developer`, key `11689` / `exahub-github-actions`) |
| Shorebird CLI / Flutter | `1.6.162` / `3.50.4` (`6ca4322a606c51d0dc77c709144e9cf9fa49b0fd`) |
| `shorebird_code_push` | `2.0.7` (confirmed latest on pub.dev) |
| QA Base release | `0.220.48+48` (ID `1121629`, `android: active`, `supports_assets: true`, `versionCode=48`, `arm64-v8a`) |
| Production candidate source | `d7c0543` (`0.220.52+52`, `versionCode = 2000 + flutter.versionCode = 2052`, default `stable`, zero QA defines/markers) |
| Signing cert SHA-256 | `1E:A0:90:49:3F:4D:8E:06:A7:7A:54:26:F2:8C:CF:BA:76:4B:8D:DA:09:E5:97:95:8C:7B:A2:2F:28:5D:16:12` (exact match with live `assetlinks.json`) |
| Patch 1 (`MANUAL-A`) | ID `990889`, `staging`, `74,092` B (`72.36 KiB`), `is_rolled_back: false`, commit `fe40f19` |
| Patch 2 (`AUTO-B`) | ID `990921`, `staging`, `74,035` B (`72.30 KiB`), `is_rolled_back: true`, commit `b6c2190` |
| Patch 3 (Clean candidate v1) | ID `991060`, `staging`, `164,709` B (`160.85 KiB`), `is_rolled_back: false`, commit `c0f9069` |
| Patch 4 (Hardened final) | `staging`, `275,263` B (`268.81 KiB`), `is_rolled_back: false`, commit `d7c0543` |
| Running patch on Redmi Note 8 Pro | **`Patch 4`** (`Pending patch`: none) |
| Stable track publication | **NONE** (`0` patches on `stable`) |

Historical releases untouched: `1.0.0+3` (`1111318`, `active`, `3.50.4`), `1.0.0+2` (`1111149`, `active`, `3.47.9`), `1.0.0+1` (`1110546`, `draft`, `3.47.9`).

---

## 2. Historical ABI & `versionCode` Audit

Inspected all historical APKs on disk under `build/app/outputs/flutter-apk/`:

| Artifact | `versionName` | `versionCode` | Packaged ABIs | Notes |
| --- | --- | ---: | --- | --- |
| `app-armeabi-v7a-release.apk` | `1.0.0` | `1001` | `armeabi-v7a` | Pre-`1017ac0` split build (Dec 26) |
| `app-x86_64-release.apk` | `1.0.0` | `4001` | `x86_64` | Pre-`1017ac0` emulator/split build (Dec 26) |
| `ExaHub.apk` | `0.220.33` | `33` | `arm64-v8a` | Single-ABI build |
| `app-arm64-v8a-release.apk` | `0.220.42` | **`2042`** | `arm64-v8a` | Flutter `--split-per-abi` offset `+2000` |
| `app-release.apk` (dry-run) | `0.220.43` | `43` | `arm64-v8a` | Below `2042` (downgrade risk!) |
| QA release (`52785288422`) | `0.220.48` | `48` | `arm64-v8a` | QA only; below `2042` |
| Production candidate (`d7c0543`) | `0.220.52` | **`2052`** | `arm64-v8a` | `2000 + flutter.versionCode` — upgrades `2042`, `2040`, `1001`, `48`, `33`, `18` cleanly |

- **Critical catch resolved:** `0.220.42` shipped with `versionCode=2042`, so `versionCode=48` would fail with `INSTALL_FAILED_VERSION_DOWNGRADE` on student devices holding `0.220.40/42`. Fixed in `android/app/build.gradle.kts` (`versionCode = 2000 + flutter.versionCode`). `MainActivity.kt` reads `info.longVersionCode`, so the Update Panel truthfully displays `2052`.
- **ABI policy note:** Since commit `1017ac0` (Dec 27), `android/app/build.gradle.kts` intentionally sets `excludes += setOf("lib/armeabi-v7a/**", "lib/x86_64/**")`. Only `1.0.0` pre-`1017ac0` included `armeabi-v7a`/`x86_64`. Keeping `arm64-v8a` avoids bloating APK/patch artifacts, and adding `android-arm` (`armeabi-v7a`) remains an explicit owner decision before building the production release.

---

## 3. Root-Cause Fixes Implemented (Phase 1 + Closure Pass)

1. **Offline false `upToDate` in `shorebird_code_push: 2.0.7` (`c0f9069`, upgraded in `d7c0543`):**
   - `shorebird_updater_io.dart` wraps `shorebird_check_for_downloadable_update()` in `Isolate.run` and returns `UpdateStatus.upToDate` even when Rust logs `UnknownHostException`.
   - Upgraded from DNS-only lookup to `probeShorebirdReachability()` (TCP connect to `api.shorebird.dev:443`, `6s` timeout, immediate `socket.destroy()`), classifying DNS/network errors as `UpdateFailureKind.offline` (`No internet connection.`) and refused/blocked port 443 as `UpdateFailureKind.serverUnreachable` (`Could not reach the update server. Try again.`).
   - Added `15s` reachability cache window + `skipReachabilityProbe: true` on downloads immediately following a successful check to avoid redundant probes.
   - **Honest SDK boundary:** TLS/HTTP/captive-portal errors occurring *after* TCP connect remain masked inside `shorebird_code_push: 2.0.7` (latest on pub.dev).

2. **Orphaned native isolates, stale late overwrites & `lastCheckedAt` corruption (`d7c0543`):**
   - Dart `.timeout()` does not cancel `Isolate.run`. `shorebird_updater_io.dart:29` explicitly warns about concurrent calls blocking Shorebird's Rust config lock.
   - Added `_trackNativeOp()` (error-safe `future.then(..., onError: ...)` — avoiding unhandled derived futures) to keep `_inFlightNativeOp` tracked past Dart timeout so retries cannot spawn a second overlapping native isolate (`finishingPreviousOpMessage`).
   - Added monotonic `_operationToken` so late completions after timeout/disposal never overwrite newer state or timestamps.
   - Fixed `_performCheck()` and `_performDownload()` to persist `lastCheckedAt` **only** on verified `upToDate`, `available`, or `restartRequired` (never on `error`, `timeout`, `offline`, `unavailable`, or `unverifiedUpdateMessage`).
   - Raised default `checkTimeout` from `12s` → `25s` to tolerate slow Algerian DNS/TLS.
   - Added `_inFlightAutoFlow` and `_manualOverrideGeneration` so manual checks cleanly cancel any pending automatic retry loop.

3. **Native `auto_update: true` launch race (`c0f9069`, hardened in `d7c0543`):**
   - When native `auto_update: true` held the lock on launch (`SHOREBIRD_UPDATE_IN_PROGRESS`), `update()` returned silently without staging a patch. Bounded `autoInProgressRetryDelays` (`[4s, 10s, 16s]`) retries outside `checkTimeout` without retry storms.

4. **CI/CD & Production Security Controls (`d253bae`, `d899fed`, `14fdad1`, `d7c0543`):**
   - Configured **real GitHub Environment Protection** on **both** `production-release` and `production-promote`: `required_reviewers: [AbderrahmaneSAOUDI (66388015)]` and `deployment_branch_policy: main` only (free on public repo).
   - Strict regex input validation (`X.Y.Z+BUILD`, positive integer `patch_number`, `rollout` in `(0, 100]`, track strictly `staging|beta`) across workflows and `scripts/shorebird_ops.sh`.
   - Explicitly blocked promoting isolated QA release `0.220.48+48` in both `shorebird-promote.yml` and `scripts/shorebird_ops.sh`.
   - Upgraded `actions/setup-java@v4` → `v5` (verified clean in `52804998107`; deprecation warning eliminated). `actions/checkout@v4` and `actions/cache@v4` remain on `@v4` (working cleanly).
   - Added `info` and `runs` subcommands to `scripts/shorebird_ops.sh`.
   - Service account auth preflight uses `shorebird releases list` (`account whoami` / `auth status` return `service_account_forbidden` for bots).

---

## 4. GitHub Actions Cloud Runs

| Workflow | Run ID | Commit | Result | Duration | URL |
| --- | --- | --- | --- | ---: | --- |
| `CI` | `52777791260` | `18c4538` | `success` | `1m58s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52777791260 |
| `CI` | `52782159936` | `a29ccdc` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52782159936 |
| `CI` | `52785287037` | `d899fed` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785287037 |
| `CI` | `52787380959` | `14fdad1` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787380959 |
| `CI` | `52797555030` | `c0f9069` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797555030 |
| `CI` | `52800261817` | `42d257c` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52800261817 |
| `CI` | `52804996204` | `d7c0543` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52804996204 |
| `Shorebird Android Base Release` | `52784773072` | `d253bae` | `failure` (`account whoami` forbidden) | `23s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52784773072 |
| `Shorebird Android Base Release` | `52785031161` | `f84b350` | `failure` (`auth status` forbidden) | `20s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785031161 |
| `Shorebird Android Base Release` | `52785288422` | `d899fed` | **`success`** (ID `1121629`) | `6m4s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785288422 |
| `Shorebird Patch (Staging)` | `52786823609` | `fe40f19` | `failure` (`--target-platform` pos.) | `1m46s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52786823609 |
| `Shorebird Patch (Staging)` (`dry_run`) | `52787382090` | `fe40f19` | **`success`** (`No issues detected.`) | `4m56s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787382090 |
| `Shorebird Patch (Staging)` (`Patch 1`) | `52790004262` | `fe40f19` | **`success`** (`74,092` B) | `4m34s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52790004262 |
| `Shorebird Patch (Staging)` (`Patch 2`) | `52791549201` | `b6c2190` | **`success`** (`74,035` B) | ~`4m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52791549201 |
| `Shorebird Rollback Patch` (`Patch 2`) | `52793876182` | `main` | **`success`** | <`1m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52793876182 |
| `Shorebird Patch (Staging)` (`Patch 3`) | `52797671356` | `c0f9069` | **`success`** (`164,709` B) | `5m16s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797671356 |
| `Shorebird Patch (Staging)` (`Patch 4`) | `52804998107` | `d7c0543` | **`success`** (`275,263` B) | `5m44s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52804998107 |

---

## 5. Corrected Bandwidth Report

| Metric | Value | Measurement method | Status |
| --- | --- | --- | --- |
| Previous APK (`0.220.42+42` arm64) | `11,679,109` B (`11.14 MiB`) | `stat -c '%s'` on local APK | MEASURED |
| QA Shorebird base APK (`0.220.48+48` arm64) | `11,926,693` B (`11.37 MiB`) | `stat -c '%s'` on CI artifact (`+247,584` B / `+2.12%`) | MEASURED |
| AAB (`0.220.43+43` dry-run) | `23,312,417` B (`22.23 MiB`) | `stat -c '%s'` on dry-run AAB | MEASURED |
| Patch 1 (`MANUAL-A`) artifact | `74,092` B (`72.36 KiB`) | Shorebird API + device log | MEASURED |
| Patch 2 (`AUTO-B`) artifact | `74,035` B (`72.30 KiB`) | Shorebird API + device log | MEASURED |
| Patch 3 (clean v1) artifact | `164,709` B (`160.85 KiB`) | Shorebird API | MEASURED |
| Patch 4 (hardened final) artifact | `275,263` B (`268.81 KiB`) | Shorebird API (cumulative diff vs `0.220.48+48` base) | MEASURED |
| Local Git payload (`fe40f19` / `b6c2190` / `c0f9069` / `d7c0543`) | `884` B / `795` B / `2,783` B / `9,251` B | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Total developer OS upload bytes | `NOT MEASURED` | Git payload != full TCP/TLS/OS traffic | NOT MEASURED |
| Local binary upload bytes (APKs/AABs/patches) | `0` B | Zero binaries uploaded locally | MEASURED |
| Local artifact download (`0.220.48+48` zip) | `11,857,289` B (`11.31 MiB`) | GitHub Actions artifact download (cached & reused) | MEASURED |
| Cloud cache size (Shorebird + Flutter) | `1,014,758,325` B (`~968 MiB`) | Restored cloud-to-runner at `209.8 MB/s` | MEASURED |
| `Patch 1` actual device RX | `86,123` B (`84.10 KiB`) | `dumpsys netstats detail` UID `10857` delta | MEASURED |
| `Patch 1` actual device TX | `6,444` B (`6.29 KiB`) | `dumpsys netstats detail` UID `10857` delta | MEASURED |
| `Patch 1` combined device traffic (RX+TX) | `92,567` B (`90.40 KiB`) | `86,123 + 6,444` B | MEASURED |
| Update-check overhead (per manual check) | `~832` B rx + `~580` B tx (`~1.41 KB`) | UID `10857` delta across 3 checks | MEASURED |
| Download-only savings (`Patch 1` RX vs base APK) | `99.28%` | `(1 - 86,123 / 11,926,693) × 100` | CALCULATED |
| Combined-network ratio (`Patch 1` RX+TX vs base APK) | `99.22%` | `(1 - 92,567 / 11,926,693) × 100` | CALCULATED |
| Artifact-size ratio (`P1` / `P3` / `P4` vs base APK) | `99.38%` / `98.62%` / `97.69%` | Artifact bytes vs `11,926,693` B (not wire bytes) | CALCULATED |
| Git payload vs APK ratio (`c0f9069` vs base APK) | `99.98%` | **Not** measured total developer network saving | CALCULATED |
| Est. local upload time (`884 B` / `9,251 B` / `11.93 MB`) | `~0.16 s` / `~1.67 s` / `~35.8 min` (est.) | Reference: 10 MB / 30 min (`5,555.56 B/s`) | ESTIMATED |

- **Note on `Patch 4` size (`275,263` B / `268.81 KiB`):** Shorebird diffs each patch cumulatively against the immutable base release (`0.220.48+48`). `Patch 4` contains both `c0f9069` fixes and the full `d7c0543` TCP reachability + isolate-lock + timestamp hardening (`+18.8 KiB` above the `250 KiB` advisory target, still `97.69%` smaller than the base APK). No correctness was sacrificed to chase bytes.

---

## 6. Performance Measurements (Redmi Note 8 Pro, Android 11, `arm64-v8a`)

| Metric | Baseline (`0.220.48+48`) | After OTA (`P1 / P2 / P3 / P4`) | Status |
| --- | --- | --- | --- |
| Cold startup (`am start -W`) | `1,465 ms` (first launch) | `656 ms` (`P1`), `450 ms` (`P2`), `793 ms` (`P3`), `733 ms` (`P4`) | MEASURED |
| Offline cold startup | `NOT MEASURED` | `476 ms` (`P1`) | MEASURED |
| Memory (`TOTAL PSS`) | `201,386 KB` | `202,195 KB` (`P3`) | MEASURED |
| Panel animation (`gfxinfo`) | `0 (0.00%) janky` (`50th: 5ms`, `90th: 13ms`) | `1 (16.67%) janky` / 6 frames (`50th: 10ms`, `90th: 21ms`, `P3`) | MEASURED |
| Patch download / apply duration | — | `P1`: `961 ms` / `47 ms`; `P2`: `3,118 ms` / `90 ms` | MEASURED |

---

## 7. Automated Verification

| Command | Exit | Result |
| --- | ---: | --- |
| `dart format lib/features/updates/ test/app_update_test.dart` | `0` | Clean |
| `flutter analyze --no-fatal-infos --no-pub` | `0` | 0 errors, 0 warnings (1 pre-existing info: `package_names`) |
| `flutter test --no-pub -r compact` | `0` | **`68/68` passed** (47 existing + 21 update/regression tests) |
| `bash -n scripts/shorebird_ops.sh` | `0` | Valid |
| `yaml.safe_load` (5 workflows) | `0` | All 5 valid |
| Secret scan | `0` | `SECRET SCAN OK` |
| Cloud `CI` (`52804996204` on `d7c0543`) | `0` | `completed / success` |

---

## 8. Feature Inventory & Real-Device Persistence Evidence

- **Actual ExaHub features (`lib/`):** Catalog browsing, PDF download & offline viewing (`PdfDownloadService` with SHA-256 metadata verification), `FlutterSecureStorage` preferences (theme mode, `lastCheckedAt`, auth session), Admin + GitHub OAuth + App Links, Shorebird OTA updater. **ExaHub has no Favorites feature and no SQLite database** (`NOT APPLICABLE`).
- **Real PDF persistence verified across `Patch 3 → Patch 4` OTA (`task-436`, no reinstall, no data clear):**
  - Pre-OTA: downloaded `Advanced Computing Cours` (`2024–2025 · 13 KB`) in `FST → MI → M2 → S1`.
  - Applied `Patch 4` via OTA (`firstInstallTime` / `lastUpdateTime` unchanged at `2026-12-30 17:34:37`).
  - Disabled Wi-Fi (`Active default network: none`):
    1. `App updates` panel showed **`No internet connection.`**, **`Patch 4`**, **`Retry`**, and preserved **`Last checked: 2026-12-30 18:50`**.
    2. Browsed offline to `Advanced Computing → Cours`: item displayed **`saved offline`** + **`Remove saved files`** (no redownload!).
    3. Opened PDF offline: **`Cours · Offline · 13 KB`** — **`Advanced Computing Cours`**.
  - Raw file SHA-256 via `adb` is blocked on non-root Android 11 (`app_flutter` is private); integrity relies on ExaHub's own SHA-256 check in `PdfDownloadService._readCachedPdf`.
  - Wi-Fi restored (`WIFI_CONNECTED_AFTER=9s`).

---

## 9. Individual Acceptance Matrix (102 Criteria)

| # | Criterion | Status | Evidence |
| ---: | --- | --- | --- |
| 1 | Existing project instructions audited | `PASS` | `AGENTS.md`, `.agents/rules/git-workflow.md` |
| 2 | Current repository state verified | `PASS` | `git status`, `git log` |
| 3 | Existing Shorebird App ID audited | `PASS` | `4b872693-d467-439a-8e17-0ca46a537883` |
| 4 | Duplicate Shorebird application avoided | `PASS` | Same App ID reused |
| 5 | Correct Shorebird configuration | `PASS` | `shorebird doctor` (`No issues detected!`), `shorebird.yaml` |
| 6 | Official updater integrated | `PASS` | `shorebird_code_push: 2.0.7` (latest) |
| 7 | Flutter compatibility verified | `PASS` | Flutter `3.50.4` (`6ca4322a...`) |
| 8 | Versioning compatibility verified | `PASS` | `versionCode = 2000 + flutter.versionCode` (`2052 > 2042`) |
| 9 | Signing requirements verified | `PASS` | `CERT_MATCH_ASSETLINKS=EXACT` |
| 10 | Existing owner changes preserved | `PASS` | Clean worktree; unrelated `refactor/code-optimization` untouched |
| 11 | Header update button implemented | `PASS` | `update_header_button.dart` |
| 12 | Existing header design preserved | `PASS` | `baseline_home.png` |
| 13 | Liquid Glass panel implemented | `PASS` | `update_panel.dart` |
| 14 | Opening animation verified | `PASS` | `baseline_panel_light.png`, `gfxinfo` |
| 15 | Closing animation verified | `PASS` | Scrim tap & back key verified |
| 16 | Light theme verified | `PASS` | `baseline_panel_light.png`, `final_p3_active.png` |
| 17 | Dark theme verified | `PASS` | `baseline_panel_dark.png`, `manual_a_pending.png` |
| 18 | Accessibility verified | `PASS` | Tooltips, semantics, narrow RTL 1.4x widget test |
| 19 | Accurate update status verified | `PASS` | Real UI states across P1/P2/P3/P4 + offline fix |
| 20 | Pending patch status verified | `PASS` | `manual_a_pending.png` (`Base release` + `Pending Patch 1`) |
| 21 | No fabricated progress or size displayed | `PASS` | Widget test + screenshots |
| 22 | Real Shorebird base release created | `PASS` | `0.220.48+48` ID `1121629` (`52785288422`) |
| 23 | Correct physical-device installation | `PASS` | Redmi Note 8 Pro (`arm64-v8a`) |
| 24 | Updater availability verified | `PASS` | Device logcat + live patch checks |
| 25 | Real staging patch published | `PASS` | `Patch 1` (`52790004262`) |
| 26 | Manual patch detection verified | `PASS` | `manual_a_available.png` |
| 27 | Manual patch download verified | `PASS` | `961 ms`, `74,092` B, signature valid |
| 28 | Pending patch number verified | `PASS` | `manual_a_pending.png` (`Patch 1`) |
| 29 | Running patch verified after restart | `PASS` | `manual_a_active.png` (`Patch 1`) |
| 30 | Visible code change delivered via OTA | `PASS` | `OTA acceptance marker: MANUAL-A` |
| 31 | Second real patch published | `PASS` | `Patch 2` (`52791549201`) |
| 32 | Automatic detection verified | `PARTIAL` | Dart `staging` auto-check detected `Patch 2` (`17:34:43`), native `stable` auto-update NOT tested (no stable release/patch authorized) |
| 33 | Automatic download verified | `PARTIAL` | `Patch 2` hit `SHOREBIRD_UPDATE_IN_PROGRESS` race before fix; retry fix unit-tested (`21/21`) |
| 34 | Automatic patch activation verified | `PARTIAL` | `Patch 2` activated via retry (`auto_b_active.png`); zero-tap `Patch 4` launch test deferred to preserve PDF fixture |
| 35 | No APK reinstall during primary OTA tests | `PASS` | `firstInstallTime` unchanged across P1 and P3→P4 |
| 36 | Base version remained unchanged | `PASS` | `0.220.48` throughout |
| 37 | Android versionCode remained unchanged | `PASS` | `48` throughout |
| 38 | Clean-install patch behavior verified | `PASS` | Clean install skipped `Patch 1`, downloaded `Patch 2` only |
| 39 | Duplicate request prevention | `PASS` | Repeated panel opens sent 0 requests; single-flight unit test |
| 40 | Concurrent request protection | `PASS` | `_inFlightCheck`, `_inFlightDownload`, `_inFlightNativeOp`, `_inFlightAutoFlow` |
| 41 | Offline behavior | `PASS` | `p4_exahub_offline_tcp.png` (`No internet connection.`, `lastCheckedAt` preserved) |
| 42 | Slow-network behavior | `PARTIAL` | Observed live `12s` timeout on `DJAWEB_91556` handled safely; raised to `25s`; no synthetic shaping |
| 43 | Connectivity restoration | `PASS` | Wi-Fi restored → `Retry` → `You're up to date.` |
| 44 | Interrupted-download recovery | `NOT TESTED` | No proxy/emulator AVD installed on host (`~/.android/avd/` empty) |
| 45 | Safe restart behavior | `PASS` | No forced restarts; clear close/reopen copy |
| 46 | Real staging rollback | `PASS` | Run `52793876182` reverted `Patch 2 → Base release` (`rollback_verified.png`) |
| 47 | Automatic bad-patch crash recovery | `NOT TESTED` | Native `auto_update: true` retained; crashing patch not pushed |
| 48 | Pending patch behavior | `PASS` | Zero re-downloads; `restartRequired` persists until restart |
| 49 | No uncontrolled retry loop | `PASS` | Logcat + bounded `[4s, 10s, 16s]` + `6h` cooldown |
| 50 | No unnecessary repeated downloads | `PASS` | `preNext != preCurrent` short-circuit + reachability cache |
| 51 | Preferences preserved during OTA | `PASS` | Dark mode & `lastCheckedAt` preserved across `Patch 1` |
| 52 | Favorites preserved during OTA | `NOT APPLICABLE` | ExaHub has no Favorites feature |
| 53 | Downloaded PDFs preserved during OTA | `PASS` | `Advanced Computing Cours` (`13 KB`) survived `P3 → P4` & opened offline (`p4_exahub_pdf_offline.png`) |
| 54 | Catalog behavior preserved | `PASS` | Live `FST`, `SNV`, `MI`, `M2` browsed |
| 55 | Existing application navigation preserved | `PASS` | Verified live + widget tests |
| 56 | Existing authentication preserved | `NOT TESTED` | Requires interactive owner GitHub OAuth |
| 57 | OAuth flow preserved | `NOT TESTED` | Requires interactive owner GitHub OAuth |
| 58 | App Links preserved | `PASS` | `assetlinks.json` HTTP 200 exact SHA-256 + `Status: always : 20000020a` |
| 59 | Admin screen access preserved | `NOT TESTED` | Interactive login not performed; tap check skipped after screen overlap |
| 60 | Existing offline academic functionality preserved | `PASS` | Offline cold start `476 ms` + offline PDF viewing |
| 61 | GitHub Actions CI workflow implemented | `PASS` | `.github/workflows/ci.yml` |
| 62 | Cloud-based base release workflow implemented | `PASS` | `.github/workflows/shorebird-release.yml` |
| 63 | Cloud-based staging patch workflow implemented | `PASS` | `.github/workflows/shorebird-patch-staging.yml` |
| 64 | Real CI workflow execution verified | `PASS` | Runs `52785288422`, `52790004262`, `52791549201`, `52793876182`, `52797671356`, `52804998107` |
| 65 | Real cloud-to-Shorebird publication verified | `PASS` | Base release `1121629` + Patches 1–4 |
| 66 | No unnecessary local binary upload | `PASS` | `0` bytes local binary upload |
| 67 | Git transport size measured | `PASS` | `884` B, `795` B, `2,783` B, `9,251` B (`git push -v`) |
| 68 | Required local artifact downloads minimized | `PASS` | Single `arm64` zip cached & reused |
| 69 | CI authentication secured | `PASS` | Least-privilege bot `github-actions[bot]` (`SHOREBIRD_TOKEN`) |
| 70 | Signing credentials secured | `PASS` | GitHub Secrets, `chmod 600`, `always()` cleanup |
| 71 | CI cache strategy verified | `PASS` | Shorebird/Flutter `~968 MiB` restored at `209.8 MB/s` |
| 72 | Stable promotion protected | `PASS` | `required_reviewers: AbderrahmaneSAOUDI`, `main`-only, QA `0.220.48+48` blocked |
| 73 | Rollback workflow verified | `PASS` | `shorebird-rollback.yml` run `52793876182` |
| 74 | No automatic stable publication on push | `PASS` | All publish workflows `workflow_dispatch` only |
| 75 | No unexpected paid service activated | `PASS` | Free tier GitHub + Shorebird (`0 of 5,000`) |
| 76 | Base APK size measured | `PASS` | `11,926,693` B (`11.37 MiB`) |
| 77 | Comparable APK size measured | `PASS` | `0.220.42` arm64: `11,679,109` B |
| 78 | Manual patch size measured | `PASS` | `74,092` B (`72.36 KiB`) |
| 79 | Automatic patch size measured | `PASS` | `74,035` B (`72.30 KiB`) |
| 80 | Final candidate patch size measured | `PASS` | `P3`: `164,709` B; `P4`: `275,263` B |
| 81 | Actual device download bytes measured | `PASS` | `P1`: `86,123` B RX / `6,444` B TX (`92,567` B total) |
| 82 | Developer local upload limitation documented | `PASS` | Git payload measured; total OS bytes `NOT MEASURED` |
| 83 | Developer local download measured | `PASS` | `11,857,289` B zip once (cached) |
| 84 | Actual bandwidth savings calculated | `PASS` | Section 5 (download-only, combined, artifact, Git ratio separated) |
| 85 | Update-check overhead measured | `PASS` | `~832` B rx + `~580` B tx (`~1.41 KB`/check) |
| 86 | Startup performance measured | `PASS` | Section 6 |
| 87 | Memory performance measured | `PASS` | `201,386 KB` → `202,195 KB` (`P3`) |
| 88 | Significant regressions investigated | `PASS` | Fixed offline false `upToDate`, launch race, orphan isolate, `lastCheckedAt` |
| 89 | Patch size optimization reviewed | `PASS` | `P4` growth (`268.81 KiB`) explained (cumulative diff) |
| 90 | No functionality sacrificed for size | `PASS` | Full UI, shaders, PDF, auth intact |
| 91 | Existing automated tests passed | `PASS` | `47/47` existing passed |
| 92 | New automated tests passed | `PASS` | `21/21` update/regression tests passed (`68/68` total) |
| 93 | Final clean staging candidate published | `PASS` | `Patch 4` (`52804998107`) |
| 94 | Exact final candidate verified on phone | `PASS` | `Patch 4` active, offline TCP probe & PDF verified |
| 95 | Temporary test markers removed | `PASS` | Zero `MANUAL-A` / `AUTO-B` in `main` or `Patch 3/4` |
| 96 | Production default track verified | `PASS` | `stable` default in code & `shorebird-release.yml` |
| 97 | No unauthorized stable promotion | `PASS` | `0` patches on `stable` |
| 98 | No credentials exposed | `PASS` | Secret scan clean |
| 99 | Documentation completed | `PASS` | This file |
| 100 | Final local & remote Git state verified | `PASS` | `main` synced with `origin/main` |
| 101 | Final phone installation state verified | `PASS` | `0.220.48+48` `Patch 4`, Wi-Fi ON |
| 102 | Future developer workflow documented | `PASS` | Section 10 below |

---

## 10. Verified Future Developer Workflow

1. **Academic content update:** Publish via `exahub-admin` / `exahub-data` (no APK, no patch).
2. **Routine Dart-only patch:** Edit → `flutter test` → commit & `git push origin main` → `./scripts/shorebird_ops.sh trigger-staging <release_version> "<desc>" [stable|staging]`.
3. **Inspect status & patch size:** `./scripts/shorebird_ops.sh runs 10` and `./scripts/shorebird_ops.sh info <release_version> <patch_number>`.
4. **Promote verified patch (explicit approval required in GitHub `production-promote` env):** `./scripts/shorebird_ops.sh promote <release_version> <patch_number> [rollout]`.
5. **Rollback specific patch (approval required in `production-promote`):** `./scripts/shorebird_ops.sh rollback <release_version> <patch_number>`.
6. **New production base release (`stable` default, `versionCode >= 2052`, approval required in `production-release`):** `./scripts/shorebird_ops.sh trigger-release apk stable`.
