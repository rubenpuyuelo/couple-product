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
    final currentUser = client.auth.currentUser;
    if (currentUser != null) {
      return currentUser;
    }

    try {
      final response = await client.auth.signInAnonymously();
      final user = response.user ?? client.auth.currentUser;
      if (user != null) {
        return user;
      }
    } on AuthException catch (error) {
      throw StateError(
        'No se pudo iniciar sesion anonima en Supabase: ${error.message}',
      );
    }

    throw StateError(
      'No se pudo iniciar sesion anonima. Activa Anonymous Sign-Ins en Supabase.',
    );
  }
}
