import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';

class WishlistState {
  const WishlistState({
    required this.isInitialLoading,
    required this.isRepositoryAvailable,
    required this.isItemsLoading,
    required this.items,
    required this.planningState,
    required this.isSaving,
    required this.loadError,
    required this.streamError,
  });

  static const _unset = Object();

  factory WishlistState.initial() {
    return const WishlistState(
      isInitialLoading: true,
      isRepositoryAvailable: false,
      isItemsLoading: true,
      items: <WishlistItem>[],
      planningState: WishlistPlanningState.empty,
      isSaving: false,
      loadError: null,
      streamError: null,
    );
  }

  final bool isInitialLoading;
  final bool isRepositoryAvailable;
  final bool isItemsLoading;
  final List<WishlistItem> items;
  final WishlistPlanningState planningState;
  final bool isSaving;
  final Object? loadError;
  final Object? streamError;

  WishlistState copyWith({
    bool? isInitialLoading,
    bool? isRepositoryAvailable,
    bool? isItemsLoading,
    List<WishlistItem>? items,
    WishlistPlanningState? planningState,
    bool? isSaving,
    Object? loadError = _unset,
    Object? streamError = _unset,
  }) {
    return WishlistState(
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isRepositoryAvailable:
          isRepositoryAvailable ?? this.isRepositoryAvailable,
      isItemsLoading: isItemsLoading ?? this.isItemsLoading,
      items: items ?? this.items,
      planningState: planningState ?? this.planningState,
      isSaving: isSaving ?? this.isSaving,
      loadError: identical(loadError, _unset) ? this.loadError : loadError,
      streamError:
          identical(streamError, _unset) ? this.streamError : streamError,
    );
  }
}
