# ExaHub mobile audit and release readiness — 2026-12-29

## Decision

**NO-GO for real mobile administration and release readiness.** The mobile app
can read and cache the catalog and can build successfully, but its administrative
mutations still use a personal GitHub PAT directly from the client. The app has
no secure mobile session or API contract with ExaHub Admin. Create, edit, and
delete have not been verified against an isolated write fixture or production.
Do not use the mobile Admin screen to modify real academic content until that
boundary is replaced and its complete write lifecycle is verified.

The verified change in this audit fixes two PDF cache integrity defects and
finishes the existing Flutter Material package migration. No repository data was
mutated by these checks.

## Audit register

| ID | Severity | Feature | Root cause and impact | Proposed action | Status |
| --- | --- | --- | --- | --- | --- |
| ADM-01 | P1 | Mobile authorization | `GitHubCatalogService` reads a user-entered PAT from Flutter secure storage and attaches it to direct GitHub Contents API requests. Secure storage protects at-rest data; it does not provide the server-side authorization boundary required by the project brief. | Replace direct GitHub access with a narrowly scoped ExaHub Admin API and establish a native sign-in/session contract. | BLOCKED |
| ADM-02 | P1 | Delete consistency | `AdminScreen._confirmDelete` deletes the exam PDF and solution in separate remote operations before saving `catalog.json`. A later failure can leave a catalog entry pointing to a missing file, or leave files deleted while the entry remains. | Perform catalog and blob mutations in one server-side Git commit; add isolated failure and retry tests. | FAILED (design) |
| ADM-03 | P1 | Create/edit consistency | Mobile upload writes PDFs and catalog metadata in separate Contents API calls. A failed later call can leave unreferenced files or an incomplete replacement. | Move mutations to ExaHub Admin's validated Git Data write service and extend it only after a versioned contract is agreed. | FAILED (design) |
| ADM-04 | P1 | Cross-project access | ExaHub Admin already has authenticated server-side metadata update/delete (`POST /api/v1/documents/manage`) and PDF replacement (`PUT /api/v1/documents/{id}`) routes, plus PDF publication. Those routes use the existing browser session; no native authentication handoff is documented or implemented for the Flutter app. | Connect mobile to the existing validated endpoints only after an allowlisted native session handoff is designed and tested. | BLOCKED |
| ADM-05 | P2 | Hierarchy paths | Mobile Admin builds GitHub paths with literal `FST/MI` even though the catalog model and browsing UI represent multiple faculties and departments. The current write form is therefore not a general hierarchy editor. | Derive paths from validated catalog hierarchy or explicitly constrain the feature to the observed supported scope. | NOT TESTED against other scopes |
| CAT-01 | P1 | PDF refresh/cache | Cache filenames used only an exam ID. Existing files were returned without checking whether the catalog PDF URL had changed, so a replaced PDF could remain stale indefinitely. | Bind cached files to their exact source URL and redownload on mismatch. | VERIFIED |
| CAT-02 | P2 | PDF download validation | A non-empty HTTP response was accepted as a PDF, including a possible HTML error page. | Check for a `%PDF-` header within the first 1024 bytes before caching. | VERIFIED |
| BUILD-01 | P2 | Flutter Material imports | Local code used `package:material_ui/material_ui.dart` without declaring `material_ui`; analysis initially reported 1608 cascading issues. | Declare `material_ui: ^1.5.0`, resolve and lock dependencies, and retain the SDK migration. | VERIFIED |
| MOT-01 | P2 | Motion and accessibility | Current source includes route and catalog loading transitions, staggered card entrances, and reduced-motion checks for those transitions. The requested complete motion coverage and device smoothness are not established. | Keep the restrained motion primitives; add scenario-specific tests and profile on supported physical devices. | PARTIALLY VERIFIED |

## Supported catalog contract and scenarios

The app's current schema is `faculties → departments → years → semesters →
modules → exams`. `ExamItem` supports `Cours`, `TD`, and `TP`, an exam PDF URL,
optional solution URL, academic year, and size metadata. The mobile Admin screen
currently creates, edits, and removes exam items and their PDFs; it does not
implement create/edit/delete for faculty, department, year, semester, or module.
No broader entity support is claimed here.

| Scenario | Status | Evidence or limitation |
| --- | --- | --- |
| Flutter unit/widget/visual suite | VERIFIED | `flutter test`: 10 tests passed. Visual capture test ran in light and dark mode. |
| PDF replacement under a stable exam ID | VERIFIED | `test/catalog_service_test.dart` changes the URL and verifies the new bytes replace the cached file. |
| Invalid PDF response | VERIFIED | Same test serves non-PDF bytes and verifies rejection with no matching cached entry. |
| Analyzer and formatting of touched Dart files | VERIFIED | `flutter analyze` reports no issues; `dart format` was run for the touched service, screens, and regression test. |
| Release-equivalent Android arm64 build | VERIFIED | `flutter build apk --release --target-platform android-arm64` succeeded. |
| Android install/upgrade and preserved application data | NOT TESTED | The connected Redmi Note 8 Pro disconnected during artifact inspection; the ExaHub process was running before the disconnect. No install, launch, or data-changing device action was performed. |
| Admin create/read/update/delete on disposable fixture | NOT TESTED | No isolated server-side fixture or native auth contract exists. No real records were touched. |
| Duplicate/concurrent writes, rate limits, missing permissions, failed upload/delete, retry recovery | NOT TESTED | The mobile direct-write flow has no end-to-end regression harness; local widget captures do not prove persistence. |
| Cold/offline startup, slow connection, connection loss, malformed or large catalog | PARTIALLY VERIFIED | Catalog code has cache and bundled fallback paths; these scenarios were not exercised by this audit. |
| Theme persistence, navigation stress, repeated panel opening | PARTIALLY VERIFIED | Existing source/tests cover UI states but not the complete restart or stress matrix. |
| PDF open/download on physical device and replaced-PDF user flow | NOT TESTED | Host test verifies cache behavior only; no device flow was run. |

## Motion system

The current implementation preserves Liquid Glass and uses `buildGlassRoute`
for forward/reverse route transitions, `AnimatedSwitcher` for catalog loading,
error, and content states, and `GlassEntrance` for restrained staggered row
entrances. `GlassEntrance` disposes its timer/controller and skips movement when
`MediaQuery.disableAnimationsOf(context)` is true. The route and catalog switch
also honor that preference.

The visual capture suite passed, but it is a widget-level rendering check. It
does not verify startup animation, bottom navigation, every modal/control,
animation interruption under rapid navigation, reduced-motion behavior on a
device, blur cost, or frame timing. Those items remain **NOT TESTED**. No claim
of 60 FPS or 120 FPS is made.

## Performance and build

- Build mode: Android release.
- Target: `android-arm64`.
- Artifact: `build/app/outputs/flutter-apk/app-release.apk`.
- Artifact size at the completed build: 11,759,677 bytes (11.76 MB decimal).
- Packaged version metadata: `0.219.17`, Android version code `17`.
- APK signature: verified with `apksigner`; certificate fingerprint is kept out
  of this report.
- Build result: succeeded; final Gradle `assembleRelease` took 97.8 seconds.
- Runtime startup, build/raster frame times, jank, memory, scroll, and repeated
  navigation: **NOT TESTED**. No before/after device measurements exist.
- Flutter reported that Gradle 9.3.1, AGP 9.1.1, and Kotlin 2.4.10 will need
  upgrades before later Flutter releases drop support. They did not fail this
  build; toolchain upgrades are not included in this change.

## ExaHub Admin integration and security

Local ExaHub Admin source has authenticated read endpoints, PDF publication at
`POST /api/v1/documents/publish`, metadata update/delete at
`POST /api/v1/documents/manage`, and PDF replacement at
`PUT /api/v1/documents/{id}`. `manageCatalogDocument` applies a metadata change
or removes an entry and referenced PDFs in one Git commit; replacement also
uses the server-side Git Data write service. The browser E2E suite includes
`catalog supports confirmed metadata edit, PDF replacement, and deletion
requests` with mocked API requests. This is local source and mock-test evidence,
not a real production write.

The mobile app still requests GitHub Contents API access with its configured
PAT and does not call these Admin routes. ExaHub Admin's
`project-docs/mobile-integration.md` confirms there is no native authentication
handoff. Its browser uses an HttpOnly cookie session, administrator allowlist,
exact Origin checks, and CSRF checks for mutations. A native handoff must
preserve those controls, the server-only repository credential, optimistic
conflict handling, schema/path validation, and atomic catalog/PDF operations.
The minimum next step is to define and implement that handoff in ExaHub Admin,
then adapt the Flutter client to the existing routes and test against an
isolated repository fixture. No production write credential or academic record
was used in this audit.

## Release readiness checklist

- [x] `material_ui` dependency resolves and analyzer passes.
- [x] PDF cache refreshes after source URL replacement.
- [x] Non-PDF response is rejected before it becomes a cache entry.
- [x] Widget/unit/visual tests pass.
- [x] Android arm64 release artifact builds.
- [ ] Secure mobile Admin authentication and server-side mutation API.
- [ ] Atomic create, edit, replacement, and delete verification on disposable data.
- [ ] Physical-device installation, data preservation, core navigation, and PDF
      flow checks.
- [ ] Profile-mode performance measurements and repeated-navigation checks.
- [ ] Production Admin publishing configuration and live readiness verification.
- [ ] Shorebird compatibility/release decision and owner visual review.

**Recommendation: NO-GO.** The read-only browsing build is locally buildable;
the full requested product and secure mobile administration are not verified.
No Shorebird release, production deployment, or production content mutation was
performed.

## Commands and actual results

- `python3 .agents/bin/brief.py flutter analyze` — passed, no issues.
- `python3 .agents/bin/brief.py flutter test test/catalog_service_test.dart` —
  passed, 1 test.
- `python3 .agents/bin/brief.py flutter test` — passed, 10 tests.
- `dart format lib/features/catalog/data/catalog_service.dart lib/features/catalog/presentation/browse_screen.dart lib/features/catalog/presentation/pdf_viewer_screen.dart test/catalog_service_test.dart` — completed; no formatting changes on final run.
- `flutter pub get` — passed; added `material_ui 1.14.0` and updated `pubspec.lock`.
- `python3 .agents/bin/brief.py flutter build apk --release --target-platform android-arm64` — passed.
- `git diff --check` — passed before documentation/version finalization.

An earlier full test run failed because the new PDF fixture used `%PDF ` instead
of the required `%PDF-` header. The fixture was corrected, the targeted test
passed, and the full suite then passed. The first analyzer run also failed while
the local `material_ui` import lacked a declared dependency; adding the package
fixed it. No tests were disabled.
