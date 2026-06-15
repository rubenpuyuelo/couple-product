import '../../../supabase/supabase_access.dart';
import '../domain/repositories/wishlist_repository.dart';
import 'datasources/supabase_wishlist_remote_data_source.dart';
import 'repositories/supabase_wishlist_repository.dart';

Future<WishlistRepository?> createWishlistRepository() async {
  final client = SupabaseAccess.clientOrNull;
  if (client == null) {
    return null;
  }

  final user = await SupabaseAccess.ensureUser(client);
  return SupabaseWishlistRepository(
    SupabaseWishlistRemoteDataSource(
      client: client,
      userId: user.id,
    ),
  );
}
