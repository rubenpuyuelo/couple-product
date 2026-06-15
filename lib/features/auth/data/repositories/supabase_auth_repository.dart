import '../../domain/entities/auth_identity.dart';
import '../../domain/entities/auth_sign_up_result.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../mappers/auth_identity_mapper.dart';

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Future<AuthIdentity?> currentIdentity() async {
    return authIdentityFromSupabaseUser(_remoteDataSource.currentUser());
  }

  @override
  Stream<AuthIdentity?> observeIdentity() {
    return _remoteDataSource.observeUser().map(authIdentityFromSupabaseUser);
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final trimmedDisplayName = displayName?.trim();
    final response = await _remoteDataSource.signUp(
      email: email,
      password: password,
      metadata: trimmedDisplayName == null || trimmedDisplayName.isEmpty
          ? null
          : <String, dynamic>{'display_name': trimmedDisplayName},
    );
    final identity = authIdentityFromSupabaseUser(response.user);
    return AuthSignUpResult(
      status: response.session == null
          ? AuthSignUpStatus.pendingEmailConfirmation
          : AuthSignUpStatus.authenticated,
      identity: identity,
    );
  }

  @override
  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final response = await _remoteDataSource.signInWithPassword(
      email: email,
      password: password,
    );
    final identity = authIdentityFromSupabaseUser(response.user);
    if (identity == null) {
      throw StateError('Sign in did not return an authenticated user.');
    }
    return identity;
  }

  @override
  Future<void> signOut() {
    return _remoteDataSource.signOut();
  }
}
