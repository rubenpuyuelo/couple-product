import 'package:flutter/material.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../domain/entities/wishlist_category.dart';

class WishlistPalette {
  const WishlistPalette._();

  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const border = Color(0xFFE5D4B8);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const ink = Color(0xFF2E211B);
  static const muted = Color(0xFF8A7B70);
  static const rose = Color(0xFFC86D50);
  static const mint = Color(0xFF5E8576);
  static const blue = Color(0xFF4E6F89);
}

extension WishlistCategoryPresentation on WishlistCategory {
  Color get accent {
    return switch (this) {
      WishlistCategory.food => WishlistPalette.rose,
      WishlistCategory.movies => WishlistPalette.blue,
      WishlistCategory.plans => WishlistPalette.mint,
    };
  }

  String get addLabel {
    return switch (this) {
      WishlistCategory.food => 'Nueva comida',
      WishlistCategory.movies => 'Nueva peli/serie',
      WishlistCategory.plans => 'Nuevo plan',
    };
  }

  String get assetIcon {
    return switch (this) {
      WishlistCategory.food => AppIconAssets.comidas,
      WishlistCategory.movies => AppIconAssets.pelis,
      WishlistCategory.plans => AppIconAssets.planes,
    };
  }

  String get emptyLabel {
    return switch (this) {
      WishlistCategory.food => 'Aun no hay comidas guardadas.',
      WishlistCategory.movies => 'Aun no hay pelis o series guardadas.',
      WishlistCategory.plans => 'Aun no hay planes guardados.',
    };
  }

  IconData get icon {
    return switch (this) {
      WishlistCategory.food => Icons.restaurant_menu_rounded,
      WishlistCategory.movies => Icons.movie_creation_rounded,
      WishlistCategory.plans => Icons.map_rounded,
    };
  }

  String get title {
    return switch (this) {
      WishlistCategory.food => 'Comidas',
      WishlistCategory.movies => 'Peliculas/series',
      WishlistCategory.plans => 'Planes',
    };
  }
}
