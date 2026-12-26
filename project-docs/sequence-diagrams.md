# ExaHub Sequence Diagrams

> **Document Version:** 1.0 — Architecture Visualizations  
> **Source of Truth:** `exahub_description.md` v1.0 & User Customizations  
> **Last Updated:** May 26, 2026

This document gathers all sequence diagrams for ExaHub's core workflows, updated to reflect the new role hierarchy (Standard, Contributor, Professor, Moderator, Admin), deep directory structures on Google Drive, and watermarking at upload time.

---

## 1. Registration & User Initialization Pipeline

```mermaid
sequenceDiagram
    autonumber
    actor U as Student / User
    participant Auth as Firebase Auth (Email/Google)
    participant SRV as Cloud Functions (Server Boundary)
    participant FS as Firestore

    U->>Auth: Sign Up (Email/Password or Google)
    Auth-->>U: Auth Session created
    Auth->>SRV: Auth Trigger (onUserCreate)
    SRV->>FS: Create user document (isContributor: false, isModerator: false, isAdmin: false, isProfessor: false, downloadCount: 0, uploadCount: 0, displayName: user_name)
    SRV-->>U: Registration complete, User Profile Loaded
```

---

## 2. Upload & Review Pipeline (Standard / Contributor User)

Under the updated architecture:
* Files are validated as **PDF or Images** (PNG, JPG, JPEG).
* Files are uploaded to `/Pending/University/Specialty/Year/Type/...` deep folders.
* Watermarking is performed **at upload time** on the server boundary prior to saving to Google Drive.
* If a Moderator rejects the submission, the file is moved to `/Rejected/...` deep folders and the Firestore exam document is deleted.

```mermaid
sequenceDiagram
    autonumber
    actor U as Student (Uploader)
    participant APP as Flutter App
    participant SRV as Cloud Functions (Server Boundary)
    participant GD as Google Drive
    participant FS as Firestore
    actor M as Moderator

    U->>APP: Fills 9-field form + selects PDF/Image
    Note over APP: Client-side validation:<br/>PDF or Image, ≤10MB, all fields required
    APP->>SRV: Upload request with file bytes + metadata
    Note over SRV: Apply Watermark at Upload Time
    SRV->>GD: Uploads watermarked file to deep directory:<br/>"/Pending/[University]/[Specialty]/[Type]/[Filename]"
    GD-->>SRV: Returns Pending Drive File ID
    SRV->>FS: Creates exam record (approvalStatus: false, driveFileLink: Pending File ID)
    APP-->>U: "Your exam is under review"

    Note over M: Moderator opens Moderation Panel
    M->>APP: Previews exam file + checks metadata
    
    alt APPROVED
        M->>SRV: Approve action
        SRV->>GD: Moves file: "/Pending/.../file" → "/Approved/.../file"
        GD-->>SRV: Returns Approved Drive File ID
        SRV->>FS: Update exam (approvalStatus: true, driveFileLink: Approved File ID)
        SRV->>FS: Update user (isContributor: true, uploadCount++)
        SRV-->>U: Push notification: "Approved! Unlimited downloads unlocked."
    
    else REJECTED
        M->>SRV: Reject action
        SRV->>GD: Moves file: "/Pending/.../file" → "/Rejected/.../file"
        GD-->>SRV: Returns Rejected Drive File ID
        SRV->>FS: Deletes exam metadata record from Firestore
        SRV-->>U: Push notification: "Submission not approved."
    end
```

---

## 3. Auto-Approved Upload Pipeline (Professor / Moderator / Admin)

Moderators, Professors, and Admins bypass the moderation review pool entirely. Their files are watermarked at upload and saved directly into `/Approved/...` deep folder structure.

```mermaid
sequenceDiagram
    autonumber
    actor P as Professor / Moderator / Admin
    participant APP as Flutter App
    participant SRV as Cloud Functions (Server Boundary)
    participant GD as Google Drive
    participant FS as Firestore

    P->>APP: Fills 9-field form + selects PDF/Image
    APP->>SRV: Upload request with file bytes + metadata
    Note over SRV: Apply Watermark at Upload Time
    SRV->>GD: Uploads watermarked file directly to:<br/>"/Approved/[University]/[Specialty]/[Type]/[Filename]"
    GD-->>SRV: Returns Approved Drive File ID
    SRV->>FS: Creates approved exam record (approvalStatus: true, driveFileLink: Approved File ID)
    SRV->>FS: Increments user's uploadCount++
    APP-->>P: "File uploaded and auto-approved!"
```

---

## 4. Download & In-App Caching Pipeline

Every user (Standard or Contributor) gets encrypted files stored inside the app's internal cache sandbox.
* `downloadCount` is **always incremented** (even for Contributor/Mod/Prof/Admin) to track download statistics.
* Standard users are blocked from downloading once their `downloadCount >= 10`.

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant APP as Flutter App
    participant FS as Firestore (cached/online)
    participant SRV as Cloud Functions (Server Boundary)
    participant GD as Google Drive

    U->>APP: Taps download on exam card
    APP->>FS: Query current user role & downloadCount
    
    alt Standard User & downloadCount >= 10
        APP-->>U: Shows Closable Limit dialog ("Upload Now" or "Upload Later")
    else Standard User (count < 10) OR Contributor/Prof/Mod/Admin
        APP->>SRV: Request file stream (verify access token)
        SRV->>GD: Fetch watermarked file using driveFileLink
        GD-->>SRV: Returns file stream
        SRV-->>APP: Serves file stream
        APP->>APP: Encrypt file & save inside app's internal cache
        APP->>FS: Increment downloadCount++ (Always)
        APP-->>U: Displays file in in-app encrypted PDF/image viewer
    end
```
