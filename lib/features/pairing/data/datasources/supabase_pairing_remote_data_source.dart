import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../supabase/supabase_tables.dart';
import 'pairing_remote_data_source.dart';

class SupabasePairingRemoteDataSource implements PairingRemoteDataSource {
  const SupabasePairingRemoteDataSource(this._client);

  static const profileSelect =
      'id,display_name,avatar_path,created_at,updated_at';
  static const coupleSelect =
      'id,created_by,status,created_at,updated_at,activated_at,disconnected_at';
  static const memberSelect = 'id,couple_id,user_id,role,joined_at,left_at';
  static const inviteSelect =
      'id,couple_id,created_by,status,expires_at,accepted_by,accepted_at,revoked_at,created_at,updated_at';

  final SupabaseClient _client;

  @override
  String? currentUserId() {
    return _client.auth.currentUser?.id;
  }

  @override
  Future<Map<String, dynamic>?> getOwnProfile() {
    final userId = currentUserId();
    if (userId == null) {
      return Future<Map<String, dynamic>?>.value();
    }
    return _client
        .from(SupabaseTables.profiles)
        .select(profileSelect)
        .eq('id', userId)
        .maybeSingle();
  }

  @override
  Future<Map<String, dynamic>> updateOwnProfile(Map<String, dynamic> values) {
    final userId = currentUserId();
    if (userId == null) {
      throw StateError('Authentication required to update profile.');
    }
    return _client
        .from(SupabaseTables.profiles)
        .update(values)
        .eq('id', userId)
        .select(profileSelect)
        .single();
  }

  @override
  Future<Object?> currentCoupleId() async {
    final response = await _client.rpc('current_couple_id');
    return response;
  }

  @override
  Future<Map<String, dynamic>?> getCouple(String coupleId) {
    return _client
        .from(SupabaseTables.couples)
        .select(coupleSelect)
        .eq('id', coupleId)
        .maybeSingle();
  }

  @override
  Future<List<Map<String, dynamic>>> getMembers(String coupleId) async {
    final rows = await _client
        .from(SupabaseTables.coupleMembers)
        .select(memberSelect)
        .eq('couple_id', coupleId)
        .isFilter('left_at', null);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<List<Map<String, dynamic>>> getProfiles(List<String> userIds) async {
    if (userIds.isEmpty) {
      return <Map<String, dynamic>>[];
    }
    final rows = await _client
        .from(SupabaseTables.profiles)
        .select(profileSelect)
        .inFilter('id', userIds);
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<Map<String, dynamic>?> getPendingInvite(String coupleId) {
    return _client
        .from(SupabaseTables.coupleInvites)
        .select(inviteSelect)
        .eq('couple_id', coupleId)
        .eq('status', 'pending')
        .maybeSingle();
  }

  @override
  Future<Object?> createCouple() {
    return _client.rpc('create_couple');
  }

  @override
  Future<Object?> createInvite({required String inviteDuration}) {
    return _client.rpc(
      'create_couple_invite',
      params: <String, dynamic>{'invite_duration': inviteDuration},
    );
  }

  @override
  Future<Object?> acceptInvite({required String token}) {
    return _client.rpc(
      'accept_couple_invite',
      params: <String, dynamic>{'invite_token': token},
    );
  }

  @override
  Future<void> revokeInvite({required String inviteId}) async {
    await _client.rpc(
      'revoke_couple_invite',
      params: <String, dynamic>{'invite_id': inviteId},
    );
  }
}
