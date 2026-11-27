import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/vault/presentation/master_setup_screen.dart';

void main() {
  testWidgets('keyboard submission cannot bypass the master-password warning', (
    tester,
  ) async {
    final controller = _RecordingAppController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appControllerProvider.overrideWith(() => controller)],
        child: const MaterialApp(home: MasterSetupScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'mastervaultpass2026');
    await tester.enterText(fields.at(1), 'mastervaultpass2026');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(controller.prepareCalled, isFalse);
    expect(
      find.text(
        'Confirm that you understand the master password cannot be reset.',
      ),
      findsOneWidget,
    );
  });
}

class _RecordingAppController extends AppController {
  bool prepareCalled = false;

  @override
  Future<AppState> build() async {
    return const AppState(phase: VaultPhase.needsSetup);
  }

  @override
  Future<void> prepareVault(String masterPassword) async {
    prepareCalled = true;
  }
}
