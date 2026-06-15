import '../../domain/entities/pairing_entities.dart';
import '../../domain/repositories/pairing_repository.dart';
import '../datasources/pairing_remote_data_source.dart';
import '../mappers/pairing_mappers.dart';

class SupabasePairingRepository implements PairingRepository {
  const SupabasePairingRepository(this._remoteDataSource);

  final PairingRemoteDataSource _remoteDataSource;

  @override
  Future<UserProfile?> getOwnProfile() async {
    final row = await _remoteDataSource.getOwnProfile();
    return row == null ? null : userProfileFromRow(row);
  }

  @override
  Future<UserProfile> updateOwnProfile({
    String? displayName,
    String? avatarPath,
  }) async {
    final values = <String, dynamic>{};
    if (displayName != null) {
      values['display_name'] =
          displayName.trim().isEmpty ? null : displayName.trim();
    }
    if (avatarPath != null) {
      values['avatar_path'] = avatarPath.trim().isEmpty ? null : avatarPath;
    }
    final row = await _remoteDataSource.updateOwnProfile(values);
    return userProfileFromRow(row);
  }

  @override
  Future<PairingSnapshot> loadSnapshot() async {
    final profile = await getOwnProfile();
    final currentUserId = _remoteDataSource.currentUserId();
    if (currentUserId == null) {
      return PairingSnapshot(
        profile: profile,
        couple: null,
        myMembership: null,
        members: const <CoupleMember>[],
        pendingInvite: null,
      );
    }
    if (profile == null) {
      throw const FormatException(
        'Authenticated user profile is not visible or does not exist.',
      );
    }

    final coupleId = optionalScalarUuidFromRpc(
      await _remoteDataSource.currentCoupleId(),
      'current_couple_id',
    );
    if (coupleId == null) {
      return PairingSnapshot(
        profile: profile,
        couple: null,
        myMembership: null,
        members: const <CoupleMember>[],
        pendingInvite: null,
      );
    }

    final coupleRow = await _remoteDataSource.getCouple(coupleId);
    if (coupleRow == null) {
      throw FormatException(
        'Current couple $coupleId is not visible or does not exist.',
      );
    }

    final couple = coupleFromRow(coupleRow);
    final memberships = (await _remoteDataSource.getMembers(coupleId))
        .map(coupleMembershipFromRow)
        .toList(growable: false);
    final profileRows = await _remoteDataSource.getProfiles(
      memberships.map((membership) => membership.userId).toList(),
    );
    final profilesById = <String, UserProfile>{
      for (final row in profileRows)
        userProfileFromRow(row).id: userProfileFromRow(row),
    };
    final members = memberships
        .map(
          (membership) => CoupleMember(
            membership: membership,
            profile: profilesById[membership.userId],
          ),
        )
        .toList(growable: false);
    CoupleMembership? myMembership;
    for (final membership in memberships) {
      if (membership.userId == currentUserId) {
        myMembership = membership;
        break;
      }
    }
    if (myMembership == null) {
      throw FormatException(
        'Current user $currentUserId has no visible membership in $coupleId.',
      );
    }

    if (couple.status == CoupleStatus.active && memberships.length < 2) {
      throw FormatException(
        'Active couple $coupleId does not expose both active memberships.',
      );
    }

    if (couple.status == CoupleStatus.active) {
      for (final membership in memberships) {
        if (profilesById[membership.userId] == null) {
          throw FormatException(
            'Active couple member ${membership.userId} has no visible profile.',
          );
        }
      }
    }

    CoupleInviteSummary? pendingInvite;
    if (myMembership.role == CoupleRole.owner) {
      final inviteRow = await _remoteDataSource.getPendingInvite(coupleId);
      pendingInvite =
          inviteRow == null ? null : coupleInviteSummaryFromRow(inviteRow);
    }

    return PairingSnapshot(
      profile: profile,
      couple: couple,
      myMembership: myMembership,
      members: members,
      pendingInvite: pendingInvite,
    );
  }

  @override
  Future<PairingSnapshot> refresh() {
    return loadSnapshot();
  }

  @override
  Future<PairingSnapshot> createCouple() async {
    final response = await _remoteDataSource.createCouple();
    scalarUuidFromRpc(response, 'create_couple');
    return loadSnapshot();
  }

  @override
  Future<CreatedCoupleInvite> createInvite({required Duration duration}) async {
    final response = await _remoteDataSource.createInvite(
      inviteDuration: _postgresInterval(duration),
    );
    return createdCoupleInviteFromRpc(response);
  }

  @override
  Future<PairingSnapshot> acceptInvite({required String token}) async {
    final response = await _remoteDataSource.acceptInvite(token: token);
    scalarUuidFromRpc(response, 'accept_couple_invite');
    return loadSnapshot();
  }

  @override
  Future<PairingSnapshot> revokeInvite({required String inviteId}) async {
    await _remoteDataSource.revokeInvite(inviteId: inviteId);
    return loadSnapshot();
  }
}

String postgresIntervalForTest(Duration duration) {
  return _postgresInterval(duration);
}

String _postgresInterval(Duration duration) {
  if (duration.inSeconds % 3600 == 0) {
    return '${duration.inHours} hours';
  }
  if (duration.inSeconds % 60 == 0) {
    return '${duration.inMinutes} minutes';
  }
  return '${duration.inSeconds} seconds';
}
