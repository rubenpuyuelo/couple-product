import 'package:flutter_test/flutter_test.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';

void main() {
  group('WishlistCategory', () {
    test('maps persisted values to domain categories', () {
      expect(
        WishlistCategory.fromPersistedValue('comidas'),
        WishlistCategory.food,
      );
      expect(
        WishlistCategory.fromPersistedValue('peliculas_series'),
        WishlistCategory.movies,
      );
      expect(
        WishlistCategory.fromPersistedValue('planes'),
        WishlistCategory.plans,
      );
    });

    test('keeps Supabase persisted values stable', () {
      expect(WishlistCategory.food.persistedValue, 'comidas');
      expect(WishlistCategory.movies.persistedValue, 'peliculas_series');
      expect(WishlistCategory.plans.persistedValue, 'planes');
    });

    test('falls back safely for unknown persisted values', () {
      expect(
        WishlistCategory.fromPersistedValue('otra_categoria'),
        WishlistCategory.plans,
      );
      expect(WishlistCategory.fromPersistedValue(null), WishlistCategory.plans);
    });
  });
}
