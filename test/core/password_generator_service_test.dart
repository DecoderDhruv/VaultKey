import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaultkey_auth/features/generator/password_generator_service.dart';

void main() {
  test('includes reference words and date while adding random characters', () {
    final service = PasswordGeneratorService(random: Random(42));
    final generated = service.generate(
      const PasswordGeneratorOptions(
        words: <String>['Happy', 'Blue'],
        dateOrNumber: '10052007',
        length: 24,
      ),
    );

    expect(generated.value, contains('Happy'));
    expect(generated.value, contains('Blue'));
    expect(generated.value, contains('10052007'));
    expect(generated.randomCharacterCount, greaterThanOrEqualTo(6));
    expect(generated.actualLength, greaterThanOrEqualTo(24));
  });

  test('excludes ambiguous characters when requested', () {
    final service = PasswordGeneratorService(random: Random(7));
    final generated = service.generate(
      const PasswordGeneratorOptions(
        words: <String>['Safe'],
        length: 32,
        excludeAmbiguous: true,
      ),
    );

    expect(generated.value, isNot(contains('I')));
    expect(generated.value, isNot(contains('l')));
    expect(generated.value, isNot(contains('1')));
    expect(generated.value, isNot(contains('O')));
    expect(generated.value, isNot(contains('0')));
  });

  test('requires at least one enabled character type', () {
    final service = PasswordGeneratorService(random: Random(1));
    expect(
      () => service.generate(
        const PasswordGeneratorOptions(
          useUppercase: false,
          useLowercase: false,
          useDigits: false,
          useSymbols: false,
        ),
      ),
      throwsArgumentError,
    );
  });
}
