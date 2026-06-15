import 'wishlist_category.dart';

class WishlistItem {
  const WishlistItem({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    required this.notes,
    required this.plannedEventId,
    required this.plannedFor,
    required this.createdAt,
  });

  static const _unset = Object();

  final String id;
  final String userId;
  final WishlistCategory category;
  final String title;
  final String? notes;
  final String? plannedEventId;
  final DateTime? plannedFor;
  final DateTime createdAt;

  WishlistItem copyWith({
    String? id,
    String? userId,
    WishlistCategory? category,
    String? title,
    Object? notes = _unset,
    Object? plannedEventId = _unset,
    Object? plannedFor = _unset,
    DateTime? createdAt,
  }) {
    return WishlistItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      category: category ?? this.category,
      title: title ?? this.title,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      plannedEventId: identical(plannedEventId, _unset)
          ? this.plannedEventId
          : plannedEventId as String?,
      plannedFor: identical(plannedFor, _unset)
          ? this.plannedFor
          : plannedFor as DateTime?,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is WishlistItem &&
            other.id == id &&
            other.userId == userId &&
            other.category == category &&
            other.title == title &&
            other.notes == notes &&
            other.plannedEventId == plannedEventId &&
            other.plannedFor == plannedFor &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      userId,
      category,
      title,
      notes,
      plannedEventId,
      plannedFor,
      createdAt,
    );
  }
}
