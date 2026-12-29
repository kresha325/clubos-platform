# ClubOS Platform

Multi-tenant sports club website SaaS built with Flutter and Firebase.

## Firebase project

The default Firebase project alias is configured as `clubos-platform-e4cef` in `.firebaserc`.

## Current foundation

- Flutter app entry point and Material 3 theme
- Firebase initialization via FlutterFire CLI
- Email/password sign-in foundation
- GoRouter navigation and Riverpod
- Club domain model and membership repository
- Firestore tenant-isolation rules
- Storage rules for private club assets and published public-site assets
- Cloud Functions v2 `createClub` callable
- Firebase Emulator Suite configuration for Auth, Firestore, Functions and Storage

## Local setup

1. Install Flutter stable, Node.js 20+, Firebase CLI and FlutterFire CLI.
2. Authenticate and select the configured project:

   ```bash
   firebase login
   firebase use clubos-platform-e4cef
   ```

3. In Firebase Console, enable **Authentication → Email/Password**.
4. Create the **Cloud Firestore** database. Choose the location carefully; database location cannot be changed later.
5. Create/enable the default **Cloud Storage** bucket.
6. Configure Firebase App Check for each app before using callable functions in production. The `createClub` callable enforces App Check.
7. Configure Flutter apps and generate the local platform options:

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure --project=clubos-platform-e4cef
   flutter pub get
   ```

8. Install and build Cloud Functions:

   ```bash
   cd functions
   npm install
   npm run build
   cd ..
   ```

9. Run local emulators:

   ```bash
   firebase emulators:start
   ```

10. Deploy rules and functions when the local checks pass:

   ```bash
   firebase deploy --only firestore:rules,storage,functions
   ```

Cloud Functions deployment generally requires the Firebase project to be on the Blaze billing plan. Review billing before enabling paid services.

## Security principles

- Club creation and ownership assignment happen only through trusted Cloud Functions.
- Membership and role assignment are server-controlled.
- Private club data is not exposed to anonymous website visitors.
- Public websites read only explicitly published projections.
- Youth player data is private by default; public visibility requires verified guardian consent and club approval.
- Do not deploy to production until emulator security tests, App Check, and privacy workflows are complete.

See [docs/architecture.md](docs/architecture.md).
