import '../../../supabase/supabase_access.dart';
import '../domain/repositories/pairing_repository.dart';
import 'datasources/supabase_pairing_remote_data_source.dart';
import 'repositories/supabase_pairing_repository.dart';

PairingRepository? createPairingRepository() {
  final client = SupabaseAccess.clientOrNull;
  if (client == null) {
    return null;
  }

  return SupabasePairingRepository(SupabasePairingRemoteDataSource(client));
}
