import 'dart:async';

import 'package:couple_product/app/app.dart';
import 'package:couple_product/features/auth/domain/entities/auth_identity.dart';
import 'package:couple_product/features/auth/domain/entities/auth_sign_up_result.dart';
import 'package:couple_product/features/auth/domain/repositories/auth_repository.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_controller.dart';
import 'package:couple_product/features/pairing/domain/entities/pairing_entities.dart';
import 'package:couple_product/features/pairing/domain/repositories/pairing_repository.dart';
import 'package:couple_product/features/pairing/presentation/controllers/pairing_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Widget onboardingApp({
  required FakeAuthRepository auth,
  FakePairingRepository? pairing,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      pairingRepositoryProvider.overrideWithValue(
        pairing ?? FakePairingRepository(),
      ),
    ],
    child: const CoupleProductApp(),
  );
}

Widget onboardingPage({
  required Widget child,
  required FakeAuthRepository auth,
  FakePairingRepository? pairing,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      pairingRepositoryProvider.overrideWithValue(
        pairing ?? FakePairingRepository(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

AuthIdentity fakeIdentity(
  String id, {
  bool isEmailConfirmed = true,
  bool isAnonymous = false,
}) {
  return AuthIdentity(
    id: id,
    email: isAnonymous ? null : '$id@example.com',
    isEmailConfirmed: isEmailConfirmed,
    isAnonymous: isAnonymous,
  );
}

class FakeAuthRepository implements AuthRepository {
  AuthIdentity? current;
  AuthIdentity signInIdentity = fakeIdentity('signed-in');
  AuthSignUpResult signUpResult = AuthSignUpResult(
    status: AuthSignUpStatus.authenticated,
    identity: fakeIdentity('signed-up'),
  );
  Object? signInError;
  Object? signUpError;
  Object? signOutError;
  Completer<void>? signInGate;
  Completer<void>? signUpGate;
  Completer<void>? signOutGate;
  int signInCount = 0;
  int signUpCount = 0;
  int signOutCount = 0;
  String? lastSignInEmail;
  String? lastSignInPassword;
  String? lastSignUpEmail;
  String? lastSignUpPassword;
  String? lastDisplayName;

  final _controller = StreamController<AuthIdentity?>.broadcast();

  void emit(AuthIdentity? identity) {
    current = identity;
    _controller.add(identity);
  }

  @override
  Future<AuthIdentity?> currentIdentity() async => current;

  @override
  Stream<AuthIdentity?> observeIdentity() => _controller.stream;

  @override
  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCount++;
    lastSignInEmail = email;
    lastSignInPassword = password;
    if (signInGate != null) {
      await signInGate!.future;
    }
    if (signInError != null) {
      throw signInError!;
    }
    current = signInIdentity;
    _controller.add(current);
    return signInIdentity;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
    if (signOutGate != null) {
      await signOutGate!.future;
    }
    if (signOutError != null) {
      throw signOutError!;
    }
    current = null;
    _controller.add(null);
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    signUpCount++;
    lastSignUpEmail = email;
    lastSignUpPassword = password;
    lastDisplayName = displayName;
    if (signUpGate != null) {
      await signUpGate!.future;
    }
    if (signUpError != null) {
      throw signUpError!;
    }
    current = signUpResult.status == AuthSignUpStatus.authenticated
        ? signUpResult.identity
        : null;
    _controller.add(current);
    return signUpResult;
  }
}

class FakePairingRepository implements PairingRepository {
  PairingSnapshot snapshot = fakeSnapshot();
  PairingSnapshot? operationSnapshot;
  CreatedCoupleInvite invite = CreatedCoupleInvite(
    inviteId: 'invite-1',
    token: 'plain-token',
    expiresAt: DateTime(2026, 6, 15, 12),
  );
  Object? createCoupleError;
  Object? acceptInviteError;
  Object? createInviteError;
  Object? revokeInviteError;
  Completer<void>? createCoupleGate;
  Completer<void>? acceptInviteGate;
  Completer<void>? createInviteGate;
  Completer<void>? revokeInviteGate;
  int createCoupleCount = 0;
  int acceptInviteCount = 0;
  int createInviteCount = 0;
  int revokeInviteCount = 0;
  int refreshCount = 0;
  String? lastAcceptedToken;
  String? lastRevokedInviteId;

  @override
  Future<PairingSnapshot> acceptInvite({required String token}) async {
    acceptInviteCount++;
    lastAcceptedToken = token;
    if (acceptInviteGate != null) {
      await acceptInviteGate!.future;
    }
    if (acceptInviteError != null) {
      throw acceptInviteError!;
    }
    snapshot = operationSnapshot ?? snapshot;
    return snapshot;
  }

  @override
  Future<PairingSnapshot> createCouple() async {
    createCoupleCount++;
    if (createCoupleGate != null) {
      await createCoupleGate!.future;
    }
    if (createCoupleError != null) {
      throw createCoupleError!;
    }
    snapshot = operationSnapshot ?? fakeSnapshot(status: CoupleStatus.forming);
    return snapshot;
  }

  @override
  Future<CreatedCoupleInvite> createInvite({required Duration duration}) async {
    createInviteCount++;
    if (createInviteGate != null) {
      await createInviteGate!.future;
    }
    if (createInviteError != null) {
      throw createInviteError!;
    }
    return invite;
  }

  @override
  Future<UserProfile?> getOwnProfile() async => snapshot.profile;

  @override
  Future<PairingSnapshot> loadSnapshot() async => snapshot;

  @override
  Future<PairingSnapshot> refresh() async {
    refreshCount++;
    return snapshot;
  }

  @override
  Future<PairingSnapshot> revokeInvite({required String inviteId}) async {
    revokeInviteCount++;
    lastRevokedInviteId = inviteId;
    if (revokeInviteGate != null) {
      await revokeInviteGate!.future;
    }
    if (revokeInviteError != null) {
      throw revokeInviteError!;
    }
    snapshot = operationSnapshot ?? snapshot;
    return snapshot;
  }

  @override
  Future<UserProfile> updateOwnProfile({
    String? displayName,
    String? avatarPath,
  }) async {
    return snapshot.profile!;
  }
}

PairingSnapshot fakeSnapshot({
  CoupleStatus? status,
  CoupleRole role = CoupleRole.owner,
  CoupleInviteSummary? pendingInvite,
  String profileId = 'user-1',
}) {
  final couple = status == null
      ? null
      : Couple(
          id: 'couple-1',
          createdBy: 'user-1',
          status: status,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          activatedAt: status == CoupleStatus.active ? DateTime(2026) : null,
          disconnectedAt: null,
        );
  return PairingSnapshot(
    profile: UserProfile(
      id: profileId,
      displayName: 'Ada',
      avatarPath: null,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    ),
    couple: couple,
    myMembership: couple == null
        ? null
        : CoupleMembership(
            id: 'member-1',
            coupleId: 'couple-1',
            userId: profileId,
            role: role,
            joinedAt: DateTime(2026),
            leftAt: null,
          ),
    members: const <CoupleMember>[],
    pendingInvite: pendingInvite,
  );
}

CoupleInviteSummary fakePendingInvite() {
  return CoupleInviteSummary(
    id: 'invite-1',
    coupleId: 'couple-1',
    createdBy: 'user-1',
    status: CoupleInviteStatus.pending,
    expiresAt: DateTime(2026, 6, 22, 12),
    acceptedBy: null,
    acceptedAt: null,
    revokedAt: null,
    createdAt: DateTime(2026, 6, 15, 12),
    updatedAt: DateTime(2026, 6, 15, 12),
  );
}
