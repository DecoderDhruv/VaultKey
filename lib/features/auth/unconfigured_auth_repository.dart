import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';

/// Keeps the app explicit while Firebase build values are unavailable.
/// Authentication calls fail with setup guidance; no fake account is created.
class UnconfiguredAuthRepository implements AuthRepository {
  UnconfiguredAuthRepository({this.setupMessage});

  final String? setupMessage;

  @override
  bool get isConfigured => false;

  @override
  Stream<AuthAccount?> authStateChanges() async* {
    yield null;
  }

  @override
  Future<AuthAccount?> currentAccount() async => null;

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) {
    throw AuthFailure(_message);
  }

  @override
  Future<AuthAccount> register({
    required String email,
    required String password,
  }) {
    throw AuthFailure(_message);
  }

  @override
  Future<void> cancelRegistration() async {}

  @override
  Future<void> sendPasswordResetEmail(String email) {
    throw AuthFailure(_message);
  }

  @override
  Future<void> signOut() async {}

  @override
  void dispose() {}

  String get _message =>
      setupMessage ??
      'Firebase is not configured. Add the Firebase build values and rebuild '
          'the app before signing in.';
}
