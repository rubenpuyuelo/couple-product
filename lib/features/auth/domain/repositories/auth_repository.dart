import '../entities/auth_identity.dart';
import '../entities/auth_sign_up_result.dart';

abstract interface class AuthRepository {
  Future<AuthIdentity?> currentIdentity();

  Stream<AuthIdentity?> observeIdentity();

  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  });

  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<void> signOut();
}
