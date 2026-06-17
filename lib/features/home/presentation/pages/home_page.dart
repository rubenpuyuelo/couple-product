import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../countdown/presentation/countdown_time.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';

const _inkBrown = Color(0xFF2A1A12);
const _leatherDark = Color(0xFF3A2118);
const _leather = Color(0xFF5A3425);
const _paper = Color(0xFFFFF8EA);
const _paperSoft = Color(0xFFFFFCF4);
const _paperBorder = Color(0xFFE5D4B8);
const _caramel = Color(0xFFA96E52);
const _antiqueGold = Color(0xFFC9A45C);
const _mistBlue = Color(0xFFD9E3E8);
const _catEarsAsset = 'assets/images/OrejasGato.png';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _items = <_HomeMenuItem>[
    _HomeMenuItem(
      title: 'Calendario',
      subtitle: 'Planes y recopilacion de momentos.',
      route: AppRoutes.calendar,
      accentColor: Color(0xFF4E6F89),
      surfaceColor: AppColors.blueSoft,
      assetIcon: AppIconAssets.elegirFecha,
      fallbackIcon: Icons.calendar_month_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(30),
        topRight: Radius.circular(24),
        bottomLeft: Radius.circular(22),
        bottomRight: Radius.circular(28),
      ),
    ),
    _HomeMenuItem(
      title: 'Timeline',
      subtitle: 'Fotos, canciones y planes en una linea de tiempo.',
      route: AppRoutes.timeline,
      accentColor: Color(0xFF8A6A45),
      surfaceColor: AppColors.amberSoft,
      assetIcon: AppIconAssets.recap,
      fallbackIcon: Icons.timeline_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(22),
        topRight: Radius.circular(30),
        bottomLeft: Radius.circular(28),
        bottomRight: Radius.circular(23),
      ),
    ),
    _HomeMenuItem(
      title: 'Mapa',
      subtitle: 'Mapa de lugares, fotos y recuerdos.',
      route: AppRoutes.storyMap,
      accentColor: Color(0xFFA96E52),
      surfaceColor: AppColors.orangeSoft,
      assetIcon: AppIconAssets.viaje,
      fallbackIcon: Icons.map_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(29),
        bottomLeft: Radius.circular(27),
        bottomRight: Radius.circular(22),
      ),
    ),
    _HomeMenuItem(
      title: 'Musica',
      subtitle: 'Ultimo track y compatibilidad semanal.',
      route: AppRoutes.music,
      accentColor: Color(0xFF5E8576),
      surfaceColor: AppColors.roseSoft,
      assetIcon: AppIconAssets.esCancion,
      fallbackIcon: Icons.music_note_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(26),
        bottomLeft: Radius.circular(30),
        bottomRight: Radius.circular(24),
      ),
    ),
    _HomeMenuItem(
      title: 'Pizarra',
      subtitle: 'Lienzo y widget compartido.',
      route: AppRoutes.whiteboard,
      accentColor: AppColors.accentMint,
      surfaceColor: AppColors.mintSoft,
      assetIcon: AppIconAssets.pincel,
      fallbackIcon: Icons.draw_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(24),
        topRight: Radius.circular(29),
        bottomLeft: Radius.circular(27),
        bottomRight: Radius.circular(22),
      ),
    ),
    _HomeMenuItem(
      title: 'Wishlist',
      subtitle: 'Comidas, pelis y planes pendientes.',
      route: AppRoutes.wishlist,
      accentColor: Color(0xFFC86D50),
      surfaceColor: AppColors.roseSoft,
      assetIcon: AppIconAssets.planes,
      fallbackIcon: Icons.favorite_border_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(28),
        topRight: Radius.circular(22),
        bottomLeft: Radius.circular(24),
        bottomRight: Radius.circular(30),
      ),
    ),
    _HomeMenuItem(
      title: 'Contador',
      subtitle: 'Fechas importantes y cuenta atras.',
      route: AppRoutes.countdown,
      accentColor: AppColors.accentAmber,
      surfaceColor: AppColors.surface,
      assetIcon: AppIconAssets.contador,
      fallbackIcon: Icons.hourglass_bottom_rounded,
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(26),
        topRight: Radius.circular(20),
        bottomLeft: Radius.circular(24),
        bottomRight: Radius.circular(30),
      ),
    ),
  ];

  late final Future<_HomeSession?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
  }

  Future<_HomeSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _HomeSession(client: client, user: user);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const _HomeScreenBackground(),
        CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 36, 20, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate(<Widget>[
                  const _HeaderHero(),
                  const SizedBox(height: 24),
                  _HomeCountdownStrip(sessionFuture: _sessionFuture),
                  const SizedBox(height: 14),
                  _TodayMemoryCard(sessionFuture: _sessionFuture),
                  const SizedBox(height: 20),
                  ..._buildOrganicCards(context),
                  const SizedBox(height: 112),
                ]),
              ),
            ),
          ],
        ),
        Positioned(
          right: 16,
          top: 10,
          child: IconButton.filledTonal(
            tooltip: 'Cuenta',
            onPressed: () => context.push(AppRoutes.account),
            icon: const Icon(Icons.account_circle_rounded),
          ),
        ),
        const Positioned(right: 8, bottom: 0, child: _FloatingBottomMark()),
      ],
    );
  }

  List<Widget> _buildOrganicCards(BuildContext context) {
    final children = <Widget>[];

    for (var index = 0; index < _items.length; index++) {
      final item = _items[index];
      children.add(
        _HomeMenuCard(item: item, onTap: () => context.push(item.route)),
      );

      if (index < _items.length - 1) {
        children.add(const SizedBox(height: 12));
        children.add(const _PaperSeparator());
        children.add(const SizedBox(height: 12));
      }
    }

    return children;
  }
}

class _HeaderHero extends StatelessWidget {
  const _HeaderHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 106,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          const Positioned(left: -8, top: -38, child: _HeaderCatEars()),
          const Positioned(left: 0, top: 12, child: _MetalProfileFrame()),
          Positioned(
            left: 106,
            right: 8,
            top: 32,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Inicio',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cormorantGaramond(
                    color: _inkBrown,
                    fontSize: 48,
                    fontWeight: FontWeight.w700,
                    height: .9,
                  ),
                ),
                const SizedBox(height: 10),
                const _HeaderTitleDivider(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCatEars extends StatelessWidget {
  const _HeaderCatEars();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Image.asset(
        _catEarsAsset,
        width: 124,
        height: 78,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}

class _HeaderTitleDivider extends StatelessWidget {
  const _HeaderTitleDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const _HeaderDividerLine(),
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: const BoxDecoration(
            color: _caramel,
            shape: BoxShape.circle,
          ),
        ),
        const _HeaderDividerLine(reversed: true),
      ],
    );
  }
}

class _HeaderDividerLine extends StatelessWidget {
  const _HeaderDividerLine({this.reversed = false});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 92),
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    _caramel.withValues(alpha: .52),
                    _caramel.withValues(alpha: 0),
                  ]
                : <Color>[
                    _caramel.withValues(alpha: 0),
                    _caramel.withValues(alpha: .52),
                  ],
          ),
        ),
      ),
    );
  }
}

class _MetalProfileFrame extends StatelessWidget {
  const _MetalProfileFrame();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF8A5A3B), _leather, _leatherDark],
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x3D000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
          BoxShadow(
            color: Color(0x80FFFFFF),
            blurRadius: 4,
            offset: Offset(-2, -2),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _paper,
          border: Border.all(color: _leatherDark, width: 1.4),
        ),
        child: const Icon(Icons.favorite_rounded, color: _caramel, size: 42),
      ),
    );
  }
}

class _HomeMenuCard extends StatelessWidget {
  const _HomeMenuCard({required this.item, required this.onTap});

  final _HomeMenuItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = item.borderRadius;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                _paperSoft,
                Color.lerp(_paper, item.surfaceColor, 0.18) ?? _paper,
              ],
            ),
            image: const DecorationImage(
              image: AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: .42,
            ),
            borderRadius: radius,
            border: Border.all(color: _paperBorder),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x245A3425),
                blurRadius: 10,
                offset: Offset(0, 6),
              ),
              BoxShadow(
                color: Color(0x80FFFFFF),
                blurRadius: 1,
                offset: Offset(0, -1),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned(
                left: 12,
                top: 20,
                bottom: 20,
                child: _MenuLeatherSpine(accentColor: item.accentColor),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(38, 14, 58, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 76,
                      height: 76,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: _paperSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _leather.withValues(alpha: .74),
                          width: 1.3,
                        ),
                        image: const DecorationImage(
                          image: AssetImage('assets/images/PaperTexture.png'),
                          fit: BoxFit.cover,
                          opacity: .32,
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x225A3425),
                            blurRadius: 7,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: Center(
                          child: AppAssetIcon(
                            item.assetIcon,
                            size: 48,
                            padding: const EdgeInsets.all(5),
                            fallback: Icon(
                              item.fallbackIcon,
                              color: item.accentColor,
                              size: 32,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cormorantGaramond(
                              color: _inkBrown,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            item.subtitle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: _inkBrown.withValues(alpha: 0.72),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _leatherDark,
                      shape: BoxShape.circle,
                      image: const DecorationImage(
                        image: AssetImage(
                          'assets/images/LeatherBackground.png',
                        ),
                        fit: BoxFit.cover,
                        opacity: .7,
                      ),
                      border: Border.all(
                        color: _antiqueGold.withValues(alpha: .4),
                      ),
                    ),
                    child: const AppAssetIcon(
                      AppIconAssets.flechaMenuHome,
                      size: 24,
                      padding: EdgeInsets.all(5),
                      fallback: Icon(
                        Icons.arrow_forward_rounded,
                        color: _paperSoft,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuLeatherSpine extends StatelessWidget {
  const _MenuLeatherSpine({required this.accentColor});

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _leatherDark,
          borderRadius: BorderRadius.circular(99),
          image: const DecorationImage(
            image: AssetImage('assets/images/LeatherBackground.png'),
            fit: BoxFit.cover,
            opacity: .72,
          ),
          border: Border.all(
            color: accentColor.withValues(alpha: .34),
            width: 1,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x335A3425),
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(
              7,
              (_) => Container(
                width: 2.3,
                height: 2.3,
                decoration: BoxDecoration(
                  color: _antiqueGold.withValues(alpha: .56),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingBottomMark extends StatelessWidget {
  const _FloatingBottomMark();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: IgnorePointer(
        child: SizedBox(
          width: 116,
          height: 118,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: <Widget>[
              Positioned(
                bottom: 2,
                child: Transform.rotate(
                  angle: -0.03,
                  child: Container(
                    width: 86,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _leather,
                      borderRadius: BorderRadius.circular(4),
                      image: const DecorationImage(
                        image: AssetImage(
                          'assets/images/LeatherBackground.png',
                        ),
                        fit: BoxFit.cover,
                        opacity: .66,
                      ),
                      border: Border.all(
                        color: _antiqueGold.withValues(alpha: .28),
                      ),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x42000000),
                          blurRadius: 7,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 28,
                right: 18,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _paperSoft,
                    border: Border.all(
                      color: _antiqueGold.withValues(alpha: .5),
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x24000000),
                        blurRadius: 10,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: _caramel,
                    size: 36,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeScreenBackground extends StatelessWidget {
  const _HomeScreenBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.68),
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(color: _paperSoft),
            ),
          ),
        ),
        const CustomPaint(
          painter: _HomePaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _HomePaperTexturePainter extends CustomPainter {
  const _HomePaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 80; i++) {
      final dx = (i * 43.0) % size.width;
      final dy = (i * 79.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .62 : .36, speckPaint);
    }

    for (var i = 0; i < 10; i++) {
      final y = (size.height / 10) * i;
      canvas.drawLine(
        Offset(0, y + (i.isEven ? 3 : -2)),
        Offset(size.width, y + (i.isEven ? -1 : 2)),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HomeMenuItem {
  const _HomeMenuItem({
    required this.title,
    required this.subtitle,
    required this.route,
    required this.accentColor,
    required this.surfaceColor,
    required this.assetIcon,
    required this.fallbackIcon,
    required this.borderRadius,
  });

  final String title;
  final String subtitle;
  final String route;
  final Color accentColor;
  final Color surfaceColor;
  final String assetIcon;
  final IconData fallbackIcon;
  final BorderRadius borderRadius;
}

class _PaperSeparator extends StatelessWidget {
  const _PaperSeparator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: _PaperDots(),
    );
  }
}

class _PaperDots extends StatelessWidget {
  const _PaperDots();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 12).floor().clamp(6, 24);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List<Widget>.generate(
            count,
            (_) => Container(
              width: 3,
              height: 3,
              decoration: BoxDecoration(
                color: _antiqueGold.withValues(alpha: 0.34),
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TodayMemoryCard extends StatelessWidget {
  const _TodayMemoryCard({required this.sessionFuture});

  final Future<_HomeSession?> sessionFuture;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeSession?>(
      future: sessionFuture,
      builder: (context, snapshot) {
        final session = snapshot.data;
        if (session == null) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: session.client
              .from(SupabaseTables.calendarDayMemories)
              .stream(primaryKey: <String>['id']).order('memory_date'),
          builder: (context, memorySnapshot) {
            final memory = _todayMemoryFromRows(
              memorySnapshot.data ?? const <Map<String, dynamic>>[],
            );
            if (memory == null) {
              return const SizedBox.shrink();
            }

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.calendarEvents)
                  .stream(primaryKey: <String>['id']).order('event_date'),
              builder: (context, eventSnapshot) {
                final location = _locationForMemoryDate(
                  memory.memoryDate,
                  eventSnapshot.data ?? const <Map<String, dynamic>>[],
                );
                return _TodayMemorySurface(
                  memory: memory,
                  location: location,
                  client: session.client,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TodayMemorySurface extends StatelessWidget {
  const _TodayMemorySurface({
    required this.memory,
    required this.location,
    required this.client,
  });

  final _HomeMemory memory;
  final String? location;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) {
    final photoUrl = memory.publicPhotoUrl(client);
    final title = _memoryDistanceLabel(memory.memoryDate);

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[_paperSoft, _paper],
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _paperBorder),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .42,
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: _leatherDark,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _antiqueGold.withValues(alpha: .4)),
                  image: const DecorationImage(
                    image: AssetImage('assets/images/LeatherBackground.png'),
                    fit: BoxFit.cover,
                    opacity: .72,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: photoUrl == null
                      ? const AppAssetIcon(
                          AppIconAssets.album,
                          size: 36,
                          padding: EdgeInsets.all(18),
                          fallback: Icon(
                            Icons.photo_album_outlined,
                            color: _paperSoft,
                          ),
                        )
                      : Image.network(
                          photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.image_not_supported_outlined,
                            color: _paperSoft,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const AppAssetIcon(
                          AppIconAssets.aniversario,
                          size: 18,
                          fallback: Icon(
                            Icons.favorite_border_rounded,
                            color: _caramel,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Recuerdo de hoy',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cormorantGaramond(
                              color: _inkBrown,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: _inkBrown.withValues(alpha: .72),
                            fontWeight: FontWeight.w800,
                            height: 1.18,
                          ),
                    ),
                    if (memory.note != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        memory.note!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: _inkBrown.withValues(alpha: .64),
                              fontWeight: FontWeight.w700,
                              height: 1.18,
                            ),
                      ),
                    ],
                    if (memory.songLabel != null ||
                        location != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: <Widget>[
                          if (location != null)
                            _TodayMemoryPill(
                              icon: Icons.place_outlined,
                              label: location!,
                            ),
                          if (memory.songLabel != null)
                            _TodayMemoryPill(
                              icon: Icons.music_note_rounded,
                              label: memory.songLabel!,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayMemoryPill extends StatelessWidget {
  const _TodayMemoryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _leatherDark,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _antiqueGold.withValues(alpha: .34)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .65,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: _paperSoft, size: 13),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: _paperSoft,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeCountdownStrip extends StatefulWidget {
  const _HomeCountdownStrip({required this.sessionFuture});

  final Future<_HomeSession?> sessionFuture;

  @override
  State<_HomeCountdownStrip> createState() => _HomeCountdownStripState();
}

class _HomeCountdownStripState extends State<_HomeCountdownStrip> {
  Future<Map<String, dynamic>?>? _initialCountdownFuture;
  Map<String, dynamic>? _lastCountdownRow;

  Future<Map<String, dynamic>?> _loadInitialCountdown(
    _HomeSession session,
  ) async {
    return session.client
        .from(SupabaseTables.sharedCountdowns)
        .select()
        .eq('id', 'main')
        .maybeSingle();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeSession?>(
      future: widget.sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 210,
            child: SharedLoadingState(
              title: 'Preparando cuenta atras...',
              message: 'Buscando la fecha compartida...',
              icon: Icons.event_available_rounded,
              accentColor: AppColors.accentBlue,
            ),
          );
        }

        if (snapshot.hasError || snapshot.data == null) {
          return const _CountdownCard(
            headline: 'Proximo encuentro',
            subtitle: 'Pulsa para fijar la fecha del encuentro',
            remaining: null,
            hasTarget: false,
          );
        }

        final session = snapshot.data!;
        _initialCountdownFuture ??= _loadInitialCountdown(session);

        return FutureBuilder<Map<String, dynamic>?>(
          future: _initialCountdownFuture,
          builder: (context, initialSnapshot) {
            final initialRow = initialSnapshot.data;
            if (countdownDateTimeFromSupabase(initialRow?['target_at']) !=
                null) {
              _lastCountdownRow = initialRow;
            }

            return StreamBuilder<List<Map<String, dynamic>>>(
              initialData: initialRow == null
                  ? null
                  : <Map<String, dynamic>>[initialRow],
              stream: session.client
                  .from(SupabaseTables.sharedCountdowns)
                  .stream(primaryKey: <String>['couple_id', 'id']).eq(
                      'id', 'main'),
              builder: (context, countdownSnapshot) {
                if (countdownSnapshot.connectionState ==
                        ConnectionState.waiting &&
                    !countdownSnapshot.hasData &&
                    initialSnapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 210,
                    child: SharedLoadingState(
                      title: 'Cargando encuentro...',
                      message: 'Comprobando la fecha compartida...',
                      icon: Icons.favorite_rounded,
                      accentColor: AppColors.accentBlue,
                    ),
                  );
                }

                final currentRow = countdownRowWithTarget(
                  countdownSnapshot.data,
                );
                if (currentRow != null) {
                  _lastCountdownRow = currentRow;
                } else if (countdownSnapshot.hasData) {
                  _lastCountdownRow = null;
                }

                final row = visibleCountdownRow(
                  streamRows:
                      countdownSnapshot.hasData ? countdownSnapshot.data : null,
                  cachedRow: _lastCountdownRow,
                );
                final targetAt =
                    countdownDateTimeFromSupabase(row?['target_at']);

                if (targetAt == null) {
                  return const _CountdownCard(
                    headline: 'Proximo encuentro',
                    subtitle: 'Pulsa para fijar la fecha',
                    remaining: null,
                    hasTarget: false,
                  );
                }

                final formattedDate = DateFormat(
                  'dd/MM/yyyy HH:mm',
                ).format(targetAt);

                return _LiveCountdownCard(
                  headline: 'Proximo encuentro',
                  subtitle: formattedDate,
                  targetAt: targetAt,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _LiveCountdownCard extends StatefulWidget {
  const _LiveCountdownCard({
    required this.headline,
    required this.subtitle,
    required this.targetAt,
  });

  final String headline;
  final String subtitle;
  final DateTime targetAt;

  @override
  State<_LiveCountdownCard> createState() => _LiveCountdownCardState();
}

class _LiveCountdownCardState extends State<_LiveCountdownCard> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _CountdownCard(
      headline: widget.headline,
      subtitle: widget.subtitle,
      remaining: countdownRemaining(widget.targetAt, _now),
      hasTarget: true,
    );
  }
}

class _CountdownCard extends StatelessWidget {
  const _CountdownCard({
    required this.headline,
    required this.subtitle,
    required this.remaining,
    required this.hasTarget,
  });

  final String headline;
  final String subtitle;
  final Duration? remaining;
  final bool hasTarget;

  @override
  Widget build(BuildContext context) {
    final effective =
        remaining == null || remaining!.isNegative ? Duration.zero : remaining!;
    final days = effective.inDays;
    final hours = effective.inHours.remainder(24);
    final minutes = effective.inMinutes.remainder(60);
    final seconds = effective.inSeconds.remainder(60);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => context.push(AppRoutes.countdown),
        child: Ink(
          decoration: BoxDecoration(
            gradient: hasTarget
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[_leatherDark, _leather, Color(0xFF2B1710)],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF5E3A28), _leather, _leatherDark],
                  ),
            image: const DecorationImage(
              image: AssetImage('assets/images/LeatherBackground.png'),
              fit: BoxFit.cover,
              opacity: .74,
            ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _antiqueGold.withValues(alpha: .52),
              width: 1.3,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x52000000),
                blurRadius: 18,
                offset: Offset(0, 10),
              ),
              BoxShadow(
                color: Color(0x35C9A45C),
                blurRadius: 8,
                offset: Offset(0, 0),
              ),
            ],
          ),
          child: Stack(
            children: <Widget>[
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _CountdownStitchPainter()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const AppAssetIcon(
                          AppIconAssets.contador,
                          size: 20,
                          fallback: Icon(
                            Icons.hourglass_bottom_rounded,
                            color: _antiqueGold,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            headline,
                            style: GoogleFonts.cormorantGaramond(
                              color: _paperSoft,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                        ),
                        const AppAssetIcon(
                          AppIconAssets.flechaMenuHome,
                          size: 18,
                          padding: EdgeInsets.all(4),
                          fallback: Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 15,
                            color: _antiqueGold,
                          ),
                        ),
                      ],
                    ),
                    if (subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: _mistBlue.withValues(alpha: .88),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (!hasTarget)
                      Text(
                        'Cuando pongais fecha, la cuenta atras aparecera aqui.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: _mistBlue.withValues(alpha: .88),
                              fontWeight: FontWeight.w700,
                            ),
                      )
                    else
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _HeroTimeOrb(
                              value: days.toString(),
                              label: 'DIAS',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroTimeOrb(
                              value: hours.toString().padLeft(2, '0'),
                              label: 'HOR',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroTimeOrb(
                              value: minutes.toString().padLeft(2, '0'),
                              label: 'MIN',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeroTimeOrb(
                              value: seconds.toString().padLeft(2, '0'),
                              label: 'SEG',
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountdownStitchPainter extends CustomPainter {
  const _CountdownStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 16 || size.height <= 16) {
      return;
    }

    final stitchPaint = Paint()
      ..color = _caramel.withValues(alpha: .5)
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

class _HeroTimeOrb extends StatelessWidget {
  const _HeroTimeOrb({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final orbSize = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(48.0, 64.0).toDouble()
            : 64.0;
        final fontSize = orbSize < 56 ? 22.0 : 25.0;

        return Container(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 1),
          child: Column(
            children: <Widget>[
              Container(
                width: orbSize,
                height: orbSize,
                padding: EdgeInsets.all(orbSize < 56 ? 3.0 : 4.0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _leatherDark,
                  image: const DecorationImage(
                    image: AssetImage('assets/images/LeatherBackground.png'),
                    fit: BoxFit.cover,
                    opacity: .72,
                  ),
                  border: Border.all(
                    color: _antiqueGold.withValues(alpha: .46),
                    width: 1,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x5E000000),
                      blurRadius: 7,
                      offset: Offset(0, 4),
                    ),
                    BoxShadow(
                      color: Color(0x66FFFFFF),
                      blurRadius: 4,
                      offset: Offset(-1, -1),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        Color(0xFFFFF9EF),
                        _paper,
                        Color(0xFFE4D4C4),
                      ],
                    ),
                    image: const DecorationImage(
                      image: AssetImage('assets/images/PaperTexture.png'),
                      fit: BoxFit.cover,
                      opacity: .26,
                    ),
                    border: Border.all(
                      color: const Color(0xFF6B3F31).withValues(alpha: 0.55),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Positioned(
                        left: 8,
                        top: 7,
                        child: Icon(
                          Icons.pets_rounded,
                          color: _inkBrown.withValues(alpha: 0.07),
                          size: 18,
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Icon(
                          Icons.pets_rounded,
                          color: _inkBrown.withValues(alpha: 0.06),
                          size: 15,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: GoogleFonts.cormorantGaramond(
                            color: _inkBrown,
                            fontSize: fontSize,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                style: const TextStyle(
                  color: _caramel,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeMemory {
  const _HomeMemory({
    required this.memoryDate,
    required this.photoPath,
    required this.note,
    required this.songTitle,
    required this.songArtist,
  });

  final DateTime memoryDate;
  final String? photoPath;
  final String? note;
  final String? songTitle;
  final String? songArtist;

  String? get songLabel {
    final title = songTitle;
    if (title == null) {
      return null;
    }
    return songArtist == null ? title : '$title - $songArtist';
  }

  String? publicPhotoUrl(SupabaseClient client) {
    final path = photoPath;
    if (path == null || path.isEmpty) {
      return null;
    }
    return client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .getPublicUrl(path);
  }

  factory _HomeMemory.fromMap(Map<String, dynamic> row) {
    return _HomeMemory(
      memoryDate: _homeDateOrNull(row['memory_date']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      photoPath: _homeTrimmedOrNull(row['photo_path'] as String?),
      note: _homeTrimmedOrNull(row['memory_note'] as String?),
      songTitle: _homeTrimmedOrNull(row['song_title'] as String?),
      songArtist: _homeTrimmedOrNull(row['song_artist'] as String?),
    );
  }
}

_HomeMemory? _todayMemoryFromRows(List<Map<String, dynamic>> rows) {
  final today = DateTime.now();
  final candidates = rows
      .map(_HomeMemory.fromMap)
      .where(
        (memory) =>
            memory.memoryDate.day == today.day &&
            memory.memoryDate.isBefore(
              DateTime(today.year, today.month, today.day),
            ),
      )
      .toList()
    ..sort((a, b) => b.memoryDate.compareTo(a.memoryDate));

  if (candidates.isEmpty) {
    return null;
  }
  return candidates.first;
}

String? _locationForMemoryDate(
  DateTime date,
  List<Map<String, dynamic>> eventRows,
) {
  for (final row in eventRows) {
    final start = _homeDateOrNull(row['event_date']);
    if (start == null ||
        start.year != date.year ||
        start.month != date.month ||
        start.day != date.day) {
      continue;
    }
    final location = _homeTrimmedOrNull(row['location'] as String?);
    if (location != null) {
      return location;
    }
  }
  return null;
}

String _memoryDistanceLabel(DateTime memoryDate) {
  final today = DateTime.now();
  final cleanToday = DateTime(today.year, today.month, today.day);
  final cleanMemory = DateTime(
    memoryDate.year,
    memoryDate.month,
    memoryDate.day,
  );
  var months = (cleanToday.year - cleanMemory.year) * 12 +
      cleanToday.month -
      cleanMemory.month;
  if (cleanToday.day < cleanMemory.day) {
    months--;
  }

  if (months >= 12 && months % 12 == 0) {
    final years = months ~/ 12;
    return years == 1
        ? 'Hace 1 anio estabais aqui.'
        : 'Hace $years anios estabais aqui.';
  }
  if (months > 0) {
    return months == 1
        ? 'Hace 1 mes estabais aqui.'
        : 'Hace $months meses estabais aqui.';
  }

  final days = cleanToday.difference(cleanMemory).inDays;
  return days == 1
      ? 'Hace 1 dia estabais aqui.'
      : 'Hace $days dias estabais aqui.';
}

DateTime? _homeDateOrNull(Object? value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

String? _homeTrimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

class _HomeSession {
  const _HomeSession({required this.client, required this.user});

  final SupabaseClient client;
  final User user;
}
