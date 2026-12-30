# Phase 2.0.1 — Production Mobile Authentication Lifecycle (Android)

**Phase 2.0.1 closed on 2026-12-30.** Native Android acceptance passed on `Redmi_Note_8_Pro` with `0.220.37+37` (`de8d692`) and Admin `bccacd9`. The final web checks passed on Admin `cc605fb`. See the [production acceptance record](https://github.com/AbderrahmaneSAOUDI/exahub-admin/blob/674222d851cf52f5a924e691c333a480707a1276/project-docs/phase-2.0.1-production-mobile-auth.md).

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

## Live Android verification on 2026-12-30
- Public `https://www.saoudi.online/.well-known/assetlinks.json` returns HTTP `200`, `application/json`, no redirect (`saoudi_website` `b21f49b`).
- At the time of Android acceptance, `exahub-admin` ran `bccacd9` (`v0.3.48`) with verified Neon bindings (`exahub-auth` prod / `exahub-auth-staging` preview).
- Android 11 App Links verified: `Status: always : 200000000`, `resolve-activity` resolves directly to `com.exahub.exahub/.MainActivity`.
- The owner signed in, returned automatically to Admin and exchanged the code. The session persisted in Production and survived restart. After natural 15-minute expiry, the app rotated the refresh token (`prev_refresh_count=1`, `last_seen_at=08:43:34Z`). Logout revoked the session at `08:44:18Z` with reason `user_logout`.
- Temporary plaintext `env-exahub-auth.txt` and `env-exahub-auth-staging.txt` were removed.

## Web acceptance on 2026-12-30 (UTC)

- **Owner login passed.** The phone browser received an owner session at `10:08:45`. Reopening Overview at `10:12:46` displayed five populated statistics. The dashboard and statistics endpoints returned `200`. In the same browser, `/api/v1/session` returned `200` with `authenticated=true`, `role=owner` and `authMethod=cookie`. The account matched the page header.
- **Non-owner rejection passed, confirmed by the project owner.** A different GitHub account saw “This GitHub account is not on the ExaHub Admin allowlist.” The callback at `10:08:53` was followed by a return to login. The owner confirmed the message because production logs omit the error parameter.

The native token lifecycle results apply to `0.220.37+37`. The browser checks used the separate web cookie session.
