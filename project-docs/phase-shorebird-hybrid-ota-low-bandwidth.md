# Phase — Shorebird Hybrid OTA, Low-Bandwidth CI/CD & Acceptance Report

**Date:** 2026-12-30  
**Repository:** `AbderrahmaneSAOUDI/exahub` (PUBLIC)  
**Branch:** `main`  
**Implementation Commit:** `18c4538f61e607bf650df1eeb58773059bee7394` (`0.220.43+43`)  
**Executive Verdict:** **`NOT READY`** — Core implementation, unit/widget tests, cloud CI, and Shorebird dry-run release build are verified. Real Shorebird base release registration, cloud-to-Shorebird patch publication, real physical-device OTA delivery (manual, automatic, clean-install, persistence, offline/recovery, rollback) are **BLOCKED** pending external prerequisites listed below.

---

## 1. Verified Initial State

| Item | Verified value |
| --- | --- |
| Previous HEAD commit | `bc7de38` (`0.220.42: Upgrade Gradle to 9.5.0, AGP to 9.3.1, and Kotlin to 2.4.20`) |
| Previous `pubspec.yaml` version | `0.220.42+42` (`versionCode = 42`) |
| Package ID | `com.exahub.exahub` |
| ABI packaging | `arm64-v8a` only (`packaging.jniLibs.excludes` excludes `armeabi-v7a` and `x86_64`) |
| Local Flutter (on PATH) | `3.50.2` (Dart `3.14.2`) |
| Shorebird CLI | `1.6.162` |
| Shorebird Flutter | `3.50.4` (`6ca4322a606c51d0dc77c709144e9cf9fa49b0fd`, cached locally) |
| Shorebird account / org | `abderrahmane.saoudi.26@gmail.com` / org `55794` |
| Shorebird plan | `free` (0 of 5,000 patch installs used, overage limit `0`) |
| Existing Shorebird App ID | `4b872693-d467-439a-8e17-0ca46a537883` (`ExaHub`) — reused |
| Historical Shorebird releases | `1.0.0+3` (`1111318`, active, `3.50.4`, 0 patches), `1.0.0+2` (`1111149`, active, `3.47.9`), `1.0.0+1` (`1110546`, draft, `3.47.9`) |
| Signing keystore | Local `android/app/upload-keystore.jks` + `android/key.properties` (gitignored), alias `exahub`, SHA-256 `1E:A0:90:49:3F:4D:8E:06:A7:7A:54:26:F2:8C:CF:BA:76:4B:8D:DA:09:E5:97:95:8C:7B:A2:2F:28:5D:16:12`, valid until `2054-05-13` |
| GitHub Actions initial state | Empty `.github/workflows/`, no secrets, no variables, no environments |
| Connected Android devices | None (`adb devices -l` empty, no USB phone attached, `~/.android/avd/` empty) |
| Baseline automated tests | `47/47` passed (`flutter test --no-pub -r compact`) |

---

## 2. Architecture Decisions

### Three-layer hybrid update model
- **Layer A — Academic content:** Existing GitHub Contents API / raw fallback sync (`exahub-data`) remains unchanged. Adding exams/solutions/PDFs requires zero APK releases and zero Shorebird patches.
- **Layer B — Shorebird Code Push:** Added `shorebird_code_push: ^2.0.7` (only transitive deps: `ffi`, `meta`). Reused existing `shorebird.yaml` App ID `4b872693-d467-439a-8e17-0ca46a537883`.
- **Layer C — Full base release:** Required for native/engine/plugin/manifest/signing changes. Zero fake backend or APK download endpoint was invented.

### `auto_update: true` (native Shorebird) + Dart `AppUpdateController`
- **Selected:** Keep `auto_update: true` in `shorebird.yaml`.
  - **Why:** Shorebird docs confirm that with `auto_update: false`, a patch that crashes during Dart startup before calling `checkForUpdate()` can lock devices out of receiving a server-side rollback. Keeping native `auto_update: true` protects `stable` users with native background updates and rollback discovery.
  - **Known limitation (honest UI):** Native `auto_update: true` cannot be paused or restricted to Wi-Fi-only from Dart. No cosmetic toggle switches were added.
  - **Track isolation:** `UpdateTrackConfig.configuredTrack` defaults to `stable` (overridable only at build time via `--dart-define=SHOREBIRD_TRACK=staging` for QA builds).
  - **Zero redundant launch requests:** On `stable`, `AppUpdateController.initialize()` only reads local `current` / `next` patch numbers (0 network bytes). Manual checks always work with single-flight coalescing. Resume checks enforce a `6h` cooldown and bounded exponential backoff (`1m → 5m → 15m → 60m`).
  - **No fake metrics:** Update UI never displays fabricated download percentages, patch sizes, speeds, ETAs, or changelogs. Uses indeterminate indicators while checking/downloading.

### CI/CD Authentication on Free Plan
- Keyless GitHub OIDC trust rules require Business/Enterprise plans on Shorebird.
- Created least-privilege organization service account: `github-actions` (`github-actions[bot]`, ID `68357`, role `developer`, org `55794`).
- `SHOREBIRD_TOKEN` secret must hold an API key generated for `github-actions[bot]` in the Shorebird Console.

---

## 3. Implemented Files

- `android/app/src/main/kotlin/com/exahub/exahub/MainActivity.kt` — Read-only `MethodChannel("com.exahub.exahub/app_info")` returning OS-verified `packageName`, `versionName`, and `versionCode` (zero extra deps/permissions).
- `lib/features/updates/data/app_update_service.dart` — `UpdateTrackConfig`, `AppInfoProvider`, `UpdateProvider` interface, `ShorebirdUpdateProvider`, `UpdateMetadataStore` (reusing `FlutterSecureStorage`).
- `lib/features/updates/data/app_update_controller.dart` — Single-flight `ChangeNotifier` state machine with cooldown, backoff, timeout, offline handling, re-read verification after `update()`, and disposal safety.
- `lib/features/updates/presentation/update_header_button.dart` — Liquid Glass header orb with state indicators (hidden when idle/upToDate, spinner when busy, blue/green/burgundy dots for available/restartRequired/error).
- `lib/features/updates/presentation/update_panel.dart` — Compact `LiquidGlassBottomSheet` reusing existing opening/closing animations, theme styling, RTL directionality, and accurate status copy.
- `lib/main.dart`, `lib/features/catalog/presentation/browse_screen.dart` — Wired non-blocking startup init, resume hook, and header button without redesigning existing controls.
- `test/app_update_test.dart` — 15 unit & widget tests covering state transitions, concurrency, offline/backoff/timeout, disposal, dark panel, and narrow RTL large-text header.
- `.github/workflows/ci.yml` — Format, analyze, test, secret scan on push/PR (no publication).
- `.github/workflows/shorebird-release.yml` — Manual `workflow_dispatch` Android base release with duplicate-release check, checksum, metadata JSON, `production-release` environment, and `always()` credential cleanup.
- `.github/workflows/shorebird-patch-staging.yml` — Manual `workflow_dispatch` patch to `staging`/`beta` (`stable` blocked).
- `.github/workflows/shorebird-promote.yml` — Manual `workflow_dispatch` promoting exact verified patch via `shorebird patches promote`.
- `.github/workflows/shorebird-rollback.yml` — Manual `workflow_dispatch` rolling back exact patch via `shorebird patches rollback --require-change`.
- `scripts/shorebird_ops.sh` — Safe developer CLI wrapper validating `app_id` and prerequisites.

**CLI flags verified against Shorebird `1.6.162`:**
- `shorebird release android` and `shorebird patch android` do **not** accept `--app-id` (they read `shorebird.yaml`). Fixed in both workflows.
- `--json` outputs `Starting.../Done...` before JSON and wraps payloads under `.data.releases` / `.data.patches`. Fixed with `awk '/^\{/{flag=1} flag' | jq`.

---

## 4. Verification Evidence

### Local checks (Shorebird Flutter `3.50.4`)
| Command | Exit code | Result |
| --- | ---: | --- |
| `dart format --output=none --set-exit-if-changed ...` | `0` | 7 files formatted (0 changed) |
| `flutter analyze --no-fatal-infos --no-pub` | `0` | 0 errors, 0 warnings (1 pre-existing `info`: `package_names` for `ExaHub`) |
| `flutter test --no-pub -r compact` | `0` | **`62/62` passed** (47 existing + 15 new) |
| `bash -n scripts/shorebird_ops.sh` | `0` | Valid shell syntax |
| YAML validation (`yaml.safe_load` on 5 workflows) | `0` | All 5 workflows valid |
| Secret scan on staged diff & tracked files | `0` | Clean (no `.jks`, `key.properties`, `.env`, or tokens) |
| `shorebird release android --dry-run --artifact=apk --target-platform=android-arm64` | `0` | Built AAB + APK with `0` upload bytes; `No issues detected.` |

### Cloud GitHub Actions execution
- Workflow: `CI` (`.github/workflows/ci.yml`) on commit `18c4538`
- Run ID: `52777791260`
- URL: `https://github.com/AbderrahmaneSAOUDI/exahub/actions/runs/52777791260`
- Status: **`completed / success`** in `1m50s`
- Evidence: `00:23 +62: All tests passed!`, `Secret scan passed.`, Shorebird + Flutter `3.50.4` cache saved (`1,014,758,325` bytes uploaded cloud-to-cache at `414.8 MB/s`).

### Built artifact verification (local `--dry-run`, NOT uploaded)
- APK path: `build/app/outputs/flutter-apk/app-release.apk`
- APK SHA-256: `59e4d4c476d27f5f5f25b48dd2c648f6c49ff97eb0797f2dcbdd5b69ba5a43fe`
- AAB path: `build/app/outputs/bundle/release/app-release.aab`
- AAB SHA-256: `e6960b91aa30f5067838c3c3e58709d9ec3c3693691120a7d9a0e11e83ce845c`
- Badging: `com.exahub.exahub`, `versionName='0.220.43'`, `versionCode='43'`, `native-code: 'arm64-v8a'`
- Permissions: `android.permission.INTERNET`, `com.exahub.exahub.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`
- Signer SHA-256: `1ea090493f4d8e06a77a5426f28ccfba764b8dda09e597958c7ba22f285d1612` (matches production keystore)

---

## 5. Bandwidth Report

| Metric | Value | Measurement method | Status |
| --- | --- | --- | --- |
| Previous APK size (`0.220.42+42` arm64) | `11,679,109` bytes (`11.14 MiB`) | `stat -c '%s'` on `app-arm64-v8a-release.apk` | MEASURED |
| New Shorebird base APK size (`0.220.43+43` arm64) | `12,345,845` bytes (`11.77 MiB`) | `stat -c '%s'` on dry-run `app-release.apk` (`+666,736` B / `+5.71%`) | MEASURED |
| Comparable ABI-specific APK size | `12,345,845` bytes (`11.77 MiB`) | Same arm64-only build | MEASURED |
| AAB size (`0.220.43+43`) | `23,312,417` bytes (`22.23 MiB`) | `stat -c '%s'` on dry-run `app-release.aab` | MEASURED |
| Manual staging patch size | `NOT MEASURED` | Blocked on `SHOREBIRD_TOKEN` + cloud release | BLOCKED |
| Automatic staging patch size | `NOT MEASURED` | Blocked on `SHOREBIRD_TOKEN` + cloud release | BLOCKED |
| Final candidate patch size | `NOT MEASURED` | Blocked on `SHOREBIRD_TOKEN` + cloud release | BLOCKED |
| Actual local Git upload bytes (`18c4538`) | `25,180` bytes (`24.59 KiB`) | `git push -v` (`POST git-receive-pack`) | MEASURED |
| Actual local binary upload bytes | `0` bytes | No APK/AAB/patch uploaded locally | MEASURED |
| Actual local download bytes | `NOT MEASURED` | Cached SDKs reused; `shorebird_code_push` resolved from pub.dev | NOT MEASURED |
| Cloud CI cache upload bytes | `1,014,758,325` bytes (`~967.7 MiB`) | GitHub Actions run `52777791260` log (`414.8 MB/s`) | MEASURED |
| Cloud release upload bytes | `NOT MEASURED` | Blocked on signing secrets + `SHOREBIRD_TOKEN` | BLOCKED |
| Cloud patch upload bytes | `NOT MEASURED` | Blocked on `SHOREBIRD_TOKEN` + cloud release | BLOCKED |
| Actual device OTA download bytes | `NOT MEASURED` | Blocked on physical device connection | BLOCKED |
| Update-check network overhead | `NOT MEASURED` | Blocked on physical device connection | BLOCKED |
| Interrupted transfer overhead | `NOT MEASURED` | Blocked on physical device connection | BLOCKED |
| Clean-install patch download | `NOT MEASURED` | Blocked on physical device connection | BLOCKED |
| Student download savings | `NOT MEASURED` | No real OTA patch downloaded yet | NOT MEASURED |
| Developer upload savings (push vs local APK) | `99.78%` | `(1 - 25180 / 11679109) × 100` (source push vs full APK upload) | CALCULATED |
| Estimated local upload duration (`25,180` B) | `~4.5 seconds` (est.) | Reference rate: 10 MB / 30 min (`5,555.56 B/s`) | ESTIMATED |
| Estimated local upload duration (full APK) | `~35.0 minutes` (est.) | Reference rate: 10 MB / 30 min (`5,555.56 B/s`) | ESTIMATED |

---

## 6. Performance Comparison

| Metric | Before integration | After integration | Difference | Status |
| --- | --- | --- | --- | --- |
| Application size (arm64 APK) | `11,679,109` B | `12,345,845` B | `+666,736` B (`+5.71%`) | MEASURED |
| Cold / warm startup | `NOT MEASURED` | `NOT MEASURED` | — | BLOCKED (no device) |
| Memory usage | `NOT MEASURED` | `NOT MEASURED` | — | BLOCKED (no device) |
| Header / panel animations | `NOT MEASURED` | `NOT MEASURED` | — | BLOCKED (no device) |
| Update-check / patch download duration | `NOT MEASURED` | `NOT MEASURED` | — | BLOCKED (no device) |
| Offline startup | `NOT MEASURED` | `NOT MEASURED` | — | BLOCKED (no device) |

---

## 7. Blockers Requiring Owner Action

1. **GitHub Secret `SHOREBIRD_TOKEN`:** Generate an API key for Shorebird service account `github-actions[bot]` (ID `68357`) in the Shorebird Console and add it as repository secret `SHOREBIRD_TOKEN` in `AbderrahmaneSAOUDI/exahub`.
2. **Android Signing Secrets (for cloud-only `shorebird-release.yml`):** Add `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, and `ANDROID_KEY_ALIAS` to GitHub repository secrets (or explicitly authorize uploading the local ~3 KB values via `gh secret set`).
3. **Physical Redmi Note 8 Pro:** Connect the device over USB (with USB Debugging enabled) or wireless ADB so real-device manual OTA, automatic OTA, clean-install, persistence, offline/recovery, rollback, auth/App Links, and performance tests can run.

---

## 8. Future Developer Workflow

1. **Academic content update:** Publish via `exahub-admin` / `exahub-data` (no APK, no Shorebird patch).
2. **Routine Dart-only change:** Commit → `git push origin main` → `./scripts/shorebird_ops.sh trigger-staging <release_version> "<desc>"` (builds & uploads from GitHub Actions).
3. **Verify on device:** Test the staging patch on the Redmi Note 8 Pro.
4. **Promote exact verified patch (when authorized):** `./scripts/shorebird_ops.sh promote <release_version> <patch_number> [rollout]`.
5. **Rollback specific patch:** `./scripts/shorebird_ops.sh rollback <release_version> <patch_number>`.
6. **Native / incompatible change:** Bump `pubspec.yaml`, push, run `./scripts/shorebird_ops.sh trigger-release apk`.
