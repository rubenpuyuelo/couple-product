import 'package:couple_product/features/wishlist/data/datasources/wishlist_remote_data_source.dart';
import 'package:couple_product/features/wishlist/data/models/wishlist_item_dto.dart';
import 'package:couple_product/features/wishlist/data/repositories/supabase_wishlist_repository.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:couple_product/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SupabaseWishlistRepository', () {
    test('delegates operations to the remote data source', () async {
      final fake = _FakeWishlistRemoteDataSource();
      final repository = SupabaseWishlistRepository(fake);
      final item = _item();
      final schedule = WishlistSchedule(
        date: DateTime(2026, 7, 2),
        hour: 21,
        minute: 5,
        location: 'Madrid',
        notes: 'Notas',
        description: 'Wishlist: Planes',
      );

      await repository.createItem(
        category: WishlistCategory.food,
        title: 'Cena',
        notes: 'Notas',
      );
      await repository.deleteItem(item);
      await repository.scheduleItem(item: item, schedule: schedule);

      expect(fake.createdCategory, WishlistCategory.food);
      expect(fake.createdTitle, 'Cena');
      expect(fake.createdNotes, 'Notas');
      expect(fake.deletedItemId, item.id);
      expect(fake.scheduledItem, item);
      expect(fake.scheduledSchedule, schedule);
    });

    test('maps item and planning streams to domain objects', () async {
      final fake = _FakeWishlistRemoteDataSource();
      final repository = SupabaseWishlistRepository(fake);

      final items = await repository.observeItems().first;
      final planningState = await repository.observePlanningState().first;

      expect(items.single.id, 'item-id');
      expect(items.single.category, WishlistCategory.food);
      expect(planningState.calendarEventIds, contains('event-id'));
      expect(planningState.savedLocations.single.label, 'Madrid');
    });
  });
}

class _FakeWishlistRemoteDataSource implements WishlistRemoteDataSource {
  WishlistCategory? createdCategory;
  String? createdTitle;
  String? createdNotes;
  String? deletedItemId;
  WishlistItem? scheduledItem;
  WishlistSchedule? scheduledSchedule;

  @override
  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  }) async {
    createdCategory = category;
    createdTitle = title;
    createdNotes = notes;
  }

  @override
  Future<void> deleteItem(String itemId) async {
    deletedItemId = itemId;
  }

  @override
  Stream<WishlistCalendarSnapshotDto> observeCalendarSnapshot() {
    return Stream<WishlistCalendarSnapshotDto>.value(
      const WishlistCalendarSnapshotDto(
        eventIds: <String>{'event-id'},
        sourceKeys: <String>{'wishlist_item-id'},
        savedLocations: <WishlistSavedLocation>[
          WishlistSavedLocation(
            label: 'Madrid',
            latitude: 40.4168,
            longitude: -3.7038,
          ),
        ],
      ),
    );
  }

  @override
  Stream<List<WishlistItemDto>> observeItems() {
    return Stream<List<WishlistItemDto>>.value(
      <WishlistItemDto>[
        WishlistItemDto(
          id: 'item-id',
          userId: 'user-id',
          category: WishlistCategory.food,
          title: 'Cena',
          notes: null,
          plannedEventId: null,
          plannedFor: null,
          createdAt: DateTime.utc(2026, 6, 1),
        ),
      ],
    );
  }

  @override
  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  }) async {
    scheduledItem = item;
    scheduledSchedule = schedule;
  }
}

WishlistItem _item() {
  return WishlistItem(
    id: 'item-id',
    userId: 'user-id',
    category: WishlistCategory.food,
    title: 'Cena',
    notes: null,
    plannedEventId: null,
    plannedFor: null,
    createdAt: DateTime.utc(2026, 6, 1),
  );
}
