import 'dart:async';

import 'package:couple_product/features/wishlist/domain/entities/wishlist_category.dart';
import 'package:couple_product/features/wishlist/domain/entities/wishlist_item.dart';
import 'package:couple_product/features/wishlist/domain/repositories/wishlist_repository.dart';
import 'package:couple_product/features/wishlist/presentation/controllers/wishlist_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WishlistController', () {
    test('initial state is loading while repository factory is pending', () {
      final completer = Completer<WishlistRepository?>();
      final container = _containerWithFactory(() => completer.future);

      final state = container.read(wishlistControllerProvider);

      expect(state.isInitialLoading, isTrue);
      expect(state.isRepositoryAvailable, isFalse);
      expect(state.isItemsLoading, isTrue);
    });

    test('null repository produces degraded state', () async {
      final container = _containerWithFactory(() async => null);

      await _settle();
      final state = container.read(wishlistControllerProvider);

      expect(state.isInitialLoading, isFalse);
      expect(state.isRepositoryAvailable, isFalse);
      expect(state.isItemsLoading, isFalse);
    });

    test('item emissions update state', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);

      await _settle();
      repository.emitItems(<WishlistItem>[_item(id: 'first')]);
      await _pump();

      final state = container.read(wishlistControllerProvider);
      expect(state.isRepositoryAvailable, isTrue);
      expect(state.isItemsLoading, isFalse);
      expect(state.items.single.id, 'first');
    });

    test('planning emissions update state', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final planningState = WishlistPlanningState(
        calendarEventIds: const <String>{'event-id'},
        calendarWishlistSourceKeys: const <String>{'wishlist_item-id'},
        savedLocations: const <WishlistSavedLocation>[
          WishlistSavedLocation(
            label: 'Madrid',
            latitude: 40.4168,
            longitude: -3.7038,
          ),
        ],
      );

      await _settle();
      repository.emitPlanning(planningState);
      await _pump();

      final state = container.read(wishlistControllerProvider);
      expect(state.planningState.calendarEventIds, contains('event-id'));
      expect(state.planningState.savedLocations.single.label, 'Madrid');
    });

    test('create delegates to repository', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      await _settle();

      await container.read(wishlistControllerProvider.notifier).createItem(
            category: WishlistCategory.movies,
            title: 'Serie',
            notes: 'Notas',
          );

      expect(repository.createdCategory, WishlistCategory.movies);
      expect(repository.createdTitle, 'Serie');
      expect(repository.createdNotes, 'Notas');
    });

    test('delete delegates to repository', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final item = _item(id: 'delete-id');
      await _settle();

      await container
          .read(wishlistControllerProvider.notifier)
          .deleteItem(item);

      expect(repository.deletedItem, item);
    });

    test('schedule delegates every value to repository', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final item = _item(id: 'schedule-id');
      final schedule = WishlistSchedule(
        date: DateTime(2026, 7, 2),
        hour: 21,
        minute: 5,
        location: 'Madrid',
        notes: 'Notas',
        description: 'Wishlist: Planes',
        latitude: 40.4168,
        longitude: -3.7038,
      );
      await _settle();

      await container
          .read(wishlistControllerProvider.notifier)
          .scheduleItem(item: item, schedule: schedule);

      expect(repository.scheduledItem, item);
      expect(repository.scheduledSchedule?.date, schedule.date);
      expect(repository.scheduledSchedule?.hour, 21);
      expect(repository.scheduledSchedule?.minute, 5);
      expect(repository.scheduledSchedule?.location, 'Madrid');
      expect(repository.scheduledSchedule?.notes, 'Notas');
      expect(repository.scheduledSchedule?.description, 'Wishlist: Planes');
      expect(repository.scheduledSchedule?.latitude, 40.4168);
      expect(repository.scheduledSchedule?.longitude, -3.7038);
    });

    test('isSaving toggles during an operation and returns to false', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final operation = Completer<void>();
      repository.createCompleter = operation;
      await _settle();

      final future =
          container.read(wishlistControllerProvider.notifier).createItem(
                category: WishlistCategory.food,
                title: 'Cena',
              );
      await _pump();

      expect(container.read(wishlistControllerProvider).isSaving, isTrue);

      operation.complete();
      await future;

      expect(container.read(wishlistControllerProvider).isSaving, isFalse);
    });

    test('write error restores isSaving and is rethrown', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final error = StateError('boom');
      repository.createError = error;
      await _settle();

      await expectLater(
        container.read(wishlistControllerProvider.notifier).createItem(
              category: WishlistCategory.food,
              title: 'Cena',
            ),
        throwsA(error),
      );

      expect(container.read(wishlistControllerProvider).isSaving, isFalse);
    });

    test('disposing controller cancels subscriptions', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      await _settle();

      container.dispose();

      expect(repository.itemsCanceled, isTrue);
      expect(repository.planningCanceled, isTrue);
    });

    test('streams can emit in different order without losing state', () async {
      final repository = _FakeWishlistRepository();
      final container = _containerWithRepository(repository);
      final planningState = WishlistPlanningState(
        calendarEventIds: const <String>{'event-id'},
        calendarWishlistSourceKeys: const <String>{'wishlist_later'},
        savedLocations: const <WishlistSavedLocation>[],
      );
      await _settle();

      repository.emitPlanning(planningState);
      await _pump();
      repository.emitItems(<WishlistItem>[_item(id: 'later')]);
      await _pump();

      final state = container.read(wishlistControllerProvider);
      expect(state.items.single.id, 'later');
      expect(
        state.planningState.calendarWishlistSourceKeys,
        contains('wishlist_later'),
      );
      expect(state.planningState.isPlanned(state.items.single), isTrue);
    });
  });
}

ProviderContainer _containerWithRepository(_FakeWishlistRepository repository) {
  return _containerWithFactory(() async => repository);
}

ProviderContainer _containerWithFactory(WishlistRepositoryFactory factory) {
  final container = ProviderContainer(
    overrides: [
      wishlistRepositoryFactoryProvider.overrideWithValue(factory),
    ],
  );
  addTearDown(container.dispose);
  container.read(wishlistControllerProvider);
  return container;
}

Future<void> _settle() async {
  await _pump();
  await _pump();
}

Future<void> _pump() {
  return Future<void>.delayed(Duration.zero);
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

class _FakeWishlistRepository implements WishlistRepository {
  final StreamController<List<WishlistItem>> _itemsController;
  final StreamController<WishlistPlanningState> _planningController;

  _FakeWishlistRepository()
      : _itemsController = StreamController<List<WishlistItem>>(),
        _planningController = StreamController<WishlistPlanningState>() {
    _itemsController.onCancel = () => itemsCanceled = true;
    _planningController.onCancel = () => planningCanceled = true;
  }

  WishlistCategory? createdCategory;
  String? createdTitle;
  String? createdNotes;
  WishlistItem? deletedItem;
  WishlistItem? scheduledItem;
  WishlistSchedule? scheduledSchedule;
  Completer<void>? createCompleter;
  Object? createError;
  bool itemsCanceled = false;
  bool planningCanceled = false;

  void emitItems(List<WishlistItem> items) {
    _itemsController.add(items);
  }

  void emitPlanning(WishlistPlanningState planningState) {
    _planningController.add(planningState);
  }

  @override
  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  }) async {
    createdCategory = category;
    createdTitle = title;
    createdNotes = notes;
    final error = createError;
    if (error != null) {
      throw error;
    }
    await createCompleter?.future;
  }

  @override
  Future<void> deleteItem(WishlistItem item) async {
    deletedItem = item;
  }

  @override
  Stream<List<WishlistItem>> observeItems() {
    return _itemsController.stream;
  }

  @override
  Stream<WishlistPlanningState> observePlanningState() {
    return _planningController.stream;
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
