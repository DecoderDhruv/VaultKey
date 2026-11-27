import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';

void main() {
  const testPolicy = Argon2Policy(memory: 64, iterations: 1, parallelism: 1);

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'master password and recovery key both unwrap the same vault key',
    () async {
      final preferences = await SharedPreferences.getInstance();
      final store = VaultKeyStore(
        preferences: preferences,
        cryptoService: CryptoService(),
        policy: testPolicy,
      );
      const profileId = 'test-user';

      final setup = await store.prepareVault(
        profileId: profileId,
        masterPassword: 'a very strong master password',
      );
      await store.persistVault(profileId: profileId, setup: setup);

      final masterKey = await store.unlockWithMaster(
        profileId: profileId,
        masterPassword: 'a very strong master password',
      );
      final recoveryKey = await store.unlockWithRecoveryKey(
        profileId: profileId,
        recoveryKey: setup.recoveryKey,
      );

      expect(masterKey, setup.vaultKey);
      expect(recoveryKey, setup.vaultKey);
      expect(setup.recoveryKey.replaceAll(' ', ''), hasLength(64));
    },
  );

  test('master password rotation replaces the old credential', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = VaultKeyStore(
      preferences: preferences,
      cryptoService: CryptoService(),
      policy: testPolicy,
    );
    const profileId = 'test-user';
    final setup = await store.prepareVault(
      profileId: profileId,
      masterPassword: 'a very strong master password',
    );
    await store.persistVault(profileId: profileId, setup: setup);

    await store.changeMasterPassword(
      profileId: profileId,
      currentMasterPassword: 'a very strong master password',
      newMasterPassword: 'an even stronger replacement password',
    );

    expect(
      await store.unlockWithMaster(
        profileId: profileId,
        masterPassword: 'an even stronger replacement password',
      ),
      setup.vaultKey,
    );
    expect(
      () => store.unlockWithMaster(
        profileId: profileId,
        masterPassword: 'a very strong master password',
      ),
      throwsA(isA<VaultUnlockFailure>()),
    );
  });

  test('recovery key rotation invalidates the previous recovery key', () async {
    final preferences = await SharedPreferences.getInstance();
    final crypto = CryptoService();
    final store = VaultKeyStore(
      preferences: preferences,
      cryptoService: crypto,
      policy: testPolicy,
    );
    const profileId = 'test-user';
    final setup = await store.prepareVault(
      profileId: profileId,
      masterPassword: 'a very strong master password',
    );
    await store.persistVault(profileId: profileId, setup: setup);

    final replacement = await store.createRecoveryMaterial(
      Uint8List.fromList(setup.vaultKey),
    );
    await store.persistRecoveryMaterial(
      profileId: profileId,
      material: replacement,
    );

    expect(
      await store.unlockWithRecoveryKey(
        profileId: profileId,
        recoveryKey: replacement.recoveryKey,
      ),
      setup.vaultKey,
    );
    expect(
      () => store.unlockWithRecoveryKey(
        profileId: profileId,
        recoveryKey: setup.recoveryKey,
      ),
      throwsA(isA<VaultUnlockFailure>()),
    );
  });

  test('Firebase profile namespaces keep local vaults isolated', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = VaultKeyStore(
      preferences: preferences,
      cryptoService: CryptoService(),
      policy: testPolicy,
    );
    const profileA = 'firebase.v1.test-project.user-a';
    const profileB = 'firebase.v1.test-project.user-b';

    final setupA = await store.prepareVault(
      profileId: profileA,
      masterPassword: 'master password for account a',
    );
    final setupB = await store.prepareVault(
      profileId: profileB,
      masterPassword: 'master password for account b',
    );
    await store.persistVault(profileId: profileA, setup: setupA);
    await store.persistVault(profileId: profileB, setup: setupB);

    expect(
      await store.unlockWithMaster(
        profileId: profileA,
        masterPassword: 'master password for account a',
      ),
      setupA.vaultKey,
    );
    expect(
      await store.unlockWithMaster(
        profileId: profileB,
        masterPassword: 'master password for account b',
      ),
      setupB.vaultKey,
    );

    await store.deleteVault(profileA);

    expect(await store.hasVault(profileA), isFalse);
    expect(await store.hasVault(profileB), isTrue);
  });

  test('short master passwords are rejected', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = VaultKeyStore(
      preferences: preferences,
      cryptoService: CryptoService(),
      policy: testPolicy,
    );

    expect(
      () => store.prepareVault(
        profileId: 'test-user',
        masterPassword: 'too short',
      ),
      throwsArgumentError,
    );
  });

  test('incorrect master password is rejected', () async {
    final preferences = await SharedPreferences.getInstance();
    final store = VaultKeyStore(
      preferences: preferences,
      cryptoService: CryptoService(),
      policy: testPolicy,
    );
    const profileId = 'test-user';
    final setup = await store.prepareVault(
      profileId: profileId,
      masterPassword: 'a very strong master password',
    );
    await store.persistVault(profileId: profileId, setup: setup);

    expect(
      () => store.unlockWithMaster(
        profileId: profileId,
        masterPassword: 'wrong master password',
      ),
      throwsA(isA<VaultUnlockFailure>()),
    );
  });
}
