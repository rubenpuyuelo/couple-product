import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../theme/wishlist_visual_tokens.dart';
import 'wishlist_content_widgets.dart';

class WishlistPlanJar extends StatefulWidget {
  const WishlistPlanJar({
    required this.items,
    super.key,
  });

  final List<WishlistItem> items;

  @override
  State<WishlistPlanJar> createState() => _WishlistPlanJarState();
}

class _WishlistPlanJarState extends State<WishlistPlanJar> {
  final math.Random _random = math.Random();
  WishlistCategory _category = WishlistCategory.food;
  WishlistItem? _selectedItem;
  WishlistItem? _rollingItem;
  Timer? _rollTimer;
  bool _rolling = false;

  @override
  void dispose() {
    _rollTimer?.cancel();
    super.dispose();
  }

  void _selectCategory(WishlistCategory category) {
    if (_category == category) {
      return;
    }
    setState(() {
      _category = category;
      _selectedItem = null;
      _rollingItem = null;
      _rolling = false;
    });
    _rollTimer?.cancel();
  }

  void _drawRandom() {
    final candidates = widget.items
        .where((item) => item.category == _category)
        .toList(growable: false);
    if (candidates.isEmpty) {
      setState(() {
        _selectedItem = null;
        _rollingItem = null;
        _rolling = false;
      });
      return;
    }

    _rollTimer?.cancel();
    var ticks = 0;
    final totalTicks = math.max(10, 8 + candidates.length * 2);
    setState(() {
      _rolling = true;
      _rollingItem = candidates[_random.nextInt(candidates.length)];
    });

    _rollTimer = Timer.periodic(const Duration(milliseconds: 82), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      ticks++;
      final next = candidates[
          (ticks + _random.nextInt(candidates.length)) % candidates.length];
      if (ticks >= totalTicks) {
        timer.cancel();
        setState(() {
          _rolling = false;
          _rollingItem = null;
          _selectedItem = next;
        });
        return;
      }

      setState(() => _rollingItem = next);
    });
  }

  String get _emptyLabel {
    return switch (_category) {
      WishlistCategory.food => 'No hay comidas en el bote.',
      WishlistCategory.movies => 'No hay series o pelis en el bote.',
      WishlistCategory.plans => 'No hay planes en el bote.',
    };
  }

  String get _drawLabel {
    return switch (_category) {
      WishlistCategory.food => 'Sacar comida',
      WishlistCategory.movies => 'Sacar serie',
      WishlistCategory.plans => 'Sacar plan',
    };
  }

  String get _titleLabel {
    return switch (_category) {
      WishlistCategory.food => 'Bote de comidas',
      WishlistCategory.movies => 'Bote de series/pelis',
      WishlistCategory.plans => 'Bote de planes',
    };
  }

  @override
  Widget build(BuildContext context) {
    final candidates =
        widget.items.where((item) => item.category == _category).toList();
    final selectedItem = _selectedItem != null &&
            _selectedItem!.category == _category &&
            candidates.any((item) => item.id == _selectedItem!.id)
        ? _selectedItem
        : null;
    final displayItem = _rolling ? _rollingItem : selectedItem;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            WishlistPalette.leather,
            WishlistPalette.leatherDark,
            Color(0xFF2B1710),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: WishlistPalette.gold.withValues(alpha: .5),
          width: 1.2,
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .76,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x52000000),
            blurRadius: 16,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: WishlistLeatherStitchPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    LeatherIconBadge(
                      icon: _category.icon,
                      assetIcon: _category.assetIcon,
                      accent: _category.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _titleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cormorantGaramond(
                          color: WishlistPalette.paperSoft,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final category in WishlistCategory.values)
                      JarCategoryChip(
                        category: category,
                        selected: category == _category,
                        onTap: () => _selectCategory(category),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, .12),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: DecoratedBox(
                    key: ValueKey<String>(
                        '${displayItem?.id ?? 'empty'}-$_rolling'),
                    decoration: BoxDecoration(
                      color: WishlistPalette.paper.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: WishlistPalette.border),
                      image: const DecorationImage(
                        image: AssetImage('assets/images/PaperTexture.png'),
                        fit: BoxFit.cover,
                        opacity: .3,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  displayItem?.title ??
                                      (_rolling ? 'Buscando...' : _emptyLabel),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        color: WishlistPalette.ink,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0,
                                      ),
                                ),
                                if (displayItem?.notes != null) ...<Widget>[
                                  const SizedBox(height: 5),
                                  Text(
                                    displayItem!.notes!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: WishlistPalette.muted,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          RoundLeatherButton(
                            tooltip: _drawLabel,
                            onPressed: candidates.isEmpty || _rolling
                                ? null
                                : _drawRandom,
                            assetIcon: AppIconAssets.reintentar,
                            fallbackIcon: Icons.shuffle_rounded,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WishlistLeatherStitchPainter extends CustomPainter {
  const WishlistLeatherStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 16 || size.height <= 16) {
      return;
    }

    final stitchPaint = Paint()
      ..color = WishlistPalette.caramel.withValues(alpha: .5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(6, 6, size.width - 12, size.height - 12),
          const Radius.circular(12),
        ),
      );

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + 8).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), stitchPaint);
        distance += 14;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class JarCategoryChip extends StatelessWidget {
  const JarCategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final WishlistCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? WishlistPalette.gold
        : WishlistPalette.paperSoft.withValues(alpha: .78);
    final foreground =
        selected ? WishlistPalette.leatherDark : WishlistPalette.paperSoft;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? WishlistPalette.gold.withValues(alpha: .9)
                : WishlistPalette.paperSoft.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: color.withValues(alpha: .62)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppAssetIcon(
                category.assetIcon,
                size: 17,
                fallback: Icon(category.icon, size: 15, color: foreground),
              ),
              const SizedBox(width: 6),
              Text(
                category == WishlistCategory.movies ? 'Serie' : category.title,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
