import 'package:flutter/material.dart';

class AppAssetIcon extends StatelessWidget {
  const AppAssetIcon(
    this.asset, {
    this.size = 22,
    this.fit = BoxFit.contain,
    this.opacity = 1,
    this.padding = EdgeInsets.zero,
    this.fallback,
    super.key,
  });

  final String asset;
  final double size;
  final BoxFit fit;
  final double opacity;
  final EdgeInsetsGeometry padding;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      fit: fit,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => fallback ?? const SizedBox.shrink(),
    );

    final paddedImage = Padding(padding: padding, child: image);

    return SizedBox.square(
      dimension: size,
      child: opacity >= 1
          ? paddedImage
          : Opacity(opacity: opacity, child: paddedImage),
    );
  }
}
