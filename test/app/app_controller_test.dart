import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';

import '../support/fake_auth_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts signed out when Firebase has no current account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = await _createContainer();

    final state = await container.read(appControllerProvider.future);

    expect(state.phase, VaultPhase.signedOut);
    expect(state.account, isNull);
  });

  test('starts in vault setup for an authenticated account', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final account = AuthAccount(
      uid: 'firebase-user-1',
      email: 'user@example.com',
      profileId: 'firebase.v1.test-project.firebase-user-1',
    );
    final container = await _createContainer(
      authRepository: FakeAuthRepository(account: account),
    );

    final state = await container.read(appControllerProvider.future);

    expect(state.phase, VaultPhase.needsSetup);
    expect(state.account, account);
  });

  test(
    'starts locked when the authenticated account has a local vault',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const account = AuthAccount(
        uid: 'firebase-user-1',
        email: 'user@example.com',
        profileId: 'firebase.v1.test-project.firebase-user-1',
      );
      final preferences = await SharedPreferences.getInstance();
      final cryptoService = CryptoService();
      final keyStore = VaultKeyStore(
        preferences: preferences,
        cryptoService: cryptoService,
      );
      final setup = await keyStore.prepareVault(
        profileId: account.profileId,
        masterPassword: 'local-master-password',
      );
      await keyStore.persistVault(profileId: account.profileId, setup: setup);
      final container = await _createContainer(
        authRepository: FakeAuthRepository(account: account),
        keyStore: keyStore,
      );

      final state = await container.read(appControllerProvider.future);

      expect(state.phase, VaultPhase.locked);
      expect(state.account, account);
    },
  );
}

Future<ProviderContainer> _createContainer({
  FakeAuthRepository? authRepository,
  VaultKeyStore? keyStore,
}) async {
  final resolvedAuthRepository = authRepository ?? FakeAuthRepository();
  final resolvedKeyStore =
      keyStore ??
      VaultKeyStore(
        preferences: await SharedPreferences.getInstance(),
        cryptoService: CryptoService(),
      );
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(resolvedAuthRepository),
      vaultKeyStoreProvider.overrideWithValue(resolvedKeyStore),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(resolvedAuthRepository.dispose);
  return container;
}
