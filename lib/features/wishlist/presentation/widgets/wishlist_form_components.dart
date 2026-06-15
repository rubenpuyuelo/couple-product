import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../theme/wishlist_visual_tokens.dart';

class LeatherWideButton extends StatelessWidget {
  const LeatherWideButton({
    required this.onPressed,
    required this.icon,
    required this.label,
    super.key,
  });

  final VoidCallback? onPressed;
  final Widget icon;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: WishlistPalette.leatherDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WishlistPalette.gold.withValues(alpha: .44)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .74,
        ),
      ),
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: enabled
              ? WishlistPalette.paperSoft
              : WishlistPalette.paperSoft.withValues(alpha: .45),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: icon,
        label: label,
      ),
    );
  }
}

class LeatherPaperSheet extends StatelessWidget {
  const LeatherPaperSheet({
    required this.title,
    required this.child,
    super.key,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * .88;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 760, maxHeight: maxHeight),
          child: Container(
            decoration: BoxDecoration(
              color: WishlistPalette.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: WishlistPalette.border, width: 1.2),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/PaperTexture.png',
                      fit: BoxFit.cover,
                      opacity: const AlwaysStoppedAnimation<double>(.5),
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: WishlistPalette.border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cormorantGaramond(
                                  color: WishlistPalette.ink,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cancelar',
                              onPressed: () => Navigator.of(context).pop(),
                              color: WishlistPalette.caramel,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        child,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WishlistTextField extends StatelessWidget {
  const WishlistTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.minLines,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int? minLines;
  final int maxLines;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      cursorColor: WishlistPalette.caramel,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: WishlistPalette.caramel),
        filled: true,
        fillColor: WishlistPalette.paper.withValues(alpha: .45),
        labelStyle: const TextStyle(color: WishlistPalette.muted),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: WishlistPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: WishlistPalette.caramel,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class PickerButton extends StatelessWidget {
  const PickerButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.assetIcon,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: assetIcon == null
          ? Icon(icon, size: 17)
          : AppAssetIcon(
              assetIcon!,
              size: 19,
              fallback: Icon(icon, size: 17),
            ),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: WishlistPalette.leather,
        side: const BorderSide(color: WishlistPalette.border),
        minimumSize: const Size(0, 45),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class WishlistPickerTheme extends StatelessWidget {
  const WishlistPickerTheme({required this.child, super.key});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: WishlistPalette.caramel,
          onPrimary: Colors.white,
          secondary: WishlistPalette.gold,
          surface: WishlistPalette.paper,
          onSurface: WishlistPalette.ink,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: WishlistPalette.leather,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}
