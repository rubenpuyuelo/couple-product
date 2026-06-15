import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/wishlist_repository_factory.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import 'wishlist_state.dart';

typedef WishlistRepositoryFactory = Future<WishlistRepository?> Function();

final wishlistRepositoryFactoryProvider =
    Provider<WishlistRepositoryFactory>((ref) {
  return createWishlistRepository;
});

final wishlistControllerProvider =
    NotifierProvider<WishlistController, WishlistState>(
  WishlistController.new,
);

class WishlistController extends Notifier<WishlistState> {
  WishlistRepository? _repository;
  StreamSubscription<List<WishlistItem>>? _itemsSubscription;
  StreamSubscription<WishlistPlanningState>? _planningSubscription;
  bool _disposed = false;

  @override
  WishlistState build() {
    ref.onDispose(_disposeSubscriptions);
    Future<void>(_initialize);
    return WishlistState.initial();
  }

  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  }) {
    return _runSavingOperation(
      (repository) => repository.createItem(
        category: category,
        title: title,
        notes: notes,
      ),
    );
  }

  Future<void> deleteItem(WishlistItem item) {
    return _runSavingOperation((repository) => repository.deleteItem(item));
  }

  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  }) {
    return _runSavingOperation(
      (repository) => repository.scheduleItem(item: item, schedule: schedule),
    );
  }

  Future<void> _initialize() async {
    try {
      final repository = await ref.read(wishlistRepositoryFactoryProvider)();
      if (_disposed) {
        return;
      }

      if (repository == null) {
        state = state.copyWith(
          isInitialLoading: false,
          isRepositoryAvailable: false,
          isItemsLoading: false,
        );
        return;
      }

      _repository = repository;
      state = state.copyWith(
        isInitialLoading: false,
        isRepositoryAvailable: true,
        isItemsLoading: true,
        loadError: null,
        streamError: null,
      );
      _subscribeToItems(repository);
      _subscribeToPlanning(repository);
    } catch (error) {
      if (_disposed) {
        return;
      }
      state = state.copyWith(
        isInitialLoading: false,
        isRepositoryAvailable: false,
        isItemsLoading: false,
        loadError: error,
      );
    }
  }

  void _subscribeToItems(WishlistRepository repository) {
    _itemsSubscription?.cancel();
    _itemsSubscription = repository.observeItems().listen(
      (items) {
        state = state.copyWith(
          isItemsLoading: false,
          items: items,
          streamError: null,
        );
      },
      onError: (Object error) {
        state = state.copyWith(
          isItemsLoading: false,
          streamError: error,
        );
      },
    );
  }

  void _subscribeToPlanning(WishlistRepository repository) {
    _planningSubscription?.cancel();
    _planningSubscription = repository.observePlanningState().listen(
      (planningState) {
        state = state.copyWith(
          planningState: planningState,
          streamError: null,
        );
      },
      onError: (Object error) {
        state = state.copyWith(streamError: error);
      },
    );
  }

  Future<void> _runSavingOperation(
    Future<void> Function(WishlistRepository repository) operation,
  ) async {
    final repository = _repository;
    if (repository == null || state.isSaving) {
      return;
    }

    state = state.copyWith(isSaving: true);
    try {
      await operation(repository);
    } finally {
      if (!_disposed) {
        state = state.copyWith(isSaving: false);
      }
    }
  }

  void _disposeSubscriptions() {
    _disposed = true;
    _itemsSubscription?.cancel();
    _planningSubscription?.cancel();
  }
}
