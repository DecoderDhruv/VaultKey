import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';

enum _AuthMode { signIn, register }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.pendingAccount});

  /// Set when Firebase created the email account but phone verification is
  /// still required before the local vault can be opened.
  final AuthAccount? pendingAccount;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  String? _errorMessage;
  bool _obscurePassword = true;
  bool _isBusy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isConfigured = ref.watch(authRepositoryProvider).isConfigured;
    final colorScheme = Theme.of(context).colorScheme;
    final pendingAccount = widget.pendingAccount;
    final isFinishingRegistration = pendingAccount != null;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 76,
                        height: 76,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          Icons.admin_panel_settings_rounded,
                          size: 40,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'VaultKey Auth',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isFinishingRegistration
                          ? 'Verify your mobile number to finish account setup.'
                          : 'Sign in to unlock your encrypted local vault.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (!isConfigured) ...<Widget>[
                      const SecurityBanner(
                        icon: Icons.cloud_off_rounded,
                        title: 'Firebase setup required',
                        message:
                            'Add the Firebase build values from '
                            'docs/FIREBASE_SETUP.md, then rebuild this app.',
                        isWarning: true,
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (!isFinishingRegistration) ...<Widget>[
                      SegmentedButton<_AuthMode>(
                        segments: const <ButtonSegment<_AuthMode>>[
                          ButtonSegment<_AuthMode>(
                            value: _AuthMode.signIn,
                            icon: Icon(Icons.login_rounded),
                            label: Text('Sign in'),
                          ),
                          ButtonSegment<_AuthMode>(
                            value: _AuthMode.register,
                            icon: Icon(Icons.person_add_alt_1_rounded),
                            label: Text('Register'),
                          ),
                        ],
                        selected: <_AuthMode>{_mode},
                        onSelectionChanged: _isBusy
                            ? null
                            : (selection) {
                                setState(() {
                                  _mode = selection.first;
                                  _errorMessage = null;
                                });
                              },
                      ),
                      const SizedBox(height: 24),
                    ],
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _buildCurrentForm(context, pendingAccount),
                    ),
                    if (_errorMessage != null) ...<Widget>[
                      const SizedBox(height: 18),
                      SecurityBanner(
                        icon: Icons.error_outline_rounded,
                        title: 'Authentication failed',
                        message: _errorMessage!,
                        isWarning: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentForm(BuildContext context, AuthAccount? pendingAccount) {
    if (pendingAccount != null) {
      return _buildPendingRegistrationForm(context, pendingAccount);
    }
    return _mode == _AuthMode.signIn
        ? _buildSignInForm(context)
        : _buildRegistrationForm(context);
  }

  Widget _buildSignInForm(BuildContext context) {
    return Column(
      key: const ValueKey<String>('sign-in'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'Email address',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
          validator: _validateEmail,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.password],
          onFieldSubmitted: (_) => _submitSignIn(),
          decoration: InputDecoration(
            labelText: 'Account password',
            prefixIcon: const Icon(Icons.password_rounded),
            suffixIcon: _passwordVisibilityButton(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Enter your account password.';
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _isBusy ? null : _requestPasswordReset,
            child: const Text('Forgot password?'),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: _isBusy ? null : _submitSignIn,
          icon: _isBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.login_rounded),
          label: const Text('Sign in with email'),
        ),
      ],
    );
  }

  Widget _buildRegistrationForm(BuildContext context) {
    return Column(
      key: const ValueKey<String>('registration-details'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.newUsername],
          decoration: const InputDecoration(
            labelText: 'Email address',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
          validator: _validateEmail,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.newPassword],
          decoration: InputDecoration(
            labelText: 'Account password',
            prefixIcon: const Icon(Icons.password_rounded),
            suffixIcon: _passwordVisibilityButton(),
          ),
          validator: (value) {
            if (value == null || value.length < 8) {
              return 'Use at least 8 characters.';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _confirmPasswordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submitRegistration(),
          decoration: const InputDecoration(
            labelText: 'Confirm account password',
            prefixIcon: Icon(Icons.verified_user_outlined),
          ),
          validator: (value) {
            if (value != _passwordController.text) {
              return 'The passwords do not match.';
            }
            return null;
          },
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _isBusy ? null : _submitRegistration,
          icon: _isBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Create account'),
        ),
      ],
    );
  }

  Widget _buildPendingRegistrationForm(
    BuildContext context,
    AuthAccount pendingAccount,
  ) {
    return Column(
      key: const ValueKey<String>('pending-registration'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SecurityBanner(
          icon: Icons.mark_email_read_outlined,
          title: 'Email account created',
          message:
              '${pendingAccount.email} is signed in. Ready to create your vault.',
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _isBusy ? null : _finishRegistration,
          icon: _isBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Icon(Icons.lock_open_rounded),
          label: const Text('Continue to vault setup'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _isBusy ? null : _useAnotherAccount,
          child: const Text('Use another account'),
        ),
        TextButton(
          onPressed: _isBusy ? null : _cancelRegistration,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Delete incomplete account'),
        ),
      ],
    );
  }

  

  Widget _passwordVisibilityButton() {
    return IconButton(
      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
      onPressed: () {
        setState(() => _obscurePassword = !_obscurePassword);
      },
      icon: Icon(
        _obscurePassword
            ? Icons.visibility_outlined
            : Icons.visibility_off_outlined,
      ),
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'Enter your email address.';
    }
    if (!email.contains('@') || !email.contains('.')) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  Future<void> _submitSignIn() async {
    if (_isBusy || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(
            email: _emailController.text,
            password: _passwordController.text,
          );
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Firebase sign-in failed.');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _submitRegistration() async {
    if (_isBusy || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final repository = ref.read(authRepositoryProvider);
      await repository.register(
        email: _emailController.text,
        password: _passwordController.text,
      );
      // Email registered, go to pending state for vault setup
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not start registration.');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _finishRegistration() async {
    // Just transition - the app controller will handle vault creation
    if (mounted) {
      setState(() => _isBusy = false);
    }
  }

  Future<void> _cancelRegistration() async {
    if (_isBusy) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await ref.read(authRepositoryProvider).cancelRegistration();
      if (mounted) {
        setState(() {
          _errorMessage = null;
        });
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not cancel registration.');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _useAnotherAccount() async {
    if (_isBusy) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await ref.read(appControllerProvider.notifier).signOut();
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not sign out. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _requestPasswordReset() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _errorMessage = 'Enter your email address first.');
      return;
    }
    setState(() => _isBusy = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordResetEmail(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('A password-reset email has been sent.'),
          ),
        );
      }
    } on AuthFailure catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not request a password reset.');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }
}
