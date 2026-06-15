import 'package:flutter_test/flutter_test.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';

void main() {
  group('WishlistItem', () {
    test('uses value equality', () {
      final createdAt = DateTime.utc(2026, 1, 2);
      final plannedFor = DateTime.utc(2026, 2, 3);

      final item = WishlistItem(
        id: 'item-id',
        userId: 'user-id',
        category: WishlistCategory.food,
        title: 'Cena',
        notes: 'Notas',
        plannedEventId: 'event-id',
        plannedFor: plannedFor,
        createdAt: createdAt,
      );

      expect(
        item,
        WishlistItem(
          id: 'item-id',
          userId: 'user-id',
          category: WishlistCategory.food,
          title: 'Cena',
          notes: 'Notas',
          plannedEventId: 'event-id',
          plannedFor: plannedFor,
          createdAt: createdAt,
        ),
      );
    });

    test('copyWith updates selected fields', () {
      final item = WishlistItem(
        id: 'item-id',
        userId: 'user-id',
        category: WishlistCategory.food,
        title: 'Cena',
        notes: 'Notas',
        plannedEventId: 'event-id',
        plannedFor: DateTime.utc(2026, 2, 3),
        createdAt: DateTime.utc(2026, 1, 2),
      );

      final updated = item.copyWith(
        title: 'Pelicula',
        category: WishlistCategory.movies,
        notes: null,
      );

      expect(updated.title, 'Pelicula');
      expect(updated.category, WishlistCategory.movies);
      expect(updated.notes, isNull);
      expect(updated.plannedEventId, 'event-id');
    });
  });
}
