import 'package:couple_product/features/wishlist/data/models/wishlist_item_dto.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WishlistItemDto', () {
    test('parses a Supabase row to a WishlistItem', () {
      final dto = WishlistItemDto.fromSupabaseRow(
        <String, dynamic>{
          'id': 'item-id',
          'user_id': 'user-id',
          'category': 'comidas',
          'title': 'Cena',
          'notes': '  Notas  ',
          'planned_event_id': ' event-id ',
          'planned_for': '2026-07-02',
          'created_at': '2026-06-01T10:30:00.000Z',
        },
      );

      final item = dto.toEntity();

      expect(item.id, 'item-id');
      expect(item.userId, 'user-id');
      expect(item.category, WishlistCategory.food);
      expect(item.title, 'Cena');
      expect(item.notes, 'Notas');
      expect(item.plannedEventId, 'event-id');
      expect(item.plannedFor, DateTime.parse('2026-07-02'));
      expect(item.createdAt, DateTime.parse('2026-06-01T10:30:00.000Z'));
    });

    test('falls back safely for unknown category', () {
      final dto = WishlistItemDto.fromSupabaseRow(
        <String, dynamic>{
          'category': 'otra',
        },
      );

      expect(dto.category, WishlistCategory.plans);
    });

    test('normalizes missing optional fields', () {
      final dto = WishlistItemDto.fromSupabaseRow(<String, dynamic>{});

      expect(dto.id, '');
      expect(dto.userId, '');
      expect(dto.title, 'Wishlist');
      expect(dto.notes, isNull);
      expect(dto.plannedEventId, isNull);
      expect(dto.plannedFor, isNull);
      expect(dto.createdAt, DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('creates insert payload with persisted category and trimmed notes',
        () {
      final payload = WishlistItemDto.createPayload(
        userId: 'user-id',
        category: WishlistCategory.movies,
        title: 'Serie',
        notes: '  verla pronto  ',
      );

      expect(payload, <String, dynamic>{
        'user_id': 'user-id',
        'category': 'peliculas_series',
        'title': 'Serie',
        'notes': 'verla pronto',
      });
    });

    test('converts DTO to entity without losing values', () {
      final createdAt = DateTime.utc(2026, 6, 1);
      final plannedFor = DateTime.utc(2026, 7, 2);
      final dto = WishlistItemDto(
        id: 'item-id',
        userId: 'user-id',
        category: WishlistCategory.plans,
        title: 'Plan',
        notes: null,
        plannedEventId: 'event-id',
        plannedFor: null,
        createdAt: createdAt,
      );

      final entity = dto.copyForTest(plannedFor: plannedFor).toEntity();

      expect(entity.id, dto.id);
      expect(entity.userId, dto.userId);
      expect(entity.category, dto.category);
      expect(entity.title, dto.title);
      expect(entity.notes, dto.notes);
      expect(entity.plannedEventId, dto.plannedEventId);
      expect(entity.plannedFor, plannedFor);
      expect(entity.createdAt, createdAt);
    });
  });
}

extension on WishlistItemDto {
  WishlistItemDto copyForTest({DateTime? plannedFor}) {
    return WishlistItemDto(
      id: id,
      userId: userId,
      category: category,
      title: title,
      notes: notes,
      plannedEventId: plannedEventId,
      plannedFor: plannedFor ?? this.plannedFor,
      createdAt: createdAt,
    );
  }
}
