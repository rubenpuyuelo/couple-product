import '../../domain/entities/wishlist_category.dart';

class WishlistItemFormResult {
  const WishlistItemFormResult({
    required this.category,
    required this.title,
    required this.notes,
  });

  final WishlistCategory category;
  final String title;
  final String notes;
}
