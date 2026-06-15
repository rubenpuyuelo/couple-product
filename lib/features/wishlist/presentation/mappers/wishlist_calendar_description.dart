import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';

String wishlistCalendarDescriptionFor({
  required WishlistItem item,
  required String draftNotes,
}) {
  final lines = <String>['Wishlist: ${_categoryTitle(item.category)}'];
  final originalNotes = item.notes?.trim();
  if (originalNotes != null && originalNotes.isNotEmpty) {
    lines.add(originalNotes);
  }
  final trimmedDraftNotes = draftNotes.trim();
  if (trimmedDraftNotes.isNotEmpty && trimmedDraftNotes != originalNotes) {
    lines.add(trimmedDraftNotes);
  }
  return lines.join('\n');
}

String _categoryTitle(WishlistCategory category) {
  return switch (category) {
    WishlistCategory.food => 'Comidas',
    WishlistCategory.movies => 'Peliculas/series',
    WishlistCategory.plans => 'Planes',
  };
}
