import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../datasources/wishlist_remote_data_source.dart';

class SupabaseWishlistRepository implements WishlistRepository {
  const SupabaseWishlistRepository(this._remoteDataSource);

  final WishlistRemoteDataSource _remoteDataSource;

  @override
  Stream<List<WishlistItem>> observeItems() {
    return _remoteDataSource.observeItems().map((items) {
      return items.map((item) => item.toEntity()).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  @override
  Stream<WishlistPlanningState> observePlanningState() {
    return _remoteDataSource
        .observeCalendarSnapshot()
        .map((snapshot) => snapshot.toDomain());
  }

  @override
  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  }) {
    return _remoteDataSource.createItem(
      category: category,
      title: title,
      notes: notes,
    );
  }

  @override
  Future<void> deleteItem(WishlistItem item) {
    return _remoteDataSource.deleteItem(item.id);
  }

  @override
  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  }) {
    return _remoteDataSource.scheduleItem(item: item, schedule: schedule);
  }
}
