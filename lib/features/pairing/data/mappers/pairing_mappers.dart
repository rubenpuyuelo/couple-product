import '../../domain/entities/pairing_entities.dart';

UserProfile userProfileFromRow(Map<String, dynamic> row) {
  return UserProfile(
    id: _requiredString(row, 'id'),
    displayName: _optionalString(row, 'display_name'),
    avatarPath: _optionalString(row, 'avatar_path'),
    createdAt: _requiredDateTime(row, 'created_at'),
    updatedAt: _requiredDateTime(row, 'updated_at'),
  );
}

Couple coupleFromRow(Map<String, dynamic> row) {
  return Couple(
    id: _requiredString(row, 'id'),
    createdBy: _requiredString(row, 'created_by'),
    status: coupleStatusFromBackend(_requiredString(row, 'status')),
    createdAt: _requiredDateTime(row, 'created_at'),
    updatedAt: _requiredDateTime(row, 'updated_at'),
    activatedAt: _optionalDateTime(row, 'activated_at'),
    disconnectedAt: _optionalDateTime(row, 'disconnected_at'),
  );
}

CoupleMembership coupleMembershipFromRow(Map<String, dynamic> row) {
  return CoupleMembership(
    id: _requiredString(row, 'id'),
    coupleId: _requiredString(row, 'couple_id'),
    userId: _requiredString(row, 'user_id'),
    role: coupleRoleFromBackend(_requiredString(row, 'role')),
    joinedAt: _requiredDateTime(row, 'joined_at'),
    leftAt: _optionalDateTime(row, 'left_at'),
  );
}

CoupleInviteSummary coupleInviteSummaryFromRow(Map<String, dynamic> row) {
  if (row.containsKey('token_hash')) {
    throw FormatException('Invite rows must not expose token_hash.');
  }
  return CoupleInviteSummary(
    id: _requiredString(row, 'id'),
    coupleId: _requiredString(row, 'couple_id'),
    createdBy: _requiredString(row, 'created_by'),
    status: coupleInviteStatusFromBackend(_requiredString(row, 'status')),
    expiresAt: _requiredDateTime(row, 'expires_at'),
    acceptedBy: _optionalString(row, 'accepted_by'),
    acceptedAt: _optionalDateTime(row, 'accepted_at'),
    revokedAt: _optionalDateTime(row, 'revoked_at'),
    createdAt: _requiredDateTime(row, 'created_at'),
    updatedAt: _requiredDateTime(row, 'updated_at'),
  );
}

CreatedCoupleInvite createdCoupleInviteFromRpc(Object? value) {
  final row = _singleRpcRow(value, 'create_couple_invite');
  return CreatedCoupleInvite(
    inviteId: _requiredString(row, 'invite_id'),
    token: _requiredString(row, 'token'),
    expiresAt: _requiredDateTime(row, 'expires_at'),
  );
}

String scalarUuidFromRpc(Object? value, String rpcName) {
  final parsed = optionalScalarUuidFromRpc(value, rpcName);
  if (parsed != null) {
    return parsed;
  }
  throw FormatException('$rpcName returned a malformed uuid response.');
}

String? optionalScalarUuidFromRpc(Object? value, String rpcName) {
  if (value == null) {
    return null;
  }
  if (value is String && value.trim().isNotEmpty) {
    return value;
  }
  if (value is List && value.length == 1) {
    final first = value.single;
    if (first is String && first.trim().isNotEmpty) {
      return first;
    }
    if (first is Map<String, dynamic>) {
      final raw = first.values.length == 1 ? first.values.single : null;
      if (raw is String && raw.trim().isNotEmpty) {
        return raw;
      }
    }
  }
  if (value is Map<String, dynamic>) {
    final raw = value.values.length == 1 ? value.values.single : null;
    if (raw is String && raw.trim().isNotEmpty) {
      return raw;
    }
  }
  throw FormatException(
      '$rpcName returned a malformed optional uuid response.');
}

CoupleStatus coupleStatusFromBackend(String value) {
  return switch (value) {
    'forming' => CoupleStatus.forming,
    'active' => CoupleStatus.active,
    'disconnected' => CoupleStatus.disconnected,
    _ => throw FormatException('Unknown couple status: $value'),
  };
}

CoupleRole coupleRoleFromBackend(String value) {
  return switch (value) {
    'owner' => CoupleRole.owner,
    'partner' => CoupleRole.partner,
    _ => throw FormatException('Unknown couple role: $value'),
  };
}

CoupleInviteStatus coupleInviteStatusFromBackend(String value) {
  return switch (value) {
    'pending' => CoupleInviteStatus.pending,
    'accepted' => CoupleInviteStatus.accepted,
    'revoked' => CoupleInviteStatus.revoked,
    'expired' => CoupleInviteStatus.expired,
    _ => throw FormatException('Unknown invite status: $value'),
  };
}

Map<String, dynamic> _singleRpcRow(Object? value, String rpcName) {
  if (value is List && value.length == 1 && value.single is Map) {
    return Map<String, dynamic>.from(value.single as Map);
  }
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('$rpcName returned a malformed row response.');
}

String _requiredString(Map<String, dynamic> row, String key) {
  final value = row[key];
  if (value is String && value.trim().isNotEmpty) {
    return value;
  }
  throw FormatException('Missing required string column: $key');
}

String? _optionalString(Map<String, dynamic> row, String key) {
  final value = row[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('Invalid optional string column: $key');
}

DateTime _requiredDateTime(Map<String, dynamic> row, String key) {
  final parsed = _dateTimeOrNull(row[key]);
  if (parsed == null) {
    throw FormatException('Missing required timestamp column: $key');
  }
  return parsed;
}

DateTime? _optionalDateTime(Map<String, dynamic> row, String key) {
  return _dateTimeOrNull(row[key]);
}

DateTime? _dateTimeOrNull(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  return null;
}
