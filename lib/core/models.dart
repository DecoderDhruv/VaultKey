import 'dart:convert';

import 'package:vaultkey_auth/core/crypto/crypto_service.dart';

class AuthAccount {
  const AuthAccount({
    required this.uid,
    required this.email,
    required this.profileId,
  });

  final String uid;
  final String email;

  /// Project-scoped namespace used for this account's local vault.
  final String profileId;

  /// Always true since we no longer require phone verification.
  bool get hasVerifiedPhone => true;
}

class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.title,
    required this.username,
    required this.password,
    required this.url,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.passwordVerifier,
  });

  final String id;
  final String title;
  final String username;
  final String password;
  final String url;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? passwordVerifier;

  VaultEntry copyWith({
    String? title,
    String? username,
    String? password,
    String? url,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? passwordVerifier,
    bool clearPasswordVerifier = false,
  }) {
    return VaultEntry(
      id: id,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      url: url ?? this.url,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      passwordVerifier: clearPasswordVerifier
          ? null
          : passwordVerifier ?? this.passwordVerifier,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'username': username,
    'password': password,
    'url': url,
    'notes': notes,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'passwordVerifier': passwordVerifier,
  };

  factory VaultEntry.fromJson(Map<String, dynamic> json) {
    return VaultEntry(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      username: json['username'] as String? ?? '',
      password: json['password'] as String? ?? '',
      url: json['url'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
      passwordVerifier: json['passwordVerifier'] as String?,
    );
  }

  String encode() => jsonEncode(toJson());

  factory VaultEntry.decode(String value) {
    return VaultEntry.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }
}

enum VaultPhase {
  signedOut,
  needsSetup,
  awaitingRecoveryConfirmation,
  locked,
  unlocked,
}

class AppState {
  const AppState({
    required this.phase,
    this.account,
    this.entries = const <VaultEntry>[],
    this.pendingSetup,
  });

  const AppState.signedOut()
    : phase = VaultPhase.signedOut,
      account = null,
      entries = const <VaultEntry>[],
      pendingSetup = null;

  final VaultPhase phase;
  final AuthAccount? account;
  final List<VaultEntry> entries;
  final PendingVaultSetup? pendingSetup;

  bool get isAuthenticated => account != null;

  bool get canAccessVault => account != null;
}

class PendingVaultSetup {
  const PendingVaultSetup({
    required this.recoveryKey,
    required this.challengeGroup,
    required this.masterWrappedKey,
    required this.recoveryWrappedKey,
    required this.vaultKey,
  });

  final String recoveryKey;
  final String challengeGroup;
  final WrappedSecret masterWrappedKey;
  final WrappedSecret recoveryWrappedKey;
  final List<int> vaultKey;
}
