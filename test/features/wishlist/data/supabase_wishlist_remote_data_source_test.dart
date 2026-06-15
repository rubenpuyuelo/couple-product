import 'package:couple_product/features/wishlist/data/datasources/supabase_wishlist_remote_data_source.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:couple_product/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Supabase wishlist data helpers', () {
    test('maps calendar rows to planning state and saved locations', () {
      final snapshot = calendarSnapshotFromSupabaseRowsForTest(
        <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'event-id',
            'source_key': 'wishlist_item-id',
            'title': 'Cena',
            'location': '  Madrid  ',
            'latitude': '40.4168',
            'longitude': -3.7038,
          },
        ],
      ).toDomain();

      expect(snapshot.calendarEventIds, contains('event-id'));
      expect(snapshot.calendarWishlistSourceKeys, contains('wishlist_item-id'));
      expect(snapshot.isPlanned(_item(id: 'item-id')), isTrue);
      expect(snapshot.savedLocations.single.label, 'Madrid');
      expect(snapshot.savedLocations.single.detail, 'Cena');
      expect(snapshot.savedLocations.single.latitude, 40.4168);
      expect(snapshot.savedLocations.single.longitude, -3.7038);
    });

    test('legacy fallback removes missing columns and preserves date/time data',
        () {
      final payload = <String, dynamic>{
        'user_id': 'user-id',
        'title': 'Cena',
        'notes': 'Wishlist: Comidas',
        'event_time': '21:05',
        'location': 'Madrid',
        'latitude': 40.4168,
        'longitude': -3.7038,
        'event_date': '2026-07-02',
        'end_date': '2026-07-02',
        'source_key': 'wishlist_item-id',
      };

      final fallback = calendarFallbackPayload(
        payload: payload,
        error: Exception('column event_time and location do not exist'),
        timeLabel: '21:05',
        location: 'Madrid',
        description: 'Wishlist: Comidas',
      );

      expect(fallback, isNotNull);
      expect(fallback, isNot(contains('event_time')));
      expect(fallback, isNot(contains('location')));
      expect(fallback!['event_date'], '2026-07-02');
      expect(fallback['end_date'], '2026-07-02');
      expect(fallback['source_key'], 'wishlist_item-id');
      expect(
        fallback['notes'],
        'Hora: 21:05\nLugar: Madrid\nNotas: Wishlist: Comidas',
      );
    });

    test('does not swallow unrelated calendar errors', () {
      final fallback = calendarFallbackPayload(
        payload: const <String, dynamic>{},
        error: Exception('permission denied'),
        timeLabel: '21:05',
        location: 'Madrid',
        description: 'Wishlist: Comidas',
      );

      expect(fallback, isNull);
    });

    test('WishlistSchedule preserves date, hour and location values', () {
      final schedule = WishlistSchedule(
        date: DateTime(2026, 7, 2),
        hour: 9,
        minute: 5,
        location: ' Madrid ',
        notes: 'Notas',
        description: 'Wishlist: Planes',
        latitude: 40.4168,
        longitude: -3.7038,
      );

      expect(schedule.dateKey, '2026-07-02');
      expect(schedule.timeKey, '09:05');
      expect(schedule.location, ' Madrid ');
      expect(schedule.notes, 'Notas');
      expect(schedule.description, 'Wishlist: Planes');
      expect(schedule.latitude, 40.4168);
      expect(schedule.longitude, -3.7038);
    });
  });
}

WishlistItem _item({required String id}) {
  return WishlistItem(
    id: id,
    userId: 'user-id',
    category: WishlistCategory.plans,
    title: 'Plan',
    notes: null,
    plannedEventId: null,
    plannedFor: null,
    createdAt: DateTime.utc(2026, 6, 1),
  );
}
