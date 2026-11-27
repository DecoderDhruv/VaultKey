import 'dart:async';

import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/auth/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.account,
    this.configured = true,
  });

  AuthAccount? account;
  bool configured;
  AuthFailure? signInFailure;
  AuthFailure? registerFailure;

  int signInCalls = 0;
  int registerCalls = 0;
  int cancelRegistrationCalls = 0;
  int signOutCalls = 0;

  final StreamController<AuthAccount?> _controller =
      StreamController<AuthAccount?>.broadcast();

  @override
  bool get isConfigured => configured;

  @override
  Stream<AuthAccount?> authStateChanges() async* {
    yield account;
    yield* _controller.stream;
  }

  @override
  Future<AuthAccount?> currentAccount() async => account;

  @override
  Future<AuthAccount> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    final failure = signInFailure;
    if (failure != null) {
      throw failure;
    }
    account = AuthAccount(
      uid: 'test-user',
      email: email,
      profileId: 'firebase.v1.test-project.test-user',
    );
    _controller.add(account);
    return account!;
  }

  @override
  Future<AuthAccount> register({
    required String email,
    required String password,
  }) async {
    registerCalls++;
    final failure = registerFailure;
    if (failure != null) {
      throw failure;
    }
    account = AuthAccount(
      uid: 'test-user',
      email: email,
      profileId: 'firebase.v1.test-project.test-user',
    );
    _controller.add(account);
    return account!;
  }

  @override
  Future<void> cancelRegistration() async {
    cancelRegistrationCalls++;
    account = null;
    _controller.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
    account = null;
    _controller.add(null);
  }

  void emit(AuthAccount? nextAccount) {
    account = nextAccount;
    _controller.add(nextAccount);
  }

  @override
  void dispose() {
    unawaited(_controller.close());
  }
}
