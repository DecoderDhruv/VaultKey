import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance {
    // Subscribe to user changes (includes token refresh, profile changes, unlinking)
    _userSubscription = _auth.userChanges().listen(_onUserChanged);
  }

  final FirebaseAuth _auth;
  final StreamController<AuthAccount?> _authController =
      StreamController<AuthAccount?>.broadcast();
  StreamSubscription<User?>? _userSubscription;
  bool _disposed = false;

  @override
  bool get isConfigured => true;

  @override
  Stream<AuthAccount?> authStateChanges() async* {
    yield _accountOrNull(_auth.currentUser);
    yield* _authController.stream;
  }

  @override
  Future<AuthAccount?> currentAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    return _toAccount(user);
  }

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Firebase did not return a signed-in user.');
      }
      final account = _toAccount(user);
      _authController.add(account);
      return account;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  @override
  Future<AuthAccount> register({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim();
    final existingUser = _auth.currentUser;
    if (existingUser != null) {
      if (existingUser.email?.toLowerCase() == normalizedEmail.toLowerCase()) {
        final account = _toAccount(existingUser);
        _authController.add(account);
        return account;
      }
      throw const AuthFailure(
        'Another Firebase account is already signed in. Sign out before '
        'registering a different account.',
      );
    }

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw StateError('Firebase did not create a user.');
      }
      final account = _toAccount(user);
      _authController.add(account);
      return account;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  @override
  Future<void> cancelRegistration() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        await user.delete();
      } on FirebaseAuthException catch (error) {
        await _auth.signOut();
        _authController.add(null);
        throw AuthFailure(
          'The incomplete Firebase account could not be deleted. ${_messageFor(error)}',
        );
      }
    } else {
      await _auth.signOut();
    }
    _authController.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_messageFor(error));
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _authController.add(null);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_userSubscription?.cancel());
    unawaited(_authController.close());
  }

  void _onUserChanged(User? user) {
    if (_disposed) {
      return;
    }
    _authController.add(_accountOrNull(user));
  }

  AuthAccount? _accountOrNull(User? user) {
    return user == null ? null : _toAccount(user);
  }

  AuthAccount _toAccount(User user) {
    final projectId = _auth.app.options.projectId;
    return AuthAccount(
      uid: user.uid,
      email: user.email ?? '',
      profileId: 'firebase.v1.$projectId.${user.uid}',
    );
  }

  String _messageFor(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'email-already-in-use' =>
        'An account already exists for this email address.',
      'weak-password' => 'Use a stronger account password.',
      'user-not-found' => 'No account exists for this email address.',
      'wrong-password' ||
      'invalid-credential' => 'Incorrect email or password.',
      'operation-not-allowed' =>
        'Enable Email/Password authentication in Firebase Console.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'network-request-failed' =>
        'Network error. Check your internet connection and try again.',
      'app-not-authorized' =>
        'This Android app is not authorized in the Firebase project.',
      'missing-android-pkg-name' =>
        'Firebase could not identify this Android application.',
      'invalid-app-credential' =>
        'Firebase app verification failed. Check the Android SHA fingerprints.',
      'invalid-api-key' || 'api-key-not-valid-for-project' =>
        'The Firebase API key is invalid for this project.',
      'user-disabled' => 'This Firebase account has been disabled.',
      'requires-recent-login' =>
        'This operation requires recent authentication. Please sign in again.',
      _ => error.message ?? 'Firebase authentication failed.',
    };
  }
}