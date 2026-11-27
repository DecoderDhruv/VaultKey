import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Parameters used by Argon2id. Memory is measured in 1 KiB blocks.
class Argon2Policy {
  const Argon2Policy({
    required this.memory,
    required this.iterations,
    required this.parallelism,
  });

  /// OWASP's minimum baseline: 19 MiB, two iterations, one lane.
  static const Argon2Policy production = Argon2Policy(
    memory: 19 * 1024,
    iterations: 2,
    parallelism: 1,
  );

  final int memory;
  final int iterations;
  final int parallelism;

  Map<String, Object> toJson() => <String, Object>{
    'memory': memory,
    'iterations': iterations,
    'parallelism': parallelism,
  };

  factory Argon2Policy.fromJson(Map<String, dynamic> json) {
    return Argon2Policy(
      memory: (json['memory'] as num).toInt(),
      iterations: (json['iterations'] as num).toInt(),
      parallelism: (json['parallelism'] as num).toInt(),
    );
  }
}

/// A secret encrypted with a password-derived key.
///
/// The password and the derived key are never persisted.
class WrappedSecret {
  const WrappedSecret({
    required this.version,
    required this.policy,
    required this.salt,
    required this.nonce,
    required this.cipherText,
    required this.mac,
  });

  final int version;
  final Argon2Policy policy;
  final String salt;
  final String nonce;
  final String cipherText;
  final String mac;

  Map<String, Object> toJson() => <String, Object>{
    'version': version,
    'kdf': 'argon2id',
    'policy': policy.toJson(),
    'salt': salt,
    'nonce': nonce,
    'cipherText': cipherText,
    'mac': mac,
  };

  String encode() => jsonEncode(toJson());

  factory WrappedSecret.decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    if (json['version'] != 1 || json['kdf'] != 'argon2id') {
      throw const FormatException('Unsupported wrapped-key format.');
    }
    return WrappedSecret(
      version: json['version'] as int,
      policy: Argon2Policy.fromJson(json['policy'] as Map<String, dynamic>),
      salt: json['salt'] as String,
      nonce: json['nonce'] as String,
      cipherText: json['cipherText'] as String,
      mac: json['mac'] as String,
    );
  }

  factory WrappedSecret.fromJson(Map<String, dynamic> json) {
    return WrappedSecret(
      version: json['version'] as int,
      policy: Argon2Policy.fromJson(json['policy'] as Map<String, dynamic>),
      salt: json['salt'] as String,
      nonce: json['nonce'] as String,
      cipherText: json['cipherText'] as String,
      mac: json['mac'] as String,
    );
  }
}

/// Low-level cryptographic operations used by VaultKey.
///
/// All encryption uses authenticated encryption (AES-256-GCM). All passwords
/// used for key derivation use Argon2id rather than a fast general-purpose hash.
class CryptoService {
  CryptoService({Random? random}) : _random = random ?? Random.secure();

  final Random _random;
  final AesGcm _aesGcm = AesGcm.with256bits();
  final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  Future<Uint8List> randomBytes(int length) async {
    if (length < 1) {
      throw ArgumentError.value(length, 'length', 'Must be positive.');
    }
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _random.nextInt(256)),
    );
  }

  Future<Uint8List> deriveArgon2id(
    String password,
    List<int> salt, {
    Argon2Policy policy = Argon2Policy.production,
  }) async {
    final algorithm = Argon2id(
      memory: policy.memory,
      iterations: policy.iterations,
      parallelism: policy.parallelism,
      hashLength: 32,
    );
    final key = await algorithm.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  Future<SecretBox> encryptBytes(
    List<int> clearText,
    List<int> key, {
    List<int>? nonce,
    List<int> aad = const <int>[],
  }) async {
    return _aesGcm.encrypt(
      clearText,
      secretKey: SecretKey(key),
      nonce: nonce ?? await randomBytes(_aesGcm.nonceLength),
      aad: aad,
    );
  }

  Future<Uint8List> decryptBytes(
    SecretBox box,
    List<int> key, {
    List<int> aad = const <int>[],
  }) async {
    final clearText = await _aesGcm.decrypt(
      box,
      secretKey: SecretKey(key),
      aad: aad,
    );
    return Uint8List.fromList(clearText);
  }

  /// Derives a key dedicated to entry encryption from the random vault key.
  Future<SecretKey> deriveEntryKey(Uint8List vaultKey) {
    // RFC 5869 defines an omitted HKDF salt as HashLen zero bytes. Supplying
    // those bytes explicitly is equivalent and avoids an Android cryptography
    // plugin limitation that rejects an empty HMAC key.
    final hkdfSalt = Uint8List(32);
    return _hkdf.deriveKey(
      secretKey: SecretKey(vaultKey),
      nonce: hkdfSalt,
      info: utf8.encode('vaultkey/entry-encryption/v1'),
    );
  }

  Future<WrappedSecret> wrapSecret(
    Uint8List secret,
    String password, {
    required String context,
    Argon2Policy policy = Argon2Policy.production,
  }) async {
    final salt = await randomBytes(16);
    final key = await deriveArgon2id(password, salt, policy: policy);
    final nonce = await randomBytes(_aesGcm.nonceLength);
    final box = await encryptBytes(
      secret,
      key,
      nonce: nonce,
      aad: utf8.encode(context),
    );
    return WrappedSecret(
      version: 1,
      policy: policy,
      salt: base64UrlEncode(salt),
      nonce: base64UrlEncode(nonce),
      cipherText: base64UrlEncode(box.cipherText),
      mac: base64UrlEncode(box.mac.bytes),
    );
  }

  Future<Uint8List> unwrapSecret(
    WrappedSecret wrapped,
    String password, {
    required String context,
  }) async {
    final salt = base64Url.decode(wrapped.salt);
    final key = await deriveArgon2id(password, salt, policy: wrapped.policy);
    final box = SecretBox(
      base64Url.decode(wrapped.cipherText),
      nonce: base64Url.decode(wrapped.nonce),
      mac: Mac(base64Url.decode(wrapped.mac)),
    );
    return decryptBytes(box, key, aad: utf8.encode(context));
  }

  Future<String> sha256Hex(List<int> bytes) async {
    final digest = await Sha256().hash(bytes);
    return digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
