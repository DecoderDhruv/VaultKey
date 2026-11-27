import 'dart:math';

class PasswordStrength {
  const PasswordStrength({
    required this.score,
    required this.label,
    required this.entropyBits,
  });

  final int score;
  final String label;
  final double entropyBits;
}

class PasswordStrengthService {
  const PasswordStrengthService();

  PasswordStrength evaluate(String password) {
    if (password.isEmpty) {
      return const PasswordStrength(score: 0, label: 'Empty', entropyBits: 0);
    }

    var poolSize = 0;
    if (password.contains(RegExp('[a-z]'))) poolSize += 26;
    if (password.contains(RegExp('[A-Z]'))) poolSize += 26;
    if (password.contains(RegExp('[0-9]'))) poolSize += 10;
    if (password.contains(RegExp(r'[^A-Za-z0-9]'))) poolSize += 33;

    double entropy =
        password.length *
        (poolSize <= 0 ? 1.0 : (log(poolSize).toDouble() / ln2));
    final lower = password.toLowerCase();
    const commonParts = <String>[
      'password',
      'qwerty',
      'admin',
      'welcome',
      'happy',
      'love',
    ];
    for (final part in commonParts) {
      if (lower.contains(part)) {
        entropy -= 12;
      }
    }
    if (RegExp(r'^(.)\1+$').hasMatch(password)) {
      entropy -= 15;
    }
    if (RegExp(r'\d{4,}').hasMatch(password)) {
      entropy -= 4;
    }
    entropy = entropy.clamp(0, 256).toDouble();

    if (entropy < 35) {
      return PasswordStrength(score: 0, label: 'Weak', entropyBits: entropy);
    }
    if (entropy < 60) {
      return PasswordStrength(score: 1, label: 'Fair', entropyBits: entropy);
    }
    if (entropy < 90) {
      return PasswordStrength(score: 2, label: 'Strong', entropyBits: entropy);
    }
    return PasswordStrength(score: 3, label: 'Excellent', entropyBits: entropy);
  }
}
