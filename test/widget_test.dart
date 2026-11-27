import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/features/generator/presentation/password_generator_screen.dart';

void main() {
  testWidgets('password generator shows a generated password', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PasswordGeneratorScreen())),
    );
    await tester.pump();

    expect(find.text('Password generator'), findsOneWidget);
    expect(find.text('Generate new password'), findsOneWidget);
    expect(find.text('Cryptographically secure randomness'), findsOneWidget);
  });
}
