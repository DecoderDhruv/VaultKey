// Named public constructor parameters intentionally differ from private fields.
// ignore_for_file: prefer_initializing_formals

import 'dart:convert';

import 'package:vaultkey_auth/core/crypto/crypto_service.dart';

/// Creates and checks salted Argon2id password verifiers.
///
/// A verifier proves that a candidate password matches without storing the
/// original password. It cannot be used to recover the password.
class PasswordVerifierService {
  PasswordVerifierService({
    required CryptoService cryptoService,
    Argon2Policy policy = Argon2Policy.production,
  }) : _cryptoService = cryptoService,
       _policy = policy;

  final CryptoService _cryptoService;
  final Argon2Policy _policy;

  Future<String> create(String password) async {
    final salt = await _cryptoService.randomBytes(16);
    final hash = await _cryptoService.deriveArgon2id(
      password,
      salt,
      policy: _policy,
    );
    return _encode(salt: salt, hash: hash, policy: _policy);
  }

  Future<bool> verify(String password, String verifier) async {
    try {
      final parts = verifier.split(r'$');
      if (parts.length != 6 || parts[0].isNotEmpty || parts[1] != 'argon2id') {
        return false;
      }
      if (parts[2] != 'v=19') {
        return false;
      }
      final parameterParts = parts[3].split(',');
      if (parameterParts.length != 3) {
        return false;
      }
      final policy = Argon2Policy(
        memory: int.parse(parameterParts[0].substring(2)),
        iterations: int.parse(parameterParts[1].substring(2)),
        parallelism: int.parse(parameterParts[2].substring(2)),
      );
      final salt = _decodeBase64Url(parts[4]);
      final expected = _decodeBase64Url(parts[5]);
      final actual = await _cryptoService.deriveArgon2id(
        password,
        salt,
        policy: policy,
      );
      return _constantTimeEquals(expected, actual);
    } on FormatException {
      return false;
    } on ArgumentError {
      return false;
    }
  }

  String _encode({
    required List<int> salt,
    required List<int> hash,
    required Argon2Policy policy,
  }) {
    return <String>[
      '',
      'argon2id',
      'v=19',
      'm=${policy.memory},t=${policy.iterations},p=${policy.parallelism}',
      base64UrlEncode(salt).replaceAll('=', ''),
      base64UrlEncode(hash).replaceAll('=', ''),
    ].join(r'$');
  }

  List<int> _decodeBase64Url(String value) {
    final padding = (4 - value.length % 4) % 4;
    return base64Url.decode('$value${'=' * padding}');
  }

  bool _constantTimeEquals(List<int> left, List<int> right) {
    var difference = left.length ^ right.length;
    final length = left.length < right.length ? left.length : right.length;
    for (var index = 0; index < length; index++) {
      difference |= left[index] ^ right[index];
    }
    return difference == 0;
  }
}
