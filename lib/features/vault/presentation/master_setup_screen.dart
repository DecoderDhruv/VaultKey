import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/widgets/password_strength_bar.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';

class MasterSetupScreen extends ConsumerStatefulWidget {
  const MasterSetupScreen({super.key});

  @override
  ConsumerState<MasterSetupScreen> createState() => _MasterSetupScreenState();
}

class _MasterSetupScreenState extends ConsumerState<MasterSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _masterController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscure = true;
  bool _understood = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _masterController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strength = ref
        .watch(passwordStrengthServiceProvider)
        .evaluate(_masterController.text);
    return Scaffold(
      appBar: AppBar(title: const Text('Protect your vault')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 38,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Create a vault master password',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'This password encrypts your local vault. It is never '
                      'stored and can only be recovered with your recovery key.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SecurityBanner(
                      icon: Icons.phone_android_rounded,
                      title: 'Stored only on this device',
                      message:
                          'Firebase verifies your account, but the encrypted '
                          'vault is not synced to Firebase. Keep a secure '
                          'backup of your recovery key.',
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _masterController,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Master password',
                        prefixIcon: const Icon(Icons.key_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Show password' : 'Hide password',
                          onPressed: () {
                            setState(() => _obscure = !_obscure);
                          },
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if ((value ?? '').length < 12) {
                          return 'Use at least 12 characters.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    PasswordStrengthBar(strength: strength),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _confirmController,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Confirm master password',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                      validator: (value) {
                        if (value != _masterController.text) {
                          return 'The passwords do not match.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      value: _understood,
                      onChanged: (value) {
                        setState(() => _understood = value ?? false);
                      },
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I understand that this master password cannot be reset.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _isSubmitting || !_understood ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Generate recovery key'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (!_understood) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Confirm that you understand the master password cannot be reset.',
          ),
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(appControllerProvider.notifier)
          .prepareVault(_masterController.text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not prepare the encrypted vault.'),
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
