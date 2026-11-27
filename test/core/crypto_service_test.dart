import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/core/crypto/password_verifier_service.dart';

void main() {
  const testPolicy = Argon2Policy(memory: 64, iterations: 1, parallelism: 1);

  group('CryptoService', () {
    test('wraps and unwraps a secret with Argon2id and AES-GCM', () async {
      final crypto = CryptoService();
      final secret = await crypto.randomBytes(32);

      final wrapped = await crypto.wrapSecret(
        secret,
        'correct horse battery staple',
        context: 'test/context/v1',
        policy: testPolicy,
      );
      final unwrapped = await crypto.unwrapSecret(
        wrapped,
        'correct horse battery staple',
        context: 'test/context/v1',
      );

      expect(unwrapped, secret);
    });

    test('rejects an incorrect password', () async {
      final crypto = CryptoService();
      final secret = await crypto.randomBytes(32);
      final wrapped = await crypto.wrapSecret(
        secret,
        'correct password',
        context: 'test/context/v1',
        policy: testPolicy,
      );

      expect(
        () => crypto.unwrapSecret(
          wrapped,
          'incorrect password',
          context: 'test/context/v1',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('derives a deterministic 256-bit entry key', () async {
      final crypto = CryptoService();
      final vaultKey = await crypto.randomBytes(32);

      final first = await (await crypto.deriveEntryKey(vaultKey))
          .extractBytes();
      final second = await (await crypto.deriveEntryKey(vaultKey))
          .extractBytes();
      final other = await (await crypto.deriveEntryKey(
        await crypto.randomBytes(32),
      )).extractBytes();

      expect(first, hasLength(32));
      expect(first, second);
      expect(first, isNot(other));
    });

    test('rejects ciphertext modified for a different context', () async {
      final crypto = CryptoService();
      final key = await crypto.randomBytes(32);
      final box = await crypto.encryptBytes(
        <int>[1, 2, 3, 4],
        key,
        aad: <int>[1],
      );

      expect(
        () => crypto.decryptBytes(box, key, aad: <int>[2]),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('PasswordVerifierService', () {
    test('verifies only the original password', () async {
      final crypto = CryptoService();
      final service = PasswordVerifierService(
        cryptoService: crypto,
        policy: testPolicy,
      );
      final verifier = await service.create('MySecretPassword!');

      expect(verifier, startsWith(r'$argon2id$v=19$'));
      expect(await service.verify('MySecretPassword!', verifier), isTrue);
      expect(await service.verify('wrong password', verifier), isFalse);
    });
  });
}
