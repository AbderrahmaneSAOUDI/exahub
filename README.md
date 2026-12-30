# ExaHub

ExaHub is a free Flutter/Android application for browsing, downloading, and viewing university exam materials (`Cours`, `TD`, `TP`) and their solutions offline. Academic data is served from the public GitHub repository `AbderrahmaneSAOUDI/exahub-data` (`catalog.json` + PDFs) with no Firebase runtime dependency.

## Implemented Architecture

- **Student catalog (offline-first):** Fetches `catalog.json` via the GitHub Contents API (`api.github.com`) with automatic fallback to `raw.githubusercontent.com` on HTTP `429` or `403` rate-limit responses, caches locally as `catalog_cache.json`, and falls back to bundled `assets/mock_catalog.json`.
- **PDF caching & viewer:** `PdfDownloadService` validates PDF headers, verifies SHA-256 digests and strong ETags, deduplicates concurrent downloads, reconciles removed items, and cleans up orphan metadata. `PdfViewerScreen` renders PDFs offline with `flutter_pdfview` and provides inline error/re-download recovery on `onError`.
- **In-app Admin (Phase 2.0.1):** Uses GitHub OAuth Authorization Code + PKCE S256 via `https://www.saoudi.online/exahub-admin/auth/mobile` and verified Android App Links (`app_links` + `flutter_deeplinking_enabled=false`). Tokens stay in `FlutterSecureStorage` with `android:allowBackup="false"`, short-lived Bearer JWTs, rotating refresh tokens, and fail-closed defaults.
- **UI:** Custom Liquid Glass design system (`lib/app/liquid_glass.dart`, `shaders/liquid_glass_ambient.frag`) with light/dark themes and reduced-motion support.

## Verification Commands

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
```

## Notes

- Application ID: `com.exahub.exahub`
- Release metadata and Phase 2.0.1 records live in `project-docs/`.
- See `AGENTS.md` and `.agents/rules/git-workflow.md` for repository conventions and versioning (`0.days.prompts+prompts`).
- Shorebird configuration lives in `shorebird.yaml`; verify Flutter/Shorebird SDK alignment before creating releases.
