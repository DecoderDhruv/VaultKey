# Firebase Setup for VaultKey Auth

This document describes how to configure Firebase Authentication for the VaultKey Auth app.

## Prerequisites

- A Google Cloud / Firebase project
- FlutterFire CLI installed (`dart pub global activate flutterfire_cli`)
- Android SDK with `minSdkVersion >= 24`

## 1. Create / Select Firebase Project

1. Go to the [Firebase Console](https://console.firebase.google.com/)
2. Create a new project or select an existing one
3. Note the **Project ID** (e.g., `my-vaultkey-project`)

## 2. Register Android App

1. In Firebase Console → Project Settings → General → "Add app" → Android
2. **Android package name**: `com.example.vaultkey_auth` (must match `android/app/build.gradle.kts`)
3. **App nickname**: `VaultKey Auth`
4. **Debug signing certificate SHA-1**: Get from `./gradlew signingReport` in `android/` directory
5. **Release signing certificate SHA-1**: Required for Play Integrity / reCAPTCHA fallback
6. Download `google-services.json` → place at `android/app/google-services.json`

## 3. Enable Authentication Providers

In Firebase Console → Authentication → Sign-in method:

- **Email/Password**: Enable
- **Phone**: Enable (required for mobile number verification)

## 4. Configure SHA Fingerprints

In Firebase Console → Project Settings → General → "Your apps" → Android app:

Add **both** SHA-1 and SHA-256 for:
- Debug signing key
- Release signing key (upload key)
- **Play App Signing certificate** (if distributing via Play Console — obtain from Play Console → App integrity → App signing)

Without these, phone verification will fail with `app-not-authorized` or `invalid-app-credential`.

## 5. Build-Time Configuration (Recommended)

This app uses `--dart-define` for Firebase configuration so secrets are not committed to source control.

Run Flutter with the following defines (get values from `google-services.json` or Project Settings → General → Your apps → Web app config):

```powershell
flutter run \
  --dart-define=FIREBASE_API_KEY=your_api_key \
  --dart-define=FIREBASE_APP_ID=1:123456789:android:abcdef123456 \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=123456789 \
  --dart-define=FIREBASE_PROJECT_ID=my-vaultkey-project \
  --dart-define=FIREBASE_AUTH_DOMAIN=my-vaultkey-project.firebaseapp.com \
  --dart-define=FIREBASE_STORAGE_BUCKET=my-vaultkey-project.appspot.com
```

For release builds:

```powershell
flutter build apk --release \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_AUTH_DOMAIN=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

The `FIREBASE_AUTH_DOMAIN` and `FIREBASE_STORAGE_BUCKET` are optional for Android.

## 6. Verify Configuration

1. Run the app on a physical Android device (phone auth requires real device)
2. Register a new account: email + password + mobile number
3. Enter the 6-digit SMS code
4. Create vault master password and recovery key
5. Sign out and sign in again — the local vault should unlock with the master password

## 7. Testing with Test Phone Numbers

During development, you can use [Firebase test phone numbers](https://firebase.google.com/docs/auth/android/phone-auth#test-with-fictional-phone-numbers) to avoid SMS charges and quotas.

Add test numbers in Firebase Console → Authentication → Sign-in method → Phone → "Phone numbers for testing".

**Never ship test numbers or bypasses in production.**

## 8. Production Checklist

- [ ] Replace debug signing key with a secure release keystore in `android/app/build.gradle.kts`
- [ ] Register release keystore SHA-1 and SHA-256 in Firebase Console
- [ ] Register Play App Signing certificate SHA-1 and SHA-256 (if using Play Console)
- [ ] Remove any test phone numbers from Firebase Console
- [ ] Verify `appVerificationDisabledForTesting` is NOT used in production code
- [ ] Test release build on a physical device with real SIM card
- [ ] Configure Firebase project SMS region quotas appropriately

## Architecture Notes

- **Firebase is used only for authentication** (identity).
- **Vault data never leaves the device**: The encrypted SQLite database, vault master password, recovery key, and vault key are stored locally only.
- **Firebase UID scopes the local vault**: Each Firebase account gets its own isolated encrypted vault at a profile ID derived from `firebase.v1.<projectId>.<uid>`.
- **Account password ≠ Vault master password**: The Firebase account password is for authentication only. The vault master password encrypts the local vault.
- **Internet permission**: Required for Firebase Auth and SMS verification. The release APK declares `android.permission.INTERNET`.
- **Backup disabled**: Android backup is disabled (`android:allowBackup="false"`) to prevent vault keys from being copied to another device.