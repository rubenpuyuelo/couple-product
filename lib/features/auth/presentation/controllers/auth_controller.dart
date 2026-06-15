import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_repository_factory.dart';
import '../../domain/entities/auth_identity.dart';
import '../../domain/entities/auth_sign_up_result.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

typedef AuthRepositoryFactory = AuthRepository? Function();

final authRepositoryFactoryProvider = Provider<AuthRepositoryFactory>((ref) {
  return createAuthRepository;
});

final authRepositoryProvider = Provider<AuthRepository?>((ref) {
  return ref.watch(authRepositoryFactoryProvider)();
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  StreamSubscription<AuthIdentity?>? _subscription;
  bool _disposed = false;
  int _operationVersion = 0;

  @override
  AuthState build() {
    ref.onDispose(_dispose);
    Future<void>(_initialize);
    return AuthState.checkingSession();
  }

  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final repository = ref.read(authRepositoryProvider);
    if (repository == null || state.isBusy) {
      return;
    }

    final version = ++_operationVersion;
    state = state.copyWith(isBusy: true, error: null);
    try {
      final result = await repository.signUpWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
      );
      if (_disposed || version != _operationVersion) {
        return;
      }
      if (result.status == AuthSignUpStatus.pendingEmailConfirmation) {
        state = state.copyWith(
          phase: AuthPhase.pendingEmailConfirmation,
          identity: result.identity,
          error: null,
        );
      } else {
        state = state.copyWith(
          phase: result.identity?.isEmailConfirmed ?? false
              ? AuthPhase.authenticated
              : AuthPhase.pendingEmailConfirmation,
          identity: result.identity,
          error: null,
        );
      }
    } catch (_) {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(
          phase: AuthPhase.error,
          error: const AuthControllerError(AuthErrorKind.signUpFailed),
        );
      }
    } finally {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final repository = ref.read(authRepositoryProvider);
    if (repository == null || state.isBusy) {
      return;
    }

    final version = ++_operationVersion;
    state = state.copyWith(isBusy: true, error: null);
    try {
      final identity = await repository.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(
          phase: identity.isEmailConfirmed
              ? AuthPhase.authenticated
              : AuthPhase.pendingEmailConfirmation,
          identity: identity,
          error: null,
        );
      }
    } catch (_) {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(
          phase: AuthPhase.error,
          error: const AuthControllerError(AuthErrorKind.signInFailed),
        );
      }
    } finally {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  Future<void> signOut() async {
    final repository = ref.read(authRepositoryProvider);
    if (repository == null) {
      state = AuthState.signedOut();
      return;
    }

    final version = ++_operationVersion;
    state = state.copyWith(isBusy: true, error: null);
    try {
      await repository.signOut();
      if (!_disposed && version == _operationVersion) {
        state = AuthState.signedOut();
      }
    } catch (_) {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(
          phase: AuthPhase.error,
          error: const AuthControllerError(AuthErrorKind.signOutFailed),
        );
      }
    } finally {
      if (!_disposed && version == _operationVersion) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  Future<void> _initialize() async {
    if (_disposed) {
      return;
    }
    final repository = ref.read(authRepositoryProvider);
    if (repository == null) {
      state = AuthState.supabaseNotConfigured();
      return;
    }

    try {
      final identity = await repository.currentIdentity();
      if (_disposed) {
        return;
      }
      if (identity?.isAnonymous ?? false) {
        await repository.signOut();
        if (!_disposed) {
          state = AuthState.signedOut();
        }
        return;
      }
      _applyIdentity(identity);
      _subscription = repository.observeIdentity().listen(
        _applyIdentity,
        onError: (Object _) {
          state = state.copyWith(
            phase: AuthPhase.error,
            error: const AuthControllerError(AuthErrorKind.sessionStreamFailed),
          );
        },
      );
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          phase: AuthPhase.error,
          error: const AuthControllerError(AuthErrorKind.sessionLoadFailed),
        );
      }
    }
  }

  void _applyIdentity(AuthIdentity? identity) {
    if (_disposed) {
      return;
    }
    if (identity == null) {
      state = AuthState.signedOut();
      return;
    }
    if (identity.isAnonymous) {
      unawaited(signOut());
      return;
    }
    state = state.copyWith(
      phase: identity.isEmailConfirmed
          ? AuthPhase.authenticated
          : AuthPhase.pendingEmailConfirmation,
      identity: identity,
      error: null,
    );
  }

  void _dispose() {
    _disposed = true;
    _subscription?.cancel();
  }
}
