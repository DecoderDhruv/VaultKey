// Named public constructor parameters intentionally differ from private fields.
// ignore_for_file: prefer_initializing_formals

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/models.dart';

class VaultUnlockFailure implements Exception {
  const VaultUnlockFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class RecoveryMaterial {
  RecoveryMaterial({
    required this.recoveryKey,
    required this.challengeGroup,
    required this.wrappedKey,
    this.profileId,
    this.generation,
  });

  final String recoveryKey;
  final String challengeGroup;
  final WrappedSecret wrappedKey;

  /// Optional: the profile ID this material was created for.
  /// Used to prevent cross-profile rotation.
  String? profileId;

  /// Optional: the vault generation this material was created for.
  /// Used to prevent stale rotation.
  int? generation;

  /// Creates a copy with context for rotation safety.
  RecoveryMaterial withContext({
    required String profileId,
    required int generation,
  }) {
    return RecoveryMaterial(
      recoveryKey: recoveryKey,
      challengeGroup: challengeGroup,
      wrappedKey: wrappedKey,
      profileId: profileId,
      generation: generation,
    );
  }
}

/// Atomic vault metadata record containing both wrapped keys.
/// This ensures atomic persistence - both keys succeed or both fail.
class VaultMetadata {
  const VaultMetadata({
    required this.masterWrappedKey,
    required this.recoveryWrappedKey,
    required this.version,
  });

  final WrappedSecret masterWrappedKey;
  final WrappedSecret recoveryWrappedKey;

  /// Schema version for future migrations.
  final int version;

  String encode() => jsonEncode({
    'version': version,
    'master': masterWrappedKey.toJson(),
    'recovery': recoveryWrappedKey.toJson(),
  });

  static VaultMetadata decode(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return VaultMetadata(
      version: map['version'] as int? ?? 1,
      masterWrappedKey: WrappedSecret.fromJson(
        map['master'] as Map<String, dynamic>,
      ),
      recoveryWrappedKey: WrappedSecret.fromJson(
        map['recovery'] as Map<String, dynamic>,
      ),
    );
  }
}

/// Stores password-wrapped copies of the random vault key.
///
/// The vault key itself is never persisted. The master-password copy and the
/// recovery-key copy are both authenticated ciphertext, stored atomically.
class VaultKeyStore {
  VaultKeyStore({
    required SharedPreferences preferences,
    required CryptoService cryptoService,
    Argon2Policy policy = Argon2Policy.production,
  }) : _preferences = preferences,
       _cryptoService = cryptoService,
       _policy = policy;

  static const String _metadataContext = 'vaultkey/metadata/v1';
  static const int _metadataVersion = 1;

  final SharedPreferences _preferences;
  final CryptoService _cryptoService;
  final Argon2Policy _policy;

  Future<bool> hasVault(String profileId) async {
    final encoded = _preferences.getString(_metadataKey(profileId));
    if (encoded == null) {
      return false;
    }
    try {
      VaultMetadata.decode(encoded);
      return true;
    } on FormatException {
      return false;
    }
  }

  Future<PendingVaultSetup> prepareVault({
    required String profileId,
    required String masterPassword,
  }) async {
    _validateMasterPassword(masterPassword);
    final vaultKey = await _cryptoService.randomBytes(32);
    final masterWrapped = await _cryptoService.wrapSecret(
      vaultKey,
      masterPassword,
      context: _metadataContext,
      policy: _policy,
    );
    final recovery = await createRecoveryMaterial(vaultKey);
    return PendingVaultSetup(
      recoveryKey: recovery.recoveryKey,
      challengeGroup: recovery.challengeGroup,
      masterWrappedKey: masterWrapped,
      recoveryWrappedKey: recovery.wrappedKey,
      vaultKey: vaultKey,
    );
  }

  Future<RecoveryMaterial> createRecoveryMaterial(Uint8List vaultKey) async {
    final recoveryBytes = await _cryptoService.randomBytes(32);
    final recoveryKey = _formatRecoveryKey(recoveryBytes);
    final wrappedKey = await _cryptoService.wrapSecret(
      vaultKey,
      normalizeRecoveryKey(recoveryKey),
      context: _metadataContext,
      policy: _policy,
    );
    final groups = _recoveryGroups(recoveryBytes);
    final selector = (await _cryptoService.randomBytes(1)).first;
    return RecoveryMaterial(
      recoveryKey: recoveryKey,
      challengeGroup: groups[selector % groups.length],
      wrappedKey: wrappedKey,
    );
  }

  /// Atomically persists both wrapped keys as a single metadata record.
  /// Returns true on success, throws on failure.
  Future<void> persistVault({
    required String profileId,
    required PendingVaultSetup setup,
  }) async {
    final metadata = VaultMetadata(
      masterWrappedKey: setup.masterWrappedKey,
      recoveryWrappedKey: setup.recoveryWrappedKey,
      version: _metadataVersion,
    );
    final encoded = metadata.encode();
    final success = await _preferences.setString(
      _metadataKey(profileId),
      encoded,
    );
    if (!success) {
      throw StateError(
        'Failed to persist vault metadata to SharedPreferences.',
      );
    }
  }

  Future<Uint8List> unlockWithMaster({
    required String profileId,
    required String masterPassword,
  }) async {
    final encoded = _preferences.getString(_metadataKey(profileId));
    if (encoded == null) {
      throw const VaultUnlockFailure('No local vault exists on this device.');
    }
    VaultMetadata metadata;
    try {
      metadata = VaultMetadata.decode(encoded);
    } on FormatException {
      throw const VaultUnlockFailure('The vault metadata is damaged.');
    }
    try {
      return await _cryptoService.unwrapSecret(
        metadata.masterWrappedKey,
        masterPassword,
        context: _metadataContext,
      );
    } on SecretBoxAuthenticationError {
      throw const VaultUnlockFailure('The master password is incorrect.');
    }
  }

  Future<Uint8List> unlockWithRecoveryKey({
    required String profileId,
    required String recoveryKey,
  }) async {
    final encoded = _preferences.getString(_metadataKey(profileId));
    if (encoded == null) {
      throw const VaultUnlockFailure('No recovery key is available.');
    }
    VaultMetadata metadata;
    try {
      metadata = VaultMetadata.decode(encoded);
    } on FormatException {
      throw const VaultUnlockFailure('The vault metadata is damaged.');
    }
    final normalized = normalizeRecoveryKey(recoveryKey);
    if (normalized.length != 64) {
      throw const VaultUnlockFailure('Enter the complete recovery key.');
    }
    try {
      return await _cryptoService.unwrapSecret(
        metadata.recoveryWrappedKey,
        normalized,
        context: _metadataContext,
      );
    } on SecretBoxAuthenticationError {
      throw const VaultUnlockFailure('The recovery key is incorrect.');
    }
  }

  Future<void> changeMasterPassword({
    required String profileId,
    required String currentMasterPassword,
    required String newMasterPassword,
  }) async {
    _validateMasterPassword(newMasterPassword);
    final vaultKey = await unlockWithMaster(
      profileId: profileId,
      masterPassword: currentMasterPassword,
    );
    final wrapped = await _cryptoService.wrapSecret(
      vaultKey,
      newMasterPassword,
      context: _metadataContext,
      policy: _policy,
    );
    // Atomically update metadata with new master wrapped key
    final encoded = _preferences.getString(_metadataKey(profileId));
    if (encoded == null) {
      throw const VaultUnlockFailure('No local vault exists on this device.');
    }
    final metadata = VaultMetadata.decode(encoded);
    final updatedMetadata = VaultMetadata(
      masterWrappedKey: wrapped,
      recoveryWrappedKey: metadata.recoveryWrappedKey,
      version: _metadataVersion,
    );
    final success = await _preferences.setString(
      _metadataKey(profileId),
      updatedMetadata.encode(),
    );
    if (!success) {
      throw StateError(
        'Failed to update master password in SharedPreferences.',
      );
    }
    // Wipe the vault key copy
    _wipeBytes(vaultKey);
  }

  Future<void> persistRecoveryMaterial({
    required String profileId,
    required RecoveryMaterial material,
  }) async {
    // Validate context if present
    if (material.profileId != null && material.profileId != profileId) {
      throw StateError('Recovery material belongs to a different profile.');
    }
    final encoded = _preferences.getString(_metadataKey(profileId));
    if (encoded == null) {
      throw const VaultUnlockFailure('No local vault exists on this device.');
    }
    final metadata = VaultMetadata.decode(encoded);
    final updatedMetadata = VaultMetadata(
      masterWrappedKey: metadata.masterWrappedKey,
      recoveryWrappedKey: material.wrappedKey,
      version: _metadataVersion,
    );
    final success = await _preferences.setString(
      _metadataKey(profileId),
      updatedMetadata.encode(),
    );
    if (!success) {
      throw StateError('Failed to update recovery key in SharedPreferences.');
    }
  }

  Future<void> deleteVault(String profileId) async {
    await _preferences.remove(_metadataKey(profileId));
  }

  void _validateMasterPassword(String password) {
    if (password.length < 12) {
      throw ArgumentError.value(
        password.length,
        'masterPassword',
        'Must contain at least 12 characters.',
      );
    }
  }

  String normalizeRecoveryKey(String value) {
    return value.toUpperCase().replaceAll(RegExp('[^0-9A-F]'), '');
  }

  String _formatRecoveryKey(Uint8List bytes) {
    final groups = _recoveryGroups(bytes);
    return groups.join(' ');
  }

  List<String> _recoveryGroups(Uint8List bytes) {
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    return List<String>.generate(
      16,
      (index) => hex.substring(index * 4, (index + 1) * 4),
      growable: false,
    );
  }

  String _metadataKey(String profileId) => 'vaultkey.$profileId.metadata.v1';

  void _wipeBytes(Uint8List bytes) {
    bytes.fillRange(0, bytes.length, 0);
  }
}
