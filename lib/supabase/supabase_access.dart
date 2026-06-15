import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';

class SupabaseAccess {
  const SupabaseAccess._();

  static SupabaseClient? get clientOrNull {
    if (!AppEnv.hasSupabaseConfig) {
      return null;
    }

    return Supabase.instance.client;
  }

  static Future<User> ensureUser(SupabaseClient client) async {
    return requireAuthenticatedUser(client);
  }

  static Future<User> requireAuthenticatedUser(SupabaseClient client) async {
    final currentUser = client.auth.currentUser;
    if (currentUser == null) {
      throw StateError('Authentication required.');
    }

    if (currentUser.isAnonymous) {
      await client.auth.signOut();
      throw StateError('Anonymous sessions are not allowed.');
    }

    return currentUser;
  }
}
