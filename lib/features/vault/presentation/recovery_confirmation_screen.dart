import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/utils/clipboard_utils.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';

class RecoveryConfirmationScreen extends ConsumerStatefulWidget {
  const RecoveryConfirmationScreen({super.key});

  @override
  ConsumerState<RecoveryConfirmationScreen> createState() =>
      _RecoveryConfirmationScreenState();
}

class _RecoveryConfirmationScreenState
    extends ConsumerState<RecoveryConfirmationScreen> {
  final _challengeController = TextEditingController();
  bool _saved = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _challengeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(appControllerProvider).value?.pendingSetup;
    if (setup == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Recovery key')),
        body: const Center(child: Text('No recovery key is pending.')),
      );
    }
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Save your recovery key'),
        leading: IconButton(
          tooltip: 'Cancel setup',
          onPressed: _isSubmitting
              ? null
              : () =>
                    ref.read(appControllerProvider.notifier).cancelVaultSetup(),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SecurityBanner(
                    icon: Icons.warning_amber_rounded,
                    title: 'This key is shown only once',
                    message:
                        'Store it in a password manager, safe, or offline '
                        'backup. Anyone with this key can unlock your vault.',
                    isWarning: true,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Your recovery key',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Enter this key if you forget the master password. It does '
                    'not restore a deleted app or a lost phone.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: SelectableText(
                      setup.recoveryKey,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        height: 1.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ClipboardUtils.copy(setup.recoveryKey);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Recovery key copied.')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copy recovery key'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Confirm one group',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enter group ${setup.challengeGroup} to prove the key was saved.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _challengeController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'Four-character group',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _saved,
                    onChanged: (value) {
                      setState(() => _saved = value ?? false);
                    },
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'I saved the recovery key somewhere safe and private.',
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed:
                        _isSubmitting ||
                            !_saved ||
                            _challengeController.text.trim().toUpperCase() !=
                                setup.challengeGroup
                        ? null
                        : _finish,
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Finish and open vault'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _finish() async {
    setState(() => _isSubmitting = true);
    try {
      await ref.read(appControllerProvider.notifier).confirmVaultSetup();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not finish opening the encrypted vault.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }
}
