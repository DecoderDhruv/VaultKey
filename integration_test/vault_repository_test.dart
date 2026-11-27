import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/vault/data/vault_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'SQLCipher vault round-trips an entry without plaintext on disk',
    (tester) async {
      final crypto = CryptoService();
      const profileId = 'integration-test-profile';
      final repository = VaultRepository(
        cryptoService: crypto,
        profileId: profileId,
      );
      final vaultKey = await crypto.randomBytes(32);
      final now = DateTime.now();
      const secretPassword = 'IntegrationSecret!42';

      await repository.open(vaultKey);
      final entry = VaultEntry(
        id: 'integration-entry',
        title: 'Integration Bank',
        username: 'integration@example.com',
        password: secretPassword,
        url: 'https://example.com',
        notes: 'A private secure note',
        createdAt: now,
        updatedAt: now,
      );
      await repository.saveEntry(entry);

      final entries = await repository.listEntries();
      expect(entries, hasLength(1));
      expect(entries.single.title, entry.title);
      expect(entries.single.password, secretPassword);

      final supportDirectory = await getApplicationSupportDirectory();
      final profileDirectoryName = (await crypto.sha256Hex(
        utf8.encode(profileId),
      )).substring(0, 24);
      final databaseFile = File(
        path.join(
          supportDirectory.path,
          'vaultkey',
          profileDirectoryName,
          'vault.db',
        ),
      );
      expect(await databaseFile.exists(), isTrue);

      final rawDatabase = await databaseFile.readAsBytes();
      final searchable = latin1.decode(rawDatabase, allowInvalid: true);
      expect(searchable, isNot(contains(entry.title)));
      expect(searchable, isNot(contains(entry.username)));
      expect(searchable, isNot(contains(secretPassword)));
      expect(searchable, isNot(contains(entry.notes)));

      await repository.deleteVaultFiles();
    },
  );
}
