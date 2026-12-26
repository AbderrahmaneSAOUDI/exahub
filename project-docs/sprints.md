# ExaHub MVP Sprint Roadmap
  
> **Document Version:** 1.0 — Greenfield Build
> **Source of Truth:** `/project-docs/overview.md`, `/project-docs/data-integrations.md`, `/project-docs/auth-system.md`, `/project-docs/config-and-env.md`
> **Last Updated:** May 26, 2026

This roadmap translates ExaHub's tactical `plan.md` into **6 hyper-focused, independent, test-driven sprints**. It incorporates all architectural refinements, including deep folder paths, image uploads, watermark-on-upload, in-app encrypted caching for all roles, and complete role definitions.

---

## 🏃‍♂️ Sprint Sequence Overview

1. **Sprint 1:** Core Architecture & Config (Directory Scaffolding, Firebase SDKs, `.env` Setup)
2. **Sprint 2:** Auth Flow & State Management (Google/Email Auth, User Docs, Global App State)
3. **Sprint 3:** Home & Filter Views (Explore Screen, Local Firestore Offline Cache, Multi-Filters)
4. **Sprint 4:** Google Drive Integration & Storage Flow (Server Boundary, Encrypted In-App Caching, 10-Download Guard)
5. **Sprint 5:** Structured Upload Form & Moderation Panel (9-field PDF/Image Upload, Auto-Approval, Moderation Panel)
6. **Sprint 6:** Security, Watermarking, and MVP Polish (Watermarking on Upload, Linter Warnings, Silent Consoles, Pre-Launch Testing)

---

## 🚀 Sprint 1: Core Architecture & Config

**Goals:**

- Set up a clean, modular **feature-first** directory layout.
- Configure Firebase for Android builds.
- Configure environment variables and target `--dart-define` configurations.

**Tasks:**

- [ ] Scaffold modular directory layout (`#infra`):
  - `lib/app/` (app.dart, router.dart, theme.dart)
  - `lib/core/` (constants/, theme/, services/, providers/)
  - `lib/features/auth/`
  - `lib/features/archive/`
  - `lib/features/upload/`
  - `lib/features/moderation/`
- [ ] Add foundational packages to `pubspec.yaml` (`#infra`):
  - `flutter_riverpod`, `go_router`, `firebase_core`, `firebase_auth`, `cloud_firestore`, `flutter_secure_storage`, `path_provider`, `encrypt`, `file_picker`, `google_sign_in`
- [ ] Configure Firebase projects (`#infra`):
  - Set up standard configuration for Android (`google-services.json`).
  - Run `flutterfire configure` to generate `firebase_options.dart`.
- [ ] Initialize Environment variables (`#infra`):
  - Create template `.env` (added to `.gitignore`).
  - Implement a configuration manager service to inject values at compile time using `--dart-define`.

**Testing/Validation:**

- `[🧪 TEST]` Run basic app verification on Android target.
- `[🧪 TEST]` Ensure Firebase initializes successfully on app launch without exceptions.
- ✅ Check and resolve any startup console warnings or configuration lints.

**Risks:**

- Platform-specific build errors (e.g. Gradle settings on Android).

---

## 🚀 Sprint 2: Auth Flow & State Management

**Goals:**

- Implement Email/Password and Google Sign-In auth flows.
- Initialize custom Firestore `users` documents on registration.
- Establish global app state to manage user roles (`Standard`, `Contributor`, `Professor`, `Moderator`, `Admin`).

**Tasks:**

- [ ] Implement Firebase Auth logic in authentication repository (`#auth`, `#logic`):
  - Email/Password login + signup.
  - Google Sign-In authentication flow.
- [ ] Implement Firestore User Document Initialization (`#data`):
  - Create trigger or post-signup logic to instantiate user metadata document:

    ```json
    {
      "id": "<UID>",
      "email": "<email>",
      "displayName": "<user_name>",
      "isContributor": false,
      "isModerator": false,
      "isProfessor": false,
      "isAdmin": false,
      "downloadCount": 0,
      "uploadCount": 0,
      "createdAt": "<Timestamp>"
    }
    ```

- [ ] Set up global Riverpod providers for auth state and current user profile (`#logic`):
  - `authStateProvider` (tracks login status).
  - `currentUserProvider` (exposes Firestore user document state).
- [ ] Build Auth Views (`#ui`):
  - Premium, modern registration and login screen (clean gradients, Outfit typography).
  - Support input validation (valid email, secure password length, mandatory name).
- [ ] Implement Route Guards in `go_router` (`#logic`):
  - Redirect anonymous users to Auth Screen.
  - Restrict `/moderation` path to users with `isModerator: true` or `isAdmin: true`.

**Testing/Validation:**

- `[🧪 TEST]` Email signup/login flow and Google Sign-In flow.
- `[🧪 TEST]` Verify the Firestore user document is instantiated on new registrations with all fields.
- `[🧪 TEST]` Test navigation constraints: verify Standard users are redirected away from moderator routes.
- ✅ Fix all auth-related console logs and clean up debugging statements.

**Risks:**

- Google Sign-In configurations (SHA-1 hashes for Android, OAuth Client ID (if needed)).

---

## 🚀 Sprint 3: Home & Filter Views (The Archive Explorer)

**Goals:**

- Build a responsive, highly premium past-exams exploration panel.
- Implement aggressive Firestore local offline caching with background synchronization.
- Configure multi-dimensional filters that react instantly.

**Tasks:**

- [ ] Implement local Firestore offline persistence (`#data`):
  - Enable offline caching in Firebase setup: standard caching on Mobile.
  - Implement a stale-while-revalidate fetching repository for approved exams (`exams` collection).
- [ ] Design and build Main Home / Explorer UI (`#ui`):
  - Search bar + active filter chips.
  - Metric counters (Total Exams, Approved papers) for instant social proof.
  - Premium cards showing Module Name, Academic Year, Semester, Type, and Uploader's Display Name.
- [ ] Wire up Multi-Filters (`#logic`, `#ui`):
  - Multi-dimensional filters (University, Department, Speciality, Year, Semester, Exam Type).
  - Use Riverpod state providers to keep the filter query reactive and instant.
- [ ] Build User Profile/Header HUD (`#ui`):
  - Show remaining download count (out of 10) for Standard users.
  - Show cumulative upload and download counters for statistics across all roles.

**Testing/Validation:**

- `[🧪 TEST]` Toggle offline mode: verify cached exam cards load immediately when network is cut.
- `[🧪 TEST]` Apply combinations of 3+ filters simultaneously and verify correct result subsets.
- `[🧪 TEST]` Verify total count indicator scales accurately based on active documents.
- ✅ Clean up any reactive loop lints or UI lag during rapid filter changes.

**Risks:**

- Firestore composite index requirements for complex filtered queries (ensure index creation links are followed in Firebase Console).

---

## 🚀 Sprint 4: Google Drive Integration & Storage Flow

**Goals:**

- Implement secure file downloads and streaming through the Google Cloud Service Account boundary.
- Implement platform-adaptive, secure in-app encrypted caching for all users.
- Enforce the 10-download guard logic with closable modals and statistical download counters.

**Tasks:**

- [ ] Establish serverless secure boundary proxy (`#api`):
  - Create a secure Cloud Function (or equivalent proxy endpoint) to fetch files using Drive Service Account.
  - Prevent the exposed client app from accessing service credentials directly.
- [ ] Build in-app encryption/cache layer (`#media`):
  - Implement `SecureFileStorage` interface.
  - **Mobile:** AES-256 encrypt files and write to the application's sandboxed internal cache directory.
- [ ] Implement the 10-Download Guard (`#logic`, `#ui`):
  - Check `downloadCount` before download stream opens.
  - Standard users with `>= 10` downloads: keep download buttons active, but trigger a closable limit modal with options **"Upload Now"** and **"Upload Later"**.
  - All roles (including Contributor/Mod/Prof/Admin): **always increment** the user's `downloadCount` in Firestore upon successful download for stats.
- [ ] Integrate in-app PDF & Image Viewer (`#ui`):
  - Render decrypted files smoothly in-memory within the app interface (never exposing external files).

**Testing/Validation:**

- `[🧪 TEST]` standard user: 1st through 10th downloads increment statistic; 11th click opens the Limit modal.
- `[🧪 TEST]` Standard user clicks "Upload Later" to close the dialog; verify download button remains active for subsequent attempts.
- `[🧪 TEST]` Verify downloaded files exist only as encrypted cache chunks and cannot be opened via external file managers.
- ✅ Ensure zero decrypted file remnants exist in temporary directories after the viewer is closed.

**Risks:**


---

## 🚀 Sprint 5: Structured Upload Form & Moderation Panel

**Goals:**

- Build a premium, 9-field structured upload form accepting PDFs and image scans.
- Support deep folder path mappings on Drive for uploaded files.
- Build the gated Moderator panel supporting review, approval, and rejection of submissions.

**Tasks:**

- [ ] Build the 9-Field Upload Form (`#ui`):
  - Fields: Country, University, Department, Speciality, Module Name, Academic Year, Semester, Exam Type, File Picker.
  - Support PDF and image files (`.jpg`, `.jpeg`, `.png`) to accommodate mobile camera scans.
  - Enforce file size limit `<= 10MB` during picker selection.
- [ ] Implement deep path folder routing on upload (`#api`, `#logic`):
  - Route uploaded files to: `/ExaHub/Pending/{Country}/{University}/{Speciality}/{ExamType}/{file_name}`.
- [ ] Implement Role-Based Upload Approvals (`#logic`):
  - **Standard/Contributor Users:** Submissions are marked `approvalStatus: false` and queued for review.
  - **Professor/Moderator/Admin Users:** Submissions bypass review and are marked `approvalStatus: true` (saved directly to `/Approved/...` folders).
- [ ] Design and build Moderation Panel (`#ui`, `#admin`):
  - Gated view (Moderators and Admins only) listing pending submissions.
  - Integrate visual preview of PDFs/images with side-by-side metadata checks.
- [ ] Implement Moderation Actions (`#logic`, `#admin`):
  - **Approve:** Move file in Google Drive from `/Pending/...` to `/Approved/...` (maintaining same deep folder structure), update Firestore status to `true`, and set `isContributor: true` for the uploader.
  - **Reject:** Move file from `/Pending/...` to `/Rejected/...`, delete Firestore exam metadata record, and send failure push notification.

**Testing/Validation:**

- `[🧪 TEST]` Upload an oversized picture (>10MB) and verify picker rejects with a clear warning.
- `[🧪 TEST]` Test Professor upload: verify it bypasses moderation and displays instantly on the Home feed.
- `[🧪 TEST]` Test Moderator Rejection: verify the file transitions to the `/Rejected` deep directory and the Firestore metadata is removed.
- ✅ Clean up all linter warnings on multi-field forms and validation controls.

**Risks:**

- Concurrent moderation conflicts (two moderators approving/rejecting the same file simultaneously — implement Firestore transaction safety).

---

## 🚀 Sprint 6: Security, Watermarking, and MVP Polish

**Goals:**

- Apply file watermarking **at upload time** to optimize CPU performance and delivery speed.
- Resolve all linter warnings, clean up debugging logs, and achieve silent consoles.
- Perform comprehensive end-to-end integration and load testing.

**Tasks:**

- [ ] Implement Watermarking on Upload (`#media`, `#api`):
  - Implement server-side watermarking during the upload processing pipeline.
  - PDF files: overlay ExaHub branding text/logo in margins.
  - Image files: overlay subtle ExaHub logo before saving permanently to Google Drive.
- [ ] Execute Codebase Polish (`#testing`, `#infra`):
  - Strip all print statements and debug alerts.
  - Fix remaining linter warnings in `analysis_options.yaml`.
  - Validate clean error logs in production builds.
- [ ] Build Admin Role Controls (`#admin`):
  - Simple Admin UI tab allowing Admin users to promote users to `isModerator` or mark users as `isProfessor`.
- [ ] Perform Launch-Ready Testing (`#testing`):
  - Run full suite of widget and integration tests.
  - Test app behavior under extreme network latency (simulated 3G throttle).

**Testing/Validation:**

- `[🧪 TEST]` Upload a clean exam PDF/Image and inspect the file on Google Drive to confirm ExaHub watermarks are applied permanently.
- `[🧪 TEST]` Verify the app console remains entirely silent (no logs, warnings, or leaks) during browsing and downloads.
- `[🧪 TEST]` Simulate role promotion: Admin promotes Standard User → verify Moderator privileges activate instantly.
- ✅ Full suite green light: 0 lints, 0 warnings, 100% test pass.

**Risks:**

- Server-side memory overhead when processing/watermarking extremely large images or PDFs concurrently.
