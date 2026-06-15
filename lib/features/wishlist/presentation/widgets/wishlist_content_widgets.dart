import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../theme/wishlist_visual_tokens.dart';
import 'wishlist_background.dart';

class WishlistHeader extends StatelessWidget {
  const WishlistHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Wishlist',
          textAlign: TextAlign.center,
          style: GoogleFonts.cormorantGaramond(
            color: WishlistPalette.ink,
            fontSize: 44,
            fontWeight: FontWeight.w700,
            height: .92,
          ),
        ),
        const SizedBox(height: 10),
        const WishlistDivider(),
      ],
    );
  }
}

class WishlistSection extends StatelessWidget {
  const WishlistSection({
    required this.category,
    required this.items,
    required this.isSaving,
    required this.isPlanned,
    required this.onAdd,
    required this.onSchedule,
    required this.onDelete,
    super.key,
  });

  final WishlistCategory category;
  final List<WishlistItem> items;
  final bool isSaving;
  final bool Function(WishlistItem item) isPlanned;
  final VoidCallback onAdd;
  final ValueChanged<WishlistItem> onSchedule;
  final ValueChanged<WishlistItem> onDelete;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: WishlistPalette.paperSoft.withValues(alpha: .7),
        border: Border.all(color: WishlistPalette.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .3,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x245A3425),
            blurRadius: 10,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                LeatherIconBadge(
                  icon: category.icon,
                  assetIcon: category.assetIcon,
                  accent: category.accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    category.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cormorantGaramond(
                      color: WishlistPalette.ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
                RoundLeatherButton(
                  tooltip: category.addLabel,
                  onPressed: isSaving ? null : onAdd,
                  assetIcon: AppIconAssets.suma,
                  fallbackIcon: Icons.add_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              EmptyWishlistCard(label: category.emptyLabel)
            else
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: WishlistCard(
                    item: item,
                    isSaving: isSaving,
                    isPlanned: isPlanned(item),
                    onSchedule: () => onSchedule(item),
                    onDelete: () => onDelete(item),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class WishlistCard extends StatelessWidget {
  const WishlistCard({
    required this.item,
    required this.isSaving,
    required this.isPlanned,
    required this.onSchedule,
    required this.onDelete,
    super.key,
  });

  final WishlistItem item;
  final bool isSaving;
  final bool isPlanned;
  final VoidCallback onSchedule;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final plannedFor = isPlanned ? item.plannedFor : null;
    final plannedLabel = plannedFor == null
        ? null
        : DateFormat('dd/MM/yyyy', 'es').format(plannedFor);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: WishlistPalette.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0,
                      ),
                ),
                if (item.notes != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    item.notes!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: WishlistPalette.muted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0,
                        ),
                  ),
                ],
                if (plannedLabel != null) ...<Widget>[
                  const SizedBox(height: 6),
                  PlannedPill(label: 'En calendario: $plannedLabel'),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          WishlistActionButton(
            tooltip: 'Agendar',
            onPressed: isSaving ? null : onSchedule,
            child: const AppAssetIcon(
              AppIconAssets.eventoProgramado,
              size: 20,
              fallback: Icon(
                Icons.event_available_rounded,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 6),
          WishlistActionButton(
            tooltip: 'Borrar',
            onPressed: isSaving ? null : onDelete,
            child: const AppAssetIcon(
              AppIconAssets.eliminar,
              size: 19,
              fallback: Icon(Icons.delete_outline_rounded, size: 19),
            ),
          ),
        ],
      ),
    );
  }
}

class WishlistActionButton extends StatelessWidget {
  const WishlistActionButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
    super.key,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 34,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        onPressed: onPressed,
        color: WishlistPalette.leatherDark,
        disabledColor: WishlistPalette.muted.withValues(alpha: .45),
        icon: child,
      ),
    );
  }
}

class LeatherIconBadge extends StatelessWidget {
  const LeatherIconBadge({
    required this.icon,
    required this.assetIcon,
    required this.accent,
    super.key,
  });

  final IconData icon;
  final String assetIcon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: WishlistPalette.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: accent.withValues(alpha: .45)),
      ),
      child: AppAssetIcon(
        assetIcon,
        size: 22,
        padding: const EdgeInsets.all(8),
        fallback: Icon(icon, color: WishlistPalette.paperSoft, size: 20),
      ),
    );
  }
}

class RoundLeatherButton extends StatelessWidget {
  const RoundLeatherButton({
    required this.tooltip,
    required this.onPressed,
    required this.assetIcon,
    required this.fallbackIcon,
    super.key,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final String assetIcon;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: WishlistPalette.leatherDark,
        border: Border.all(color: WishlistPalette.gold.withValues(alpha: .44)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x285A3425),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        color: WishlistPalette.paperSoft,
        disabledColor: WishlistPalette.paperSoft.withValues(alpha: .52),
        icon: AppAssetIcon(
          assetIcon,
          size: 22,
          fallback: Icon(fallbackIcon, size: 22),
        ),
      ),
    );
  }
}

class EmptyWishlistCard extends StatelessWidget {
  const EmptyWishlistCard({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: WishlistPalette.paper.withValues(alpha: .68),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: WishlistPalette.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .2,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: WishlistPalette.muted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
      ),
    );
  }
}

class PlannedPill extends StatelessWidget {
  const PlannedPill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: WishlistPalette.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .65,
        ),
        border: Border.all(color: WishlistPalette.gold.withValues(alpha: .34)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: WishlistPalette.paperSoft,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
        ),
      ),
    );
  }
}
