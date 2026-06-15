import '../../../supabase/supabase_access.dart';
import '../domain/repositories/auth_repository.dart';
import 'datasources/supabase_auth_remote_data_source.dart';
import 'repositories/supabase_auth_repository.dart';

AuthRepository? createAuthRepository() {
  final client = SupabaseAccess.clientOrNull;
  if (client == null) {
    return null;
  }

  return SupabaseAuthRepository(SupabaseAuthRemoteDataSource(client));
}
