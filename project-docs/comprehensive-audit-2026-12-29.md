# ExaHub mobile audit and release readiness — updated 2026-12-29

## Decision summary

This update fixes same-path PDF replacement detection, removes mobile GitHub
writes, retires legacy credential keys, removes FST/MI-specific display logic,
and adds local module search. The Android arm64 release build installed over
the existing Redmi Note 8 Pro installation with `adb install -r`; the app
reopened as `0.219.18` / code `18`, with the prior local signing certificate
matching. No app data was cleared.

Student browsing, hierarchy navigation, download behavior, and full animation
performance are not completely accepted on-device: a personal floating
messaging window took focus during the first navigation tap. I stopped device
interaction at that point. Host regression checks and the build passed, but
this leaves physical navigation/PDF workflow and controlled frame profiling
unverified. Native mobile administration and Shorebird publication remain
NO-GO.

## Status register

| Area | Status | Evidence / remaining boundary |
| --- | --- | --- |
| Student-facing application | PARTIALLY VERIFIED | Full Flutter tests, analyzer, arm64 release build, same-certificate in-place install, and launch passed. Physical academic navigation and PDF open/download were stopped when the floating messaging window took focus. |
| PDF cache consistency | VERIFIED (host regressions) | Strong HTTP `ETag` plus SHA-256 sidecar; same-URL replacement, URL changes, unchanged content, solution updates, deletion, interrupted/invalid responses, corruption, offline/reconnect, restart, concurrency, and refresh during download tested. Cross-project live replacement remains untested. |
| Academic hierarchy compatibility | VERIFIED (model/widget scope) | Generic `faculties → departments → years → semesters → modules → exams`; removed FST/MI display overrides. Multi-faculty and multi-department fixture round-trip and navigation tests pass. |
| Native administration | NO-GO | Direct GitHub Contents API writes and file-picker form removed; mobile now opens the authenticated web dashboard. Admin has no documented native session handoff. No native CRUD or disposable cross-project fixture was run. |
| Animation quality and performance | PARTIALLY VERIFIED | Shared motion tokens/switcher, search expansion, existing route/glass transitions and reduced-motion handling are in source and widget tests. No controlled before/after frame, jank, memory, or sustained-use profile was obtained; do not infer FPS. |
| Android release readiness | PARTIALLY VERIFIED | Release APK built, manifest inspected, signature valid, local certificate matched installed package, in-place install and launch succeeded. Physical student workflow and a production distribution channel were not verified. |
| Shorebird publication readiness | NO-GO | Local app is `0.219.18+18`; Shorebird's active Android release is `1.0.0+3`, managed signing, and Flutter revision `6ca4322a…` / 3.50.4. Local APK is Flutter 3.50.2 / revision `7ba05ddf…`. No patch was published; a new compatible release and signing/owner review would be required. |

## PDF cache revision contract

ExaHub Admin replaces a PDF while retaining its path. Mobile therefore no longer
uses path or URL equality as proof that the bytes are unchanged. It probes the
current URL with `HEAD` and a strong `ETag`; cached bytes are accepted only when
the `ETag` matches the sidecar. Every stored file is checked for a `%PDF-`
header and its SHA-256 is stored and verified locally. If `HEAD` is unavailable,
valid cached content remains available offline; when connected without a strong
`ETag`, mobile downloads and hashes the body rather than trusting an old copy.

Downloads go to a temporary file. The service validates the body and checks
revision consistency before replacing the old file. A changed ETag during the
GET triggers one retry. Failed/invalid responses leave the last valid file
intact. A confirmed HTTP 404 removes that document's cached exam/solution.
Successful fresh catalog reconciliation removes cache entries no longer
present; a catalog refresh that removes or changes an item while its download
is running prevents stale bytes from being committed. Cache metadata is local
and does not alter `catalog.json` or add schema fields.

Admin's catalog API currently exposes catalog/blob commit metadata, not a
per-PDF revision field. Strong HTTP ETag is the shared read contract where the
origin provides one; if the origin omits it, body validation and digest-based
refresh are used. The mocked local server tests exercise this contract; they do
not establish a live cross-project write/read scenario.

## Hierarchy, search, and cache identity

The app traverses the hierarchy supplied by the catalog. FST and MI are no
longer substituted with app-owned English labels. Existing IDs and serialized
fields remain unchanged. Module search expands in place and filters document
title and academic year within the selected category. Search expansion uses the
shared motion duration and becomes immediate when reduced motion is requested.

The current mock catalog has 30 exam records and 30 unique exam IDs. The mobile
cache filename remains keyed by the canonical document ID; no ID collision was
found in that fixture. The service validates IDs before using them as filenames.

## Administration and credential handling

`github_catalog_service.dart` and the native write form were removed, along
with the now-unused `file_picker` dependency. The mobile screen offers a
system-browser link to `https://www.saoudi.online/exahub-admin/`; sign-in and
writes remain on the Admin server. There is no cookie copying, token-bearing
deep link, native token, or fake local persistence. Widget tests verify the
route and browser-launch failure message.

At app startup, ExaHub attempts to delete the legacy secure-storage keys for
the old GitHub token/owner/repository/branch. It never reads or logs their
values, and logs only a generic cleanup failure. The old client implementation
accepted a user-entered GitHub token, so if a privileged token was ever entered
there, the owner should revoke/rotate it. This audit did not inspect or print
stored credential values and cannot determine whether a live token was present.

The Admin project already has server-side document management/replacement
routes, but its browser session is HttpOnly and its docs do not define an
allowlisted, replay-safe native handoff. The existing mutation boundary is used
by the web dashboard only. Native CRUD and the 13-step isolated Admin/mobile
scenario remain NOT TESTED until that contract and disposable fixture exist.

## Motion, rendering, and performance

A shared `ExaMotionCurves` set and `ExaMotionSwitcher` now cover catalog
loading/error/content transitions. Route transitions use those curves. Module
search expansion uses `AnimatedSize` and reduced-motion preference. Existing
Liquid Glass press, segmented controls, radio indicators, sheets/dialogs,
skeleton shimmer, route transitions, and ambient shader remain in place. The
admin page is now a browser handoff, so its former native edit panels no longer
exist in mobile.

No redesign of the shader or blanket blur removal was made. The current glass
surfaces still use bounded `BackdropFilter`, clipping, custom optical painting,
and the ambient fragment shader; this update did not run a GPU trace. Startup,
all rapid-interaction patterns, repeated expansion, long-running memory, and
before/after build/raster frame timing are **NOT TESTED**. The device reports
60 Hz (16.67 ms frame budget), but no controlled sample was collected. A
`dumpsys gfxinfo` snapshot spanning prior app use was excluded because it was
not a controlled run. No smoothness/FPS claim is made.

## Physical device and release artifact

- Device: authorized Redmi Note 8 Pro (`begoniain`, USB ADB).
- Installed before update: `0.218.16`, code `16`.
- Built artifact: `build/app/outputs/flutter-apk/app-release.apk`.
- Artifact bytes: 11,855,333 (about 11.86 MB decimal).
- Manifest: package `com.exahub.exahub`, `versionName=0.219.18`, `versionCode=18`, min SDK 24, target SDK 36.
- Signature: `apksigner verify` passed; SHA-256 signer digest matched the installed base APK. The digest and key material are not included here.
- Install: `adb install -r` succeeded; `am start -n com.exahub.exahub/.MainActivity` brought the updated app to foreground. Installed metadata then showed `0.219.18` / `18`. No uninstall, app-data clear, Wi-Fi change, or hotspot change was performed.
- Physical verification stopped after a floating personal messaging overlay unexpectedly took focus on the first navigation tap. No messages were inspected further. PDF download/open and the same-URL live replacement scenario were not exercised on-device.
- Runtime log scan after launch found no ExaHub fatal exception or unhandled error. `uiautomator dump` emitted a Xiaomi/MIUI missing theme-config warning; its output was not used as app evidence.

## Versioning and Shorebird

`pubspec.yaml` is now `0.219.18+18`; `aapt dump badging` reports `0.219.18` and code `18`; the updated device reports the same. There are zero Git tags in this repository. The working branch is `main`; final commit and remote-tip evidence are in the delivery summary.

`shorebird.yaml` selects app ID `4b872693-d467-439a-8e17-0ca46a537883`. Read-only `shorebird releases list --app-id … --platform android --json` returned active `1.0.0+3` with Shorebird-managed Android signing, plus active `1.0.0+2` and draft `1.0.0+1`. These are not the app's `pubspec` version sequence. Current Flutter build revision/toolchain differs from the active Shorebird release. No release or patch was published. Local APK upgrade compatibility with the currently installed local signer is verified; compatibility with the Shorebird-managed distribution signer is not established.

## Golden-image review

The 34 modified PNGs were generated by the prior visual-capture test run. The preceding WOFF2 substitution rendered text as black blocks; the original supplied Google Sans TTF files were restored. Visual captures now use readable fixture labels for the faculty/department while production continues to show the catalog's Arabic strings; the home capture also waits for the catalog transition to finish, avoiding overlapping loading skeletons. Light/dark `00-home-faculties` and `01-years` images were regenerated and visually reviewed. `03-module-tp` now shows the added search control, and `15-empty-category` reflects its new layout. The obsolete native Admin catalog/settings/upload/edit/delete/error and popup captures were removed because those mobile forms no longer exist. New light/dark `10-admin-web-dashboard` captures were generated and visually reviewed; they show the safe browser route. No screenshot update was used to hide a visual regression.

## Checks and results

- `flutter test` — passed, 21 tests, including visual capture, model compatibility, search/filter, Admin browser-route feedback, credential-key cleanup, and PDF cache regressions.
- `flutter analyze` — passed, no issues.
- `dart format` on touched Dart files — completed.
- `git diff --check` — passed before final report/commit staging; rerun before commit.
- `flutter build apk --release --target-platform android-arm64` — passed in 165.8 seconds; artifact and metadata listed above.
- `apksigner verify` — passed; certificate comparison against the installed APK matched.
- `adb install -r` and activity launch — passed; app data preserved.
- Shorebird release listing — read-only lookup succeeded; no publication attempted.
- Failed checks: an initial focused test run exposed Uri/String fixture type errors; fixed with explicit URL strings. The next run exposed a non-const `Uri` declaration and an overly strict text finder; fixed, then focused tests passed. Initial full suite exposed stale assertions for the removed FST/MI label overrides; assertions now use the actual catalog-provided Arabic labels, and full `flutter test` passed. A later exact-refresh fixture exposed a catalog URL mismatch; the test now reconciles the moved URL before requesting it, and the focused cache suite passed. An initial signing comparison shell script could not find `apksigner` on `PATH`; rerun with the Android SDK tool path passed. No failed test was disabled.

## Remaining blockers and owner actions

1. If a privileged GitHub token was ever entered in an older ExaHub build, revoke/rotate it; mobile now retires the legacy keys without revealing values.
2. To enable native Admin, define and implement a secure server-native session contract with authorization, replay protection, revocation/expiry/logout, then test all CRUD and PDF replacement operations against a disposable Admin fixture.
3. Complete physical browse/search/download/PDF/cache replacement and animation checks with the messaging overlay out of the way, without disabling network connectivity; then collect a controlled profile trace on the 60 Hz device.
4. Reconcile the `0.219.18+18` app release with Shorebird's `1.0.0+3` managed-signing line and Flutter revision. A new Shorebird release decision is needed before publishing; no patch is compatible by assumption.
5. Cross-project Admin/mobile create-upload-edit-replace-solution-delete-restart verification remains BLOCKED on the native/shared fixture and was not run against real academic content.
