import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/utils/clipboard_utils.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(appControllerProvider).value?.account;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 27,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              child: Icon(
                                Icons.person_rounded,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    account?.email ?? 'Signed out',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Firebase Authentication',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SecurityBanner(
                      icon: Icons.phone_android_rounded,
                      title: 'Encrypted local vault',
                      message:
                          'Firebase is used only for authentication. Vault '
                          'entries, passwords, master password, and recovery '
                          'key stay on this device.',
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Security',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Column(
                        children: <Widget>[
                          ListTile(
                            leading: const Icon(Icons.lock_outline_rounded),
                            title: const Text('Lock vault now'),
                            subtitle: const Text(
                              'Clear the vault key from memory.',
                            ),
                            onTap: () {
                              ref.read(appControllerProvider.notifier).lock();
                              Navigator.of(context).pop();
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.password_rounded),
                            title: const Text('Change master password'),
                            subtitle: const Text(
                              'Re-wraps the vault key; entries are not re-encrypted.',
                            ),
                            onTap: () => _changeMasterPassword(context, ref),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.vpn_key_outlined),
                            title: const Text('Rotate recovery key'),
                            subtitle: const Text(
                              'Create a new key and invalidate the previous one.',
                            ),
                            onTap: () => _rotateRecoveryKey(context, ref),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Account',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.logout_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: const Text('Sign out'),
                        subtitle: const Text(
                          'The encrypted local vault remains on this device.',
                        ),
                        onTap: () async {
                          await ref
                              .read(appControllerProvider.notifier)
                              .signOut();
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Vault data',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      child: Column(
                        children: <Widget>[
                          ListTile(
                            leading: Icon(
                              Icons.delete_forever_rounded,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            title: const Text('Delete local vault'),
                            subtitle: const Text(
                              'Permanently removes all local entries and keys.',
                            ),
                            onTap: () => _deleteVault(context, ref),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'VaultKey Auth 1.0.0',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeMasterPassword(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    final shouldChange = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change master password'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: currentController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Current master password',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'New master password',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm new password',
                      ),
                    ),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (currentController.text.isEmpty) {
                      setDialogState(
                        () => error = 'Enter the current password.',
                      );
                    } else if (newController.text.length < 12) {
                      setDialogState(
                        () => error = 'The new password needs 12 characters.',
                      );
                    } else if (newController.text != confirmController.text) {
                      setDialogState(
                        () => error = 'The new passwords do not match.',
                      );
                    } else {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Change'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldChange == true) {
      try {
        await ref
            .read(appControllerProvider.notifier)
            .changeMasterPassword(
              currentMasterPassword: currentController.text,
              newMasterPassword: newController.text,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Master password changed.')),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('The current master password is incorrect.'),
            ),
          );
        }
      }
    }
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
  }

  Future<void> _rotateRecoveryKey(BuildContext context, WidgetRef ref) async {
    RecoveryMaterial material;
    try {
      material = await ref
          .read(appControllerProvider.notifier)
          .prepareRecoveryRotation();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not prepare a new recovery key.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) {
      return;
    }

    var saved = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Save the new recovery key'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text(
                      'The old recovery key will stop working only after you '
                      'confirm this new key.',
                    ),
                    const SizedBox(height: 16),
                    SelectableText(
                      material.recoveryKey,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          ClipboardUtils.copy(material.recoveryKey),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy'),
                    ),
                    CheckboxListTile(
                      value: saved,
                      onChanged: (value) {
                        setDialogState(() => saved = value ?? false);
                      },
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('I saved the new recovery key.'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saved
                      ? () => Navigator.of(dialogContext).pop(true)
                      : null,
                  child: const Text('Activate'),
                ),
              ],
            );
          },
        );
      },
    );
    if (confirmed == true) {
      await ref
          .read(appControllerProvider.notifier)
          .confirmRecoveryRotation(material);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New recovery key activated.')),
        );
      }
    }
  }

  Future<void> _deleteVault(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete local vault?'),
        content: const Text(
          'All local entries, the database, and both wrapped vault keys will '
          'be permanently deleted. This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete vault'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appControllerProvider.notifier).deleteLocalVault();
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }
}
