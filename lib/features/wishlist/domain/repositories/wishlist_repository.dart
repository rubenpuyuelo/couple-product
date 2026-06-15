import '../entities/wishlist_category.dart';
import '../entities/wishlist_item.dart';

abstract class WishlistRepository {
  Stream<List<WishlistItem>> observeItems();

  Stream<WishlistPlanningState> observePlanningState();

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
    required this.hour,
    required this.minute,
    required this.location,
    required this.notes,
    required this.description,
    this.latitude,
    this.longitude,
  });

  final DateTime date;
  final int hour;
  final int minute;
  final String location;
  final String notes;
  final String description;
  final double? latitude;
  final double? longitude;

  String get dateKey {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String get timeKey {
    final paddedHour = hour.toString().padLeft(2, '0');
    final paddedMinute = minute.toString().padLeft(2, '0');
    return '$paddedHour:$paddedMinute';
  }
}

class WishlistPlanningState {
  const WishlistPlanningState({
    required this.calendarEventIds,
    required this.calendarWishlistSourceKeys,
    required this.savedLocations,
  });

  static const empty = WishlistPlanningState(
    calendarEventIds: <String>{},
    calendarWishlistSourceKeys: <String>{},
    savedLocations: <WishlistSavedLocation>[],
  );

  final Set<String> calendarEventIds;
  final Set<String> calendarWishlistSourceKeys;
  final List<WishlistSavedLocation> savedLocations;

  bool isPlanned(WishlistItem item) {
    final plannedEventId = item.plannedEventId;
    return (plannedEventId != null &&
            calendarEventIds.contains(plannedEventId)) ||
        calendarWishlistSourceKeys.contains(wishlistSourceKeyFor(item.id));
  }
}

class WishlistSavedLocation {
  const WishlistSavedLocation({
    required this.label,
    required this.latitude,
    required this.longitude,
    this.detail,
  });

  final String label;
  final String? detail;
  final double latitude;
  final double longitude;
}

String wishlistSourceKeyFor(String itemId) {
  return 'wishlist_$itemId';
}
