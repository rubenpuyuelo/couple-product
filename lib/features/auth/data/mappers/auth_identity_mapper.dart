import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/auth_identity.dart';

AuthIdentity? authIdentityFromSupabaseUser(User? user) {
  if (user == null) {
    return null;
  }

  return AuthIdentity(
    id: user.id,
    email: user.email,
    isEmailConfirmed: user.emailConfirmedAt != null,
    isAnonymous: user.isAnonymous,
  );
}
