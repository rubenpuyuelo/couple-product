import 'auth_identity.dart';

enum AuthSignUpStatus {
  authenticated,
  pendingEmailConfirmation,
}

class AuthSignUpResult {
  const AuthSignUpResult({
    required this.status,
    required this.identity,
  });

  final AuthSignUpStatus status;
  final AuthIdentity? identity;

  bool get isPendingEmailConfirmation {
    return status == AuthSignUpStatus.pendingEmailConfirmation;
  }

  @override
  String toString() {
    return 'AuthSignUpResult(status: $status, identity: $identity)';
  }
}
