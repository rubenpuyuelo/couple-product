enum CoupleStatus {
  forming,
  active,
  disconnected,
}

enum CoupleRole {
  owner,
  partner,
}

enum CoupleInviteStatus {
  pending,
  accepted,
  revoked,
  expired,
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    required this.avatarPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? displayName;
  final String? avatarPath;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class Couple {
  const Couple({
    required this.id,
    required this.createdBy,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.activatedAt,
    required this.disconnectedAt,
  });

  final String id;
  final String createdBy;
  final CoupleStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? activatedAt;
  final DateTime? disconnectedAt;
}

class CoupleMembership {
  const CoupleMembership({
    required this.id,
    required this.coupleId,
    required this.userId,
    required this.role,
    required this.joinedAt,
    required this.leftAt,
  });

  final String id;
  final String coupleId;
  final String userId;
  final CoupleRole role;
  final DateTime joinedAt;
  final DateTime? leftAt;
}

class CoupleMember {
  const CoupleMember({
    required this.membership,
    required this.profile,
  });

  final CoupleMembership membership;
  final UserProfile? profile;
}

class CoupleInviteSummary {
  const CoupleInviteSummary({
    required this.id,
    required this.coupleId,
    required this.createdBy,
    required this.status,
    required this.expiresAt,
    required this.acceptedBy,
    required this.acceptedAt,
    required this.revokedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String coupleId;
  final String createdBy;
  final CoupleInviteStatus status;
  final DateTime expiresAt;
  final String? acceptedBy;
  final DateTime? acceptedAt;
  final DateTime? revokedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class CreatedCoupleInvite {
  const CreatedCoupleInvite({
    required this.inviteId,
    required this.token,
    required this.expiresAt,
  });

  final String inviteId;
  final String token;
  final DateTime expiresAt;

  @override
  String toString() {
    return 'CreatedCoupleInvite(inviteId: $inviteId, expiresAt: $expiresAt, token: <redacted>)';
  }

  @override
  bool operator ==(Object other) {
    return other is CreatedCoupleInvite &&
        other.inviteId == inviteId &&
        other.expiresAt == expiresAt;
  }

  @override
  int get hashCode => Object.hash(inviteId, expiresAt);
}

class PairingSnapshot {
  const PairingSnapshot({
    required this.profile,
    required this.couple,
    required this.myMembership,
    required this.members,
    required this.pendingInvite,
  });

  final UserProfile? profile;
  final Couple? couple;
  final CoupleMembership? myMembership;
  final List<CoupleMember> members;
  final CoupleInviteSummary? pendingInvite;

  bool get hasCouple => couple != null;
}
