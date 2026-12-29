# ExaHub mobile audit and release readiness — updated 2026-12-29

## Decision summary

This update fixes same-path PDF replacement detection, removes mobile GitHub
writes, retires legacy credential keys, removes FST/MI-specific display logic,
and adds local module search. The Android arm64 release build installed over
the existing Redmi Note 8 Pro installation with `adb install -r`; the app
reopened as `0.219.18` / code `18`, with the prior local signing certificate
matching. No app data was cleared.

The latest run verified the installed release's academic hierarchy, module
filters/search, PDF exam and solution viewing, cache persistence after the
first `adb install -r`, theme persistence after restart, and the HTTPS Admin
login entry point. The PDF used by the live catalog for this course is the W3C
13 KB fixture, so this does not verify a real academic PDF. Offline simulation,
staging replacement/deletion, and authenticated Admin operations remain
unverified. A short on-device `gfxinfo` sample reported high jank and needs a
full trace; animation/performance readiness is NO-GO. Shorebird publication
remains NO-GO.

## Status register

| Area | Status | Evidence / remaining boundary |
| --- | --- | --- |
| Student-facing application | PARTIALLY VERIFIED | Full Flutter tests, analyzer, arm64 release build, same-certificate in-place install, and launch passed. Physical hierarchy, filters/search, W3C fixture PDF, cache-after-install, theme persistence, and Admin login entry were exercised. Offline simulation and real academic PDFs remain unverified. |
| PDF cache consistency | VERIFIED (host regressions) | Strong HTTP `ETag` plus SHA-256 sidecar; same-URL replacement, URL changes, unchanged content, solution updates, deletion, interrupted/invalid responses, corruption, offline/reconnect, restart, concurrency, and refresh during download tested. Cross-project live replacement remains untested. |
| Academic hierarchy compatibility | VERIFIED (model/widget scope) | Generic `faculties → departments → years → semesters → modules → exams`; removed FST/MI display overrides. Multi-faculty and multi-department fixture round-trip and navigation tests pass. |
| Native administration | NO-GO | Direct GitHub Contents API writes and file-picker form removed; mobile now opens the authenticated web dashboard. Admin has no documented native session handoff. No native CRUD or disposable cross-project fixture was run. |
| Animation quality and performance | NO-GO | Source motion tokens, search/category/page transitions, and reduced-motion handling exist. On the installed release build, a short 60 Hz `gfxinfo` interaction sample recorded 12 janky frames of 16, 32 ms median and 69 ms p90. The sample is too small for a stable performance estimate but is a measured defect signal; a deeper trace and optimization are required. |
| Android release readiness | PARTIALLY VERIFIED | Release APK built, manifest inspected, signature valid, local certificate matched installed package, in-place install and launch succeeded. Physical student workflow and a production distribution channel were not verified. |
| Shorebird publication readiness | NO-GO | Local app is `0.219.18+18`; Shorebird's active Android release is `1.0.0+3`, managed signing, and Flutter revision `6ca4322a…` / 3.50.4. Local APK is Flutter 3.50.2 / revision `7ba05ddf…`. No patch was published; a new compatible release and signing/owner review would be required. |

## Final verification follow-up

Screen-by-screen motion coverage in the current code:

| Screen/interaction | Motion in source | Device evidence / boundary |
| --- | --- | --- |
| Startup and catalog home | Loading/content `ExaMotionSwitcher`, staggered `GlassEntrance` cards, glass route transitions | Launch and faculty render seen; the loading crossfade settled normally after startup. |
| Departments, years, semesters, modules | Shared forward/reverse glass page route and card entrances | Physical hierarchy traversal and system Back tested through module entry. Rapid Back stress remains pending. |
| Module categories and search | Animated segmented indicator, `AnimatedSize` search expansion/collapse, reduced-motion handling | `Cours`/`TD`/`TP`, search open/close, and empty-result UI seen. Rapid repeated toggles remain pending. |
| Search result changes and document download feedback | Filtered cards rebuild, card entrance and progress UI exist; no dedicated keyed result-list transition | Fixture PDF opened and cache state appeared. Progress duration with a real larger PDF remains unverified. |
| PDF viewer | Shared route transition; animated exam/solution segmented control; loading overlay | Exam and solution fixture pages rendered; saved TP fixture reopened after the first `adb install -r`. |
| Appearance | Theme changes animate with shared state curve/duration; platform reduced motion sets duration to zero and observes runtime setting changes | Light/dark changed on device; dark preference persisted after restart. |
| Menus, dialogs, bottom sheets | Shared Liquid Glass surfaces/transitions; bottom sheets now use `AnimationStyle.noAnimation` under reduced motion | Popup menu observed; destructive confirmation was not opened on device. Widget regression checks zero-duration sheet route. |
| Ambient Liquid Glass background | Existing shader and curved layers are static; press feedback is animated | Preserved as-is. No per-frame ambient motion was added or profiled. |
| Admin handoff | Shared glass route and launch feedback state; external browser owns authentication | Trusted HTTPS login route rendered in Chrome. Authentication and CRUD remain untested. |

The app has no bottom navigation or in-place expandable academic tree; these
requirements do not map to current screens. Full reverse-gesture stress and
visual/performance acceptance remain incomplete.

Live read-only hosting checks on 2026-12-29 found:

- `catalog.json` returned HTTP 200, a quoted strong ETag, and
  `Cache-Control: max-age=300` through Fastly (`Via: 1.1 varnish`, `X-Cache:
  HIT`). A GET carrying the returned `If-None-Match` returned HTTP 304 through
  that cache.
- The 4 unique PDF URLs in the live catalog include 3 hosted exam/solution
  files plus the W3C fixture. HEAD returned HTTP 200 and a quoted ETag for all
  4. The GitHub-hosted PDFs reported `Cache-Control: max-age=300`; the W3C
  fixture reported `public, max-age=2592000, s-maxage=2592000`.
- These reads establish current ETag/cache behavior only. No production file
  was changed, and same-URL replacement, deletion, CDN invalidation after a
  write, and Admin/mobile staging-fixture coordination remain unverified.

The Admin fixture JSON and Mobile mock JSON are byte-equivalent after JSON
decoding. The live catalog's `FST / MI / L1 / S1 / Algebra and Analysis`
module is also exactly equal to that Admin fixture module. Device PDF tests
therefore exercised the same selected W3C fixture record, but no Admin staging
mutation or same-URL replacement/deletion was performed.

The Android source was updated with the theme transition above. Follow-up
`flutter analyze` and `flutter test` passed (23 tests). A fresh ARM64 release
build passed and produced `build/app/outputs/flutter-apk/app-release.apk`
(11,855,965 bytes; manifest `0.219.18`, code `18`; APK signature verifies).
No version number was changed. `flutter analyze` reported no issues. The build
printed upcoming Flutter compatibility warnings for Gradle 9.3.1, AGP 9.1.1,
and Kotlin 2.4.10; these did not fail the build.

The widget suite has reduced-motion regressions for runtime theme changes and
zero-duration bottom-sheet routes. A static scan of the
packaged DEX found no `api.github.com`, `github_pat_`, `ghp_`, or “personal
access token” markers. Source review confirms legacy secure-storage cleanup
only deletes the known old key names; it does not read or expose their values.
No direct GitHub mutation endpoint or PAT input is present in the Android app.
This does not determine whether an old token was entered in a previous version
or revoke any such credential.

On the Redmi Note 8 Pro release build, `dumpsys gfxinfo` was reset and sampled
after navigating between hierarchy levels, changing `Cours`/`TD`/`TP`, opening
the cached PDF, and returning to the module. The device is 1080×2340 at 60 Hz
(16.67 ms budget). Android reported 16 frames, 12 janky (75%), p50 32 ms, p90
69 ms, p95/p99 109 ms, 11 missed vsyncs, 5 slow UI-thread frames, and 1 slow
draw-command frame. `gfxinfo` reports very few frames for this Flutter session,
so these figures are a small diagnostic sample, not a sustained benchmark and
do not support an FPS claim. The warmed interaction snapshot showed 267,890 KB
PSS, 404,914 KB RSS, and 168,446 KB Graphics; a separate 3-second cold-start
snapshot showed 145,526 KB PSS, 275,169 KB RSS, and 70,349 KB Graphics. The
sample points to jank and graphics-memory growth but does not isolate a cause;
no blur or shader change was made without a trace that attributes the cost.

The latest APK was installed with `adb install -r` after comparing its signer
to the installed package. `firstInstallTime` stayed
`2026-12-29 11:04:56`; `lastUpdateTime` advanced to `2026-12-29 13:41:00`.
The previously saved TP fixture reopened after the earlier in-place install.
During the cache recheck after this final install, a personal app overlay
came to the foreground; I stopped ADB input. Latest package version and
`firstInstallTime` are verified, but cache reopening after this final install
is pending. The Admin handoff opened Chrome at
`https://www.saoudi.online/exahub-admin/login` and rendered the `Continue with
GitHub` sign-in entry. No authentication or write action was performed.
Runtime logs for the app process after installation contained zero
`FATAL EXCEPTION`, `FlutterError`, `Unhandled Exception`, or `E/flutter` lines.

Shorebird's current read-only listing confirms Android release `1.0.0+3` is
active with managed signing and Flutter 3.50.4 revision
`6ca4322a606c51d0dc77c709144e9cf9fa49b0fd`. This checkout uses Flutter 3.50.2
revision `7ba05ddf9b`; patch compatibility is not established, so a patch is
NO-GO. The inspected app ID and release metadata do not resolve certificate
compatibility with the managed signing key. No Shorebird release or patch was
published.

## Redmi Note 8 Pro physical verification and remaining checklist

ADB reports package `com.exahub.exahub`, version `0.219.18` / code `18`, and
the app process running. App-only screenshots confirmed the following physical
flows: launch and hierarchy navigation, filter changes, a nonmatching search
state, exam and solution PDF opening, cache marker and reopen after the first
install, light/dark switching and persistence after restart, and the trusted
Admin browser login entry. The selected exam and solution are the 13 KB W3C
demo PDF from the live catalog. Wi-Fi/hotspot remained unchanged. The final
cache recheck stopped when a personal app overlay came forward; remove that
overlay yourself before the owner-only retry below.

Remaining owner acceptance steps:

1. After dismissing the personal overlay, reopen the cached TP fixture after
   the final `adb install -r` and confirm it is intact.
2. Use an app-scoped offline simulation, if available, to verify offline
   reopening and reconnection. Do not toggle Wi-Fi/hotspot for this test.
3. Exercise rapid repeated back gestures, panel open/close, filter/search
   toggles, and longer scrolling; confirm final state and reversals settle.
4. Repeat PDF open/download/reopen/solution against a real academic document
   and the shared Admin staging fixture. Verify same-URL replacement and
   deletion without touching production documents.
5. Capture a Flutter/Perfetto profile with enough frames to diagnose the
   observed jank and graphics-memory growth. Compare before/after fixes on the
   60 Hz device and review app-only screenshots.
6. If Admin CRUD acceptance is required, complete the browser sign-in and
   operations yourself; this run stopped at the `Continue with GitHub` login
   entry and made no authenticated changes.

## Updated readiness decisions

- Student-facing Android app: **NO-GO for full release acceptance** — hierarchy,
  search, filters, demo PDF, cache persistence, and theme persistence passed;
  offline behavior and real academic documents remain pending.
- PDF synchronization: **NO-GO** — mocked regressions and live ETag/304 reads
  passed, but same-URL staging replacement/deletion and app-scoped offline
  acceptance remain pending.
- Animation quality and performance: **NO-GO** — reduced-motion theme
  regression passed; short release-device sample reported 12/16 janky frames
  and requires deeper profiling and optimization.
- Android distribution: **GO for the signed local ARM64 APK** — manifest and
  signature verified, matching-signer `adb install -r` passed and preserved
  app data. Play/store or Shorebird distribution is not approved by this
  evidence.
- Shorebird release: **NO-GO** — active release toolchain differs and managed
  signer compatibility is unresolved; no patch is considered compatible.
- Administration through web dashboard: **GO for login handoff only** — the
  app opened the trusted HTTPS login page on-device. Authenticated operations
  were not tested; native mobile administration remains intentionally deferred.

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
and a static ambient fragment shader. A short release-device `gfxinfo` sample
is recorded above; it reported high jank but only 16 frames, so it cannot
attribute cost or establish sustained performance. No Flutter/Perfetto GPU
trace, long-session memory run, or before/after optimization comparison was
collected. No smoothness/FPS claim is made.

## Physical device and release artifact

- Device: authorized Redmi Note 8 Pro (`begoniain`, USB ADB).
- Installed before update: `0.218.16`, code `16`.
- Built artifact: `build/app/outputs/flutter-apk/app-release.apk`.
- Artifact bytes: 11,855,965 (about 11.86 MB decimal).
- Manifest: package `com.exahub.exahub`, `versionName=0.219.18`, `versionCode=18`, min SDK 24, target SDK 36.
- Signature: `apksigner verify` passed; SHA-256 signer digest matched the installed base APK. The digest and key material are not included here.
- Install: `adb install -r` succeeded; `am start -n com.exahub.exahub/.MainActivity` brought the updated app to foreground. Installed metadata then showed `0.219.18` / `18`. No uninstall, app-data clear, Wi-Fi change, or hotspot change was performed.
- Physical verification traversed the live hierarchy and opened exam/solution PDFs from the live catalog's W3C 13 KB fixture. Cache persistence after the first data-preserving install, theme persistence, and Admin HTTPS login handoff were verified. No messaging app/notification was opened; offline simulation, cache reopen after the final install, and same-URL staging replacement remain pending.
- Runtime log scan after launch found no ExaHub fatal exception or unhandled error. `uiautomator dump` emitted a Xiaomi/MIUI missing theme-config warning; its output was not used as app evidence.

## Versioning and Shorebird

`pubspec.yaml` is now `0.219.18+18`; `aapt dump badging` reports `0.219.18` and code `18`; the updated device reports the same. There are zero Git tags in this repository. The working branch is `main`; final commit and remote-tip evidence are in the delivery summary.

`shorebird.yaml` selects app ID `4b872693-d467-439a-8e17-0ca46a537883`. Read-only `shorebird releases list --app-id … --platform android --json` returned active `1.0.0+3` with Shorebird-managed Android signing, plus active `1.0.0+2` and draft `1.0.0+1`. These are not the app's `pubspec` version sequence. Current Flutter build revision/toolchain differs from the active Shorebird release. No release or patch was published. Local APK upgrade compatibility with the currently installed local signer is verified; compatibility with the Shorebird-managed distribution signer is not established.

## Golden-image review

The 34 modified PNGs were generated by the prior visual-capture test run. The preceding WOFF2 substitution rendered text as black blocks; the original supplied Google Sans TTF files were restored. Visual captures now use readable fixture labels for the faculty/department while production continues to show the catalog's Arabic strings; the home capture also waits for the catalog transition to finish, avoiding overlapping loading skeletons. Light/dark `00-home-faculties` and `01-years` images were regenerated and visually reviewed. `03-module-tp` now shows the added search control, and `15-empty-category` reflects its new layout. The obsolete native Admin catalog/settings/upload/edit/delete/error and popup captures were removed because those mobile forms no longer exist. New light/dark `10-admin-web-dashboard` captures were generated and visually reviewed; they show the safe browser route. No screenshot update was used to hide a visual regression.

## Checks and results

- `flutter test` — passed, 23 tests, including visual capture, reduced-motion theme and bottom-sheet handling, model compatibility, search/filter, Admin browser-route feedback, credential-key cleanup, and PDF cache regressions.
- `flutter analyze` — passed, no issues.
- `dart format` on touched Dart files — completed.
- `git diff --check` — passed before final report/commit staging; rerun before commit.
- `flutter build apk --release --target-platform android-arm64` — passed; final artifact and metadata listed above.
- `apksigner verify` — passed; certificate comparison against the installed APK matched.
- `adb install -r` and activity launch — passed; app data preserved.
- Shorebird release listing — read-only lookup succeeded; no publication attempted.
- Failed checks: an initial focused test run exposed Uri/String fixture type errors; fixed with explicit URL strings. The next run exposed a non-const `Uri` declaration and an overly strict text finder; fixed, then focused tests passed. Initial full suite exposed stale assertions for the removed FST/MI label overrides; assertions now use the actual catalog-provided Arabic labels, and full `flutter test` passed. A later exact-refresh fixture exposed a catalog URL mismatch; the test now reconciles the moved URL before requesting it, and the focused cache suite passed. An initial signing comparison shell script could not find `apksigner` on `PATH`; rerun with the Android SDK tool path passed. No failed test was disabled.

## Remaining blockers and owner actions

1. If a privileged GitHub token was ever entered in an older ExaHub build, revoke/rotate it; mobile now retires the legacy keys without revealing values.
2. To enable native Admin, define and implement a secure server-native session contract with authorization, replay protection, revocation/expiry/logout, then test all CRUD and PDF replacement operations against a disposable Admin fixture.
3. Complete app-scoped offline acceptance, real academic PDF validation, and same-URL replacement/deletion using the shared staging fixture. Keep Wi-Fi/hotspot unchanged.
4. Profile the installed release with a Flutter/Perfetto trace to diagnose the short `gfxinfo` jank and graphics-memory growth sample; make and compare measured optimizations before animation/performance GO.
5. Reconcile the `0.219.18+18` app release with Shorebird's `1.0.0+3` managed-signing line and Flutter revision. A new Shorebird release decision is needed before publishing; no patch is compatible by assumption.
5. Cross-project Admin/mobile create-upload-edit-replace-solution-delete-restart verification remains BLOCKED on the native/shared fixture and was not run against real academic content.
