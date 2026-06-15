import 'package:flutter/material.dart';

import '../theme/wishlist_visual_tokens.dart';

class WishlistBackground extends StatelessWidget {
  const WishlistBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.64),
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(color: WishlistPalette.paperSoft),
            ),
          ),
        ),
        const CustomPaint(
          painter: WishlistPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class WishlistPaperTexturePainter extends CustomPainter {
  const WishlistPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x0FA96E52);
    final linePaint = Paint()
      ..color = const Color(0x10C9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 90; i++) {
      final dx = (i * 47.0) % size.width;
      final dy = (i * 89.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .65 : .38, speckPaint);
    }

    for (var i = 0; i < 12; i++) {
      final y = (size.height / 12) * i;
      canvas.drawLine(
        Offset(0, y + (i.isEven ? 2 : -1)),
        Offset(size.width, y + (i.isEven ? -1 : 2)),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class WishlistDivider extends StatelessWidget {
  const WishlistDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const WishlistDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: WishlistPalette.gold.withValues(alpha: .7),
            shape: BoxShape.circle,
          ),
        ),
        const WishlistDividerLine(reversed: true),
      ],
    );
  }
}

class WishlistDividerLine extends StatelessWidget {
  const WishlistDividerLine({this.reversed = false, super.key});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 118),
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    WishlistPalette.gold.withValues(alpha: .48),
                    WishlistPalette.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    WishlistPalette.gold.withValues(alpha: 0),
                    WishlistPalette.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class WishlistCenteredState extends StatelessWidget {
  const WishlistCenteredState({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: <Widget>[
        const WishlistBackground(),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 42, color: WishlistPalette.caramel),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    color: WishlistPalette.ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: WishlistPalette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
