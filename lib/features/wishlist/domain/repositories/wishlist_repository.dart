import '../entities/wishlist_category.dart';
import '../entities/wishlist_item.dart';

abstract class WishlistRepository {
  Stream<List<WishlistItem>> observeItems();

  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  });

  Future<void> deleteItem(WishlistItem item);

  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  });
}

class WishlistSchedule {
  const WishlistSchedule({
    required this.date,
    required this.eventTime,
    required this.location,
    required this.notes,
    this.latitude,
    this.longitude,
  });

  final DateTime date;
  final String eventTime;
  final String location;
  final String notes;
  final double? latitude;
  final double? longitude;
}
