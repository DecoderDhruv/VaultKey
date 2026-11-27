import 'package:cryptography/cryptography.dart';
import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaultkey_auth/app/app.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/crypto/crypto_service.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';
import 'package:vaultkey_auth/features/auth/firebase_auth_repository.dart';
import 'package:vaultkey_auth/features/auth/unconfigured_auth_repository.dart';
import 'package:vaultkey_auth/features/vault/data/vault_key_store.dart';
import 'package:vaultkey_auth/firebase/firebase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Cryptography.instance = FlutterCryptography.defaultInstance;

  final preferences = await SharedPreferences.getInstance();
  final cryptoService = CryptoService();
  final vaultKeyStore = VaultKeyStore(
    preferences: preferences,
    cryptoService: cryptoService,
  );
  final authRepository = await _createAuthRepository();

  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        cryptoServiceProvider.overrideWithValue(cryptoService),
        vaultKeyStoreProvider.overrideWithValue(vaultKeyStore),
      ],
      child: const VaultApp(),
    ),
  );
}

Future<AuthRepository> _createAuthRepository() async {
  if (!FirebaseConfig.isConfigured) {
    return UnconfiguredAuthRepository();
  }
  try {
    await Firebase.initializeApp(options: FirebaseConfig.options);
    return FirebaseAuthRepository();
  } catch (_) {
    return UnconfiguredAuthRepository(
      setupMessage:
          'Firebase could not start with the supplied build values. Check the '
          'Firebase configuration and rebuild the app.',
    );
  }
}
