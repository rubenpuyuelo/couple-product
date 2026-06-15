import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../models/wishlist_item_dto.dart';

abstract class WishlistRemoteDataSource {
  Stream<List<WishlistItemDto>> observeItems();

  Stream<WishlistCalendarSnapshotDto> observeCalendarSnapshot();

  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  });

  Future<void> deleteItem(String itemId);

  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  });
}

class WishlistCalendarSnapshotDto {
  const WishlistCalendarSnapshotDto({
    required this.eventIds,
    required this.sourceKeys,
    required this.savedLocations,
  });

  final Set<String> eventIds;
  final Set<String> sourceKeys;
  final List<WishlistSavedLocation> savedLocations;

  WishlistPlanningState toDomain() {
    return WishlistPlanningState(
      calendarEventIds: eventIds,
      calendarWishlistSourceKeys: sourceKeys,
      savedLocations: savedLocations,
    );
  }
}
