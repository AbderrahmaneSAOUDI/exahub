# Phase 2.0 — Mobile Authentication & Authorization Foundation (Android)

Companion mobile documentation for `exahub-admin/project-docs/phase-2.0-mobile-auth-and-authz.md`.

> Status update: See [phase-2.0.1-mobile-auth-lifecycle.md](phase-2.0.1-mobile-auth-lifecycle.md) for cold/warm-start App Links coordination, transient-outage refresh preservation, and current production readiness (`BLOCKED` pending Neon `DATABASE_URL` and root `/.well-known/assetlinks.json`).

## Changes in `exahub`

- Replaced custom scheme `exahub://admin-auth/callback` with verified HTTPS Android App Link:
  `https://www.saoudi.online/exahub-admin/auth/mobile/callback` (`android:autoVerify="true"` in `android/app/src/main/AndroidManifest.xml`).
- Updated `lib/features/admin/data/admin_api_client.dart` to:
  - Enforce strict HTTPS App Link validation (`isAdminAuthCallbackUri`).
  - Send `code_challenge_method=S256` with PKCE `state` and `code_challenge`.
  - Store short-lived `accessToken`, rotating `refreshToken`, `sessionId`, `role`, and `permissions` securely via `flutter_secure_storage`.
  - Perform single-flight token refresh (`POST /api/v1/auth/mobile/refresh`) on `401` and revoke sessions server-side (`POST /api/v1/auth/mobile/logout`) on sign-out.
  - Keep public student catalog browsing (`CatalogService`) completely independent of admin auth headers.
- Added unit tests in `test/admin_api_client_test.dart`.

## External Prerequisites Before Production Mobile Sign-In

1. Host `https://www.saoudi.online/.well-known/assetlinks.json` on the root site with package `com.exahub.exahub` and the release signing certificate SHA-256 fingerprint.
2. Provision the private PostgreSQL auth store (`DATABASE_URL`) and run `0001_auth_and_rbac.sql` in `exahub-admin`.
3. Verify on device: `adb shell pm get-app-links com.exahub.exahub`.
4. Do not enable contributor accounts until Phase 2.3 completes server-side catalog-resolved scope enforcement and audit persistence.
