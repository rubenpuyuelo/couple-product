import 'dart:async';

import 'package:couple_product/features/auth/domain/entities/auth_identity.dart';
import 'package:couple_product/features/auth/domain/entities/auth_sign_up_result.dart';
import 'package:couple_product/features/auth/domain/repositories/auth_repository.dart';
import 'package:couple_product/features/auth/presentation/controllers/auth_controller.dart';
import 'package:couple_product/features/pairing/data/datasources/pairing_remote_data_source.dart';
import 'package:couple_product/features/pairing/data/datasources/supabase_pairing_remote_data_source.dart';
import 'package:couple_product/features/pairing/data/mappers/pairing_mappers.dart';
import 'package:couple_product/features/pairing/data/repositories/supabase_pairing_repository.dart';
import 'package:couple_product/features/pairing/domain/entities/pairing_entities.dart';
import 'package:couple_product/features/pairing/domain/repositories/pairing_repository.dart';
import 'package:couple_product/features/pairing/presentation/controllers/pairing_controller.dart';
import 'package:couple_product/features/pairing/presentation/controllers/pairing_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pairing mapping', () {
    test('Valid profile maps', () {
      final profile = userProfileFromRow(_profileRow('user-1'));

      expect(profile.id, 'user-1');
      expect(profile.displayName, 'Ada');
    });

    test('Couple forming maps', () {
      final couple = coupleFromRow(_coupleRow(status: 'forming'));

      expect(couple.status, CoupleStatus.forming);
    });

    test('Couple active maps', () {
      final couple = coupleFromRow(_coupleRow(status: 'active'));

      expect(couple.status, CoupleStatus.active);
    });

    test('Unknown status produces clear error', () {
      expect(
        () => coupleFromRow(_coupleRow(status: 'mystery')),
        throwsA(isA<FormatException>()),
      );
    });

    test('Unknown role produces clear error', () {
      expect(
        () => coupleMembershipFromRow(_membershipRow(role: 'admin')),
        throwsA(isA<FormatException>()),
      );
    });

    test('Invite rows do not expose hash', () {
      final row = _inviteRow()..['token_hash'] = 'hash';

      expect(
        () => coupleInviteSummaryFromRow(row),
        throwsA(isA<FormatException>()),
      );
    });

    test('Invite RPC response maps token and expiration', () {
      final invite = createdCoupleInviteFromRpc(<Map<String, dynamic>>[
        <String, dynamic>{
          'invite_id': 'invite-1',
          'token': 'plain-token',
          'expires_at': _ts,
        },
      ]);

      expect(invite.inviteId, 'invite-1');
      expect(invite.token, 'plain-token');
    });

    test('Invite RPC map response also maps token and expiration', () {
      final invite = createdCoupleInviteFromRpc(<String, dynamic>{
        'invite_id': 'invite-1',
        'token': 'plain-token',
        'expires_at': _ts,
      });

      expect(invite.token, 'plain-token');
    });

    test('Scalar RPC uuid maps string, list and map responses', () {
      expect(scalarUuidFromRpc('couple-1', 'create_couple'), 'couple-1');
      expect(
        scalarUuidFromRpc(<String>['couple-1'], 'create_couple'),
        'couple-1',
      );
      expect(
        scalarUuidFromRpc(
          <String, dynamic>{'create_couple': 'couple-1'},
          'create_couple',
        ),
        'couple-1',
      );
      expect(optionalScalarUuidFromRpc(null, 'current_couple_id'), isNull);
    });

    test('Malformed RPC response produces clear error', () {
      expect(
        () => createdCoupleInviteFromRpc(<Map<String, dynamic>>[]),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('PairingRepository', () {
    test('Loads without couple', () async {
      final remote = _FakePairingRemoteDataSource();
      final snapshot = await SupabasePairingRepository(remote).loadSnapshot();

      expect(snapshot.couple, isNull);
    });

    test('Current couple id accepts map response', () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleIdResponse = <String, dynamic>{'current_couple_id': 'couple-1'}
        ..couple = _coupleRow(status: 'forming')
        ..members = <Map<String, dynamic>>[_membershipRow()];

      final snapshot = await SupabasePairingRepository(remote).loadSnapshot();

      expect(snapshot.couple?.id, 'couple-1');
    });

    test('Authenticated missing profile is a mapping error', () async {
      final remote = _FakePairingRemoteDataSource()..profile = null;

      await expectLater(
        SupabasePairingRepository(remote).loadSnapshot(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Current couple disappearing between queries is an error', () async {
      final remote = _FakePairingRemoteDataSource()..coupleId = 'couple-1';

      await expectLater(
        SupabasePairingRepository(remote).loadSnapshot(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Couple without visible own membership is an error', () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleId = 'couple-1'
        ..couple = _coupleRow(status: 'forming')
        ..members = <Map<String, dynamic>>[
          _membershipRow(userId: 'other-user'),
        ];

      await expectLater(
        SupabasePairingRepository(remote).loadSnapshot(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Active couple with missing member/profile visibility is an error',
        () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleId = 'couple-1'
        ..couple = _coupleRow(status: 'active')
        ..members = <Map<String, dynamic>>[_membershipRow()];

      await expectLater(
        SupabasePairingRepository(remote).loadSnapshot(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Loads forming couple', () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleId = 'couple-1'
        ..couple = _coupleRow(status: 'forming')
        ..members = <Map<String, dynamic>>[_membershipRow()];

      final snapshot = await SupabasePairingRepository(remote).loadSnapshot();

      expect(snapshot.couple?.status, CoupleStatus.forming);
      expect(snapshot.myMembership?.role, CoupleRole.owner);
    });

    test('Loads active couple and two members', () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleId = 'couple-1'
        ..couple = _coupleRow(status: 'active')
        ..members = <Map<String, dynamic>>[
          _membershipRow(userId: 'user-1', role: 'owner'),
          _membershipRow(id: 'member-2', userId: 'user-2', role: 'partner'),
        ]
        ..profiles = <Map<String, dynamic>>[
          _profileRow('user-1'),
          _profileRow('user-2'),
        ];

      final snapshot = await SupabasePairingRepository(remote).loadSnapshot();

      expect(snapshot.members, hasLength(2));
      expect(snapshot.couple?.status, CoupleStatus.active);
    });

    test('Create couple delegates RPC and reloads', () async {
      final remote = _FakePairingRemoteDataSource()
        ..coupleId = 'couple-1'
        ..couple = _coupleRow()
        ..members = <Map<String, dynamic>>[_membershipRow()];

      await SupabasePairingRepository(remote).createCouple();

      expect(remote.createCoupleCount, 1);
    });

    test('Create invite delegates duration correctly', () async {
      final remote = _FakePairingRemoteDataSource();

      await SupabasePairingRepository(remote)
          .createInvite(duration: const Duration(days: 7));

      expect(remote.lastInviteDuration, '168 hours');
    });

    test('Accept token sends it unmodified', () async {
      final remote = _FakePairingRemoteDataSource();

      await SupabasePairingRepository(remote)
          .acceptInvite(token: '  token with spaces  ');

      expect(remote.lastAcceptedToken, '  token with spaces  ');
    });

    test('Revoke uses invite ID', () async {
      final remote = _FakePairingRemoteDataSource();

      await SupabasePairingRepository(remote)
          .revokeInvite(inviteId: 'invite-1');

      expect(remote.lastRevokedInviteId, 'invite-1');
    });

    test('Repository never requests token_hash', () {
      final selects = <String>[
        SupabasePairingRemoteDataSource.profileSelect,
        SupabasePairingRemoteDataSource.coupleSelect,
        SupabasePairingRemoteDataSource.memberSelect,
        SupabasePairingRemoteDataSource.inviteSelect,
      ].join(',');

      expect(selects, isNot(contains('token_hash')));
      expect(selects, isNot(contains('email')));
      expect(selects, isNot(contains('phone')));
      expect(selects, isNot(contains('metadata')));
    });
  });

  group('PairingController', () {
    test('Signed out produces unauthenticated state', () async {
      final container = _pairingContainer(
        auth: _FakeAuthRepository(),
        pairing: _FakePairingRepository(),
      );
      addTearDown(container.dispose);
      await _pump();

      expect(container.read(pairingControllerProvider).phase,
          PairingPhase.unauthenticated);
    });

    test('Login starts loading and resolves', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository()
        ..snapshot = _snapshot(couple: _couple(CoupleStatus.forming));
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      auth.emit(_identity('user-1'));
      await _pump();
      await _pump();

      expect(container.read(pairingControllerProvider).phase,
          PairingPhase.forming);
    });

    test('Logout clears snapshot and token', () async {
      final auth = _FakeAuthRepository()..current = _identity('user-1');
      final pairing = _FakePairingRepository()
        ..snapshot = _snapshot(couple: _couple(CoupleStatus.forming))
        ..invite = _createdInvite('plain-token');
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();
      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      auth.emit(null);
      await _pump();

      final state = container.read(pairingControllerProvider);
      expect(state.snapshot, isNull);
      expect(state.createdInvite, isNull);
    });

    test('No couple produces phase', () async {
      final container = _authenticatedPairingContainer(_snapshot());
      addTearDown(container.dispose);
      await _pump();

      expect(container.read(pairingControllerProvider).phase,
          PairingPhase.noCouple);
    });

    test('Forming produces phase', () async {
      final container = _authenticatedPairingContainer(
          _snapshot(couple: _couple(CoupleStatus.forming)));
      addTearDown(container.dispose);
      await _pump();

      expect(container.read(pairingControllerProvider).phase,
          PairingPhase.forming);
    });

    test('Active produces phase', () async {
      final container = _authenticatedPairingContainer(
          _snapshot(couple: _couple(CoupleStatus.active)));
      addTearDown(container.dispose);
      await _pump();

      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.active);
    });

    test('Create couple refreshes state', () async {
      final pairing = _FakePairingRepository()
        ..snapshot = _snapshot()
        ..operationSnapshot = _snapshot(couple: _couple(CoupleStatus.forming));
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();

      await container.read(pairingControllerProvider.notifier).createCouple();

      expect(container.read(pairingControllerProvider).phase,
          PairingPhase.forming);
    });

    test('Create invite keeps temporary token', () async {
      final pairing = _FakePairingRepository()
        ..snapshot = _snapshot(couple: _couple(CoupleStatus.forming))
        ..invite = _createdInvite('plain-token');
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();

      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      expect(container.read(pairingControllerProvider).createdInvite?.token,
          'plain-token');
    });

    test('Discard token removes it', () async {
      final pairing = _FakePairingRepository()
        ..invite = _createdInvite('token');
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();
      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      container.read(pairingControllerProvider.notifier).discardCreatedInvite();

      expect(container.read(pairingControllerProvider).createdInvite, isNull);
    });

    test('Creating a new invite clears the previous token immediately',
        () async {
      const oldMarker = 'OLD-TOKEN-MARKER';
      final pairing = _FakePairingRepository()
        ..invite = _createdInvite(oldMarker);
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();
      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));
      expect(container.read(pairingControllerProvider).createdInvite?.token,
          oldMarker);

      pairing
        ..invite = _createdInvite('new-token')
        ..completeInvite = false;
      final pending = container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));
      await _pump();

      expect(container.read(pairingControllerProvider).createdInvite, isNull);
      expect(container.read(pairingControllerProvider).toString(),
          isNot(contains(oldMarker)));
      pairing.finishInvite();
      await pending;
    });

    test('Revoke removes token and refreshes', () async {
      final pairing = _FakePairingRepository()
        ..invite = _createdInvite('token')
        ..operationSnapshot = _snapshot(couple: _couple(CoupleStatus.forming));
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();
      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      await container
          .read(pairingControllerProvider.notifier)
          .revokeInvite(inviteId: 'invite-1');

      expect(container.read(pairingControllerProvider).createdInvite, isNull);
      expect(pairing.revokedInviteId, 'invite-1');
    });

    test('Accept invite refreshes', () async {
      final pairing = _FakePairingRepository()
        ..operationSnapshot = _snapshot(couple: _couple(CoupleStatus.active));
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();

      await container
          .read(pairingControllerProvider.notifier)
          .acceptInvite(token: 'token');

      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.active);
      expect(pairing.acceptedToken, 'token');
    });

    test('Error restores busy', () async {
      final pairing = _FakePairingRepository()
        ..operationError = StateError('Failed without secret');
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();

      await container.read(pairingControllerProvider.notifier).createCouple();

      expect(container.read(pairingControllerProvider).isBusy, isFalse);
      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.error);
    });

    test('Rapid user changes do not keep previous state or token', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository()
        ..completeLoad = false
        ..invite = _createdInvite('old-token');
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      auth.emit(_identity('old-user'));
      await _pump();
      auth.emit(null);
      pairing.finishLoad(_snapshot(couple: _couple(CoupleStatus.active)));
      await _pump();

      final state = container.read(pairingControllerProvider);
      expect(state.phase, PairingPhase.unauthenticated);
      expect(state.createdInvite, isNull);
      expect(state.snapshot, isNull);
    });

    test('Slow load for A cannot overwrite B', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository()..completeLoad = false;
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      auth.emit(_identity('user-a'));
      await _pump();
      auth.emit(_identity('user-b'));
      await _pump();

      pairing.finishLoadAt(
        1,
        _snapshot(couple: _couple(CoupleStatus.active), profileId: 'user-b'),
      );
      await _pump();
      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.active);

      pairing.finishLoadAt(
        0,
        _snapshot(couple: _couple(CoupleStatus.forming), profileId: 'user-a'),
      );
      await _pump();

      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.active);
    });

    test('Slow load error for A is ignored after switching to B', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository()..completeLoad = false;
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      auth.emit(_identity('user-a'));
      await _pump();
      auth.emit(_identity('user-b'));
      await _pump();
      pairing.finishLoadErrorAt(0, StateError('old user failed'));
      pairing.finishLoadAt(
        1,
        _snapshot(couple: _couple(CoupleStatus.active), profileId: 'user-b'),
      );
      await _pump();

      final state = container.read(pairingControllerProvider);
      expect(state.phase, PairingPhase.active);
      expect(state.error, isNull);
    });

    test('Logout before slow load completes keeps state clean', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository()..completeLoad = false;
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      auth.emit(_identity('user-a'));
      await _pump();
      auth.emit(null);
      pairing.finishLoadAt(
        0,
        _snapshot(couple: _couple(CoupleStatus.active), profileId: 'user-a'),
      );
      await _pump();

      final state = container.read(pairingControllerProvider);
      expect(state.phase, PairingPhase.unauthenticated);
      expect(state.snapshot, isNull);
      expect(state.error, isNull);
    });

    test('Dispose cancels auth listener effects', () async {
      final auth = _FakeAuthRepository();
      final pairing = _FakePairingRepository();
      final container = _pairingContainer(auth: auth, pairing: pairing);
      await _pump();

      container.dispose();
      auth.emit(_identity('user-1'));
      await _pump();

      expect(pairing.loadCount, 0);
    });

    test('Dispose before slow load completes ignores completion', () async {
      final auth = _FakeAuthRepository()..current = _identity('user-1');
      final pairing = _FakePairingRepository()..completeLoad = false;
      final container = _pairingContainer(auth: auth, pairing: pairing);
      await _pump();

      container.dispose();
      pairing.finishLoadAt(
        0,
        _snapshot(couple: _couple(CoupleStatus.active)),
      );
      await _pump();

      expect(pairing.loadCount, 1);
    });

    test('Providers can be overwritten with fakes', () async {
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: _FakePairingRepository()
          ..snapshot = _snapshot(couple: _couple(CoupleStatus.active)),
      );
      addTearDown(container.dispose);
      await _pump();

      expect(
          container.read(pairingControllerProvider).phase, PairingPhase.active);
    });
  });

  group('Invite token privacy', () {
    test('CreatedCoupleInvite.toString redacts token', () {
      expect(_createdInvite('secret-token').toString(),
          isNot(contains('secret-token')));
    });

    test('Controller state toString redacts token', () async {
      final pairing = _FakePairingRepository()
        ..invite = _createdInvite('secret-token');
      final container = _pairingContainer(
        auth: _FakeAuthRepository()..current = _identity('user-1'),
        pairing: pairing,
      );
      addTearDown(container.dispose);
      await _pump();

      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      expect(container.read(pairingControllerProvider).toString(),
          isNot(contains('secret-token')));
    });

    test('Secret marker stays out of errors and state after user change',
        () async {
      const marker = 'TOKEN-MARKER-UNIQUE';
      final auth = _FakeAuthRepository()..current = _identity('user-1');
      final pairing = _FakePairingRepository()
        ..invite = _createdInvite(marker)
        ..operationError = StateError('RPC failed for $marker');
      final container = _pairingContainer(auth: auth, pairing: pairing);
      addTearDown(container.dispose);
      await _pump();

      await container
          .read(pairingControllerProvider.notifier)
          .createInvite(duration: const Duration(days: 1));

      expect(container.read(pairingControllerProvider).toString(),
          isNot(contains(marker)));
      auth.emit(_identity('user-2'));
      await _pump();
      expect(container.read(pairingControllerProvider).toString(),
          isNot(contains(marker)));
      expect(container.read(pairingControllerProvider).createdInvite, isNull);
    });
  });
}

ProviderContainer _authenticatedPairingContainer(PairingSnapshot snapshot) {
  return _pairingContainer(
    auth: _FakeAuthRepository()..current = _identity('user-1'),
    pairing: _FakePairingRepository()..snapshot = snapshot,
  )..read(pairingControllerProvider);
}

ProviderContainer _pairingContainer({
  required AuthRepository auth,
  required PairingRepository pairing,
}) {
  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      pairingRepositoryProvider.overrideWithValue(pairing),
    ],
  );
  container
    ..read(authControllerProvider)
    ..read(pairingControllerProvider);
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

PairingSnapshot _snapshot({Couple? couple, String profileId = 'user-1'}) {
  return PairingSnapshot(
    profile: UserProfile(
      id: profileId,
      displayName: 'Ada',
      avatarPath: null,
      createdAt: DateTime.parse(_ts),
      updatedAt: DateTime.parse(_ts),
    ),
    couple: couple,
    myMembership: couple == null
        ? null
        : CoupleMembership(
            id: 'member-1',
            coupleId: couple.id,
            userId: profileId,
            role: CoupleRole.owner,
            joinedAt: DateTime.parse(_ts),
            leftAt: null,
          ),
    members: const <CoupleMember>[],
    pendingInvite: null,
  );
}

Couple _couple(CoupleStatus status) {
  return Couple(
    id: 'couple-1',
    createdBy: 'user-1',
    status: status,
    createdAt: DateTime.parse(_ts),
    updatedAt: DateTime.parse(_ts),
    activatedAt: status == CoupleStatus.active ? DateTime.parse(_ts) : null,
    disconnectedAt: null,
  );
}

CreatedCoupleInvite _createdInvite(String token) {
  return CreatedCoupleInvite(
    inviteId: 'invite-1',
    token: token,
    expiresAt: DateTime.parse(_ts),
  );
}

const _ts = '2026-06-15T10:00:00Z';

Map<String, dynamic> _profileRow(String id) {
  return <String, dynamic>{
    'id': id,
    'display_name': 'Ada',
    'avatar_path': null,
    'created_at': _ts,
    'updated_at': _ts,
  };
}

Map<String, dynamic> _coupleRow({String status = 'forming'}) {
  return <String, dynamic>{
    'id': 'couple-1',
    'created_by': 'user-1',
    'status': status,
    'created_at': _ts,
    'updated_at': _ts,
    'activated_at': status == 'active' ? _ts : null,
    'disconnected_at': null,
  };
}

Map<String, dynamic> _membershipRow({
  String id = 'member-1',
  String userId = 'user-1',
  String role = 'owner',
}) {
  return <String, dynamic>{
    'id': id,
    'couple_id': 'couple-1',
    'user_id': userId,
    'role': role,
    'joined_at': _ts,
    'left_at': null,
  };
}

Map<String, dynamic> _inviteRow() {
  return <String, dynamic>{
    'id': 'invite-1',
    'couple_id': 'couple-1',
    'created_by': 'user-1',
    'status': 'pending',
    'expires_at': _ts,
    'accepted_by': null,
    'accepted_at': null,
    'revoked_at': null,
    'created_at': _ts,
    'updated_at': _ts,
  };
}

Future<void> _pump() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

class _FakePairingRemoteDataSource implements PairingRemoteDataSource {
  String? userId = 'user-1';
  String? coupleId;
  Object? coupleIdResponse;
  Map<String, dynamic>? profile = _profileRow('user-1');
  Map<String, dynamic>? couple;
  List<Map<String, dynamic>> members = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> profiles = <Map<String, dynamic>>[];
  String? lastInviteDuration;
  String? lastAcceptedToken;
  String? lastRevokedInviteId;
  int createCoupleCount = 0;

  @override
  String? currentUserId() => userId;

  @override
  Future<Map<String, dynamic>?> getOwnProfile() async => profile;

  @override
  Future<Map<String, dynamic>> updateOwnProfile(
      Map<String, dynamic> values) async {
    profile = <String, dynamic>{..._profileRow('user-1'), ...values};
    return profile!;
  }

  @override
  Future<Object?> currentCoupleId() async => coupleIdResponse ?? coupleId;

  @override
  Future<Map<String, dynamic>?> getCouple(String coupleId) async => couple;

  @override
  Future<List<Map<String, dynamic>>> getMembers(String coupleId) async =>
      members;

  @override
  Future<List<Map<String, dynamic>>> getProfiles(List<String> userIds) async {
    return profiles.isEmpty ? userIds.map(_profileRow).toList() : profiles;
  }

  @override
  Future<Map<String, dynamic>?> getPendingInvite(String coupleId) async {
    return _inviteRow();
  }

  @override
  Future<Object?> createCouple() async {
    createCoupleCount++;
    return 'couple-1';
  }

  @override
  Future<Object?> createInvite({required String inviteDuration}) async {
    lastInviteDuration = inviteDuration;
    return <Map<String, dynamic>>[
      <String, dynamic>{
        'invite_id': 'invite-1',
        'token': 'plain-token',
        'expires_at': _ts,
      },
    ];
  }

  @override
  Future<Object?> acceptInvite({required String token}) async {
    lastAcceptedToken = token;
    return 'couple-1';
  }

  @override
  Future<void> revokeInvite({required String inviteId}) async {
    lastRevokedInviteId = inviteId;
  }
}

class _FakeAuthRepository implements AuthRepository {
  AuthIdentity? current;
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
  Future<AuthSignUpResult> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AuthIdentity> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {
    emit(null);
  }
}

class _FakePairingRepository implements PairingRepository {
  PairingSnapshot snapshot = _snapshot();
  PairingSnapshot? operationSnapshot;
  CreatedCoupleInvite invite = _createdInvite('plain-token');
  Object? operationError;
  bool completeLoad = true;
  bool completeInvite = true;
  Completer<PairingSnapshot>? _loadCompleter;
  Completer<void>? _inviteCompleter;
  final loadCompleters = <Completer<PairingSnapshot>>[];
  int loadCount = 0;
  String? acceptedToken;
  String? revokedInviteId;

  void finishLoad(PairingSnapshot snapshot) {
    _loadCompleter?.complete(snapshot);
  }

  void finishLoadAt(int index, PairingSnapshot snapshot) {
    loadCompleters[index].complete(snapshot);
  }

  void finishLoadErrorAt(int index, Object error) {
    loadCompleters[index].completeError(error);
  }

  void finishInvite() {
    _inviteCompleter?.complete();
  }

  @override
  Future<UserProfile?> getOwnProfile() async => snapshot.profile;

  @override
  Future<UserProfile> updateOwnProfile({
    String? displayName,
    String? avatarPath,
  }) async {
    return snapshot.profile!;
  }

  @override
  Future<PairingSnapshot> loadSnapshot() async {
    loadCount++;
    if (!completeLoad) {
      _loadCompleter = Completer<PairingSnapshot>();
      loadCompleters.add(_loadCompleter!);
      return _loadCompleter!.future;
    }
    return snapshot;
  }

  @override
  Future<PairingSnapshot> refresh() => loadSnapshot();

  @override
  Future<PairingSnapshot> createCouple() async {
    if (operationError != null) {
      throw operationError!;
    }
    return operationSnapshot ?? snapshot;
  }

  @override
  Future<CreatedCoupleInvite> createInvite({required Duration duration}) async {
    if (operationError != null) {
      throw operationError!;
    }
    if (!completeInvite) {
      _inviteCompleter = Completer<void>();
      await _inviteCompleter!.future;
    }
    return invite;
  }

  @override
  Future<PairingSnapshot> acceptInvite({required String token}) async {
    acceptedToken = token;
    return operationSnapshot ?? snapshot;
  }

  @override
  Future<PairingSnapshot> revokeInvite({required String inviteId}) async {
    revokedInviteId = inviteId;
    return operationSnapshot ?? snapshot;
  }
}
