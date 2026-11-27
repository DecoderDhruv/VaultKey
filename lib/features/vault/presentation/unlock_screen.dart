import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final _masterController = TextEditingController();
  final _recoveryController = TextEditingController();

  bool _obscureMaster = true;
  bool _showRecovery = false;
  bool _isUnlocking = false;

  @override
  void dispose() {
    _masterController.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(appControllerProvider).value?.account;
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.lock_open_rounded,
                        size: 38,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Unlock VaultKey',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    account == null
                        ? 'Enter your master password to decrypt the vault '
                              'stored on this device.'
                        : 'Signed in as ${account.email}. Enter your master '
                              'password to decrypt your local vault.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const SecurityBanner(
                    icon: Icons.lock_outline_rounded,
                    title: 'Encrypted on this device',
                    message:
                        'Your vault key stays in memory only while the app is '
                        'unlocked. Lock the app when you are done.',
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _masterController,
                    obscureText: _obscureMaster,
                    textInputAction: _showRecovery
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onSubmitted: (_) {
                      if (!_showRecovery) {
                        _unlockWithMaster();
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Vault master password',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        tooltip: _obscureMaster
                            ? 'Show password'
                            : 'Hide password',
                        onPressed: () {
                          setState(() => _obscureMaster = !_obscureMaster);
                        },
                        icon: Icon(
                          _obscureMaster
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _isUnlocking ? null : _unlockWithMaster,
                    child: _isUnlocking
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Unlock vault'),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _showRecovery = !_showRecovery);
                    },
                    icon: Icon(
                      _showRecovery
                          ? Icons.expand_less_rounded
                          : Icons.key_rounded,
                    ),
                    label: Text(
                      _showRecovery
                          ? 'Hide recovery option'
                          : 'Unlock with recovery key',
                    ),
                  ),
                  if (_showRecovery) ...<Widget>[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _recoveryController,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.characters,
                      onSubmitted: (_) => _unlockWithRecovery(),
                      decoration: const InputDecoration(
                        labelText: 'Recovery key',
                        hintText: 'AAAA BBBB CCCC ...',
                        prefixIcon: Icon(Icons.vpn_key_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _isUnlocking ? null : _unlockWithRecovery,
                      child: const Text('Recover and unlock'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _isUnlocking
                        ? null
                        : () => ref
                              .read(appControllerProvider.notifier)
                              .signOut(),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlockWithMaster() async {
    if (_masterController.text.isEmpty) {
      return;
    }
    await _runUnlock(
      () => ref
          .read(appControllerProvider.notifier)
          .unlockWithMasterPassword(_masterController.text),
    );
  }

  Future<void> _unlockWithRecovery() async {
    if (_recoveryController.text.trim().isEmpty) {
      return;
    }
    await _runUnlock(
      () => ref
          .read(appControllerProvider.notifier)
          .unlockWithRecoveryKey(_recoveryController.text),
    );
  }

  Future<void> _runUnlock(Future<void> Function() action) async {
    setState(() => _isUnlocking = true);
    try {
      await action();
    } on VaultUnlockFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The encrypted vault could not be opened.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUnlocking = false);
      }
    }
  }
}
