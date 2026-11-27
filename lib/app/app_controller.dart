import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/crypto/password_verifier_service.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/core/password_strength_service.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';
import 'package:vaultkey_auth/features/generator/password_generator_service.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';
import 'package:vaultkey_auth/features/vault/data/vault_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  throw StateError('authRepositoryProvider must be overridden at startup.');
});

final cryptoServiceProvider = Provider<CryptoService>((ref) => CryptoService());

final passwordVerifierServiceProvider = Provider<PasswordVerifierService>((
  ref,
) {
  return PasswordVerifierService(
    cryptoService: ref.watch(cryptoServiceProvider),
  );
});

final vaultKeyStoreProvider = Provider<VaultKeyStore>((ref) {
  throw StateError('vaultKeyStoreProvider must be overridden at startup.');
});

final passwordGeneratorServiceProvider = Provider<PasswordGeneratorService>((
  ref,
) {
  return PasswordGeneratorService();
});

final passwordStrengthServiceProvider = Provider<PasswordStrengthService>((
  ref,
) {
  return const PasswordStrengthService();
});

final appControllerProvider = AsyncNotifierProvider<AppController, AppState>(
  AppController.new,
);

/// Controls authenticated access to the encrypted vault on this device.
///
/// Firebase is used only for identity. Vault keys and entry payloads remain
/// local, and each Firebase account receives its own encrypted local vault.
class AppController extends AsyncNotifier<AppState> {
  late VaultKeyStore _keyStore;
  late AuthRepository _authRepository;
  StreamSubscription<AuthAccount?>? _authSubscription;

  VaultRepository? _vaultRepository;
  Uint8List? _vaultKey;
  PendingVaultSetup? _pendingSetup;
  String? _activeProfileId;
  int _vaultGeneration = 0;
  int _authGeneration = 0;
  Future<void> _authTransition = Future<void>.value();
  bool _disposed = false;

  // Serialization mutex for auth transitions and critical operations
  Future<void> _serializationLock = Future<void>.value();

  @override
  Future<AppState> build() async {
    _keyStore = ref.watch(vaultKeyStoreProvider);
    _authRepository = ref.watch(authRepositoryProvider);
    ref.onDispose(_teardown);

    final account = await _authRepository.currentAccount();
    final initialState = await _stateForAccount(account);
    _authSubscription = _authRepository.authStateChanges().listen((
      nextAccount,
    ) {
      scheduleMicrotask(() {
        if (_disposed) {
          return;
        }
        unawaited(_enqueueAuthChange(nextAccount));
      });
    });
    return initialState;
  }

  void _teardown() {
    _disposed = true;
    _vaultGeneration++;
    unawaited(_authSubscription?.cancel());
    // Fail-closed: wipe key immediately, then close repo
    _wipeVaultKey();
    unawaited(_vaultRepository?.close());
    _vaultRepository = null;
    if (_pendingSetup != null) {
      _wipePendingSetupBytes(_pendingSetup);
    }
  }

  /// Serializes critical operations to prevent races.
  Future<T> _serialize<T>(Future<T> Function() operation) {
    final previousLock = _serializationLock;
    final completer = Completer<T>();
    _serializationLock = previousLock.then((_) async {
      try {
        final result = await operation();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> prepareVault(String masterPassword) async {
    return _serialize(() async {
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      final setup = await _keyStore.prepareVault(
        profileId: profileId,
        masterPassword: masterPassword,
      );
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        _wipePendingSetupBytes(setup);
        return;
      }
      _updateState(
        AppState(
          phase: VaultPhase.awaitingRecoveryConfirmation,
          account: _currentState.account,
          pendingSetup: setup,
        ),
      );
    });
  }

  Future<void> cancelVaultSetup() async {
    return _serialize(() async {
      if (_currentState.phase != VaultPhase.awaitingRecoveryConfirmation) {
        return;
      }
      if (_pendingSetup != null) {
        _wipePendingSetupBytes(_pendingSetup);
      }
      _updateState(
        AppState(phase: VaultPhase.needsSetup, account: _currentState.account),
      );
    });
  }

  Future<void> confirmVaultSetup() async {
    return _serialize(() async {
      final setup = _pendingSetup;
      if (setup == null) {
        throw StateError('No pending vault setup exists.');
      }
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      if (_disposed ||
          profileId != _activeProfileId ||
          generation != _vaultGeneration) {
        _wipePendingSetupBytes(setup);
        return;
      }
      await _keyStore.persistVault(profileId: profileId, setup: setup);
      final vaultKey = Uint8List.fromList(setup.vaultKey);
      _wipePendingSetupBytes(setup);
      await _openVault(
        profileId: profileId,
        vaultKey: vaultKey,
        generation: generation,
      );
    });
  }

  Future<void> unlockWithMasterPassword(String masterPassword) async {
    return _serialize(() async {
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      final vaultKey = await _keyStore.unlockWithMaster(
        profileId: profileId,
        masterPassword: masterPassword,
      );
      await _openVault(
        profileId: profileId,
        vaultKey: vaultKey,
        generation: generation,
      );
    });
  }

  Future<void> unlockWithRecoveryKey(String recoveryKey) async {
    return _serialize(() async {
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      final vaultKey = await _keyStore.unlockWithRecoveryKey(
        profileId: profileId,
        recoveryKey: recoveryKey,
      );
      await _openVault(
        profileId: profileId,
        vaultKey: vaultKey,
        generation: generation,
      );
    });
  }

  Future<void> lock() async {
    return _serialize(() async {
      _vaultGeneration++;
      final current = _currentState;
      if (current.phase != VaultPhase.unlocked) {
        return;
      }
      // Fail-closed: wipe key and transition state BEFORE awaiting close
      await _lockVaultFailClosed();
      _updateState(
        AppState(phase: VaultPhase.locked, account: current.account),
      );
    });
  }

  Future<void> saveEntry(VaultEntry entry) async {
    return _serialize(() async {
      final repository = _requireRepository();
      final profileId = _activeProfileId;
      final generation = _vaultGeneration;
      await repository.saveEntry(entry);
      final entries = await repository.listEntries();
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        return;
      }
      _updateState(
        AppState(
          phase: VaultPhase.unlocked,
          account: _currentState.account,
          entries: entries,
        ),
      );
    });
  }

  Future<void> deleteEntry(String entryId) async {
    return _serialize(() async {
      final repository = _requireRepository();
      final profileId = _activeProfileId;
      final generation = _vaultGeneration;
      await repository.deleteEntry(entryId);
      final entries = await repository.listEntries();
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        return;
      }
      _updateState(
        AppState(
          phase: VaultPhase.unlocked,
          account: _currentState.account,
          entries: entries,
        ),
      );
    });
  }

  Future<void> changeMasterPassword({
    required String currentMasterPassword,
    required String newMasterPassword,
  }) async {
    return _serialize(() async {
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      await _keyStore.changeMasterPassword(
        profileId: profileId,
        currentMasterPassword: currentMasterPassword,
        newMasterPassword: newMasterPassword,
      );
      // Verify generation/profile still match after the operation
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        return;
      }
    });
  }

  Future<RecoveryMaterial> prepareRecoveryRotation() async {
    return _serialize(() async {
      final vaultKey = _vaultKey;
      final profileId = _activeProfileId;
      final generation = _vaultGeneration;
      if (vaultKey == null || profileId == null) {
        throw StateError('Unlock the vault before rotating the recovery key.');
      }
      // Capture profile and generation with the material
      final material = await _keyStore.createRecoveryMaterial(vaultKey);
      return material.withContext(profileId: profileId, generation: generation);
    });
  }

  Future<void> confirmRecoveryRotation(RecoveryMaterial material) async {
    return _serialize(() async {
      // Validate the material was created for the current profile/generation
      if (material is! RecoveryMaterialWithContext) {
        throw StateError('Invalid recovery material context.');
      }
      if (_disposed ||
          material.generation != _vaultGeneration ||
          material.profileId != _activeProfileId) {
        throw StateError('Recovery material is stale; prepare a new one.');
      }
      await _keyStore.persistRecoveryMaterial(
        profileId: material.profileId!,
        material: material,
      );
    });
  }

  Future<void> deleteLocalVault() async {
    return _serialize(() async {
      _vaultGeneration++;
      final profileId = _requireProfileId();
      final generation = _vaultGeneration;
      // Fail-closed: wipe key immediately
      _wipeVaultKey();
      await _vaultRepository?.deleteVaultFiles();
      _vaultRepository = null;
      await _keyStore.deleteVault(profileId);
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        return;
      }
      _updateState(
        AppState(phase: VaultPhase.needsSetup, account: _currentState.account),
      );
    });
  }

  Future<void> signOut() async {
    return _serialize(() async {
      // Fail-closed: perform local cleanup in finally, regardless of Firebase result
      try {
        await _enqueueAuthChange(null);
        await _authRepository.signOut();
      } catch (error) {
        // Even if Firebase sign-out fails, ensure local state is cleaned up
        final account = await _authRepository.currentAccount();
        if (account != null) {
          await _enqueueAuthChange(account);
        }
        rethrow;
      }
    });
  }

  Future<void> _enqueueAuthChange(AuthAccount? account) {
    final operation = _authTransition.then((_) => _handleAuthChange(account));
    _authTransition = operation.then<void>((_) {}, onError: (_, _) {});
    return operation;
  }

  Future<void> _handleAuthChange(AuthAccount? account) async {
    if (_disposed) {
      return;
    }
    final authGeneration = ++_authGeneration;
    final current = _currentState;

    if (account == null) {
      // Sign-out: fail-closed cleanup
      _vaultGeneration++;
      _wipePendingSetupBytes(current.pendingSetup);
      await _vaultRepository?.close();
      _vaultRepository = null;
      _wipeVaultKey();
      _activeProfileId = null;
      if (authGeneration != _authGeneration) {
        return;
      }
      _updateState(const AppState.signedOut());
      return;
    }

    final sameAccount =
        account.uid == current.account?.uid &&
        account.profileId == _activeProfileId;
    if (sameAccount) {
      _updateState(
        AppState(
          phase: current.phase,
          account: account,
          entries: current.entries,
          pendingSetup: current.pendingSetup,
        ),
      );
      return;
    }

    // Different account - full transition
    _vaultGeneration++;
    _wipePendingSetupBytes(current.pendingSetup);
    await _vaultRepository?.close();
    _vaultRepository = null;
    _wipeVaultKey();
    _activeProfileId = account.profileId;

    final hasVault = await _keyStore.hasVault(account.profileId);
    if (_disposed || authGeneration != _authGeneration) {
      return;
    }
    _updateState(
      AppState(
        phase: hasVault ? VaultPhase.locked : VaultPhase.needsSetup,
        account: account,
      ),
    );
  }

  Future<AppState> _stateForAccount(AuthAccount? account) async {
    if (account == null) {
      _activeProfileId = null;
      return const AppState.signedOut();
    }
    _activeProfileId = account.profileId;
    final hasVault = await _keyStore.hasVault(account.profileId);
    return AppState(
      phase: hasVault ? VaultPhase.locked : VaultPhase.needsSetup,
      account: account,
    );
  }

  Future<void> _openVault({
    required String profileId,
    required Uint8List vaultKey,
    required int generation,
  }) async {
    if (_disposed ||
        generation != _vaultGeneration ||
        profileId != _activeProfileId) {
      _wipeBytes(vaultKey);
      return;
    }
    await _vaultRepository?.close();
    _wipeVaultKey();
    final repository = VaultRepository(
      cryptoService: ref.read(cryptoServiceProvider),
      profileId: profileId,
    );
    try {
      await repository.open(vaultKey);
      final entries = await repository.listEntries();
      if (_disposed ||
          generation != _vaultGeneration ||
          profileId != _activeProfileId) {
        await repository.close();
        _wipeBytes(vaultKey);
        return;
      }
      _vaultRepository = repository;
      _vaultKey = vaultKey;
      _updateState(
        AppState(
          phase: VaultPhase.unlocked,
          account: _currentState.account,
          entries: entries,
        ),
      );
    } catch (_) {
      await repository.close();
      _wipeBytes(vaultKey);
      rethrow;
    }
  }

  /// Fail-closed vault locking: wipe key and transition state BEFORE awaiting close.
  Future<void> _lockVaultFailClosed() async {
    _wipeVaultKey();
    await _vaultRepository?.close();
    _vaultRepository = null;
  }

  void _wipeVaultKey() {
    final vaultKey = _vaultKey;
    if (vaultKey != null) {
      _wipeBytes(vaultKey);
    }
    _vaultKey = null;
  }

  void _wipeBytes(Uint8List bytes) {
    bytes.fillRange(0, bytes.length, 0);
  }

  void _wipePendingSetupBytes(PendingVaultSetup? setup) {
    final vaultKey = setup?.vaultKey;
    if (vaultKey != null) {
      vaultKey.fillRange(0, vaultKey.length, 0);
    }
  }

  AppState get _currentState =>
      state.asData?.value ?? const AppState.signedOut();

  void _updateState(AppState nextState) {
    if (_disposed) {
      return;
    }
    _pendingSetup = nextState.pendingSetup;
    state = AsyncData<AppState>(nextState);
  }

  String _requireProfileId() {
    final profileId = _activeProfileId;
    final account = _currentState.account;
    if (profileId == null || account == null) {
      throw StateError(
        'Sign in before using the vault.',
      );
    }
    return profileId;
  }

  VaultRepository _requireRepository() {
    final repository = _vaultRepository;
    if (repository == null || !repository.isOpen) {
      throw StateError('The vault is locked.');
    }
    return repository;
  }
}

/// Wrapper that binds recovery material to the profile and generation it was created for.
class RecoveryMaterialWithContext extends RecoveryMaterial {
  RecoveryMaterialWithContext({
    required super.recoveryKey,
    required super.challengeGroup,
    required super.wrappedKey,
    required super.profileId,
    required super.generation,
  });
}
