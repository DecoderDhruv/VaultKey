import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/features/auth/presentation/auth_screen.dart';

import '../../support/fake_auth_repository.dart';

void main() {
  testWidgets('registration collects email and password', (
    tester,
  ) async {
    final authRepository = FakeAuthRepository();
    addTearDown(authRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(authRepository)],
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VaultKey Auth'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);

    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Account password'), findsOneWidget);
    expect(find.text('Confirm account password'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });
}