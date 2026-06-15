import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/controllers/auth_state.dart';
import '../../data/pairing_repository_factory.dart';
import '../../domain/entities/pairing_entities.dart';
import '../../domain/repositories/pairing_repository.dart';
import 'pairing_state.dart';

typedef PairingRepositoryFactory = PairingRepository? Function();

final pairingRepositoryFactoryProvider =
    Provider<PairingRepositoryFactory>((ref) {
  return createPairingRepository;
});

final pairingRepositoryProvider = Provider<PairingRepository?>((ref) {
  return ref.watch(pairingRepositoryFactoryProvider)();
});

final pairingControllerProvider =
    NotifierProvider<PairingController, PairingState>(
  PairingController.new,
);

class PairingController extends Notifier<PairingState> {
  bool _disposed = false;
  int _sessionVersion = 0;

  @override
  PairingState build() {
    ref.onDispose(() {
      _disposed = true;
      _sessionVersion++;
    });
    ref.listen<AuthState>(
      authControllerProvider,
      (previous, next) => _handleAuthState(next),
      fireImmediately: true,
    );
    return PairingState.loading();
  }

  Future<void> refresh() async {
    final authState = ref.read(authControllerProvider);
    if (!authState.isAuthenticated) {
      state = PairingState.unauthenticated();
      return;
    }
    await _loadForAuthenticatedUser(authState.identity?.id);
  }

  Future<void> createCouple() {
    return _runSnapshotOperation(
      (repository) => repository.createCouple(),
      errorKind: PairingErrorKind.createCoupleFailed,
    );
  }

  Future<void> createInvite({required Duration duration}) async {
    final repository = ref.read(pairingRepositoryProvider);
    if (repository == null || state.isBusy) {
      return;
    }

    final version = _sessionVersion;
    final userId = ref.read(authControllerProvider).identity?.id;
    state = state.copyWith(
      isBusy: true,
      clearCreatedInvite: true,
      error: null,
    );
    try {
      final invite = await repository.createInvite(duration: duration);
      if (_isCurrentSession(version, userId)) {
        state = state.copyWith(createdInvite: invite, error: null);
      }
    } catch (_) {
      if (_isCurrentSession(version, userId)) {
        state = state.copyWith(
          phase: PairingPhase.error,
          error: const PairingControllerError(
            PairingErrorKind.createInviteFailed,
          ),
        );
      }
    } finally {
      if (_isCurrentSession(version, userId)) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  Future<void> acceptInvite({required String token}) {
    return _runSnapshotOperation(
      (repository) => repository.acceptInvite(token: token),
      clearCreatedInvite: true,
      errorKind: PairingErrorKind.acceptInviteFailed,
    );
  }

  Future<void> revokeInvite({required String inviteId}) {
    return _runSnapshotOperation(
      (repository) => repository.revokeInvite(inviteId: inviteId),
      clearCreatedInvite: true,
      errorKind: PairingErrorKind.revokeInviteFailed,
    );
  }

  void discardCreatedInvite() {
    state = state.copyWith(clearCreatedInvite: true);
  }

  Future<void> _runSnapshotOperation(
    Future<PairingSnapshot> Function(PairingRepository repository) operation, {
    bool clearCreatedInvite = false,
    PairingErrorKind errorKind = PairingErrorKind.loadFailed,
  }) async {
    final repository = ref.read(pairingRepositoryProvider);
    if (repository == null || state.isBusy) {
      return;
    }

    final version = _sessionVersion;
    final userId = ref.read(authControllerProvider).identity?.id;
    state = state.copyWith(
      isBusy: true,
      clearCreatedInvite: clearCreatedInvite,
      error: null,
    );
    try {
      final snapshot = await operation(repository);
      if (_isCurrentSession(version, userId)) {
        state = _stateForSnapshot(
          snapshot,
          clearCreatedInvite: clearCreatedInvite,
        );
      }
    } catch (_) {
      if (_isCurrentSession(version, userId)) {
        state = state.copyWith(
          phase: PairingPhase.error,
          error: PairingControllerError(errorKind),
        );
      }
    } finally {
      if (_isCurrentSession(version, userId)) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  void _handleAuthState(AuthState authState) {
    _sessionVersion++;
    final version = _sessionVersion;
    if (authState.phase == AuthPhase.supabaseNotConfigured) {
      state = PairingState.supabaseNotConfigured();
      return;
    }
    if (!authState.isAuthenticated) {
      state = PairingState.unauthenticated();
      return;
    }
    unawaited(_loadForAuthenticatedUser(authState.identity?.id, version));
  }

  Future<void> _loadForAuthenticatedUser([
    String? userId,
    int? expectedVersion,
  ]) async {
    if (_disposed) {
      return;
    }
    final repository = ref.read(pairingRepositoryProvider);
    if (repository == null) {
      state = PairingState.supabaseNotConfigured();
      return;
    }

    final version = expectedVersion ?? ++_sessionVersion;
    state = state.copyWith(
      phase: PairingPhase.loading,
      clearSnapshot: true,
      clearCreatedInvite: true,
      error: null,
    );
    try {
      final snapshot = await repository.loadSnapshot();
      if (_disposed || version != _sessionVersion) {
        return;
      }
      final currentAuth = ref.read(authControllerProvider);
      if (userId != null && currentAuth.identity?.id != userId) {
        return;
      }
      state = _stateForSnapshot(snapshot, clearCreatedInvite: true);
    } catch (_) {
      if (!_disposed && version == _sessionVersion) {
        state = state.copyWith(
          phase: PairingPhase.error,
          error: const PairingControllerError(PairingErrorKind.loadFailed),
        );
      }
    }
  }

  bool _isCurrentSession(int version, String? userId) {
    if (_disposed || version != _sessionVersion) {
      return false;
    }
    final currentAuth = ref.read(authControllerProvider);
    return currentAuth.identity?.id == userId;
  }

  PairingState _stateForSnapshot(
    PairingSnapshot snapshot, {
    bool clearCreatedInvite = false,
  }) {
    final status = snapshot.couple?.status;
    final phase = switch (status) {
      null => PairingPhase.noCouple,
      CoupleStatus.forming => PairingPhase.forming,
      CoupleStatus.active => PairingPhase.active,
      CoupleStatus.disconnected => PairingPhase.noCouple,
    };
    return state.copyWith(
      phase: phase,
      snapshot: snapshot,
      clearCreatedInvite: clearCreatedInvite,
      error: null,
    );
  }
}
