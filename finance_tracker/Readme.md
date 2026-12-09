# Personal Finance Tracker

A Flutter personal finance tracker using Firebase Authentication, Cloud Firestore, Riverpod, and an offline-first SQLite database.

## Current features

- Firebase email/password registration and sign-in.
- Password reset email, persistent sessions, and sign out.
- Authentication gate for the finance dashboard.
- Local-first transaction create, read, update, and delete.
- Per-account transaction isolation in SQLite.
- Firestore transaction synchronization under each authenticated user's UID.
- Pending offline writes are retried on the next app load or transaction refresh.
- Deletion tombstones propagate deletes to other devices.
- Riverpod state management.
- Nepalese rupee (NPR) display with paisa-precision storage and Indian/Nepal-style digit grouping.

## Tech stack

- Flutter / Dart
- Firebase Core and Firebase Authentication
- Cloud Firestore
- Riverpod
- SQLite (sqflite)

## Firebase setup (Android)

Firebase project: `personalfinancetracker-ea070`

Android application ID: `com.example.myapplication`

- Android config: `android/app/google-services.json`
- FlutterFire options: `lib/firebase_options.dart`

Enable **Email/Password** under Firebase Console → Build → Authentication → Sign-in method.

### Configure Firestore

1. In Firebase Console, open **Build → Firestore Database**.
2. Create a Firestore database.
3. Open the **Rules** tab.
4. Publish the rules from the project's `firestore.rules` file.
5. Keep Firebase Authentication enabled; every transaction request is scoped to the signed-in user's UID.

The rules permit a signed-in user to read and write only:
`users/{their-uid}/transactions/{transaction-id}`.
All other client document access is denied by default.

## Transaction synchronization design

- SQLite remains the app's immediate local data source, so adding and editing transactions works offline.
- Each local transaction is associated with the current Firebase UID.
- New and updated rows are marked pending; successful Firestore writes mark them synced.
- Deletes are stored as tombstones until the cloud delete marker is uploaded. Other devices then remove the matching local row.
- Cloud documents are stored at `users/{uid}/transactions/{transactionId}`.
- Each document contains transaction fields, a `deleted` flag, and an `updatedAt` millisecond timestamp.
- During sync, pending local changes are uploaded first; then newer remote records are merged into SQLite.
- If Firestore is unavailable, the local change remains available and unsynced. Sync is retried on the next app load or transaction refresh.
- The first signed-in account claims pre-existing SQLite rows that were created before account support. After that, all reads and writes are filtered by UID. If multiple people have already used this installation, back up and review its old local records before signing in.

## Run

From the project root:

```bash
flutter pub get
flutter run
```

Run checks:

```bash
dart format lib
flutter analyze
flutter test
```

Build a debug APK:

```bash
flutter build apk --debug
```

## Architecture

- `data/database/app_database.dart`: SQLite schema and migrations.
- `data/repositories/transaction_repository.dart`: local persistence, per-user scoping, Firestore push/pull and merge.
- `features/transactions/viewmodels/transactions_viewmodel.dart`: sync triggers and UI state.
- `data/datasources/remote/auth_remote_datasource.dart`: Firebase Authentication operations.
- `features/auth`: login, registration, password reset, and auth gate.

## Important notes

- Firestore rules must be published in Firebase Console; adding `firestore.rules` to the repository does not publish them automatically.
- Sync is best-effort and local-first. A failed network request does not discard a local edit.
- The current conflict policy compares `updatedAt` timestamps; the most recently updated record wins. For simultaneous edits on multiple devices, a stronger conflict-resolution policy may be needed.
- The first signed-in account claims legacy rows with no UID. This preserves existing single-user local data but should be reviewed if the installation was shared.
- Verify Android builds separately; a successful analyzer/test run does not prove Gradle can produce an APK.
