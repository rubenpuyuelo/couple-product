import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:couple_product/features/wishlist/presentation/mappers/wishlist_calendar_description.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('wishlistCalendarDescriptionFor', () {
    test('uses the visible category label', () {
      expect(
        wishlistCalendarDescriptionFor(
          item: _item(category: WishlistCategory.movies),
          draftNotes: '',
        ),
        'Wishlist: Peliculas/series',
      );
    });

    test('keeps original notes before draft notes', () {
      expect(
        wishlistCalendarDescriptionFor(
          item: _item(notes: 'Nota original'),
          draftNotes: 'Nota del calendario',
        ),
        'Wishlist: Planes\nNota original\nNota del calendario',
      );
    });

    test('does not duplicate unchanged draft notes', () {
      expect(
        wishlistCalendarDescriptionFor(
          item: _item(notes: 'Misma nota'),
          draftNotes: '  Misma nota  ',
        ),
        'Wishlist: Planes\nMisma nota',
      );
    });

    test('trims and ignores empty notes', () {
      expect(
        wishlistCalendarDescriptionFor(
          item: _item(notes: '   '),
          draftNotes: '  Ir pronto  ',
        ),
        'Wishlist: Planes\nIr pronto',
      );
    });
  });
}

WishlistItem _item({
  WishlistCategory category = WishlistCategory.plans,
  String? notes,
}) {
  return WishlistItem(
    id: 'item-id',
    userId: 'user-id',
    category: category,
    title: 'Plan',
    notes: notes,
    plannedEventId: null,
    plannedFor: null,
    createdAt: DateTime.utc(2026, 6, 1),
  );
}
