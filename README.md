# VaultKey Auth

VaultKey Auth is an Android-first, local-first Flutter password manager with Firebase Authentication.

## Features

- **Firebase Authentication**: Email/password sign-in with mandatory mobile number verification via SMS OTP
- **Local-first encrypted vault**: One encrypted vault per Firebase account stored on the device; no cloud sync of vault data
- **Vault master password and one-time recovery key**: Independent of the Firebase account password
- **SQLCipher-encrypted SQLite database**
- **Independent AES-256-GCM encryption for every vault entry**
- **Argon2id master-key derivation and optional per-entry password verifiers**
- **Searchable vault entries with username, password, URL, and secure notes**
- **Password generator using reference words, an optional date/number, and cryptographically secure random characters**
- **Password reveal/copy controls, automatic locking, master-password rotation, and recovery-key rotation**
- **Material 3 light and dark themes**

## Security model

VaultKey Auth uses Firebase Authentication to identify each account. **Vault entries, the vault master password, the recovery key, and the vault key are not sent to Firebase.**

1. The master password never leaves the device.
2. Argon2id derives a key-encryption key from the master password.
3. A random 256-bit vault key encrypts vault data.
4. The vault key is wrapped separately by the master password and recovery key.
5. The unwrapped vault key exists only in process memory while the vault is unlocked.
6. SQLite is opened with SQLCipher, and each entry payload is additionally encrypted with AES-256-GCM and authenticated using its entry ID.
7. The recovery key can unwrap the vault key if the master password is forgotten. It cannot recover a deleted application or a lost device.
8. The Firebase account password is separate from the vault master password and is used only for authentication.

MD5 and plain SHA-256 are not used for password storage. SHA-256 is used only for non-secret identifiers where a fast general-purpose hash is appropriate.

## Project layout

```text
lib/
  app/                 App state, lifecycle, and routing gate
  core/                Models, theme, crypto, and shared widgets
  features/
    auth/              Firebase authentication, registration, phone verification
    generator/         Secure password generation
    vault/             Key management, SQLCipher repository, and UI
  firebase/            Build-time Firebase configuration
test/                  Unit and widget tests
integration_test/      On-device SQLCipher and plaintext-at-rest tests
docs/                  Firebase setup documentation
```

## Prerequisites

- Flutter 3.50.1 or newer stable
- Android SDK with API 36+, Build Tools 36, Platform-Tools, and NDK 28.2.13676358
- Android 7.0 (API 24) or newer
- A physical Android device with USB debugging, or an Android emulator
- A Firebase project with Email/Password and Phone authentication enabled
- `google-services.json` placed at `android/app/google-services.json`
- Correct SHA-1 and SHA-256 fingerprints registered in Firebase Console

## Run locally

```powershell
flutter pub get
flutter run \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_AUTH_DOMAIN=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=... \
  -d <device-id>
```

On first launch:
1. Sign in with email and password (or create a new account)
2. Verify your mobile number via SMS
3. Create the vault master password and save the generated recovery key
4. Confirm the recovery key
5. VaultKey Auth opens the local encrypted vault for that Firebase account

See [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md) for complete Firebase configuration instructions.

## Quality checks

```powershell
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_AUTH_DOMAIN=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

The APKs are written to `build/app/outputs/flutter-apk/`.

The on-device SQLCipher integration test can be run with a connected Android device:

```powershell
flutter test integration_test/vault_repository_test.dart -d <device-id>
```

## Current limitations

- The vault is local to one device; there is no cloud sync or encrypted export.
- Uninstalling the app or losing the device destroys access to the local vault.
- The recovery key recovers a forgotten master password, but it cannot recover a deleted application or a lost device.
- Signing in on another device does not restore the local vault — each device has its own vault per Firebase account.
- Deleting and recreating a Firebase account can produce a new UID and orphan the previous local profile.
- Android release signing still uses the debug key and must be replaced with a private release key before publishing.
- Phone authentication requires a physical device with a SIM card; it does not work on most emulators.