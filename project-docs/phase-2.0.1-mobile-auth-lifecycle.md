# Phase 2.0.1 — Production Mobile Authentication Lifecycle (Android)

Companion Android documentation for `exahub-admin/project-docs/phase-2.0.1-production-mobile-auth.md`.

Status: **BLOCKED (external backend/App Links provisioning pending)** — Android implementation, unit/widget tests, and arm64 release APK are ready, awaiting live Neon `DATABASE_URL` and root `https://www.saoudi.online/.well-known/assetlinks.json`.

## Changes in `exahub` (`0.220.37+37`)

- **`android/app/src/main/AndroidManifest.xml`**: Added `flutter_deeplinking_enabled=false` meta-data under `.MainActivity` to prevent Flutter's built-in deep linker from interfering with `app_links` `7.2.2` on cold starts.
- **`lib/features/admin/data/admin_auth_links.dart`**: Added `AdminAuthLinkCoordinator` handling:
  - Cold-start `AppLinks().getInitialLink()` callbacks.
  - Warm-start `AppLinks().uriLinkStream` callbacks.
  - Exact-URI deduplication to prevent duplicate callback processing.
  - Buffering and routing callbacks straight to `AdminScreen` when the app was terminated or not on the Admin route.
  - Strict rejection of non-HTTPS or custom-scheme callbacks (`exahub://` remains prohibited).
- **`lib/main.dart` & `lib/features/catalog/presentation/browse_screen.dart`**: Wired `GlobalKey<NavigatorState>` and `AdminAuthLinkCoordinator` at app root so process death during browser OAuth routes straight back into `AdminScreen` while keeping student catalog browsing completely independent.
- **`lib/features/admin/data/admin_api_client.dart`**:
  - Added `AdminAuthStatus` states (`signedOut`, `connecting`, `waitingForBrowser`, `completing`, `canceled`, `serverUnavailable`, `sessionExpired`, `unauthorized`, `networkUnavailable`, `authenticated`).
  - Fixed `_performRefresh()` and `restoreSession()` so transient network errors and HTTP `503` outages **preserve** local credentials instead of logging the user out; only `401`/`403` clear stored tokens.
  - Added `_sessionEpoch` guard preventing an in-flight refresh from resurrecting a session after `signOut()`.
  - Added duplicate-callback guard (`_lastCompletedState`), `cancelPendingSignIn()`, `deviceLabel: 'ExaHub Android'`, server session payload syncing, and non-sensitive `correlationId` extraction.
- **`lib/features/catalog/presentation/admin_screen.dart`**:
  - Handles `initialAuthCallback` before `restoreSession()` on cold start without login loops.
  - Displays clear states for connecting, waiting for browser (with non-spinning Cancel action), completing, canceled, unauthorized, session expired, network unavailable, and server unavailable (showing optional `Ref: <correlationId>`).
  - Never displays raw tokens, codes, verifiers, DB errors, or stack traces.
- **`test/admin_api_client_test.dart`**, **`test/glass_test.dart`**, **`test/visual_capture_test.dart`**: Added comprehensive lifecycle, process-death, refresh preservation, single-flight refresh, logout, coordinator deduplication, and waiting-for-browser UI tests; passed `Stream<Uri>.empty()` where `app_links` platform channel is absent.

## Signing Certificate & App Links

- Application ID: `com.exahub.exahub`
- Release APK signer SHA-256 (verified on installed APK `0.220.35` and local release APK):
  `1E:A0:90:49:3F:4D:8E:06:A7:7A:54:26:F2:8C:CF:BA:76:4B:8D:DA:09:E5:97:95:8C:7B:A2:2F:28:5D:16:12`
- Connected device: `Redmi_Note_8_Pro` (Android 11 / API 30). Note `pm get-app-links` requires Android 12+; verify on Android 11 using:
  - `adb shell dumpsys package d | grep -A 5 com.exahub.exahub`
  - `adb shell am start -W -a android.intent.action.VIEW -d "https://www.saoudi.online/exahub-admin/auth/mobile/callback?error=provider_denied"`

## Remaining External Prerequisites

1. Deploy `exahub-admin` (`v0.3.47+`), provision Neon PostgreSQL, set `DATABASE_URL` in Vercel (separate prod/preview DBs), and run `pnpm db:migrate` + `pnpm db:verify`.
2. Host `/.well-known/assetlinks.json` at `https://www.saoudi.online/.well-known/assetlinks.json` (in `saoudi_website` or `saoudi-router`) with HTTP `200`, `Content-Type: application/json`, and no redirects.
3. Re-verify Android App Links on device and complete a live owner GitHub sign-in test (cold start, warm start, restart persistence, refresh, logout).
