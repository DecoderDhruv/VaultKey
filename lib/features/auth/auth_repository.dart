import 'dart:async';

import 'package:vaultkey_auth/core/models.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Represents a single phone verification request bound to a specific Firebase UID.
/// Each request has a monotonically increasing generation to handle races.
class PhoneVerificationRequest {
  PhoneVerificationRequest({
    required this.uid,
    required this.generation,
    required this.phoneNumber,
    required this.completer,
  });

  /// The Firebase UID that initiated this verification.
  final String uid;

  /// Monotonically increasing generation to distinguish stale callbacks.
  final int generation;

  /// The phone number being verified (normalized E.164 format).
  final String phoneNumber;

  /// Completes when the request reaches a terminal state.
  final Completer<PhoneVerificationResult> completer;

  /// Whether a terminal result has been set.
  bool get isCompleted => completer.isCompleted;
}

/// Result of a phone verification request with exactly one terminal outcome.
sealed class PhoneVerificationResult {
  const PhoneVerificationResult();

  /// Manual code entry required - contains verification ID and optional resend token.
  static PhoneVerificationResult manual({
    required String verificationId,
    int? resendToken,
  }) => ManualResult(verificationId: verificationId, resendToken: resendToken);

  /// Automatic verification succeeded - phone was linked without user code entry.
  static PhoneVerificationResult autoVerified() => const AutoVerifiedResult();

  /// Request was cancelled by user or superseded by newer request.
  static PhoneVerificationResult cancelled() => const CancelledResult();

  /// Request timed out (no auto-verification, no manual entry within window).
  static PhoneVerificationResult timedOut() => const TimedOutResult();
}

/// Manual code entry required - contains verification ID and optional resend token.
class ManualResult extends PhoneVerificationResult {
  const ManualResult({required this.verificationId, this.resendToken});

  final String verificationId;
  final int? resendToken;
}

/// Automatic verification succeeded - phone was linked without user code entry.
class AutoVerifiedResult extends PhoneVerificationResult {
  const AutoVerifiedResult();
}

/// Request was cancelled by user or superseded by newer request.
class CancelledResult extends PhoneVerificationResult {
  const CancelledResult();
}

/// Request timed out (no auto-verification, no manual entry within window).
class TimedOutResult extends PhoneVerificationResult {
  const TimedOutResult();
}

/// Identity boundary used by the app.
///
/// Implementations emit the current account as the first item of
/// [authStateChanges], followed by subsequent sign-in, sign-out, and profile
/// changes.
abstract interface class AuthRepository {
  bool get isConfigured;

  Stream<AuthAccount?> authStateChanges();

  Future<AuthAccount?> currentAccount();

  Future<AuthAccount> signIn({required String email, required String password});

  Future<AuthAccount> register({
    required String email,
    required String password,
  });

  /// Deletes the currently signed-in incomplete account when possible.
  Future<void> cancelRegistration();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();

  void dispose();
}
