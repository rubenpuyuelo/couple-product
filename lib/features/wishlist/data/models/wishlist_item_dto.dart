import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';

class WishlistItemDto {
  const WishlistItemDto({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    required this.notes,
    required this.plannedEventId,
    required this.plannedFor,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final WishlistCategory category;
  final String title;
  final String? notes;
  final String? plannedEventId;
  final DateTime? plannedFor;
  final DateTime createdAt;

  factory WishlistItemDto.fromSupabaseRow(Map<String, dynamic> row) {
    final createdAtRaw = row['created_at'] as String?;
    final createdAt = DateTime.tryParse(createdAtRaw ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return WishlistItemDto(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      category: WishlistCategory.fromPersistedValue(row['category'] as String?),
      title: row['title'] as String? ?? 'Wishlist',
      notes: trimmedOrNull(row['notes'] as String?),
      plannedEventId: trimmedOrNull(row['planned_event_id'] as String?),
      plannedFor: parseSupabaseDate(row['planned_for']),
      createdAt: createdAt,
    );
  }

  static Map<String, dynamic> createPayload({
    required String userId,
    required WishlistCategory category,
    required String title,
    String? notes,
  }) {
    return <String, dynamic>{
      'user_id': userId,
      'category': category.persistedValue,
      'title': title,
      'notes': trimmedOrNull(notes),
    };
  }

  WishlistItem toEntity() {
    return WishlistItem(
      id: id,
      userId: userId,
      category: category,
      title: title,
      notes: notes,
      plannedEventId: plannedEventId,
      plannedFor: plannedFor,
      createdAt: createdAt,
    );
  }
}

DateTime? parseSupabaseDate(Object? value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

String? trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}
