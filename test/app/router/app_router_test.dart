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
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('no entra en Home sin sesion', (tester) async {
    await tester.pumpWidget(_app(auth: _FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);
  });

  testWidgets('no entra en Home sin pareja', (tester) async {
    await tester.pumpWidget(
      _app(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: _FakePairingRepository()..snapshot = _snapshot(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Crear vuestra pareja'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);
  });

  testWidgets('active entra en producto', (tester) async {
    await tester.pumpWidget(
      _app(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: _FakePairingRepository()
          ..snapshot = _snapshot(status: CoupleStatus.active),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
  });

  testWidgets('logout sale de rutas protegidas', (tester) async {
    final auth = _FakeAuthRepository()..current = _identity('user-1');
    await tester.pumpWidget(
      _app(
        auth: auth,
        pairing: _FakePairingRepository()
          ..snapshot = _snapshot(status: CoupleStatus.active),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account_sign_out')));
    await tester.pumpAndSettle();

    expect(auth.signOutCount, 1);
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Cuenta'), findsNothing);
  });
}

Widget _app({
  required _FakeAuthRepository auth,
  _FakePairingRepository? pairing,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      pairingRepositoryProvider.overrideWithValue(
        pairing ?? _FakePairingRepository(),
      ),
    ],
    child: const CoupleProductApp(),
  );
}

AuthIdentity _identity(String id) {
  return AuthIdentity(
    id: id,
    email: '$id@example.com',
    isEmailConfirmed: true,
    isAnonymous: false,
  );
}

class _FakeAuthRepository implements AuthRepository {
  AuthIdentity? current;
  int signOutCount = 0;
  final _controller = StreamController<AuthIdentity?>.broadcast();

  @override
  Future<AuthIdentity?> currentIdentity() async => current;

  @override
  Stream<AuthIdentity?> observeIdentity() => _controller.stream;

  @override
  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    current = _identity('signed-in');
    _controller.add(current);
    return current!;
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
    current = null;
    _controller.add(null);
  }

  @override
  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    current = _identity('signed-up');
    _controller.add(current);
    return AuthSignUpResult(
      status: AuthSignUpStatus.authenticated,
      identity: current,
    );
  }
}

class _FakePairingRepository implements PairingRepository {
  PairingSnapshot snapshot = _snapshot();

  @override
  Future<PairingSnapshot> acceptInvite({required String token}) async =>
      snapshot;

  @override
  Future<PairingSnapshot> createCouple() async => snapshot;

  @override
  Future<CreatedCoupleInvite> createInvite({required Duration duration}) async {
    return CreatedCoupleInvite(
      inviteId: 'invite-1',
      token: 'plain-token',
      expiresAt: DateTime(2026),
    );
  }

  @override
  Future<UserProfile?> getOwnProfile() async => snapshot.profile;

  @override
  Future<PairingSnapshot> loadSnapshot() async => snapshot;

  @override
  Future<PairingSnapshot> refresh() async => snapshot;

  @override
  Future<PairingSnapshot> revokeInvite({required String inviteId}) async =>
      snapshot;

  @override
  Future<UserProfile> updateOwnProfile({
    String? displayName,
    String? avatarPath,
  }) async {
    return snapshot.profile!;
  }
}

PairingSnapshot _snapshot({CoupleStatus? status}) {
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
      id: 'user-1',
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
            userId: 'user-1',
            role: CoupleRole.owner,
            joinedAt: DateTime(2026),
            leftAt: null,
          ),
    members: const <CoupleMember>[],
    pendingInvite: null,
  );
}
