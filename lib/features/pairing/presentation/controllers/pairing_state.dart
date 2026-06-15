import '../../domain/entities/pairing_entities.dart';

enum PairingErrorKind {
  loadFailed,
  createCoupleFailed,
  createInviteFailed,
  acceptInviteFailed,
  revokeInviteFailed,
}

class PairingControllerError {
  const PairingControllerError(this.kind);

  final PairingErrorKind kind;

  @override
  String toString() {
    return 'PairingControllerError(kind: $kind)';
  }
}

enum PairingPhase {
  supabaseNotConfigured,
  unauthenticated,
  loading,
  noCouple,
  forming,
  active,
  error,
}

class PairingState {
  const PairingState({
    required this.phase,
    required this.snapshot,
    required this.createdInvite,
    required this.isBusy,
    required this.error,
  });

  static const _unset = Object();

  factory PairingState.loading() {
    return const PairingState(
      phase: PairingPhase.loading,
      snapshot: null,
      createdInvite: null,
      isBusy: false,
      error: null,
    );
  }

  factory PairingState.supabaseNotConfigured() {
    return const PairingState(
      phase: PairingPhase.supabaseNotConfigured,
      snapshot: null,
      createdInvite: null,
      isBusy: false,
      error: null,
    );
  }

  factory PairingState.unauthenticated() {
    return const PairingState(
      phase: PairingPhase.unauthenticated,
      snapshot: null,
      createdInvite: null,
      isBusy: false,
      error: null,
    );
  }

  final PairingPhase phase;
  final PairingSnapshot? snapshot;
  final CreatedCoupleInvite? createdInvite;
  final bool isBusy;
  final Object? error;

  PairingState copyWith({
    PairingPhase? phase,
    PairingSnapshot? snapshot,
    bool clearSnapshot = false,
    CreatedCoupleInvite? createdInvite,
    bool clearCreatedInvite = false,
    bool? isBusy,
    Object? error = _unset,
  }) {
    return PairingState(
      phase: phase ?? this.phase,
      snapshot: clearSnapshot ? null : snapshot ?? this.snapshot,
      createdInvite:
          clearCreatedInvite ? null : createdInvite ?? this.createdInvite,
      isBusy: isBusy ?? this.isBusy,
      error: identical(error, _unset) ? this.error : error,
    );
  }

  @override
  String toString() {
    return 'PairingState(phase: $phase, snapshot: $snapshot, createdInvite: $createdInvite, isBusy: $isBusy, error: $error)';
  }
}
