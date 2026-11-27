import 'dart:math';

class PasswordGeneratorOptions {
  const PasswordGeneratorOptions({
    this.words = const <String>[],
    this.dateOrNumber,
    this.length = 20,
    this.useUppercase = true,
    this.useLowercase = true,
    this.useDigits = true,
    this.useSymbols = true,
    this.separator = '-',
    this.excludeAmbiguous = true,
    this.preserveWordCase = true,
  });

  final List<String> words;
  final String? dateOrNumber;
  final int length;
  final bool useUppercase;
  final bool useLowercase;
  final bool useDigits;
  final bool useSymbols;
  final String separator;
  final bool excludeAmbiguous;
  final bool preserveWordCase;
}

class GeneratedPassword {
  const GeneratedPassword({
    required this.value,
    required this.actualLength,
    required this.randomCharacterCount,
  });

  final String value;
  final int actualLength;
  final int randomCharacterCount;
}

/// Generates passwords with a cryptographically secure random source.
///
/// Reference words and dates improve memorability, while random characters
/// provide the unpredictable part of the password.
class PasswordGeneratorService {
  PasswordGeneratorService({Random? random})
    : _random = random ?? Random.secure();

  final Random _random;

  static const String _uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _lowercase = 'abcdefghijklmnopqrstuvwxyz';
  static const String _digits = '0123456789';
  static const String _symbols = r'!@#$%^&*()-_=+[]{};:,.?';
  static const String _ambiguous = 'Il1O0o|`\'"';

  GeneratedPassword generate(PasswordGeneratorOptions options) {
    if (!options.useUppercase &&
        !options.useLowercase &&
        !options.useDigits &&
        !options.useSymbols) {
      throw ArgumentError('At least one character type must be enabled.');
    }

    final pools = <String>[
      if (options.useUppercase) _filter(_uppercase, options.excludeAmbiguous),
      if (options.useLowercase) _filter(_lowercase, options.excludeAmbiguous),
      if (options.useDigits) _filter(_digits, options.excludeAmbiguous),
      if (options.useSymbols) _filter(_symbols, options.excludeAmbiguous),
    ].where((pool) => pool.isNotEmpty).toList(growable: false);
    if (pools.isEmpty) {
      throw ArgumentError('No characters are available with these options.');
    }

    final referenceParts = <String>[
      for (final rawWord in options.words)
        if (rawWord.trim().isNotEmpty)
          _normalizeReference(rawWord.trim(), options.preserveWordCase),
      if ((options.dateOrNumber ?? '').trim().isNotEmpty)
        _normalizeReference(options.dateOrNumber!.trim(), true),
    ].where((part) => part.isNotEmpty).toList(growable: false);

    final separatorLength = referenceParts.isEmpty
        ? 0
        : (referenceParts.length - 1) * options.separator.length;
    final fixedLength =
        referenceParts.fold<int>(0, (total, part) => total + part.length) +
        separatorLength;
    final randomSeparatorLength = referenceParts.isEmpty
        ? 0
        : options.separator.length;
    final randomCount = max(
      6,
      options.length - fixedLength - randomSeparatorLength,
    );
    final combinedPool = pools.join();
    final randomCharacters = <String>[];

    // Guarantee at least one character from every enabled category.
    for (final pool in pools) {
      randomCharacters.add(_pick(pool));
    }
    while (randomCharacters.length < randomCount) {
      randomCharacters.add(_pick(combinedPool));
    }
    _shuffle(randomCharacters);

    final parts = <String>[...referenceParts, randomCharacters.join()];
    _shuffle(parts);
    final value = parts.join(options.separator);
    return GeneratedPassword(
      value: value,
      actualLength: value.length,
      randomCharacterCount: randomCharacters.length,
    );
  }

  String _filter(String pool, bool excludeAmbiguous) {
    if (!excludeAmbiguous) {
      return pool;
    }
    return pool
        .split('')
        .where((character) => !_ambiguous.contains(character))
        .join();
  }

  String _normalizeReference(String value, bool preserveCase) {
    final sanitized = value.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (sanitized.isEmpty) {
      return '';
    }
    if (preserveCase) {
      return sanitized;
    }
    final style = _random.nextInt(3);
    if (style == 0) {
      return sanitized.toLowerCase();
    }
    if (style == 1) {
      return sanitized.toUpperCase();
    }
    return sanitized[0].toUpperCase() + sanitized.substring(1).toLowerCase();
  }

  String _pick(String pool) => pool[_random.nextInt(pool.length)];

  void _shuffle(List<String> values) {
    for (var index = values.length - 1; index > 0; index--) {
      final swapIndex = _random.nextInt(index + 1);
      final temporary = values[index];
      values[index] = values[swapIndex];
      values[swapIndex] = temporary;
    }
  }
}
