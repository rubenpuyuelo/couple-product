enum WishlistCategory {
  food('comidas'),
  movies('peliculas_series'),
  plans('planes');

  const WishlistCategory(this.persistedValue);

  final String persistedValue;

  static WishlistCategory fromPersistedValue(String? value) {
    for (final category in values) {
      if (category.persistedValue == value) {
        return category;
      }
    }
    return WishlistCategory.plans;
  }
}
