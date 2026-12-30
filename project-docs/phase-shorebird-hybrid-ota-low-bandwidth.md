# Phase — Shorebird Hybrid OTA, Low-Bandwidth CI/CD & Production Readiness Report

**Date:** 2026-12-30  
**Repository:** `AbderrahmaneSAOUDI/exahub` (PUBLIC)  
**Branch:** `main` (QA patch history preserved on `ota-qa/0.220.48` and `ota-qa/0.220.53`)  
**Production Base Release:** `0.220.53+2053` (ID `1121962`, commit `ad0e7c24a2b0010265f5067d521fee7ef9855039`, `stable` default, `auto_update: true`, zero QA markers, **`0` patches on `stable`**)  
**QA Base Release (preserved):** `0.220.48+48` (ID `1121629`, commit `d899fedac4dc5f70e342bab9912161ab7d9b6a18`, isolated `--dart-define=SHOREBIRD_TRACK=staging`)  
**Latest Workflow Fix Commit:** `549aca7a8c3cbe377b57dd8bfe72f256dd1d0e02` (`0.220.54+54`, CI run `52829901031` `success`)  
**Executive Verdict:** **`READY WITH KNOWN LIMITATIONS`**

> Why `READY WITH KNOWN LIMITATIONS` (and NOT `READY FOR CONTROLLED PRODUCTION PROMOTION`):
> 1. **Now verified on real hardware & cloud CI:** Production base release `0.220.53+2053` (ID `1121962`, owner-approved via live `production-release` gate), real APK manifest (`VERSION_CODE=2053`, zero double offset, `arm64-v8a` only, signer matching `assetlinks.json`, clean embedded `shorebird.yaml`), real **in-place historical upgrade** (`0.220.42+2042 → 0.220.53+2053` preserving Dark mode & offline PDF), **independent native `auto_update: true` OTA delivery** (`shorebird preview --track staging`, `Patch 1` `92,767` B / `90.59 KiB`, `Last checked: Not checked yet`), manual OTA (`0.220.48` `Patch 1`), clean-install patch skip (`Patch 2`), server-side rollback (`52793876182`), TCP reachability + orphan-isolate lock + `lastCheckedAt` hardening (`Patch 4`), `+2000` release duplicate-guard fix (`549aca7`), and `68/68` automated tests.
> 2. **Honestly still unverified / constrained:** (a) Native automatic OTA was proven on `staging` via `shorebird preview`, NOT directly on public `stable` (`0` patches on `stable`); (b) Interactive GitHub OAuth login/logout/session persistence in `AdminScreen` (`NOT TESTED`); (c) Mid-transfer interrupted-download recovery via proxy/emulator (`NOT TESTED` — no AVD system images or `mitmproxy`); (d) Deliberate crashing-patch automatic recovery (`NOT TESTED`); (e) Repo-level `SHOREBIRD_TOKEN`/`ANDROID_KEYSTORE_*` secrets (Shorebird Free plan has no Protected Tracks); (f) `shorebird_code_push: 2.0.7` masks TLS/HTTP errors occurring *after* TCP connect on port 443; (g) Clean final reinstall briefly showed `Status: ask` during a Wi-Fi settings transition at install time (identical APK previously verified `Status: always : 20000020c` after in-place upgrade and `20000020d` on preview); phone was unplugged before re-checking.

---

## 1. Shorebird, Releases & Signing Configuration

| Field | Verified value |
| --- | --- |
| Shorebird App ID | `4b872693-d467-439a-8e17-0ca46a537883` (`ExaHub`, reused — no duplicate app) |
| Organization / Plan | `55794` / `free` (`0 of 5,000` patch installs reported earlier by `shorebird usage`) |
| Service Account (CI) | `github-actions[bot]` (ID `68357`, role `developer`, key `11689` / `exahub-github-actions`) |
| Shorebird CLI / Flutter | `1.6.162` / `3.50.4` (`6ca4322a606c51d0dc77c709144e9cf9fa49b0fd`) |
| `shorebird_code_push` | `2.0.7` (confirmed latest on pub.dev) |
| **Production Base Release** | **`0.220.53+2053`** (ID **`1121962`**, `android: active`, `supports_assets: true`, `signing_mode: managed`, `dart_define_track=stable`, `auto_update: true`) |
| Production Base APK (`arm64-v8a`) | `11,934,705` B (`11.38 MiB`), SHA-256 `ebc7628f7dc1ac36f741ef60ee04f76178bb0b04ab9ded5c335911547038b719` |
| Production `0.220.53+2053` `Patch 1` | ID `991351`, `staging`, `92,767` B (`90.59 KiB`), hash `088e861a66526774a29d313051436280df4234da89c55a334a2107dc1ed60767`, `is_rolled_back: false`, commit `914e1c2` (`NATIVE-AUTO-1`) |
| Embedded `shorebird.yaml` (`0.220.53+2053`) | `app_id` + `patch_public_key` only (NO `channel` override, NO `auto_update: false`) |
| Signing cert SHA-256 (v2/v3) | `1E:A0:90:49:3F:4D:8E:06:A7:7A:54:26:F2:8C:CF:BA:76:4B:8D:DA:09:E5:97:95:8C:7B:A2:2F:28:5D:16:12` (`CN=ExaHub, OU=Release, O=ExaHub, L=Ghardaia, ST=Ghardaia, C=DZ`) |
| Live `assetlinks.json` | HTTP `200`, exact SHA-256 match (`https://www.saoudi.online/.well-known/assetlinks.json`) |
| QA Base Release (preserved) | `0.220.48+48` (ID `1121629`, `versionCode=48`, `dart_define_track=staging`) |
| QA Patches (`0.220.48+48`) | P1 `990889` (`74,092` B), P2 `990921` (`74,035` B, `is_rolled_back: true`), P3 `991060` (`164,709` B), P4 (`275,263` B) |
| Stable track publication | **NONE** (`0` patches on `stable`) |
| Final phone state (Redmi Note 8 Pro) | Clean production **`0.220.53+2053`** (`userId=10861`, `firstInstallTime=2026-12-30 20:57:05`, `Active default network: 129`, then unplugged) |

Historical releases untouched: `1.0.0+3` (`1111318`, `active`, `3.50.4`), `1.0.0+2` (`1111149`, `active`, `3.47.9`), `1.0.0+1` (`1110546`, `draft`, `3.47.9`).

---

## 2. Historical ABI, `versionCode` & Real In-Place Upgrade Proof

Inspected historical APKs on disk under `build/app/outputs/flutter-apk/` and the downloaded cloud APK:

| Artifact | `versionName` | `versionCode` | Packaged ABIs | Signer |
| --- | --- | ---: | --- | --- |
| `app-armeabi-v7a-release.apk` | `1.0.0` | `1001` | `armeabi-v7a` | **Android Debug (`55787f49...`) — NOT production** |
| `app-x86_64-release.apk` | `1.0.0` | `4001` | `x86_64` | Emulator/split build |
| `ExaHub.apk` | `0.220.33` | `33` | `arm64-v8a` | Production (`1ea09049...`) |
| `app-arm64-v8a-release.apk` | `0.220.42` | **`2042`** | `arm64-v8a` | Production (`1ea09049...`) |
| QA release (`52785288422`) | `0.220.48` | `48` | `arm64-v8a` | Production (below `2042`; QA only) |
| **Production (`52810454151`)** | **`0.220.53`** | **`2053`** | **`arm64-v8a` only** | **Production (`1ea09049...`)** |

- **No double offset verified via `apkanalyzer`:** `APP_ID=com.exahub.exahub`, `VERSION_NAME=0.220.53`, **`VERSION_CODE=2053`** (Flutter `3.50.4` `FlutterPlugin.kt:656-686` only adds `+2000` when `--split-per-abi` is used).
- **Packaged libraries (`unzip -l`):** `lib/arm64-v8a/{libapp.so, libdartjni.so, libflutter.so, libpdfium.cr.so, libpdfiumandroid.so}` only.
- **32-bit compatibility decision:** Kept `arm64-v8a` only per owner decision (consistent with commits since `1017ac0`). Because `1.0.0` `armeabi-v7a` was debug-signed (not a production student release), no evidence of signed 32-bit production users was found. Older 32-bit-only hardware is not covered by this APK.
- **Real historical in-place upgrade (`0.220.42+2042 → 0.220.53+2053`, NO uninstall):**
  - Pre-upgrade: `userId=10859`, `versionCode=2042`, `versionName=0.220.42`, `firstInstallTime=2026-12-30 19:44:55`, `Appearance: dark`, downloaded `Advanced Computing Cours` (`13 KB` offline PDF).
  - Ran `adb install -r scratch/release-0.220.53+53/.../app-release.apk` → **`Success`** (no downgrade or signing error).
  - Post-upgrade: `userId=10859`, **`versionCode=2053`**, **`versionName=0.220.53`**, **`firstInstallTime=2026-12-30 19:44:55` (unchanged!)**, `lastUpdateTime=2026-12-30 20:03:25`, App Links `Status: always : 20000020c`, cold launch `TotalTime: 1,724 ms`.
  - Persistence verified offline (`Active default network: none`): **`Appearance: dark`** survived; `Advanced Computing Cours` showed **`saved offline`** + **`Remove saved files`** and opened displaying **`Dummy PDF file`**; Wi-Fi restored after `8s`.
  - Update Panel verified clean: `Version: 0.220.53`, `Build / versionCode: 2053`, `Current patch: Base release`, `Track: stable`, `Last checked: 2026-12-30 20:04`, `You're up to date.`

---

## 3. Independent Native Automatic OTA Proof (`0.220.53+2053`, `staging` Preview)

Used the officially supported `shorebird preview --release-version 0.220.53+2053 --track staging` mechanism signed with the production keystore (via temporary `chmod 600` password files deleted immediately by `trap EXIT`).

- **Why this cleanly isolates native `auto_update: true`:** `0.220.53+2053` was compiled with `SHOREBIRD_TRACK=stable`, so Dart's `_autoCheckOnLaunch` is `false` (and `0` patches exist on `stable`). Only `shorebird preview`'s rewritten `shorebird.yaml` (`channel: staging`) enabled the native Rust updater to see `Patch 1` (`991351`, `NATIVE-AUTO-1`).
- **Observed sequence (zero taps on header update button):**
  1. `20:19:33` — Installed (`userId=10860`, `versionCode=2053`, `firstInstallTime == lastUpdateTime`).
  2. `20:19:36.050` — `updater::network: [shorebird] Sending patch check request: ... channel: staging, release_version: 0.220.53+2053, ... current_patch_number: None`.
  3. `20:19:44.846` — `Patch check response: patch_available: true, patch: Some(Patch { number: 1, hash: "088e861a...", ... })` (`8,796 ms`).
  4. `20:19:44.847` — `Patch signature is valid` → downloading `92,767` B.
  5. `20:19:52.149` — Downloaded `92,767` B (`7,298 ms`).
  6. `20:19:52.268` — Applied (`45 ms`, `base_size=6292440b`).
  7. `20:19:52.288` — **`Update thread finished with status: Update installed`**.
  8. Force-stopped & cold-relaunched (`TotalTime: 671 ms`): logcat confirmed `patches/1/dlc.vmcode` loaded with `current_patch_number: Some(1)` and `Reporting successful launch.`
  9. `App updates` panel (`native_auto_active.png`): **`Version: 0.220.53`**, **`Build / versionCode: 2053`**, **`Current patch: Patch 1`**, **`Last checked: Not checked yet`** (proving Dart never checked!), **`OTA acceptance marker: NATIVE-AUTO-1`**, `firstInstallTime == lastUpdateTime == 2026-12-30 20:19:33` (NO reinstall!).
- **Honest scope label:** This proves **native automatic updating on `staging`**; direct `stable`-track patch delivery remains untested until authorized.

---

## 4. Root-Cause Fixes & Security Hardening

1. **Offline false `upToDate` (`c0f9069`, upgraded `d7c0543`):** TCP connect probe (`api.shorebird.dev:443`, `6s` timeout, immediate `socket.destroy()`, `15s` cache window) distinguishes `offline` vs `serverUnreachable` vs `timeout`. Residual SDK limit: TLS/HTTP/captive-portal errors *after* TCP connect remain masked in `shorebird_code_push: 2.0.7`.
2. **Orphaned isolates, stale overwrites & `lastCheckedAt` (`d7c0543`):** `_trackNativeOp()` (error-safe `then(..., onError: ...)`), monotonic `_operationToken`, `_inFlightAutoFlow` + `_manualOverrideGeneration`, `checkTimeout` raised `12s → 25s`, and `lastCheckedAt` persists only on verified `upToDate`/`available`/`restartRequired`.
3. **Native `auto_update: true` launch race (`c0f9069`, `d7c0543`):** Bounded `[4s, 10s, 16s]` retries on `SHOREBIRD_UPDATE_IN_PROGRESS`.
4. **Release duplicate guard (`549aca7`):** Updated `.github/workflows/shorebird-release.yml` to compute `ANDROID_VERSION_CODE=$((2000 + 10#$BUILD_NUMBER))` and check both `pubspec` version and `X.Y.Z+20XX` in Shorebird + record `android_release_version` in `release-metadata.json`.
5. **Production Environment Protection & credential scope:** Both `production-release` and `production-promote` enforce `required_reviewers: [AbderrahmaneSAOUDI (66388015)]` and `custom_branch_policies: true` (`main` only) — **proven live** when run `52810454151` paused in `waiting` until owner approval. Honest limitation: `SHOREBIRD_TOKEN` and `ANDROID_KEYSTORE_*` are repo-level secrets (Shorebird Free plan lacks Enterprise Protected Tracks), so GitHub gates the *workflows*, not complete server-side credential isolation against a collaborator pushing a custom workflow.
6. **Automatic bad-patch recovery (official Shorebird guarantee):** Patches that fail to load into the Dart runtime are automatically marked bad and rolled back to the previous working patch/base release; severe Dart startup crashes occurring *before* update checks may crash too fast for remote rollback (recovery: store update, reinstall, or clear app data).

---

## 5. GitHub Actions Cloud Runs

| Workflow | Run ID | Commit | Result | Duration | URL |
| --- | --- | --- | --- | ---: | --- |
| `CI` | `52777791260` | `18c4538` | `success` | `1m58s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52777791260 |
| `CI` | `52782159936` | `a29ccdc` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52782159936 |
| `CI` | `52785287037` | `d899fed` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785287037 |
| `CI` | `52787380959` | `14fdad1` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787380959 |
| `CI` | `52797555030` | `c0f9069` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797555030 |
| `CI` | `52800261817` | `42d257c` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52800261817 |
| `CI` | `52804996204` | `d7c0543` | `success` | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52804996204 |
| `CI` | `52829901031` | `549aca7` | **`success`** | — | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52829901031 |
| `Shorebird Android Base Release` | `52784773072` | `d253bae` | `failure` (`account whoami`) | `23s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52784773072 |
| `Shorebird Android Base Release` | `52785031161` | `f84b350` | `failure` (`auth status`) | `20s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785031161 |
| `Shorebird Android Base Release` (QA) | `52785288422` | `d899fed` | **`success`** (`0.220.48+48`, ID `1121629`) | `6m4s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52785288422 |
| **`Shorebird Android Base Release` (Prod)** | **`52810454151`** | **`ad0e7c2`** | **`success`** (`0.220.53+2053`, ID `1121962`) | owner-approved | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52810454151 |
| `Shorebird Patch (Staging)` | `52786823609` | `fe40f19` | `failure` (`--target-platform` pos.) | `1m46s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52786823609 |
| `Shorebird Patch (Staging)` (`dry_run`) | `52787382090` | `fe40f19` | **`success`** | `4m56s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52787382090 |
| `Shorebird Patch (Staging)` (QA P1) | `52790004262` | `fe40f19` | **`success`** (`74,092` B) | `4m34s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52790004262 |
| `Shorebird Patch (Staging)` (QA P2) | `52791549201` | `b6c2190` | **`success`** (`74,035` B) | ~`4m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52791549201 |
| `Shorebird Rollback Patch` (QA P2) | `52793876182` | `main` | **`success`** | <`1m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52793876182 |
| `Shorebird Patch (Staging)` (QA P3) | `52797671356` | `c0f9069` | **`success`** (`164,709` B) | `5m16s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52797671356 |
| `Shorebird Patch (Staging)` (QA P4) | `52804998107` | `d7c0543` | **`success`** (`275,263` B) | `5m44s` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52804998107 |
| **`Shorebird Patch (Staging)` (`0.220.53` P1)** | **`52813930326`** | **`914e1c2`** | **`success`** (**`92,767` B**) | ~`5m` | https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52813930326 |

---

## 6. Bandwidth & Patch Size Report

| Metric | Value | Measurement method | Status |
| --- | --- | --- | --- |
| Historical APK (`0.220.42+2042` arm64) | `11,679,109` B (`11.14 MiB`) | `stat -c '%s'` | MEASURED |
| QA Base APK (`0.220.48+48` arm64) | `11,926,693` B (`11.37 MiB`) | CI artifact | MEASURED |
| **Production Base APK (`0.220.53+2053` arm64)** | **`11,934,705` B (`11.38 MiB`)** | `stat -c '%s'` (`exahub-release-0.220.53+53-apk` zip `11,865,001` B) | MEASURED |
| Cached preview AAB (`0.220.53+2053`) | `~23 MiB` (`177.8s` download once) | `shorebird preview` cache (`ls -lh`) | MEASURED |
| QA `0.220.48` P1 / P2 / P3 / P4 | `74,092` / `74,035` / `164,709` / `275,263` B | Shorebird API | MEASURED |
| **`0.220.53+2053` `Patch 1` (`NATIVE-AUTO-1`)** | **`92,767` B (`90.59 KiB`)** | Shorebird API + device log (`-66.3%` vs QA P4!) | MEASURED |
| Local Git payload (`fe40f19` / `b6c2190` / `c0f9069` / `d7c0543` / `914e1c2` / `549aca7`) | `884` / `795` / `2,783` / `9,251` / `877` / `990` B | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Total developer OS upload bytes | `NOT MEASURED` | Git payload != full TCP/TLS/OS traffic | NOT MEASURED |
| Local binary upload bytes | `0` B | Zero APKs/AABs/patches uploaded locally | MEASURED |
| QA `Patch 1` device RX / TX / combined | `86,123` / `6,444` / `92,567` B | `dumpsys netstats detail` UID `10857` delta | MEASURED |
| `0.220.53` `Patch 1` total UID `10860` RX / TX | `114,640` / `11,181` B (`125,821` B combined) | Includes initial launch catalog + check + `92,767` B patch | MEASURED |
| Update-check overhead (per manual check) | `~832` B rx + `~580` B tx (`~1.41 KB`) | UID `10857` delta across 3 checks | MEASURED |
| Download-only savings (`QA P1` RX vs QA APK) | `99.28%` | `(1 - 86,123 / 11,926,693) × 100` | CALCULATED |
| Combined-network ratio (`QA P1` RX+TX vs QA APK) | `99.22%` | `(1 - 92,567 / 11,926,693) × 100` | CALCULATED |
| Artifact ratio (`0.220.53` P1 vs Prod APK) | `99.22%` | `(1 - 92,767 / 11,934,705) × 100` (not wire bytes) | CALCULATED |
| Git payload vs APK ratio (`914e1c2` vs Prod APK) | `99.99%` | **Not** measured total developer network saving | CALCULATED |

---

## 7. Performance & Automated Verification

- **Redmi Note 8 Pro cold launches (`am start -W`):** `0.220.42+2042`: `3,436 ms`; `0.220.53+2053` after upgrade: `1,724 ms`; `0.220.53+2053` with `Patch 1` active: **`671 ms`**; clean `0.220.53+2053` install: `1,642 ms`.
- **QA `0.220.48` memory/animation retained:** `TOTAL PSS` `201,386 KB → 202,195 KB` (`P3`); `P1` download `961 ms` / apply `47 ms`; `0.220.53` `P1` download `7,298 ms` / apply `45 ms`.
- **Automated suite (`0.220.54`):** `dart format` (`26` files, `0` changed), `flutter analyze --no-fatal-infos` (`0` errors, `0` warnings, `1` pre-existing `package_names` info), **`flutter test`: `68/68` passed**, `bash -n scripts/shorebird_ops.sh`, `5/5` YAML valid, `SECRET SCAN OK`, cloud `CI` `52829901031` `success`.

---

## 8. Individual Acceptance Matrix (102 Criteria)

| # | Criterion | Status | Evidence |
| ---: | --- | --- | --- |
| 1 | Existing project instructions audited | `PASS` | `AGENTS.md`, `.agents/rules/git-workflow.md` |
| 2 | Current repository state verified | `PASS` | `git status`, `git log` |
| 3 | Existing Shorebird App ID audited | `PASS` | `4b872693-d467-439a-8e17-0ca46a537883` |
| 4 | Duplicate Shorebird application avoided | `PASS` | Same App ID reused |
| 5 | Correct Shorebird configuration | `PASS` | `shorebird doctor`, clean embedded `shorebird.yaml` |
| 6 | Official updater integrated | `PASS` | `shorebird_code_push: 2.0.7` (latest) |
| 7 | Flutter compatibility verified | `PASS` | Flutter `3.50.4` (`6ca4322a...`) |
| 8 | Versioning compatibility verified | `PASS` | Real APK `VERSION_CODE=2053` (`2000 + 53`, no double offset) + `549aca7` guard |
| 9 | Signing requirements verified | `PASS` | `apksigner` `1ea09049...` matches `0.220.42` & live `assetlinks.json` |
| 10 | Existing owner changes preserved | `PASS` | Clean worktree; unrelated `refactor/code-optimization` untouched |
| 11 | Header update button implemented | `PASS` | `update_header_button.dart` |
| 12 | Existing header design preserved | `PASS` | `upgrade_53_home_dark.png` |
| 13 | Liquid Glass panel implemented | `PASS` | `update_panel.dart` |
| 14 | Opening animation verified | `PASS` | `baseline_panel_light.png`, `gfxinfo` |
| 15 | Closing animation verified | `PASS` | Scrim tap & back key verified |
| 16 | Light theme verified | `PASS` | `native_auto_active.png` |
| 17 | Dark theme verified | `PASS` | `upgrade_53_panel.png` |
| 18 | Accessibility verified | `PASS` | Tooltips, semantics, narrow RTL 1.4x widget test |
| 19 | Accurate update status verified | `PASS` | Real UI states across QA P1–P4 and `0.220.53` |
| 20 | Pending patch status verified | `PASS` | `manual_a_pending.png` (`Base release` + `Pending Patch 1`) |
| 21 | No fabricated progress or size displayed | `PASS` | Widget test + screenshots |
| 22 | Real Shorebird base release created | `PASS` | Production **`0.220.53+2053`** ID **`1121962`** (`52810454151`) + QA `1121629` |
| 23 | Correct physical-device installation | `PASS` | Redmi Note 8 Pro (`arm64-v8a`) |
| 24 | Updater availability verified | `PASS` | Device logcat + live patch checks on both releases |
| 25 | Real staging patch published | `PASS` | `0.220.48` P1–P4 + **`0.220.53` P1 (`52813930326`)** |
| 26 | Manual patch detection verified | `PASS` | `manual_a_available.png` |
| 27 | Manual patch download verified | `PASS` | `961 ms`, `74,092` B, signature valid |
| 28 | Pending patch number verified | `PASS` | `manual_a_pending.png` (`Patch 1`) |
| 29 | Running patch verified after restart | `PASS` | `manual_a_active.png` (`Patch 1`) & `native_auto_active.png` (`Patch 1`) |
| 30 | Visible code change delivered via OTA | `PASS` | `MANUAL-A` (manual) & `NATIVE-AUTO-1` (native auto staging) |
| 31 | Second real patch published | `PASS` | `Patch 2` (`52791549201`) |
| 32 | Automatic detection verified | `PARTIAL` | **Native `auto_update: true` proven on `staging`** (`preview`, `Last checked: Not checked yet`); direct `stable` track NOT tested |
| 33 | Automatic download verified | `PARTIAL` | **Native `auto_update: true` downloaded `92,767` B on `staging`** (`20:19:44–52`); direct `stable` track NOT tested |
| 34 | Automatic patch activation verified | `PARTIAL` | **Native `Patch 1` activated after cold start** (`671 ms`, `NATIVE-AUTO-1`); direct `stable` track NOT tested |
| 35 | No APK reinstall during primary OTA tests | `PASS` | `firstInstallTime == lastUpdateTime == 2026-12-30 20:19:33` (`0.220.53` P1) & `0.220.48` tests |
| 36 | Base version remained unchanged | `PASS` | `0.220.53` (`0.220.48` in QA) |
| 37 | Android versionCode remained unchanged | `PASS` | `2053` (`48` in QA) |
| 38 | Clean-install patch behavior verified | `PASS` | Clean install skipped QA `P1`, downloaded QA `P2` only |
| 39 | Duplicate request prevention | `PASS` | Single-flight unit tests + repeated panel opens |
| 40 | Concurrent request protection | `PASS` | `_inFlightCheck`, `_inFlightDownload`, `_inFlightNativeOp`, `_inFlightAutoFlow` |
| 41 | Offline behavior | `PASS` | `p4_exahub_offline_tcp.png` (`No internet connection.`, `lastCheckedAt` preserved) |
| 42 | Slow-network behavior | `PARTIAL` | Observed live `8.8s` check / `7.3s` download (`0.220.53`) and `12s` timeout (`0.220.48`); raised to `25s`; no synthetic shaping |
| 43 | Connectivity restoration | `PASS` | Wi-Fi restored → `Retry` → `You're up to date.` |
| 44 | Interrupted-download recovery | `NOT TESTED` | No AVD system images or `mitmproxy` on host; unrooted phone |
| 45 | Safe restart behavior | `PASS` | No forced restarts; clear close/reopen copy |
| 46 | Real staging rollback | `PASS` | Run `52793876182` reverted `Patch 2 → Base release` |
| 47 | Automatic bad-patch crash recovery | `NOT TESTED` | Official Shorebird load-failure guarantee documented; crashing patch not pushed |
| 48 | Pending patch behavior | `PASS` | Zero re-downloads; `restartRequired` persists until restart |
| 49 | No uncontrolled retry loop | `PASS` | Bounded `[4s, 10s, 16s]` + `6h` cooldown |
| 50 | No unnecessary repeated downloads | `PASS` | `preNext != preCurrent` short-circuit + reachability cache |
| 51 | Preferences preserved during OTA | `PASS` | Dark mode & `lastCheckedAt` preserved across OTA **and** `0.220.42 → 0.220.53` upgrade |
| 52 | Favorites preserved during OTA | `NOT APPLICABLE` | ExaHub has no Favorites feature |
| 53 | Downloaded PDFs preserved during OTA | `PASS` | `Advanced Computing Cours` (`13 KB`) survived both `QA P3→P4` **and** `0.220.42 → 0.220.53+2053` upgrade offline |
| 54 | Catalog behavior preserved | `PASS` | Live `FST → MI → M2 → S1 → Advanced Computing` |
| 55 | Existing application navigation preserved | `PASS` | Verified live + widget tests |
| 56 | Existing authentication preserved | `NOT TESTED` | Requires interactive owner GitHub OAuth |
| 57 | OAuth flow preserved | `NOT TESTED` | Requires interactive owner GitHub OAuth |
| 58 | App Links preserved | `PARTIAL` | `assetlinks.json` HTTP 200 exact SHA-256; verified `always : 20000020c` (upgrade) & `20000020d` (preview); final clean install transiently showed `ask` during Wi-Fi transition (unplugged before re-check) |
| 59 | Admin screen access preserved | `NOT TESTED` | Interactive login not performed |
| 60 | Existing offline academic functionality preserved | `PASS` | `upgrade_53_pdf_offline.png` (`Dummy PDF file`, `Active default network: none`) |
| 61 | GitHub Actions CI workflow implemented | `PASS` | `.github/workflows/ci.yml` |
| 62 | Cloud-based base release workflow implemented | `PASS` | `.github/workflows/shorebird-release.yml` (fixed `+2000` guard in `549aca7`) |
| 63 | Cloud-based staging patch workflow implemented | `PASS` | `.github/workflows/shorebird-patch-staging.yml` |
| 64 | Real CI workflow execution verified | `PASS` | Runs `52810454151`, `52813930326`, `52829901031` + QA runs |
| 65 | Real cloud-to-Shorebird publication verified | `PASS` | Releases `1121629`, `1121962` + Patches |
| 66 | No unnecessary local binary upload | `PASS` | `0` bytes local binary upload |
| 67 | Git transport size measured | `PASS` | `884`, `795`, `2,783`, `9,251`, `877`, `990` B (`git push -v`) |
| 68 | Required local artifact downloads minimized | `PASS` | Single `arm64` APK zip + single preview AAB cached & reused |
| 69 | CI authentication secured | `PASS` | Least-privilege bot `github-actions[bot]` |
| 70 | Signing credentials secured | `PASS` | GitHub Secrets, `chmod 600`, `always()` / `trap EXIT` cleanup |
| 71 | CI cache strategy verified | `PASS` | Shorebird/Flutter `~968 MiB` restored at `209.8 MB/s` |
| 72 | Stable promotion protected | `PASS` | Live `waiting` gate proven (`52810454151`); `required_reviewers: AbderrahmaneSAOUDI`, `main`-only, QA `0.220.48+48` blocked |
| 73 | Rollback workflow verified | `PASS` | `shorebird-rollback.yml` run `52793876182` |
| 74 | No automatic stable publication on push | `PASS` | All publish workflows `workflow_dispatch` only |
| 75 | No unexpected paid service activated | `PASS` | Free tier GitHub + Shorebird |
| 76 | Base APK size measured | `PASS` | `11,934,705` B (`0.220.53+2053`) / `11,926,693` B (`0.220.48+48`) |
| 77 | Comparable APK size measured | `PASS` | `0.220.42+2042` arm64: `11,679,109` B |
| 78 | Manual patch size measured | `PASS` | `74,092` B (`0.220.48` P1) |
| 79 | Automatic patch size measured | `PASS` | **`92,767` B (`0.220.53` P1)** / `74,035` B (`0.220.48` P2) |
| 80 | Final candidate patch size measured | `PASS` | `0.220.53` P1: `92,767` B (`90.59 KiB`, well under `250 KiB` target) |
| 81 | Actual device download bytes measured | `PASS` | `QA P1`: `86,123` B RX / `6,444` B TX; `0.220.53 P1` total UID: `114,640` B RX / `11,181` B TX |
| 82 | Developer local upload limitation documented | `PASS` | Git payload measured; total OS bytes `NOT MEASURED` |
| 83 | Developer local download measured | `PASS` | `11,865,001` B prod zip + `11,857,289` B QA zip + `~23 MiB` preview AAB (cached) |
| 84 | Actual bandwidth savings calculated | `PASS` | Section 6 |
| 85 | Update-check overhead measured | `PASS` | `~832` B rx + `~580` B tx (`~1.41 KB`/check) |
| 86 | Startup performance measured | `PASS` | Section 7 |
| 87 | Memory performance measured | `PASS` | `201,386 KB` → `202,195 KB` (`QA P3`) |
| 88 | Significant regressions investigated | `PASS` | Offline false `upToDate`, launch race, orphan isolate, `lastCheckedAt`, `+2000` release guard |
| 89 | Patch size optimization reviewed | `PASS` | Baking fixes into `0.220.53+2053` dropped patch size from `268.81 KiB` → **`90.59 KiB`** |
| 90 | No functionality sacrificed for size | `PASS` | Full UI, shaders, PDF, auth intact |
| 91 | Existing automated tests passed | `PASS` | `47/47` existing passed |
| 92 | New automated tests passed | `PASS` | `21/21` update/regression tests passed (`68/68` total) |
| 93 | Final clean staging candidate published | `PARTIAL` | QA `0.220.48` `P4` (`d7c0543`) was clean; `0.220.53` `P1` (`991351`) on `staging` holds `NATIVE-AUTO-1` QA marker (NOT `stable`); `main` is completely clean |
| 94 | Exact final candidate verified on phone | `PASS` | Clean production `0.220.53+2053` (`Base release`, `stable`, zero QA markers) installed (`20:57:05`) |
| 95 | Temporary test markers removed | `PASS` | Zero `MANUAL-A` / `AUTO-B` / `NATIVE-AUTO-1` in `main` or installed phone APK |
| 96 | Production default track verified | `PASS` | `stable` default in code, `shorebird.yaml`, & `shorebird-release.yml` |
| 97 | No unauthorized stable promotion | `PASS` | `0` patches on `stable` |
| 98 | No credentials exposed | `PASS` | Secret scan clean; `tmp-ks` deleted via `trap EXIT` |
| 99 | Documentation completed | `PASS` | This file |
| 100 | Final local & remote Git state verified | `PASS` | `main` synced with `origin/main` |
| 101 | Final phone installation state verified | `PASS` | `0.220.53+2053` (`userId=10861`, `20:57:05`, Wi-Fi ON, then unplugged) |
| 102 | Future developer workflow documented | `PASS` | Section 9 below |

---

## 9. Verified Future Developer Workflow

1. **Academic content changes:** Update via `exahub-admin` / `exahub-data` (no APK, no patch).
2. **Ordinary Dart-only change:** Edit → `flutter test` → commit & `git push origin main` → `./scripts/shorebird_ops.sh trigger-staging 0.220.53+2053 "<desc>" stable`.
3. **Inspect cloud runs & patch size:** `./scripts/shorebird_ops.sh runs 10` and `./scripts/shorebird_ops.sh info 0.220.53+2053 <patch>`.
4. **Device staging test:** `shorebird preview --release-version 0.220.53+2053 --track staging --ks ...` (or manual QA build).
5. **Controlled promotion to `stable` (requires owner approval in GitHub `production-promote`):** `./scripts/shorebird_ops.sh promote 0.220.53+2053 <patch> [rollout]`.
6. **Rollback specific patch (requires approval in `production-promote`):** `./scripts/shorebird_ops.sh rollback 0.220.53+2053 <patch>`.
7. **Native changes requiring a new base release (`stable`, `versionCode = 2000 + build`, requires approval in `production-release`):** `./scripts/shorebird_ops.sh trigger-release apk stable`.
