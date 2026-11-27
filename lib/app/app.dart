import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/core/theme/app_theme.dart';
import 'package:vaultkey_auth/features/auth/presentation/auth_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/master_setup_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/recovery_confirmation_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/unlock_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/vault_home_screen.dart';

class VaultApp extends ConsumerStatefulWidget {
  const VaultApp({super.key});

  @override
  ConsumerState<VaultApp> createState() => _VaultAppState();
}

class _VaultAppState extends ConsumerState<VaultApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(ref.read(appControllerProvider.notifier).lock());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppState>>(appControllerProvider, (previous, next) {
      final phase = next.when(
        data: (state) => state.phase,
        loading: () => null,
        error: (error, stackTrace) => null,
      );
      if (phase == null || phase == VaultPhase.unlocked) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    });

    final appState = ref.watch(appControllerProvider);
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'VaultKey Auth',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: appState.when(
        data: (state) => _AppGate(state: state),
        loading: () => const _SplashScreen(),
        error: (error, stackTrace) => _StartupErrorScreen(error: error),
      ),
    );
  }
}

class _AppGate extends StatelessWidget {
  const _AppGate({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return switch (state.phase) {
      VaultPhase.signedOut => const AuthScreen(),
      VaultPhase.needsSetup => const MasterSetupScreen(),
      VaultPhase.awaitingRecoveryConfirmation =>
        const RecoveryConfirmationScreen(),
      VaultPhase.locked => const UnlockScreen(),
      VaultPhase.unlocked => const VaultHomeScreen(),
    };
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.key_rounded,
                size: 40,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'VaultKey Auth',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.gpp_bad_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 20),
                Text(
                  'VaultKey could not start',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'Restart the app and check your internet connection, device '
                  'storage, and access to the app data directory.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}