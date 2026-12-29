# ClubOS Platform

Multi-tenant sports club website SaaS built with Flutter and Firebase.

## Current milestone: foundation scaffold
- Flutter app entry point and Material 3 themes
- Firebase initialization via FlutterFire CLI
- Email/password sign-in screen
- GoRouter navigation
- Club domain model and repository contract
- Dashboard shell
- Firestore security baseline
- Architecture and tenant-isolation notes

## Setup
1. Install Flutter stable, Firebase CLI, and FlutterFire CLI.
2. Create a Firebase project.
3. Run `dart pub global activate flutterfire_cli`.
4. Run `flutterfire configure` from this directory.
5. Run `flutter pub get`.
6. Run `flutter run -d chrome` or launch on an iOS/Android device.

The generated `lib/firebase_options.dart` is intentionally excluded from Git.

## Security principles
- Club membership and role assignment are server-controlled.
- Private club data is never exposed to anonymous website visitors.
- Public websites read only explicitly published projections.
- Youth player data is private by default; public visibility requires verified guardian consent and club approval.
- Do not deploy to production until Firebase Emulator tests and Storage rules are complete.

See [docs/architecture.md](docs/architecture.md).
