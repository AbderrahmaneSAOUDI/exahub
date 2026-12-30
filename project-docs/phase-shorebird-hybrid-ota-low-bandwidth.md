# Phase — Shorebird Hybrid OTA, Low-Bandwidth CI/CD & Real-Device Acceptance Report

**Date:** 2026-12-30  
**Repository:** `AbderrahmaneSAOUDI/exahub` (PUBLIC)  
**Branch:** `main` (QA patch history preserved on `ota-qa/0.220.48`)  
**Base Release Commit:** `d899fedac4dc5f70e342bab9912161ab7d9b6a18` (`0.220.48+48`, isolated QA `--dart-define=SHOREBIRD_TRACK=staging`)  
**Final Clean Candidate Commit:** `c0f906963b0e081dd104c348673b6a083ba2bbea` (`0.220.50+50` → published as `Patch 3` on `staging`)  
**Executive Verdict:** **`READY WITH KNOWN LIMITATIONS`**

> Why `READY WITH KNOWN LIMITATIONS` instead of `READY FOR CONTROLLED PRODUCTION PROMOTION`:
> 1. All core cloud CI/CD, real manual OTA (`Patch 1`), clean-install patch skip (`Patch 2`), real server-side rollback (`Patch 2 → Base release`), real offline DNS detection fix & recovery (`Patch 3`), signing/App Links verification (`always`), and clean final staging candidate (`Patch 3`) are **verified on the physical Redmi Note 8 Pro**.
> 2. However, `0.220.48+48` is an **isolated QA base release** compiled with `--dart-define=SHOREBIRD_TRACK=staging` so `stable` remained 100% untouched. Native `auto_update: true` on the public `stable` track, interactive GitHub OAuth login inside Admin, real PDF download persistence, and slow-network mid-download interruption were **not** verified end-to-end (documented honestly below). Promoting to production requires creating a clean `stable`-default base release when authorized.

---

## 1. Shorebird Configuration & Release Registry

| Field | Verified value |
| --- | --- |
| Shorebird App ID | `4b872693-d467-439a-8e17-0ca46a537883` (`ExaHub`, reused — no duplicate app) |
| Organization / Plan | `55794` / `free` (`0 of 5,000` patch installs reported by `shorebird usage`) |
| Service Account (CI) | `github-actions[bot]` (ID `68357`, role `developer`, key `11689` / `exahub-github-actions`) |
| Shorebird CLI / Flutter | `1.6.162` / `3.50.4` (`6ca4322a606c51d0dc77c709144e9cf9fa49b0fd`) |
| Base release (QA) | `0.220.48+48` (ID `1121629`, `android: active`, `supports_assets: true`, `signing_mode: managed`) |
| Android `versionCode` / `packageName` | `48` / `com.exahub.exahub` (`arm64-v8a` only) |
| Signing cert SHA-256 | `1E:A0:90:49:3F:4D:8E:06:A7:7A:54:26:F2:8C:CF:BA:76:4B:8D:DA:09:E5:97:95:8C:7B:A2:2F:28:5D:16:12` (exact match with live `assetlinks.json`) |
| Patch 1 (`MANUAL-A`) | ID `990889`, `staging`, `74,092` B (`72.36 KiB`), `is_rolled_back: false`, commit `fe40f19` (`ota-qa/0.220.48`) |
| Patch 2 (`AUTO-B`) | ID `990921`, `staging`, `74,035` B (`72.30 KiB`), `is_rolled_back: true`, commit `b6c2190` (`ota-qa/0.220.48`) |
| Patch 3 (Final clean candidate) | ID `991060`, `staging`, `164,709` B (`160.85 KiB`), `is_rolled_back: false`, commit `c0f9069` (`main`) |
| Running patch on Redmi Note 8 Pro | **`Patch 3`** (`Pending patch`: none) |
| Production default track | `stable` (`pubspec.yaml`, `UpdateTrackConfig.configuredTrack`, `shorebird-release.yml` default) |
| Stable track publication | **NONE** (`0` patches on `stable`) |

Historical releases left untouched: `1.0.0+3` (`1111318`, `active`, `3.50.4`), `1.0.0+2` (`1111149`, `active`, `3.47.9`), `1.0.0+1` (`1110546`, `draft`, `3.47.9`).

---

## 2. Real-Device Bugs Found & Fixed During Acceptance

Mocked tests (`62/62`) did **not** catch these two real bugs; physical Redmi Note 8 Pro testing did:

1. **Offline false `upToDate` in `shorebird_code_push: 2.0.7`:**
   - **Evidence:** With `Active default network: none`, native Rust logged `UnknownHostException: Unable to resolve host "api.shorebird.dev"`, yet `shorebird_updater_io.dart` swallowed the error and returned `UpdateStatus.upToDate`. The UI falsely displayed `You're up to date.` and updated `Last checked`.
   - **Fix (`c0f9069`):** Added injectable `InternetAddress.lookup('api.shorebird.dev').timeout(const Duration(seconds: 4))` inside `ShorebirdUpdateProvider.checkForUpdate()` and `update()` in `lib/features/updates/data/app_update_service.dart` (zero extra deps/permissions).
   - **Re-verified on device (`Patch 3`):** Offline check now shows red icon, `No internet connection.`, `Retry` button, and preserves `Last checked` (`2026-12-30 18:11`). Restoring Wi-Fi and tapping `Retry` recovers cleanly to `You're up to date.`.

2. **Native `auto_update: true` launch race on non-`stable` tracks (`SHOREBIRD_UPDATE_IN_PROGRESS`):**
   - **Evidence:** On clean install (`17:34:40`), native `auto_update` checked `stable` (took ~14s on `DJAWEB_91556`). At `17:34:43`, Dart `AppUpdateController.initialize()` checked `staging` and called `update(track: staging)`, which silently returned `SHOREBIRD_UPDATE_IN_PROGRESS`. Honest post-`update()` verification surfaced `Update could not be verified. Try again.`.
   - **Fix (`c0f9069`):** Added bounded `autoInProgressRetryDelays` (`[4s, 10s, 16s]`) in `AppUpdateController.runAutomaticCheckAndDownload()` when `update()` returns `unverifiedUpdateMessage` without staging a patch. Stops immediately on disposal, pending patch, offline, or upToDate.

3. **Workflow CLI fixes discovered during real CI execution:**
   - `shorebird account whoami` and `shorebird auth status` fail for service accounts with `service_account_forbidden` (`52784773072`, `52785031161`). Fixed in `d899fed` by using `shorebird releases list --app-id "$APP_ID" --json` as the service-account preflight.
   - `shorebird patch android` requires `--target-platform=android-arm64` after `--` (`52786823609`). Fixed in `14fdad1`.
   - Moved `${{ inputs.* }}` out of shell `run:` scripts into `env:` vars across all 4 publication workflows (`d253bae`).

---

## 3. GitHub Actions Cloud Runs

| Workflow | Run ID | Commit | Result | Duration | URL |
| --- | --- | --- | --- | ---: | --- |
| `CI` | `52777791260` | `18c4538` | `success` | `1m58s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52777791260 |
| `CI` | `52782159936` | `a29ccdc` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52782159936 |
| `CI` | `52785287037` | `d899fed` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785287037 |
| `CI` | `52787380959` | `14fdad1` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787380959 |
| `CI` | `52797555030` | `c0f9069` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797555030 |
| `Shorebird Android Base Release` | `52784773072` | `d253bae` | `failure` (`account whoami` forbidden for bot) | `23s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52784773072 |
| `Shorebird Android Base Release` | `52785031161` | `f84b350` | `failure` (`auth status` forbidden for bot) | `20s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785031161 |
| `Shorebird Android Base Release` | `52785288422` | `d899fed` | **`success`** (ID `1121629`) | `6m4s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785288422 |
| `Shorebird Patch (Staging)` | `52786823609` | `fe40f19` | `failure` (`--target-platform` arg position) | `1m46s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52786823609 |
| `Shorebird Patch (Staging)` (`dry_run`) | `52787382090` | `fe40f19` | **`success`** (`No issues detected.`) | `4m56s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787382090 |
| `Shorebird Patch (Staging)` (`Patch 1`) | `52790004262` | `fe40f19` | **`success`** (`74,092` B) | `4m34s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52790004262 |
| `Shorebird Patch (Staging)` (`Patch 2`) | `52791549201` | `b6c2190` | **`success`** (`74,035` B) | ~`4m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52791549201 |
| `Shorebird Rollback Patch` (`Patch 2`) | `52793876182` | `main` | **`success`** | <`1m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52793876182 |
| `Shorebird Patch (Staging)` (`Patch 3`) | `52797671356` | `c0f9069` | **`success`** (`164,709` B) | `5m16s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797671356 |

GitHub Secrets provisioned (names only; zero values logged or committed): `SHOREBIRD_TOKEN`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.

---

## 4. Bandwidth Report

| Metric | Value | Measurement method | Status |
| --- | --- | --- | --- |
| Previous APK (`0.220.42+42` arm64) | `11,679,109` B (`11.14 MiB`) | `stat -c '%s'` on local APK | MEASURED |
| New Shorebird base APK (`0.220.48+48` arm64) | `11,926,693` B (`11.37 MiB`) | `stat -c '%s'` on CI artifact (`+247,584` B / `+2.12%`) | MEASURED |
| Comparable ABI-specific APK | `11,926,693` B (`11.37 MiB`) | Same arm64-only build | MEASURED |
| AAB (`0.220.43+43` dry-run) | `23,312,417` B (`22.23 MiB`) | `stat -c '%s'` on dry-run AAB | MEASURED |
| Manual staging patch (`Patch 1`) | `74,092` B (`72.36 KiB`) | Shorebird API `patches list` + device log | MEASURED |
| Automatic staging patch (`Patch 2`) | `74,035` B (`72.30 KiB`) | Shorebird API `patches list` + device log | MEASURED |
| Final candidate patch (`Patch 3`) | `164,709` B (`160.85 KiB`) | Shorebird API `patches list` | MEASURED |
| Local Git upload (`Patch 1` `fe40f19`) | `884` B | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Local Git upload (`Patch 2` `b6c2190`) | `795` B | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Local Git upload (`Patch 3` `c0f9069`) | `2,783` B | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Local binary upload bytes | `0` B | Zero APKs/AABs/patches uploaded locally | MEASURED |
| Local artifact download (`0.220.48+48` zip) | `11,857,289` B (`11.31 MiB`) | GitHub Actions artifact upload/download | MEASURED |
| Cloud cache size (Shorebird + Flutter) | `1,014,758,325` B (`~968 MiB`) | Restored cloud-to-runner at `209.8 MB/s` | MEASURED |
| Cloud release upload duration | `1.29s` artifacts + `0.36s` supplement | GitHub Actions run `52785288422` log | MEASURED |
| Cloud patch upload bytes | `74,092` / `74,035` / `164,709` B | Patch artifact sizes on Shorebird CDN | MEASURED |
| Actual device OTA download (`Patch 1`, wire) | `86,123` B rx + `6,444` B tx (`92,567` B total) | `dumpsys netstats detail` UID `10857` delta | MEASURED |
| Update-check overhead (per manual check) | `~832` B rx + `~580` B tx (`~1.41 KB` total) | UID `10857` delta across 3 checks (`+2,495` B rx / `+1,740` B tx) | MEASURED |
| Interrupted transfer overhead | `NOT MEASURED` | Not reproduced cleanly without proxy shaping | NOT TESTED |
| Clean-install patch download (`Patch 2`) | `74,035` B (skipped `Patch 1`) | Device logcat `Downloading patch 2` | MEASURED |
| Student download savings (`Patch 1` artifact / wire) | **`99.38%`** / **`99.28%`** | `(1 - bytes / 11,926,693) × 100` | CALCULATED |
| Student download savings (`Patch 3` artifact) | **`98.62%`** | `(1 - 164,709 / 11,926,693) × 100` | CALCULATED |
| Developer upload savings (`c0f9069` vs full APK) | **`99.98%`** | `(1 - 2,783 / 11,926,693) × 100` | CALCULATED |
| Est. local upload time (`884 B` / `2,783 B` / `11.93 MB`) | `~0.16 s` / `~0.50 s` / `~35.8 min` (est.) | Reference: 10 MB / 30 min (`5,555.56 B/s`) | ESTIMATED |

**Direct answers:**
1. Developer needs to upload full APK from Algeria for Dart-only changes? **No.** Cloud handles builds & uploads.
2. Local upload bytes in CI workflow? **`795`–`2,783` B** per commit push; **`0` B** binary upload.
3. Device download bytes for `Patch 1`? **`74,092` B** artifact (**`86,123` B** rx on wire including checks + TLS).
4. Delivered without reinstalling APK? **Yes** (`firstInstallTime` / `lastUpdateTime` unchanged).
5. Final candidate smaller than full APK? **Yes** (`164,709` B vs `11,926,693` B, `98.62%` smaller).
6. Changes requiring a new base release? Native code/plugins, engine/Flutter version, manifest/permissions, signing key, or changing `--dart-define=SHOREBIRD_TRACK`.
7. Recurring bandwidth costs? Tiny Git pushes (<3 KB) + student OTA checks (`~1.4 KB`/check) + patch downloads (`72–161 KB`).
8. Usage limits? Shorebird `free`: `5,000` patch installs/month (`0` overage); GitHub Actions public repo free tier.

---

## 5. Performance Comparison (Redmi Note 8 Pro, Android 11, `arm64-v8a`)

| Metric | Baseline (`0.220.48+48`) | After OTA (`Patch 1 / 2 / 3`) | Difference | Status |
| --- | --- | --- | --- | --- |
| Cold startup (`am start -W`) | `1,465 ms` (first launch) | `656 ms` (`P1`), `450 ms` (`P2`), `793 ms` (`P3`) | Faster after ART warmup | MEASURED |
| Warm/offline cold startup | `NOT MEASURED` | `476 ms` (offline cold start `P1`) | — | MEASURED |
| Memory (`TOTAL PSS`) | `201,386 KB` | `202,195 KB` (`P3`) | `+809 KB` (`+0.40%`) | MEASURED |
| Panel animation (`gfxinfo`) | `0 (0.00%) janky`, `50th: 5ms`, `90th: 13ms` | `1 (16.67%) janky` / 6 frames, `50th: 10ms`, `90th: 21ms` (`P3`) | Minor sample variance (6 frames) | MEASURED |
| Patch download duration | — | `961 ms` (`P1`), `3,118 ms` (`P2`) | Network-dependent | MEASURED |
| Patch inflate/apply duration | — | `47 ms` (`P1`), `90 ms` (`P2`) | Negligible | MEASURED |
| Application size (arm64 APK) | `11,679,109` B (`0.220.42`) | `11,926,693` B (`0.220.48`) | `+247,584` B (`+2.12%`) | MEASURED |

---

## 6. Automated Verification

| Command | Exit | Result |
| --- | ---: | --- |
| `dart format lib/features/updates/ test/app_update_test.dart` | `0` | Clean (1 file formatted) |
| `flutter analyze --no-fatal-infos --no-pub` | `0` | 0 errors, 0 warnings (1 pre-existing info: `package_names`) |
| `flutter test --no-pub -r compact` | `0` | **`64/64` passed** (47 existing + 17 update tests incl. 2 new regression tests) |
| `python3 -c "yaml.safe_load(...)"` (5 workflows) | `0` | All 5 valid |
| Cloud `CI` (`52797555030` on `c0f9069`) | `0` | `completed / success` |

---

## 7. Real-Device Evidence Summary (Screenshots stored in conversation scratch, NOT committed)

- `baseline_home.png` / `baseline_panel_light.png` / `baseline_panel_dark.png`: Header orb & Liquid Glass sheet in light and dark themes.
- `manual_a_available.png` / `manual_a_pending.png` / `manual_a_active.png`: Full `Patch 1` (`MANUAL-A`) lifecycle (`Base release → Pending Patch 1 → Active Patch 1`).
- `offline_real_panel.png`: Captured original `shorebird_code_push 2.0.7` bug falsely showing `You're up to date.` offline.
- `auto_b_active.png`: `Patch 2` (`AUTO-B`) active after clean-install skipped `Patch 1`.
- `rollback_verified.png`: Real server-side rollback of `Patch 2` reverted device back to `Base release` without reinstall.
- `final_p3_active.png`: Clean `Patch 3` active (zero temporary markers).
- `final_p3_offline_fixed.png`: `Patch 3` offline showing red icon, `No internet connection.`, and `Retry`.

---

## 8. Acceptance Matrix (102 Criteria)

| # | Criterion | Status | Evidence |
| ---: | --- | --- | --- |
| 1–10 | Repo, instructions, Shorebird App ID reused (no duplicate), config, updater, Flutter/version/signing continuity, owner changes preserved | `PASS` | `AGENTS.md`, `4b872693-...`, `CERT_MATCH_ASSETLINKS=EXACT`, `d899fed` |
| 11–21 | Header update button, Liquid Glass panel, open/close/back/scrim dismiss, light & dark themes, a11y, honest states, pending patch, zero fake progress/sizes | `PASS` | `baseline_panel_light/dark.png`, `manual_a_pending.png`, `test/app_update_test.dart` |
| 22–30 | Cloud base release `0.220.48+48`, device install, updater available, `Patch 1` (`MANUAL-A`) published, manual check, download, pending `Patch 1`, active `Patch 1` after restart, visible `MANUAL-A` | `PASS` | Run `52785288422`, `52790004262`, `manual_a_available/pending/active.png` |
| 31–34 | Second patch (`AUTO-B`) published, automatic check & download on clean launch | `PARTIAL` | `Patch 2` (`52791549201`) hit native `auto_update` race before fix; `Patch 3` clean launch hit 12s DNS timeout on slow Wi-Fi (`Update check timed out. Try again.`). Retry logic fixed & unit-tested (`64/64`). |
| 35–38 | No APK reinstall during primary OTA tests, unchanged version/versionCode/installTime, clean-install downloads only latest (`Patch 2`, skips `Patch 1`) | `PASS` | `firstInstallTime=2026-12-30 17:17:55` (P1) / `17:34:37` (P3), logcat `Downloading patch 2` |
| 39–40 | Duplicate & concurrent request protection | `PASS` | Unit test single-flight + zero requests on repeated panel opens |
| 41 | Offline behavior (`No internet connection.`) | `PASS` | Fixed in `c0f9069`, verified live in `final_p3_offline_fixed.png` |
| 42 | Slow-network behavior | `PARTIAL` | Observed live 12s check timeout on `DJAWEB_91556` handled gracefully (`Retry`); no synthetic shaping |
| 43 | Connectivity restoration | `PASS` | Wi-Fi restored → tapped `Retry` → `You're up to date.` on `Patch 3` |
| 44 | Interrupted-download recovery | `NOT TESTED` | No controlled proxy kill during active transfer |
| 45 | Safe restart behavior | `PASS` | No forced restart; user instructed to close/reopen |
| 46 | Real staging rollback | `PASS` | Run `52793876182` rolled back `Patch 2` → device reverted to `Base release` (`rollback_verified.png`) |
| 47 | Automatic bad-patch crash recovery | `NOT TESTED` | Native `auto_update: true` retained for recovery; crashing patch deliberately not published |
| 48–50 | Pending patch handling, no retry loop, no redundant downloads | `PASS` | Logcat verified + `6h` cooldown observed live on resume (`17:23`) |
| 51–53 | Preferences (Dark mode) & `lastCheckedAt` preserved; favorites/PDF fixtures | `PARTIAL` | Dark mode & `lastCheckedAt` verified across `P1` OTA; L1 had `0 materials` so no PDF download tested |
| 54–55 | Catalog & navigation preserved | `PASS` | Live `FST`, `SNV`, `MI`, `L1` browsed |
| 56–57, 59 | OAuth / interactive Admin login | `NOT TESTED` | Requires interactive owner GitHub login |
| 58 | Android App Links preserved | `PASS` | `assetlinks.json` HTTP 200 exact SHA-256 + Android `Status: always : 20000020a` |
| 60 | Offline academic browsing preserved | `PASS` | Offline cold start `476 ms` cleanly without crash |
| 61–75 | Cloud CI/CD, release/patch/rollback workflows, real cloud publication, 0 local binary uploads, Git bytes measured, secrets secured, stable blocked, no paid services | `PASS` | Runs `52785288422`, `52790004262`, `52791549201`, `52793876182`, `52797671356`, `52797555030` |
| 76–88 | APK, patch sizes, wire rx, local upload, savings, overhead, startup, memory measured | `PASS` | Sections 4 & 5 |
| 89–90 | Patch size optimization reviewed, zero functionality sacrificed | `PASS` | `72–161 KB` patches, `MaterialIcons` tree-shaken `99.6%` |
| 91–97 | All 64 tests pass, final clean `Patch 3` live on phone, markers removed, `stable` default intact, 0 stable promotion | `PASS` | `final_p3_active.png`, `c0f9069`, `0` patches on `stable` |
| 98–102 | No secrets exposed, docs updated, Git synced, final phone state verified, workflow documented | `PASS` | Section 9 below |

---

## 9. Remaining Limitations & Future Workflow

- **Isolated QA release (`0.220.48+48`):** Built with `--dart-define=SHOREBIRD_TRACK=staging` solely to test `staging` without touching `stable`. **Do not promote `0.220.48+48` patches to production users.** For production, trigger `shorebird-release.yml` with default `dart_define_track=stable`.
- **Native `auto_update: true` on `stable`:** Cannot be paused or restricted to Wi-Fi-only from Dart; intentionally kept enabled for crash-rollback safety.
- **GitHub environment protection rules:** `production-release` and `production-promote` environments have no required reviewers configured yet on GitHub UI (free public repo allows adding rules if desired).
- **Node.js 20 deprecation warnings** on `actions/checkout@v4`, `actions/setup-java@v4`, `actions/cache@v4`, `actions/upload-artifact@v4`: harmless today; consider upgrading to `@v5` later.

### Future developer workflow
1. **Academic content:** Publish via `exahub-admin` / `exahub-data` (no APK, no patch).
2. **Routine Dart-only change:** Edit → `flutter test` → commit & `git push origin main` (~1–3 KB) → `./scripts/shorebird_ops.sh trigger-staging <release_version> "<desc>"`.
3. **Verify on device:** Install/open on staging QA build, check panel, restart, verify patch #.
4. **Promote verified patch (when authorized):** `./scripts/shorebird_ops.sh promote <release_version> <patch_number> [rollout]`.
5. **Rollback specific patch:** `./scripts/shorebird_ops.sh rollback <release_version> <patch_number>`.
6. **Native / incompatible change:** Bump `pubspec.yaml`, push, run `./scripts/shorebird_ops.sh trigger-release apk` (cloud builds & uploads; download only the single `arm64` APK).
