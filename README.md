# ExaHub

## Agent workflow

Codex and Gemini CLI share the project guidance in [AGENTS.md](AGENTS.md).
Task-specific rules, skills, and local helpers are in [.agents](.agents/);
[GEMINI.md](GEMINI.md) links Gemini to the same instructions. For example,
`python3 .agents/bin/lookup.py "authentication"` searches the project docs.
The supplied [portable kit](agents/README.md) contains installation and
maintenance details. Start a new agent session to load the project settings.

ExaHub is a free, community-powered Flutter app for organizing and sharing past university exam papers in one searchable place. It is designed as an archive for students who need fast access to previous exams, filtered by university, department, module, year, semester, and exam type.

The current app is a Flutter counter scaffold with Android Firebase configuration.
The following features and architecture are planned, not yet implemented.

## Planned Features

- **Browse & Filter**: Find approved exam papers effortlessly.
- **Fair Access Model**: Standard users get 10 downloads. Uploading a single approved exam unlocks unlimited contributor access.
- **Secure File Delivery**: Exams are stored in an encrypted in-app cache to mitigate organic piracy.
- **Uploads & Moderation**: Users can upload new papers (PDF, PNG, JPG) to a pending queue for review by student moderators.

## Tech Stack & Architecture

The planned architecture is feature-first.

- **Frontend**: Flutter (Android Mobile)
- **State Management**: Riverpod (`@riverpod` generation)
- **Authentication**: Firebase Auth (Google & Email/Password)
- **Database**: Cloud Firestore (Aggressively cached locally)
- **File Storage & Delivery**: Google Drive API (For zero-cost high-volume file delivery)

## Getting Started

1. **Install Dependencies**
   ```bash
   flutter pub get
   ```

2. **Configure Firebase**  
   We have Firebase configured for Android. Ensure you have the FlutterFire CLI installed:
   ```bash
   dart pub global activate flutterfire_cli
   ~/.pub-cache/bin/flutterfire configure --project=exahub-firebase
   ```

3. **Run the App**
   ```bash
   # OR
   flutter run            # Run on available Android device/emulator
   ```

## Project Status & Documentation

This repository is the main Flutter app for ExaHub. 
- The **source of truth** for the overarching vision and rules is `exahub_description.md`.
- Tactical specs, architecture blueprints, data models, and access guard logic are isolated within the `project-docs/` folder.

## License

No license file is currently included in this repository.
