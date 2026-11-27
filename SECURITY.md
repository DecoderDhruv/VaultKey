# Security notes

## Assets

- Vault-entry plaintext, especially passwords and recovery keys
- The random 256-bit vault key
- The vault master password

## Cryptography

- Password-based key derivation: Argon2id, 19 MiB, two iterations, one lane
- Secret wrapping and entry encryption: AES-256-GCM
- Entry-key separation: HKDF-SHA-256
- Database encryption: SQLCipher
- Random generation: Dart `Random.secure()`

Argon2id parameters are stored with each wrapped secret so they can be strengthened and migrated in a future release.

## Storage

- **Firebase stores account credentials and email/phone identifiers only.**
- **Vault data and vault keys are not stored in Firebase.**
- Each Firebase account receives an isolated local vault at a profile ID derived from `firebase.v1.<projectId>.<uid>`.
- The release application requests Android's **Internet permission** for Firebase Authentication and SMS verification, not for vault synchronization.
- The vault key is never persisted directly.
- Wrapped keys are authenticated ciphertext stored in Android SharedPreferences.
- Entry titles, usernames, passwords, URLs, notes, and verifiers are encrypted before insertion into SQLite.
- Android backup is disabled to avoid copying app-private key material and databases to another device.
- Plaintext is not written to application logs.
- Sensitive byte arrays (vault key, pending setup key) are zeroed after use.

## Threat-model notes

VaultKey Auth protects data at rest and while the application is locked. It does not claim to defend against:

- A rooted or fully compromised device while the vault is unlocked
- Malicious keyboard software or clipboard readers
- Screen cameras or a compromised operating system
- Physical destruction or loss of the only device containing the vault
- A weak master password that an attacker can guess with an offline dictionary
- SIM swap, SMS interception, phone-number recycling, or account recovery attacks on the Firebase account

The Firebase account password is a separate threat surface from the local master password. Compromise of the Firebase account does not directly expose the encrypted vault without the master password or recovery key.

### Firebase UID scope

- Firebase UIDs are unique **within a Firebase project**. Two projects can contain unrelated users with the same UID.
- The profile ID includes the project ID: `firebase.v1.<projectId>.<uid>`.
- Deleting a Firebase account and registering again can produce a new UID, orphaning the previous local profile even if the email address is identical.
- Automatic reuse based only on email address would be unsafe and is not implemented.

## Account management

- **Password reset** (Firebase) does not affect the local vault master password or recovery key.
- **Sign out** locks the local vault and wipes the vault key from memory; the encrypted vault remains on the device.
- **Delete local vault** permanently removes the local database and wrapped keys for the current account; the Firebase account is not deleted.
- **Account disabled/deleted by admin**: The app locks the vault and clears the session on detection.

## Network

- Internet permission is used exclusively for:
  - Firebase Authentication (email/password sign-in, token refresh)
  - SMS verification via Firebase Phone Auth
  - Firebase Auth state listeners and token management
- No vault data, master password, recovery key, or vault key is ever transmitted.

## Release build requirements

- Replace debug signing key with a secure release keystore.
- Register release keystore SHA-1 and SHA-256 fingerprints in Firebase Console.
- Register Play App Signing certificate SHA-1 and SHA-256 (if distributing via Play Console).
- Remove all test phone numbers from Firebase Console.
- Do not ship `appVerificationDisabledForTesting` or any test bypasses.
- Build with `--dart-define` Firebase values; do not commit them to source control.

## Limitations

- No encrypted backup or sync. Cloud backup and encrypted export are possible follow-up features, but neither is implied by the current security guarantees.
- Local-only vault means device loss = vault loss (unless recovery key + master password are available on another device with the same Firebase account — but the vault database itself is not synced).