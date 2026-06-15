import '../../domain/entities/auth_identity.dart';

enum AuthErrorKind {
  sessionLoadFailed,
  sessionStreamFailed,
  signUpFailed,
  signInFailed,
  signOutFailed,
}

class AuthControllerError {
  const AuthControllerError(this.kind);

  final AuthErrorKind kind;

  @override
  String toString() {
    return 'AuthControllerError(kind: $kind)';
  }
}

enum AuthPhase {
  supabaseNotConfigured,
  checkingSession,
  signedOut,
  pendingEmailConfirmation,
  authenticated,
  error,
}

class AuthState {
  const AuthState({
    required this.phase,
    required this.identity,
    required this.isBusy,
    required this.error,
  });

  static const _unset = Object();

  factory AuthState.checkingSession() {
    return const AuthState(
      phase: AuthPhase.checkingSession,
      identity: null,
      isBusy: false,
      error: null,
    );
  }

  factory AuthState.supabaseNotConfigured() {
    return const AuthState(
      phase: AuthPhase.supabaseNotConfigured,
      identity: null,
      isBusy: false,
      error: null,
    );
  }

  factory AuthState.signedOut() {
    return const AuthState(
      phase: AuthPhase.signedOut,
      identity: null,
      isBusy: false,
      error: null,
    );
  }

  final AuthPhase phase;
  final AuthIdentity? identity;
  final bool isBusy;
  final Object? error;

  bool get isAuthenticated => phase == AuthPhase.authenticated;

  AuthState copyWith({
    AuthPhase? phase,
    AuthIdentity? identity,
    bool clearIdentity = false,
    bool? isBusy,
    Object? error = _unset,
  }) {
    return AuthState(
      phase: phase ?? this.phase,
      identity: clearIdentity ? null : identity ?? this.identity,
      isBusy: isBusy ?? this.isBusy,
      error: identical(error, _unset) ? this.error : error,
    );
  }

  @override
  String toString() {
    return 'AuthState(phase: $phase, identity: $identity, isBusy: $isBusy, error: $error)';
  }
}
