abstract interface class PairingRemoteDataSource {
  String? currentUserId();

  Future<Map<String, dynamic>?> getOwnProfile();

  Future<Map<String, dynamic>> updateOwnProfile(Map<String, dynamic> values);

  Future<Object?> currentCoupleId();

  Future<Map<String, dynamic>?> getCouple(String coupleId);

  Future<List<Map<String, dynamic>>> getMembers(String coupleId);

  Future<List<Map<String, dynamic>>> getProfiles(List<String> userIds);

  Future<Map<String, dynamic>?> getPendingInvite(String coupleId);

  Future<Object?> createCouple();

  Future<Object?> createInvite({required String inviteDuration});

  Future<Object?> acceptInvite({required String token});

  Future<void> revokeInvite({required String inviteId});
}
