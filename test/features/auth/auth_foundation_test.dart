import 'dart:async';

import 'package:couple_product/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:couple_product/features/auth/data/mappers/auth_identity_mapper.dart';
import 'package:couple_product/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:couple_product/features/auth/domain/entities/auth_identity.dart';
import 'package:couple_product/features/auth/domain/entities/auth_sign_up_result.dart';
import 'package:couple_product/features/auth/domain/repositories/auth_repository.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_controller.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('Auth mapping and repository', () {
    test('Supabase user converts to AuthIdentity', () {
      final identity = authIdentityFromSupabaseUser(
        _user(emailConfirmedAt: '2026-06-15T10:00:00Z'),
      );

      expect(
          identity,
          const AuthIdentity(
            id: 'user-1',
            email: 'user@example.com',
            isEmailConfirmed: true,
            isAnonymous: false,
          ));
    });

    test('Absent session produces null identity', () {
      final remote = _FakeAuthRemoteDataSource();
      final repository = SupabaseAuthRepository(remote);

      expect(repository.currentIdentity(), completion(isNull));
    });

    test('Sign up with session returns authenticated', () async {
      final remote = _FakeAuthRemoteDataSource()
        ..signUpResponse = AuthResponse(
          user: _user(emailConfirmedAt: '2026-06-15T10:00:00Z'),
          session: _session(),
        );

      final result =
          await SupabaseAuthRepository(remote).signUpWithEmailAndPassword(
        email: 'user@example.com',
        password: 'secret-password',
        displayName: '  Ada  ',
      );

      expect(result.status, AuthSignUpStatus.authenticated);
      expect(remote.lastMetadata, <String, dynamic>{'display_name': 'Ada'});
    });

    test('Sign up without session represents pending email confirmation',
        () async {
      final remote = _FakeAuthRemoteDataSource()
        ..signUpResponse = AuthResponse(user: _user());

      final result =
          await SupabaseAuthRepository(remote).signUpWithEmailAndPassword(
        email: 'user@example.com',
        password: 'secret-password',
        displayName: null,
      );

      expect(result.status, AuthSignUpStatus.pendingEmailConfirmation);
      expect(result.identity?.id, 'user-1');
    });

    test('Sign in delegates email and password', () async {
      final remote = _FakeAuthRemoteDataSource()
        ..signInResponse = AuthResponse(user: _user(), session: _session());

      await SupabaseAuthRepository(remote).signInWithEmailAndPassword(
        email: 'login@example.com',
        password: 'secret-password',
      );

      expect(remote.lastSignInEmail, 'login@example.com');
      expect(remote.lastSignInPassword, 'secret-password');
    });

    test('Sign out delegates correctly', () async {
      final remote = _FakeAuthRemoteDataSource();

      await SupabaseAuthRepository(remote).signOut();

      expect(remote.signOutCount, 1);
    });

    test('Errors stored by controller do not include passwords or tokens',
        () async {
      final repository = _FakeAuthRepository()
        ..signInError = StateError('Invalid credentials secret-password');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      await container.read(authControllerProvider.notifier).signIn(
            email: 'user@example.com',
            password: 'secret-password',
          );

      final text = container.read(authControllerProvider).toString();
      expect(text, isNot(contains('secret-password')));
      expect(text, isNot(contains('access-token')));
    });

    test('Password marker stays out of state and result entities', () async {
      const password = 'PASSWORD-MARKER-123';
      final repository = _FakeAuthRepository()
        ..signUpError = StateError('Rejected $password');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      await container.read(authControllerProvider.notifier).signUp(
            email: 'user@example.com',
            password: password,
          );

      expect(container.read(authControllerProvider).toString(),
          isNot(contains(password)));
      expect(
        const AuthSignUpResult(
          status: AuthSignUpStatus.pendingEmailConfirmation,
          identity: null,
        ).toString(),
        isNot(contains(password)),
      );
    });
  });

  group('AuthController', () {
    test('Supabase not configured', () async {
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);
      container.read(authControllerProvider);
      await _pump();

      expect(
        container.read(authControllerProvider).phase,
        AuthPhase.supabaseNotConfigured,
      );
    });

    test('Initial signed out session', () async {
      final container = _authContainer(_FakeAuthRepository());
      addTearDown(container.dispose);
      await _pump();

      expect(container.read(authControllerProvider).phase, AuthPhase.signedOut);
    });

    test('Initial authenticated session', () async {
      final repository = _FakeAuthRepository()..current = _identity('user-1');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      expect(
        container.read(authControllerProvider).phase,
        AuthPhase.authenticated,
      );
    });

    test('Auth stream updates identity', () async {
      final repository = _FakeAuthRepository();
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      repository.emit(_identity('user-2'));
      await _pump();

      expect(container.read(authControllerProvider).identity?.id, 'user-2');
    });

    test('Sign up toggles busy and restores it', () async {
      final repository = _FakeAuthRepository()..completeOperations = false;
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      final pending = container.read(authControllerProvider.notifier).signUp(
            email: 'user@example.com',
            password: 'secret-password',
          );
      await _pump();
      expect(container.read(authControllerProvider).isBusy, isTrue);
      repository.finishSignUp();
      await pending;

      expect(container.read(authControllerProvider).isBusy, isFalse);
    });

    test('Sign in toggles busy and restores it', () async {
      final repository = _FakeAuthRepository()..completeOperations = false;
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      final pending = container.read(authControllerProvider.notifier).signIn(
            email: 'user@example.com',
            password: 'secret-password',
          );
      await _pump();
      expect(container.read(authControllerProvider).isBusy, isTrue);
      repository.finishSignIn();
      await pending;

      expect(container.read(authControllerProvider).isBusy, isFalse);
    });

    test('Sign out clears identity', () async {
      final repository = _FakeAuthRepository()..current = _identity('user-1');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      await container.read(authControllerProvider.notifier).signOut();

      expect(container.read(authControllerProvider).identity, isNull);
      expect(container.read(authControllerProvider).phase, AuthPhase.signedOut);
    });

    test('Slow sign in cannot restore identity after sign out', () async {
      final repository = _FakeAuthRepository()
        ..current = _identity('user-1')
        ..completeOperations = false;
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      final pendingSignIn =
          container.read(authControllerProvider.notifier).signIn(
                email: 'user@example.com',
                password: 'secret-password',
              );
      await _pump();
      final pendingSignOut =
          container.read(authControllerProvider.notifier).signOut();
      repository.finishSignIn();
      await pendingSignIn;
      await pendingSignOut;

      expect(container.read(authControllerProvider).phase, AuthPhase.signedOut);
      expect(container.read(authControllerProvider).identity, isNull);
      expect(repository.signOutCount, 1);
    });

    test('Sign out errors are sanitized', () async {
      const marker = 'PASSWORD-MARKER-SIGNOUT';
      final repository = _FakeAuthRepository()
        ..current = _identity('user-1')
        ..signOutError = StateError('boom $marker');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      await container.read(authControllerProvider.notifier).signOut();

      expect(container.read(authControllerProvider).phase, AuthPhase.error);
      expect(container.read(authControllerProvider).toString(),
          isNot(contains(marker)));
    });

    test('Error restores busy', () async {
      final repository = _FakeAuthRepository()
        ..signInError = StateError('Invalid credentials');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      await container.read(authControllerProvider.notifier).signIn(
            email: 'user@example.com',
            password: 'secret-password',
          );

      expect(container.read(authControllerProvider).isBusy, isFalse);
      expect(container.read(authControllerProvider).phase, AuthPhase.error);
    });

    test('Dispose cancels subscription', () async {
      final repository = _FakeAuthRepository();
      final container = _authContainer(repository);
      container.read(authControllerProvider);
      await _pump();

      container.dispose();

      expect(repository.hasListener, isFalse);
    });

    test('Dispose during sign in ignores completion', () async {
      final repository = _FakeAuthRepository()..completeOperations = false;
      final container = _authContainer(repository);
      await _pump();

      final pending = container.read(authControllerProvider.notifier).signIn(
            email: 'user@example.com',
            password: 'secret-password',
          );
      await _pump();
      container.dispose();
      repository.finishSignIn();
      await pending;

      expect(repository.hasListener, isFalse);
    });

    test('Repository can be injected with fake', () async {
      final repository = _FakeAuthRepository()
        ..current = _identity('fake-user');
      final container = _authContainer(repository);
      addTearDown(container.dispose);
      await _pump();

      expect(container.read(authControllerProvider).identity?.id, 'fake-user');
    });
  });
}

ProviderContainer _authContainer(AuthRepository repository) {
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(repository),
    ],
  );
  container.read(authControllerProvider);
  return container;
}

AuthIdentity _identity(String id) {
  return AuthIdentity(
    id: id,
    email: '$id@example.com',
    isEmailConfirmed: true,
    isAnonymous: false,
  );
}

User _user({String? emailConfirmedAt}) {
  return User(
    id: 'user-1',
    appMetadata: const <String, dynamic>{},
    userMetadata: const <String, dynamic>{},
    aud: 'authenticated',
    email: 'user@example.com',
    createdAt: '2026-06-15T09:00:00Z',
    emailConfirmedAt: emailConfirmedAt,
  );
}

Session _session() {
  return Session(
    accessToken: 'access-token',
    tokenType: 'bearer',
    user: _user(emailConfirmedAt: '2026-06-15T10:00:00Z'),
  );
}

Future<void> _pump() {
  return Future<void>.delayed(Duration.zero);
}

class _FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  User? user;
  AuthResponse signUpResponse = AuthResponse(user: _user());
  AuthResponse signInResponse = AuthResponse(user: _user());
  String? lastSignInEmail;
  String? lastSignInPassword;
  Map<String, dynamic>? lastMetadata;
  int signOutCount = 0;
  final controller = StreamController<User?>.broadcast();

  @override
  User? currentUser() => user;

  @override
  Stream<User?> observeUser() => controller.stream;

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? metadata,
  }) async {
    lastMetadata = metadata;
    return signUpResponse;
  }

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    lastSignInEmail = email;
    lastSignInPassword = password;
    return signInResponse;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
  }
}

class _FakeAuthRepository implements AuthRepository {
  AuthIdentity? current;
  Object? signUpError;
  Object? signInError;
  Object? signOutError;
  bool completeOperations = true;
  Completer<void>? _signUpCompleter;
  Completer<void>? _signInCompleter;
  final _controller = StreamController<AuthIdentity?>.broadcast();

  bool get hasListener => _controller.hasListener;

  void emit(AuthIdentity? identity) {
    _controller.add(identity);
  }

  void finishSignUp() {
    _signUpCompleter?.complete();
  }

  void finishSignIn() {
    _signInCompleter?.complete();
  }

  @override
  Future<AuthIdentity?> currentIdentity() async => current;

  @override
  Stream<AuthIdentity?> observeIdentity() => _controller.stream;

  @override
  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    if (signUpError != null) {
      throw signUpError!;
    }
    if (!completeOperations) {
      _signUpCompleter = Completer<void>();
      await _signUpCompleter!.future;
    }
    return AuthSignUpResult(
      status: AuthSignUpStatus.authenticated,
      identity: _identity('signed-up'),
    );
  }

  @override
  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (signInError != null) {
      throw signInError!;
    }
    if (!completeOperations) {
      _signInCompleter = Completer<void>();
      await _signInCompleter!.future;
    }
    return _identity('signed-in');
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
    if (signOutError != null) {
      throw signOutError!;
    }
    current = null;
  }

  int signOutCount = 0;
}
