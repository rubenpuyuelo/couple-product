import 'package:couple_product/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:couple_product/features/wishlist/presentation/mappers/wishlist_saved_locations_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('planSavedLocationsFromWishlist', () {
    test('returns an empty list for an empty planning state', () {
      expect(
        planSavedLocationsFromWishlist(WishlistPlanningState.empty),
        isEmpty,
      );
    });

    test('returns an empty list when there are no saved locations', () {
      const state = WishlistPlanningState(
        calendarEventIds: <String>{'event-id'},
        calendarWishlistSourceKeys: <String>{'wishlist_item-id'},
        savedLocations: <WishlistSavedLocation>[],
      );

      expect(planSavedLocationsFromWishlist(state), isEmpty);
    });

    test('maps valid saved locations', () {
      final locations = planSavedLocationsFromWishlist(
        _state(
          const <WishlistSavedLocation>[
            WishlistSavedLocation(
              label: 'Madrid',
              detail: 'Cena',
              latitude: 40.4168,
              longitude: -3.7038,
            ),
          ],
        ),
      );

      expect(locations.single.label, 'Madrid');
      expect(locations.single.detail, 'Cena');
      expect(locations.single.selection.latitude, 40.4168);
      expect(locations.single.selection.longitude, -3.7038);
    });

    test('deduplicates locations by visible name', () {
      final locations = planSavedLocationsFromWishlist(
        _state(
          const <WishlistSavedLocation>[
            WishlistSavedLocation(
              label: 'Madrid',
              detail: 'Cena',
              latitude: 40.4168,
              longitude: -3.7038,
            ),
            WishlistSavedLocation(
              label: 'madrid',
              detail: 'Plan',
              latitude: 40.5,
              longitude: -3.8,
            ),
          ],
        ),
      );

      expect(locations, hasLength(1));
      expect(locations.single.detail, 'Cena');
    });

    test('keeps coordinates on mapped locations', () {
      final locations = planSavedLocationsFromWishlist(
        _state(
          const <WishlistSavedLocation>[
            WishlistSavedLocation(
              label: 'Parque',
              latitude: 1.25,
              longitude: 2.5,
            ),
          ],
        ),
      );

      expect(locations.single.selection.latitude, 1.25);
      expect(locations.single.selection.longitude, 2.5);
    });

    test('sorts by current visible label order', () {
      final locations = planSavedLocationsFromWishlist(
        _state(
          const <WishlistSavedLocation>[
            WishlistSavedLocation(
              label: 'Zoo',
              latitude: 3,
              longitude: 3,
            ),
            WishlistSavedLocation(
              label: 'Alameda',
              latitude: 1,
              longitude: 1,
            ),
          ],
        ),
      );

      expect(locations.map((location) => location.label), <String>[
        'Alameda',
        'Zoo',
      ]);
    });

    test('trims the current visible name', () {
      final locations = planSavedLocationsFromWishlist(
        _state(
          const <WishlistSavedLocation>[
            WishlistSavedLocation(
              label: '  Madrid  ',
              latitude: 40.4168,
              longitude: -3.7038,
            ),
          ],
        ),
      );

      expect(locations.single.label, 'Madrid');
    });
  });
}

WishlistPlanningState _state(List<WishlistSavedLocation> locations) {
  return WishlistPlanningState(
    calendarEventIds: const <String>{},
    calendarWishlistSourceKeys: const <String>{},
    savedLocations: locations,
  );
}
