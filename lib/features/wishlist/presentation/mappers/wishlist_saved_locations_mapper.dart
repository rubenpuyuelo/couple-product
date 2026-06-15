import '../../domain/repositories/wishlist_repository.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';

List<PlanSavedLocation> planSavedLocationsFromWishlist(
  WishlistPlanningState planningState,
) {
  final byKey = <String, PlanSavedLocation>{};
  for (final location in planningState.savedLocations) {
    final label = location.label.trim();
    if (label.isEmpty) {
      continue;
    }

    final normalizedLabel = label.toLowerCase();
    final coordinateKey =
        '${location.latitude.toStringAsFixed(5)},${location.longitude.toStringAsFixed(5)}';
    final key = normalizedLabel.isEmpty ? coordinateKey : normalizedLabel;
    byKey.putIfAbsent(
      key,
      () => PlanSavedLocation(
        label: label,
        detail: location.detail,
        selection: PlanMapSelection(
          latitude: location.latitude,
          longitude: location.longitude,
        ),
      ),
    );
  }

  final locations = byKey.values.toList()
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return locations;
}
