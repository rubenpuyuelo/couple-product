import '../entities/pairing_entities.dart';

abstract interface class PairingRepository {
  Future<UserProfile?> getOwnProfile();

  Future<UserProfile> updateOwnProfile({
    String? displayName,
    String? avatarPath,
  });

  Future<PairingSnapshot> loadSnapshot();

  Future<PairingSnapshot> refresh();

  Future<PairingSnapshot> createCouple();

  Future<CreatedCoupleInvite> createInvite({required Duration duration});

  Future<PairingSnapshot> acceptInvite({required String token});

  Future<PairingSnapshot> revokeInvite({required String inviteId});
}
