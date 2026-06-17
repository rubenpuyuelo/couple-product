import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../../../supabase/supabase_tables.dart';
import '../widgets/calendar_private_image.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';

enum CalendarRecapScope { month, year, allTime }

const _recapMapStyleJson = '''
[
  {"elementType":"geometry","stylers":[{"color":"#EFE0C4"}]},
  {"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#6B5947"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#F7EBD6"}]},
  {"featureType":"administrative","elementType":"geometry","stylers":[{"visibility":"off"}]},
  {"featureType":"poi","stylers":[{"visibility":"off"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#D8BE8D"}]},
  {"featureType":"road","elementType":"labels","stylers":[{"visibility":"off"}]},
  {"featureType":"transit","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#AFC0B1"}]},
  {"featureType":"water","elementType":"labels.text.fill","stylers":[{"color":"#5E766D"}]}
]
''';

class CalendarRecapPage extends StatefulWidget {
  const CalendarRecapPage({
    required this.client,
    required this.visibleMonth,
    required this.scope,
    required this.memoryRows,
    required this.eventRows,
    required this.interactionRows,
    required this.eventPhotoRows,
    super.key,
  });

  final SupabaseClient client;
  final DateTime visibleMonth;
  final CalendarRecapScope scope;
  final List<Map<String, dynamic>> memoryRows;
  final List<Map<String, dynamic>> eventRows;
  final List<Map<String, dynamic>> interactionRows;
  final List<Map<String, dynamic>> eventPhotoRows;

  @override
  State<CalendarRecapPage> createState() => _CalendarRecapPageState();
}

class _CalendarRecapPageState extends State<CalendarRecapPage> {
  late final PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _RecapSummary.fromRows(
      client: widget.client,
      visibleMonth: widget.visibleMonth,
      scope: widget.scope,
      memoryRows: widget.memoryRows,
      eventRows: widget.eventRows,
      interactionRows: widget.interactionRows,
      eventPhotoRows: widget.eventPhotoRows,
    );
    final slides = <Widget>[
      _IntroSlide(summary: summary),
      _PlansSlide(summary: summary),
      _PlacesSlide(summary: summary),
      _MapSlide(summary: summary),
      _MemoryPulseSlide(summary: summary),
      _BestOfSlide(summary: summary),
      _ArtistSlide(summary: summary),
      _PhotoSlide(summary: summary),
      _FinalSlide(summary: summary),
    ];

    return Scaffold(
      backgroundColor: _RecapPalette.paperSoft,
      body: Stack(
        children: <Widget>[
          PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) => slides[index],
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _RecapDots(
                  currentIndex: _currentPage,
                  total: slides.length,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroSlide extends StatelessWidget {
  const _IntroSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    return _RecapSlideFrame(
      accent: _RecapPalette.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          _SlideEyebrow(summary.scopeLabel.toUpperCase()),
          const SizedBox(height: 14),
          Text(
            summary.title,
            style: _RecapTypography.hero(context),
          ),
          const SizedBox(height: 14),
          Text(
            summary.subtitle,
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 28),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatPill(
                  value: '${summary.completedPlanCount}',
                  label: 'planes',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatPill(
                  value: '${summary.photoCount}',
                  label: 'fotos',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatPill(
                  value: '${summary.songCount}',
                  label: 'canciones',
                ),
              ),
            ],
          ),
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _PlansSlide extends StatelessWidget {
  const _PlansSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final featuredPlan = summary.featuredPlan;

    return _RecapSlideFrame(
      accent: _RecapPalette.caramel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const _SlideEyebrow('PLANES HECHOS'),
          const SizedBox(height: 16),
          _HugeNumber(value: summary.completedPlanCount),
          const SizedBox(height: 10),
          Text(
            summary.completedPlanCount == 1
                ? 'plan hemos hecho.'
                : 'planes hemos hecho.',
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 30),
          if (featuredPlan == null)
            _SoftPanel(
              icon: Icons.event_busy_rounded,
              assetIcon: AppIconAssets.eventoProgramado,
              title: 'Sin plan destacado',
              body: 'Cuando haya planes cerrados, uno saldra elegido aqui.',
            )
          else
            _SoftPanel(
              icon: Icons.auto_awesome_rounded,
              assetIcon: AppIconAssets.recap,
              title: 'Plan destacado',
              body: featuredPlan.title,
              footer: featuredPlan.detailLabel,
            ),
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _PlacesSlide extends StatelessWidget {
  const _PlacesSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final leaders = summary.placeLeaders;
    final hasTie = leaders.length > 1;
    final photoPlaceLeaders = summary.photoPlaceLeaders;

    return _RecapSlideFrame(
      accent: _RecapPalette.moss,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const _SlideEyebrow('LUGAR ESTRELLA'),
          const SizedBox(height: 18),
          if (leaders.isEmpty) ...<Widget>[
            Text(
              'Aun no hay un lugar ganador.',
              style: _RecapTypography.title(context),
            ),
            const SizedBox(height: 14),
            Text(
              'Los lugares salen de los planes completados que tienen ubicacion.',
              style: _RecapTypography.body(context),
            ),
          ] else ...<Widget>[
            Text(
              hasTie ? 'Empate perfecto' : leaders.first.label,
              style: _RecapTypography.title(context),
            ),
            const SizedBox(height: 16),
            if (hasTie)
              _LeaderList(leaders: leaders)
            else
              Text(
                '${leaders.first.count} planes hechos alli.',
                style: _RecapTypography.body(context),
              ),
            const SizedBox(height: 24),
            _SoftPanel(
              icon: Icons.place_rounded,
              assetIcon: AppIconAssets.precisionUbicacion,
              title: hasTie ? 'Lugares empatados' : 'Mas planes aqui',
              body: summary.placeLeaderLabel,
            ),
            const SizedBox(height: 18),
            _SoftPanel(
              icon: Icons.photo_camera_back_rounded,
              assetIcon: AppIconAssets.esImagen,
              title: 'Lugar mas nuestro',
              body: photoPlaceLeaders.isEmpty
                  ? 'Sin lugar fotografiado'
                  : summary.photoPlaceLeaderLabel,
              footer: photoPlaceLeaders.isEmpty
                  ? 'Cuenta fotos del plan y fotos de calendario asociadas.'
                  : photoPlaceLeaders.length > 1
                      ? 'Empate por fotos asociadas.'
                      : '${photoPlaceLeaders.first.count} fotos asociadas.',
            ),
          ],
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _MapSlide extends StatelessWidget {
  const _MapSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final places = summary.mapPlaces;
    final hasPlaces = places.isNotEmpty;

    return _RecapSlideFrame(
      accent: _RecapPalette.moss,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SlideEyebrow('MAPA DEL RECAP'),
          const SizedBox(height: 18),
          Text(
            hasPlaces
                ? places.length == 1
                    ? '1 lugar en el mapa'
                    : '${places.length} lugares en el mapa'
                : 'Todavia sin mapa.',
            style: _RecapTypography.title(context),
          ),
          const SizedBox(height: 12),
          Text(
            hasPlaces
                ? 'Cada punto es un recuerdo.'
                : 'Cuando haya planes hechos con ubicacion, este mapa se llenara.',
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 22),
          Expanded(
            child: _RecapRealMapPanel(places: places),
          ),
          const SizedBox(height: 18),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _ArtistSlide extends StatelessWidget {
  const _ArtistSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final leaders = summary.artistLeaders;
    final title = summary.scope == CalendarRecapScope.month
        ? 'Artista del mes'
        : 'Artista del recap';

    return _RecapSlideFrame(
      accent: _RecapPalette.rose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          _SlideEyebrow(title.toUpperCase()),
          const SizedBox(height: 18),
          if (leaders.isEmpty) ...<Widget>[
            Text(
              'Todavia no hay artista ganador.',
              style: _RecapTypography.title(context),
            ),
            const SizedBox(height: 14),
            Text(
              'Sale de las canciones que elegis para las fotos del periodo.',
              style: _RecapTypography.body(context),
            ),
          ] else ...<Widget>[
            Text(
              summary.artistLeaderLabel,
              style: _RecapTypography.title(context),
            ),
            const SizedBox(height: 16),
            Text(
              leaders.length > 1
                  ? 'Empate en la banda sonora de este recap.'
                  : '${leaders.first.count} canciones guardadas con este artista.',
              style: _RecapTypography.body(context),
            ),
            const SizedBox(height: 24),
            _SoftPanel(
              icon: Icons.album_rounded,
              assetIcon: AppIconAssets.esCancion,
              title: 'Banda sonora',
              body: '${summary.songCount} canciones elegidas para fotos.',
            ),
          ],
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _PhotoSlide extends StatelessWidget {
  const _PhotoSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final photo = summary.featuredPhoto;

    return _RecapSlideFrame(
      accent: _RecapPalette.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SlideEyebrow('FOTO DESTACADA'),
          const SizedBox(height: 18),
          Text(
            photo == null
                ? 'Aun no hay foto para elegir.'
                : 'Nuestra foto favorita.',
            style: _RecapTypography.title(context),
          ),
          const SizedBox(height: 14),
          Text(
            photo == null
                ? 'Cuando guardes fotos en el calendario, el recap elegira una automaticamente.'
                : DateFormat('EEEE d MMMM yyyy', 'es').format(photo.date),
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 22),
          Expanded(
            child: _FeaturedPhotoPanel(
              client: summary.client,
              photoBucketId: photo?.photoBucketId,
              photoPath: photo?.photoPath,
            ),
          ),
          const SizedBox(height: 18),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _MemoryPulseSlide extends StatelessWidget {
  const _MemoryPulseSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final remembered = summary.mostRememberedDay;

    return _RecapSlideFrame(
      accent: _RecapPalette.rose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const _SlideEyebrow('PULSO DEL RECUERDO'),
          const SizedBox(height: 18),
          if (remembered == null)
            Text(
              'Todavia no hay un dia ganador.',
              style: _RecapTypography.title(context),
            )
          else
            Text(
              DateFormat('d MMMM yyyy', 'es').format(remembered.date),
              style: _RecapTypography.title(context),
            ),
          const SizedBox(height: 14),
          Text(
            remembered == null
                ? 'Cuando abrais fotos del calendario, el recap sabra cual volvio mas veces.'
                : '${remembered.count} visitas a esa foto. Fue el dia mas recordado.',
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 26),
          _SoftPanel(
            icon: Icons.timeline_rounded,
            assetIcon: AppIconAssets.recap,
            title: 'Racha de recuerdos',
            body: summary.memoryStreakLabel,
            footer: summary.memoryStreakDetail,
          ),
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _BestOfSlide extends StatelessWidget {
  const _BestOfSlide({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    final favoritePlan = summary.featuredPlan;
    final photographedPlan = summary.mostPhotographedPlan;
    final intenseMonth = summary.mostIntenseMonth;

    return _RecapSlideFrame(
      accent: _RecapPalette.moss,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const _SlideEyebrow('LO MAS NUESTRO'),
          const SizedBox(height: 18),
          Text(
            intenseMonth == null ? 'Aun falta volumen.' : intenseMonth.label,
            style: _RecapTypography.title(context),
          ),
          const SizedBox(height: 14),
          Text(
            intenseMonth == null
                ? 'El mes mas intenso saldra cuando haya planes, fotos o canciones.'
                : '${intenseMonth.score} momentos entre planes, fotos y canciones.',
            style: _RecapTypography.body(context),
          ),
          const SizedBox(height: 26),
          _SoftPanel(
            icon: Icons.favorite_rounded,
            assetIcon: AppIconAssets.recap,
            title: 'Plan favorito',
            body: favoritePlan?.title ?? 'Sin plan favorito todavia',
            footer: favoritePlan == null
                ? 'Se mide por visitas al detalle del plan.'
                : summary.favoritePlanVisitsLabel,
          ),
          const SizedBox(height: 20),
          _SoftPanel(
            icon: Icons.photo_camera_back_rounded,
            assetIcon: AppIconAssets.esImagen,
            title: 'Plan mas fotografiado',
            body: photographedPlan?.event.title ?? 'Sin fotos de plan',
            footer: photographedPlan == null
                ? 'Cuenta fotos del evento y fotos del calendario asociadas.'
                : '${photographedPlan.photoCount} fotos del plan.',
          ),
          const Spacer(),
          const _SlideHint(),
        ],
      ),
    );
  }
}

class _FinalSlide extends StatelessWidget {
  const _FinalSlide({
    required this.summary,
  });

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    return _RecapSlideFrame(
      accent: _RecapPalette.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Spacer(),
          const _SlideEyebrow('QUEDA GUARDADO'),
          const SizedBox(height: 18),
          Text(
            'Un pedacito mas de nuestra historia.',
            style: _RecapTypography.title(context),
          ),
          const SizedBox(height: 26),
          _RecapStatsGrid(summary: summary),
          const Spacer(),
        ],
      ),
    );
  }
}

class _RecapSlideFrame extends StatelessWidget {
  const _RecapSlideFrame({
    required this.accent,
    required this.child,
  });

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        _RecapBackdrop(accent: accent),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 66, 16, 52),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width =
                    constraints.maxWidth > 620 ? 620.0 : constraints.maxWidth;
                return Center(
                  child: SizedBox(
                    width: width,
                    height: constraints.maxHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _RecapPalette.paper,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _RecapPalette.paperSoft.withValues(alpha: .78),
                          width: 1,
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x245A3425),
                            blurRadius: 22,
                            offset: Offset(0, 12),
                          ),
                          BoxShadow(
                            color: Color(0x88FFFFFF),
                            blurRadius: 2,
                            offset: Offset(-1, -1),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Stack(
                          children: <Widget>[
                            Positioned.fill(
                              child: Image.asset(
                                'assets/images/PaperTexture.png',
                                fit: BoxFit.cover,
                                opacity:
                                    const AlwaysStoppedAnimation<double>(.62),
                                errorBuilder: (_, __, ___) =>
                                    const DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: _RecapPalette.paper,
                                  ),
                                ),
                              ),
                            ),
                            const Positioned.fill(
                              child: CustomPaint(
                                painter: _RecapPaperTexturePainter(),
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _RecapSheetEdgePainter(
                                    accent: accent,
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 26, 24, 24),
                                child: child,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _RecapBackdrop extends StatelessWidget {
  const _RecapBackdrop({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  _RecapPalette.paperSoft,
                  Color(0xFFF4E8D2),
                  Color(0xFFE8D5B8),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.42),
            errorBuilder: (_, __, ___) => const SizedBox.expand(),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: _RecapBackdropPainter(accent: accent),
          ),
        ),
      ],
    );
  }
}

class _RecapBackdropPainter extends CustomPainter {
  const _RecapBackdropPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final washPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          accent.withValues(alpha: .10),
          Colors.transparent,
          _RecapPalette.caramel.withValues(alpha: .12),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, washPaint);

    final linePaint = Paint()
      ..color = _RecapPalette.gold.withValues(alpha: .14)
      ..strokeWidth = .8;
    for (var i = 0; i < 9; i++) {
      final y = size.height * (i + 1) / 10;
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 18), linePaint);
    }

    final sidePaint = Paint()..color = accent.withValues(alpha: .09);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * .08, size.height),
      sidePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * .92, 0, size.width * .08, size.height),
      sidePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RecapBackdropPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _RecapSheetEdgePainter extends CustomPainter {
  const _RecapSheetEdgePainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final borderPaint = Paint()
      ..color = _RecapPalette.border.withValues(alpha: .72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(
      Rect.fromLTWH(8, 8, size.width - 16, size.height - 16),
      borderPaint,
    );

    final accentPaint = Paint()
      ..color = accent.withValues(alpha: .68)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const corner = 24.0;
    canvas
      ..drawLine(
          const Offset(18, 18), const Offset(18 + corner, 18), accentPaint)
      ..drawLine(
          const Offset(18, 18), const Offset(18, 18 + corner), accentPaint)
      ..drawLine(Offset(size.width - 18, size.height - 18),
          Offset(size.width - 18 - corner, size.height - 18), accentPaint)
      ..drawLine(Offset(size.width - 18, size.height - 18),
          Offset(size.width - 18, size.height - 18 - corner), accentPaint);
  }

  @override
  bool shouldRepaint(covariant _RecapSheetEdgePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _RecapPaperTexturePainter extends CustomPainter {
  const _RecapPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x12A96E52);
    final linePaint = Paint()
      ..color = const Color(0x10C9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 92; i++) {
      final dx = (i * 47.0) % size.width;
      final dy = (i * 83.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .62 : .36, speckPaint);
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

class _RecapRealMapPanel extends StatefulWidget {
  const _RecapRealMapPanel({required this.places});

  final List<_RecapMapPlace> places;

  @override
  State<_RecapRealMapPanel> createState() => _RecapRealMapPanelState();
}

class _RecapRealMapPanelState extends State<_RecapRealMapPanel> {
  GoogleMapController? _controller;
  BitmapDescriptor? _markerIcon;

  @override
  void initState() {
    super.initState();
    _loadMarkerIcon();
  }

  @override
  void didUpdateWidget(covariant _RecapRealMapPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mapPlaceSignature(oldWidget.places) !=
        _mapPlaceSignature(widget.places)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitToPlaces());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _loadMarkerIcon() async {
    try {
      final icon = await _recapMapPinDescriptor(
        fillColor: _RecapPalette.moss,
        ringColor: _RecapPalette.gold,
        centerColor: _RecapPalette.paperSoft,
        glyphColor: _RecapPalette.leatherDark,
      );
      if (mounted) {
        setState(() => _markerIcon = icon);
      }
    } catch (_) {}
  }

  Future<void> _fitToPlaces() async {
    final controller = _controller;
    final places = widget.places;
    if (controller == null || places.isEmpty) {
      return;
    }
    try {
      if (places.length == 1) {
        await controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: places.first.position, zoom: 13),
          ),
        );
        return;
      }
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(_recapBoundsFor(places), 52),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final markers = _recapMarkersFor(widget.places, _markerIcon);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paperSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _RecapPalette.border, width: 1.1),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              GoogleMap(
                initialCameraPosition: _recapInitialCameraFor(widget.places),
                style: _recapMapStyleJson,
                markers: markers,
                minMaxZoomPreference: const MinMaxZoomPreference(2.5, 18),
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                scrollGesturesEnabled: false,
                zoomGesturesEnabled: false,
                buildingsEnabled: false,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                compassEnabled: false,
                onMapCreated: (controller) {
                  _controller = controller;
                  WidgetsBinding.instance
                      .addPostFrameCallback((_) => _fitToPlaces());
                },
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: Image.asset(
                    'assets/images/PaperTexture.png',
                    fit: BoxFit.cover,
                    opacity: const AlwaysStoppedAnimation<double>(.16),
                    errorBuilder: (_, __, ___) => const SizedBox.expand(),
                  ),
                ),
              ),
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _RecapRealMapAgingPainter()),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: _RealMapLegend(places: widget.places),
              ),
              if (widget.places.isEmpty)
                const Positioned.fill(
                  child: _EmptyRecapMapOverlay(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RealMapLegend extends StatelessWidget {
  const _RealMapLegend({required this.places});

  final List<_RecapMapPlace> places;

  @override
  Widget build(BuildContext context) {
    if (places.isEmpty) {
      return const SizedBox.shrink();
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paper.withValues(alpha: .9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _RecapPalette.border.withValues(alpha: .72)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: <Widget>[
            const AppAssetIcon(
              AppIconAssets.precisionUbicacion,
              size: 22,
              fallback: Icon(
                Icons.place_rounded,
                color: _RecapPalette.caramel,
                size: 22,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                places
                    .take(3)
                    .map((place) => '${place.label} (${place.count})')
                    .join('  /  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _RecapPalette.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecapMapOverlay extends StatelessWidget {
  const _EmptyRecapMapOverlay();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paperSoft.withValues(alpha: .42),
      ),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: _RecapPalette.paper.withValues(alpha: .9),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _RecapPalette.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const AppAssetIcon(
                AppIconAssets.viaje,
                size: 28,
                fallback: Icon(
                  Icons.map_rounded,
                  color: _RecapPalette.caramel,
                  size: 28,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'Faltan planes con posicion en mapa.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _RecapPalette.textPrimary,
                        fontWeight: FontWeight.w900,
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

class _RecapRealMapAgingPainter extends CustomPainter {
  const _RecapRealMapAgingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final washPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0x20FFF8EA),
          Color(0x24C9A45C),
          Color(0x16A96E52),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, washPaint);

    final linePaint = Paint()
      ..color = _RecapPalette.caramel.withValues(alpha: .08)
      ..strokeWidth = .8;
    for (var i = 0; i < 10; i++) {
      final y = size.height * i / 10;
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 4), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ignore: unused_element
class _RecapMapPanel extends StatelessWidget {
  const _RecapMapPanel({required this.places});

  final List<_RecapLeader> places;

  @override
  Widget build(BuildContext context) {
    final visiblePlaces = places.take(6).toList();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paperSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _RecapPalette.border, width: 1.1),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CustomPaint(
              painter: _RecapMapPainter(
                pinCount: visiblePlaces.length,
                hasPlaces: places.isNotEmpty,
              ),
            ),
            if (visiblePlaces.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const AppAssetIcon(
                        AppIconAssets.viaje,
                        size: 46,
                        fallback: Icon(
                          Icons.map_rounded,
                          color: _RecapPalette.caramel,
                          size: 44,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'El mapa se dibujara con vuestros sitios.',
                        textAlign: TextAlign.center,
                        style: _RecapTypography.body(context),
                      ),
                    ],
                  ),
                ),
              )
            else
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final positions = _mapPinPositions(
                      visiblePlaces.length,
                      Size(constraints.maxWidth, constraints.maxHeight),
                    );
                    return Stack(
                      children: <Widget>[
                        for (var i = 0; i < visiblePlaces.length; i++)
                          Positioned(
                            left: positions[i].dx - 18,
                            top: positions[i].dy - 33,
                            child: _MapPin(
                              place: visiblePlaces[i],
                              index: i,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: _MapLegend(places: visiblePlaces),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({
    required this.place,
    required this.index,
  });

  final _RecapLeader place;
  final int index;

  @override
  Widget build(BuildContext context) {
    final important = index == 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (important)
          Container(
            constraints: const BoxConstraints(maxWidth: 118),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: _RecapPalette.paper.withValues(alpha: .94),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: _RecapPalette.border),
            ),
            child: Text(
              place.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: _RecapPalette.leatherDark,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
            ),
          ),
        if (important) const SizedBox(height: 4),
        Container(
          width: important ? 34 : 28,
          height: important ? 34 : 28,
          decoration: BoxDecoration(
            color: important ? _RecapPalette.caramel : _RecapPalette.paper,
            shape: BoxShape.circle,
            border: Border.all(
              color: important ? _RecapPalette.leatherDark : _RecapPalette.gold,
              width: important ? 1.5 : 1,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: AppAssetIcon(
            AppIconAssets.precisionUbicacion,
            size: important ? 20 : 17,
            fallback: Icon(
              Icons.place_rounded,
              color:
                  important ? _RecapPalette.paperSoft : _RecapPalette.caramel,
              size: important ? 20 : 17,
            ),
          ),
        ),
      ],
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.places});

  final List<_RecapLeader> places;

  @override
  Widget build(BuildContext context) {
    if (places.isEmpty) {
      return const SizedBox.shrink();
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paper.withValues(alpha: .9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _RecapPalette.border.withValues(alpha: .72)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: <Widget>[
            const AppAssetIcon(
              AppIconAssets.viaje,
              size: 22,
              fallback: Icon(
                Icons.explore_rounded,
                color: _RecapPalette.caramel,
                size: 22,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                places
                    .take(3)
                    .map((place) => '${place.label} (${place.count})')
                    .join('  /  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _RecapPalette.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecapMapPainter extends CustomPainter {
  const _RecapMapPainter({
    required this.pinCount,
    required this.hasPlaces,
  });

  final int pinCount;
  final bool hasPlaces;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final background = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFFFFFAED),
          Color(0xFFF0E5CF),
          Color(0xFFE4D3B4),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, background);

    final waterPaint = Paint()
      ..color = _RecapPalette.moss.withValues(alpha: .18);
    final waterPath = Path()
      ..moveTo(size.width * .64, 0)
      ..cubicTo(
        size.width * .54,
        size.height * .18,
        size.width * .88,
        size.height * .27,
        size.width * .74,
        size.height * .48,
      )
      ..cubicTo(
        size.width * .62,
        size.height * .67,
        size.width * .85,
        size.height * .78,
        size.width * .70,
        size.height,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(waterPath, waterPaint);

    final districtPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = _RecapPalette.gold.withValues(alpha: .24);
    for (var i = 0; i < 6; i++) {
      final x = size.width * (i + 1) / 7;
      canvas.drawLine(Offset(x, 0), Offset(x - 24, size.height), districtPaint);
    }
    for (var i = 0; i < 5; i++) {
      final y = size.height * (i + 1) / 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 18), districtPaint);
    }

    final routePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _RecapPalette.caramel.withValues(alpha: hasPlaces ? .36 : .16);
    final route = Path()
      ..moveTo(size.width * .13, size.height * .72)
      ..cubicTo(
        size.width * .26,
        size.height * .55,
        size.width * .18,
        size.height * .28,
        size.width * .42,
        size.height * .35,
      )
      ..cubicTo(
        size.width * .60,
        size.height * .40,
        size.width * .54,
        size.height * .67,
        size.width * .82,
        size.height * .58,
      );
    canvas.drawPath(route, routePaint);

    final routeHighlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = _RecapPalette.paperSoft.withValues(alpha: .62);
    canvas.drawPath(route, routeHighlight);

    final positions = _mapPinPositions(pinCount, size);
    if (positions.length > 1) {
      final connectionPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = _RecapPalette.leatherDark.withValues(alpha: .18);
      final connection = Path()..moveTo(positions.first.dx, positions.first.dy);
      for (final position in positions.skip(1)) {
        connection.lineTo(position.dx, position.dy);
      }
      canvas.drawPath(connection, connectionPaint);
    }

    final speckPaint = Paint()
      ..color = _RecapPalette.leatherDark.withValues(alpha: .08);
    for (var i = 0; i < 52; i++) {
      final dx = (i * 61.0) % size.width;
      final dy = (i * 37.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .52 : .34, speckPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RecapMapPainter oldDelegate) {
    return oldDelegate.pinCount != pinCount ||
        oldDelegate.hasPlaces != hasPlaces;
  }
}

List<Offset> _mapPinPositions(int count, Size size) {
  if (count <= 0 || size.width <= 0 || size.height <= 0) {
    return const <Offset>[];
  }
  const ratios = <Offset>[
    Offset(.28, .32),
    Offset(.64, .28),
    Offset(.48, .56),
    Offset(.78, .62),
    Offset(.22, .68),
    Offset(.58, .78),
  ];
  return ratios
      .take(count)
      .map((ratio) => Offset(size.width * ratio.dx, size.height * ratio.dy))
      .toList();
}

class _RecapStatsGrid extends StatelessWidget {
  const _RecapStatsGrid({required this.summary});

  final _RecapSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _StatPill(
                value: '${summary.completedPlanCount}',
                label: 'planes hechos',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child:
                  _StatPill(value: '${summary.placeCount}', label: 'lugares'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatPill(value: '${summary.photoCount}', label: 'fotos'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatPill(
                value: '${summary.songCount}',
                label: 'canciones',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _LeaderList extends StatelessWidget {
  const _LeaderList({required this.leaders});

  final List<_RecapLeader> leaders;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: leaders
          .map(
            (leader) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${leader.label} - ${leader.count} planes',
                style: _RecapTypography.body(context),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _SoftPanel extends StatelessWidget {
  const _SoftPanel({
    required this.icon,
    required this.title,
    required this.body,
    this.footer,
    this.assetIcon,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? footer;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          height: 1,
          color: _RecapPalette.border.withValues(alpha: .88),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            assetIcon == null
                ? Icon(icon, color: _RecapPalette.caramel, size: 30)
                : AppAssetIcon(
                    assetIcon!,
                    size: 34,
                    fallback: Icon(
                      icon,
                      color: _RecapPalette.caramel,
                      size: 30,
                    ),
                  ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: _RecapPalette.caramel,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0,
                        ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    body,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cormorantGaramond(
                      color: _RecapPalette.textPrimary,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                  if (footer != null && footer!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 7),
                    Text(
                      footer!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _RecapPalette.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.cormorantGaramond(
            color: _RecapPalette.leatherDark,
            fontSize: 40,
            fontWeight: FontWeight.w700,
            height: .86,
          ),
        ),
        const SizedBox(height: 7),
        Container(
          width: 30,
          height: 1,
          color: _RecapPalette.gold.withValues(alpha: .72),
        ),
        const SizedBox(height: 7),
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _RecapPalette.caramel,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
        ),
      ],
    );
  }
}

class _HugeNumber extends StatelessWidget {
  const _HugeNumber({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 122,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$value',
              style: GoogleFonts.cormorantGaramond(
                color: _RecapPalette.leatherDark,
                fontSize: 138,
                fontWeight: FontWeight.w700,
                height: .86,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideEyebrow extends StatelessWidget {
  const _SlideEyebrow(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: _RecapPalette.caramel,
            fontWeight: FontWeight.w900,
            letterSpacing: 0,
          ),
    );
  }
}

class _SlideHint extends StatelessWidget {
  const _SlideHint();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          'Desliza',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _RecapPalette.textSecondary,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(width: 6),
        const AppAssetIcon(
          AppIconAssets.flechaMenuHome,
          size: 17,
          fallback: Icon(
            Icons.arrow_forward_rounded,
            color: _RecapPalette.caramel,
            size: 17,
          ),
        ),
      ],
    );
  }
}

class _RecapDots extends StatelessWidget {
  const _RecapDots({
    required this.currentIndex,
    required this.total,
  });

  final int currentIndex;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(total, (index) {
          final active = index == currentIndex;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: active ? 20 : 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: active
                  ? _RecapPalette.leatherDark
                  : _RecapPalette.caramel.withValues(alpha: .34),
              borderRadius: BorderRadius.circular(99),
            ),
          );
        }),
      ),
    );
  }
}

class _PhotoFallbackBackground extends StatelessWidget {
  const _PhotoFallbackBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          'assets/images/PaperTexture.png',
          fit: BoxFit.cover,
          opacity: const AlwaysStoppedAnimation<double>(.62),
          errorBuilder: (_, __, ___) => const DecoratedBox(
            decoration: BoxDecoration(color: _RecapPalette.paperSoft),
          ),
        ),
        Center(
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: _RecapPalette.leatherDark,
              borderRadius: BorderRadius.circular(14),
              image: const DecorationImage(
                image: AssetImage('assets/images/LeatherBackground.png'),
                fit: BoxFit.cover,
                opacity: .72,
              ),
            ),
            child: const AppAssetIcon(
              AppIconAssets.esImagen,
              size: 34,
              fallback: Icon(
                Icons.photo_library_rounded,
                color: _RecapPalette.paperSoft,
                size: 34,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FeaturedPhotoPanel extends StatelessWidget {
  const _FeaturedPhotoPanel({
    required this.client,
    required this.photoBucketId,
    required this.photoPath,
  });

  final SupabaseClient client;
  final String? photoBucketId;
  final String? photoPath;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _RecapPalette.paperSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _RecapPalette.border, width: 1.2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 14,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: photoPath == null || photoPath!.isEmpty
            ? const _PhotoFallbackBackground()
            : Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CalendarPrivateImage(
                    client: client,
                    bucketId:
                        photoBucketId ?? SupabaseTables.calendarDayPhotosBucket,
                    objectPath: photoPath!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const _PhotoFallbackBackground(),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.transparent,
                          _RecapPalette.leatherDark.withValues(alpha: .2),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _RecapTypography {
  const _RecapTypography._();

  static TextStyle hero(BuildContext context) {
    return GoogleFonts.cormorantGaramond(
      color: _RecapPalette.textPrimary,
      fontSize: 58,
      fontWeight: FontWeight.w700,
      height: .9,
      letterSpacing: 0,
    );
  }

  static TextStyle title(BuildContext context) {
    return GoogleFonts.cormorantGaramond(
      color: _RecapPalette.textPrimary,
      fontSize: 44,
      fontWeight: FontWeight.w700,
      height: .94,
      letterSpacing: 0,
    );
  }

  static TextStyle body(BuildContext context) {
    return Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _RecapPalette.textSecondary,
              fontWeight: FontWeight.w800,
              height: 1.22,
            ) ??
        const TextStyle(color: _RecapPalette.textSecondary);
  }
}

class _RecapPalette {
  const _RecapPalette._();

  static const leatherDark = Color(0xFF3A2118);
  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const border = Color(0xFFE5D4B8);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const moss = Color(0xFF5E8576);
  static const rose = Color(0xFFC86D50);
  static const textPrimary = Color(0xFF2E211B);
  static const textSecondary = Color(0xFF8A7B70);
}

class _RecapSummary {
  const _RecapSummary({
    required this.client,
    required this.scope,
    required this.title,
    required this.subtitle,
    required this.scopeLabel,
    required this.memories,
    required this.completedPlans,
    required this.placeLeaders,
    required this.photoPlaceLeaders,
    required this.artistLeaders,
    required this.featuredPhoto,
    required this.featuredPlan,
    required this.favoritePlanViewCount,
    required this.mostRememberedDay,
    required this.mostIntenseMonth,
    required this.longestMemoryStreak,
    required this.mostPhotographedPlan,
  });

  final SupabaseClient client;
  final CalendarRecapScope scope;
  final String title;
  final String subtitle;
  final String scopeLabel;
  final List<_RecapMemory> memories;
  final List<_RecapEvent> completedPlans;
  final List<_RecapLeader> placeLeaders;
  final List<_RecapLeader> photoPlaceLeaders;
  final List<_RecapLeader> artistLeaders;
  final _RecapMemory? featuredPhoto;
  final _RecapEvent? featuredPlan;
  final int favoritePlanViewCount;
  final _RememberedDay? mostRememberedDay;
  final _IntenseMonth? mostIntenseMonth;
  final _MemoryStreak longestMemoryStreak;
  final _PhotographedPlan? mostPhotographedPlan;

  int get completedPlanCount => completedPlans.length;

  int get photoCount => memories.where((memory) => memory.hasPhoto).length;

  int get songCount =>
      memories.where((memory) => memory.songTitle != null).length;

  int get placeCount => completedPlans
      .map((event) => event.location)
      .whereType<String>()
      .map(_normalizedCounterKey)
      .where((value) => value.isNotEmpty)
      .toSet()
      .length;

  List<_RecapMapPlace> get mapPlaces {
    final counters = <String, _MapCounterValue>{};
    for (final event in completedPlans) {
      final position = event.position;
      if (position == null) {
        continue;
      }
      final location = _trimmedOrNull(event.location) ?? event.title;
      final key = _normalizedCounterKey(location);
      if (key.isEmpty) {
        continue;
      }
      final counter = counters[key];
      if (counter == null) {
        counters[key] = _MapCounterValue(
          label: location,
          count: 1,
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } else {
        counter.count += 1;
      }
    }
    final places = counters.values
        .map(
          (counter) => _RecapMapPlace(
            label: counter.label,
            count: counter.count,
            latitude: counter.latitude,
            longitude: counter.longitude,
          ),
        )
        .toList()
      ..sort((a, b) {
        final countCompare = b.count.compareTo(a.count);
        if (countCompare != 0) {
          return countCompare;
        }
        return a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });
    return places;
  }

  String get placeLeaderLabel {
    if (placeLeaders.isEmpty) {
      return 'Sin lugar destacado';
    }
    return placeLeaders.map((leader) => leader.label).join(', ');
  }

  String get photoPlaceLeaderLabel {
    if (photoPlaceLeaders.isEmpty) {
      return 'Sin lugar fotografiado';
    }
    return photoPlaceLeaders.map((leader) => leader.label).join(', ');
  }

  String get artistLeaderLabel {
    if (artistLeaders.isEmpty) {
      return 'Sin artista destacado';
    }
    return artistLeaders.map((leader) => leader.label).join(', ');
  }

  String get favoritePlanVisitsLabel {
    if (favoritePlanViewCount <= 0) {
      return 'Se medira por las visitas al detalle del plan.';
    }
    return favoritePlanViewCount == 1
        ? '1 visita al detalle.'
        : '$favoritePlanViewCount visitas al detalle.';
  }

  String get memoryStreakLabel {
    if (longestMemoryStreak.length <= 0) {
      return 'Sin racha todavia';
    }
    return longestMemoryStreak.length == 1
        ? '1 dia seguido'
        : '${longestMemoryStreak.length} dias seguidos';
  }

  String get memoryStreakDetail {
    if (longestMemoryStreak.length <= 0) {
      return 'Cuenta dias consecutivos con foto, cancion o nota.';
    }
    if (longestMemoryStreak.start == longestMemoryStreak.end) {
      return DateFormat('d MMM yyyy', 'es').format(longestMemoryStreak.start);
    }
    return '${DateFormat('d MMM', 'es').format(longestMemoryStreak.start)} - ${DateFormat('d MMM yyyy', 'es').format(longestMemoryStreak.end)}';
  }

  static _RecapSummary fromRows({
    required SupabaseClient client,
    required DateTime visibleMonth,
    required CalendarRecapScope scope,
    required List<Map<String, dynamic>> memoryRows,
    required List<Map<String, dynamic>> eventRows,
    required List<Map<String, dynamic>> interactionRows,
    required List<Map<String, dynamic>> eventPhotoRows,
  }) {
    final period = _RecapPeriod.from(visibleMonth: visibleMonth, scope: scope);
    final planViews = _interactionCounts(
      interactionRows,
      targetType: 'plan_detail',
    );
    final photoViews = _interactionCounts(
      interactionRows,
      targetType: 'day_photo',
    );
    final memories = memoryRows
        .map(_RecapMemory.fromMap)
        .whereType<_RecapMemory>()
        .where((memory) => period.includesDate(memory.date))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final events = eventRows
        .map(_RecapEvent.fromMap)
        .whereType<_RecapEvent>()
        .where(period.includesEvent)
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final eventPhotos = eventPhotoRows
        .map(_RecapEventPhoto.fromMap)
        .whereType<_RecapEventPhoto>()
        .where((photo) => period.includesDate(photo.effectiveDate))
        .toList();
    final today = DateTime.now();
    final completedPlans = events
        .where((event) => event.isDoneBy(today))
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final photoCandidates = memories.where((memory) => memory.hasPhoto).toList()
      ..sort((a, b) {
        final dateCompare = a.date.compareTo(b.date);
        if (dateCompare != 0) {
          return dateCompare;
        }
        return (a.photoPath ?? '').compareTo(b.photoPath ?? '');
      });
    final featuredPlan = _pickMostVisited(
      completedPlans,
      (event) => planViews[event.id] ?? 0,
      fallbackSeedKey: '${period.seedKey}-plan',
    );
    final featuredPhoto = _pickMostVisited(
      photoCandidates,
      (memory) => photoViews[memory.targetId] ?? 0,
      fallbackSeedKey: '${period.seedKey}-photo',
    );

    return _RecapSummary(
      client: client,
      scope: scope,
      title: period.title,
      subtitle: period.subtitle,
      scopeLabel: period.scopeLabel,
      memories: memories,
      completedPlans: completedPlans,
      placeLeaders: _leadersFor(
        completedPlans.map((event) => event.location).whereType<String>(),
      ),
      photoPlaceLeaders: _photoPlaceLeaders(
        completedPlans: completedPlans,
        memories: memories,
        eventPhotos: eventPhotos,
      ),
      artistLeaders: _leadersFor(
        memories.map((memory) => memory.songArtist).whereType<String>(),
      ),
      featuredPhoto: featuredPhoto,
      featuredPlan: featuredPlan,
      favoritePlanViewCount:
          featuredPlan == null ? 0 : planViews[featuredPlan.id] ?? 0,
      mostRememberedDay: _mostRememberedDay(photoCandidates, photoViews),
      mostIntenseMonth: _mostIntenseMonth(
        completedPlans: completedPlans,
        memories: memories,
      ),
      longestMemoryStreak: _longestMemoryStreak(memories),
      mostPhotographedPlan: _mostPhotographedPlan(
        completedPlans: completedPlans,
        memories: memories,
        eventPhotos: eventPhotos,
      ),
    );
  }
}

class _RecapPeriod {
  const _RecapPeriod({
    required this.scope,
    required this.start,
    required this.end,
    required this.title,
    required this.subtitle,
    required this.scopeLabel,
    required this.seedKey,
  });

  final CalendarRecapScope scope;
  final DateTime? start;
  final DateTime? end;
  final String title;
  final String subtitle;
  final String scopeLabel;
  final String seedKey;

  factory _RecapPeriod.from({
    required DateTime visibleMonth,
    required CalendarRecapScope scope,
  }) {
    final now = DateTime.now();
    switch (scope) {
      case CalendarRecapScope.month:
        final monthStart = DateTime(visibleMonth.year, visibleMonth.month);
        final monthEnd = DateTime(visibleMonth.year, visibleMonth.month + 1, 0);
        final monthName =
            _capitalized(DateFormat('MMMM', 'es').format(monthStart));
        return _RecapPeriod(
          scope: scope,
          start: monthStart,
          end: monthEnd,
          title: 'Nuestro $monthName',
          subtitle:
              'El recap de ${DateFormat('MMMM yyyy', 'es').format(monthStart)}.',
          scopeLabel: 'Recap del mes',
          seedKey: 'month-${visibleMonth.year}-${visibleMonth.month}',
        );
      case CalendarRecapScope.year:
        final yearStart = DateTime(visibleMonth.year);
        final yearEnd = DateTime(visibleMonth.year, 12, 31);
        final currentYear = visibleMonth.year == now.year;
        return _RecapPeriod(
          scope: scope,
          start: yearStart,
          end: yearEnd,
          title: currentYear
              ? 'Nuestro ${visibleMonth.year}'
              : 'Nuestro año ${visibleMonth.year}',
          subtitle: currentYear
              ? 'Lo que llevamos guardado este año.'
              : 'Todo lo que quedo guardado durante ${visibleMonth.year}.',
          scopeLabel:
              currentYear ? 'Recap del año hasta ahora' : 'Recap del año',
          seedKey: 'year-${visibleMonth.year}',
        );
      case CalendarRecapScope.allTime:
        return const _RecapPeriod(
          scope: CalendarRecapScope.allTime,
          start: null,
          end: null,
          title: 'Nuestro recap',
          subtitle: 'Todo lo que habeis ido guardando juntos.',
          scopeLabel: 'Recap general',
          seedKey: 'all-time',
        );
    }
  }

  bool includesDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final periodStart = start;
    final periodEnd = end;
    if (periodStart != null && normalized.isBefore(periodStart)) {
      return false;
    }
    if (periodEnd != null && normalized.isAfter(periodEnd)) {
      return false;
    }
    return true;
  }

  bool includesEvent(_RecapEvent event) {
    final periodStart = start;
    final periodEnd = end;
    if (periodStart == null || periodEnd == null) {
      return true;
    }
    return !event.startDate.isAfter(periodEnd) &&
        !event.effectiveEndDate.isBefore(periodStart);
  }
}

class _RecapMemory {
  const _RecapMemory({
    required this.date,
    required this.photoBucketId,
    required this.photoPath,
    required this.note,
    required this.songTitle,
    required this.songArtist,
  });

  final DateTime date;
  final String? photoBucketId;
  final String? photoPath;
  final String? note;
  final String? songTitle;
  final String? songArtist;

  bool get hasPhoto => photoPath != null && photoPath!.isNotEmpty;
  bool get hasSong => songTitle != null && songTitle!.isNotEmpty;
  bool get hasAnyMemory => hasPhoto || hasSong || note != null;

  String get targetId => DateFormat('yyyy-MM-dd').format(date);

  static _RecapMemory? fromMap(Map<String, dynamic> row) {
    final date = _parseDate(row['memory_date']);
    if (date == null) {
      return null;
    }
    return _RecapMemory(
      date: DateTime(date.year, date.month, date.day),
      photoBucketId: _trimmedOrNull(row['photo_bucket_id'] as String?),
      photoPath: _trimmedOrNull(row['photo_path'] as String?),
      note: _trimmedOrNull(row['memory_note'] as String?),
      songTitle: _trimmedOrNull(row['song_title'] as String?),
      songArtist: _trimmedOrNull(row['song_artist'] as String?),
    );
  }
}

class _RecapEventPhoto {
  const _RecapEventPhoto({
    required this.eventId,
    required this.photoPath,
    required this.effectiveDate,
  });

  final String eventId;
  final String photoPath;
  final DateTime effectiveDate;

  static _RecapEventPhoto? fromMap(Map<String, dynamic> row) {
    final eventId = _trimmedOrNull(row['event_id'] as String?);
    final photoPath = _trimmedOrNull(row['photo_path'] as String?);
    final date = _parseDate(row['photo_date']) ?? _parseDate(row['created_at']);
    if (eventId == null || photoPath == null || date == null) {
      return null;
    }
    return _RecapEventPhoto(
      eventId: eventId,
      photoPath: photoPath,
      effectiveDate: DateTime(date.year, date.month, date.day),
    );
  }
}

class _RecapEvent {
  const _RecapEvent({
    required this.id,
    required this.title,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.planStatusKey,
    required this.startDate,
    required this.endDate,
    required this.sourceKey,
  });

  final String id;
  final String title;
  final String? location;
  final double? latitude;
  final double? longitude;
  final String? planStatusKey;
  final DateTime startDate;
  final DateTime? endDate;
  final String? sourceKey;

  LatLng? get position {
    final lat = latitude;
    final lng = longitude;
    if (lat == null || lng == null) {
      return null;
    }
    return LatLng(lat, lng);
  }

  DateTime get effectiveEndDate {
    final parsedEndDate = endDate;
    if (parsedEndDate == null || parsedEndDate.isBefore(startDate)) {
      return startDate;
    }
    return parsedEndDate;
  }

  String get detailLabel {
    final parts = <String>[
      DateFormat('d MMM yyyy', 'es').format(startDate),
      if (location != null) location!,
    ];
    return parts.join(' - ');
  }

  bool get _isCountdownEvent =>
      sourceKey != null && sourceKey!.startsWith('countdown_');

  bool get _isCancelled => planStatusKey == 'cancelado';

  bool containsDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return !normalized.isBefore(startDate) &&
        !normalized.isAfter(effectiveEndDate);
  }

  bool isDoneBy(DateTime today) {
    if (_isCountdownEvent || _isCancelled) {
      return false;
    }
    if (planStatusKey == 'completado') {
      return true;
    }
    final currentDay = DateTime(today.year, today.month, today.day);
    return effectiveEndDate.isBefore(currentDay.add(const Duration(days: 1)));
  }

  static _RecapEvent? fromMap(Map<String, dynamic> row) {
    final startDate = _parseDate(row['event_date']);
    if (startDate == null) {
      return null;
    }
    final sourceKey = _trimmedOrNull(row['source_key'] as String?);
    final rawNotes = row['notes'] as String?;
    final rawLocation = _trimmedOrNull(row['location'] as String?);
    return _RecapEvent(
      id: row['id'] as String? ?? '',
      title: _trimmedOrNull(row['title'] as String?) ?? 'Plan',
      location: rawLocation ?? _legacyLocationFromNotes(rawNotes),
      latitude: _doubleOrNull(row['latitude']),
      longitude: _doubleOrNull(row['longitude']),
      planStatusKey:
          _trimmedOrNull(row['plan_status'] as String?)?.toLowerCase(),
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      endDate: _parseDate(row['end_date']),
      sourceKey: sourceKey,
    );
  }
}

class _RememberedDay {
  const _RememberedDay({
    required this.date,
    required this.count,
  });

  final DateTime date;
  final int count;
}

class _IntenseMonth {
  const _IntenseMonth({
    required this.date,
    required this.score,
  });

  final DateTime date;
  final int score;

  String get label => _capitalized(DateFormat('MMMM yyyy', 'es').format(date));
}

class _MemoryStreak {
  const _MemoryStreak({
    required this.start,
    required this.end,
    required this.length,
  });

  final DateTime start;
  final DateTime end;
  final int length;

  static final empty = _MemoryStreak(
    start: DateTime.fromMillisecondsSinceEpoch(0),
    end: DateTime.fromMillisecondsSinceEpoch(0),
    length: 0,
  );
}

class _PhotographedPlan {
  const _PhotographedPlan({
    required this.event,
    required this.photoCount,
  });

  final _RecapEvent event;
  final int photoCount;
}

class _RecapLeader {
  const _RecapLeader({
    required this.label,
    required this.count,
  });

  final String label;
  final int count;
}

class _RecapMapPlace {
  const _RecapMapPlace({
    required this.label,
    required this.count,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final int count;
  final double latitude;
  final double longitude;

  LatLng get position => LatLng(latitude, longitude);
}

class _CounterValue {
  _CounterValue({
    required this.label,
    required this.count,
  });

  final String label;
  int count;
}

class _MapCounterValue {
  _MapCounterValue({
    required this.label,
    required this.count,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  int count;
  final double latitude;
  final double longitude;
}

Set<Marker> _recapMarkersFor(
  List<_RecapMapPlace> places,
  BitmapDescriptor? markerIcon,
) {
  return places
      .map(
        (place) => Marker(
          markerId: MarkerId(
            'recap_${_normalizedCounterKey(place.label)}_${place.latitude}_${place.longitude}',
          ),
          position: place.position,
          infoWindow: InfoWindow(
            title: place.label,
            snippet: place.count == 1
                ? '1 plan hecho'
                : '${place.count} planes hechos',
          ),
          icon: markerIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        ),
      )
      .toSet();
}

Future<BitmapDescriptor> _recapMapPinDescriptor({
  required Color fillColor,
  required Color ringColor,
  required Color centerColor,
  required Color glyphColor,
}) async {
  const markerPixels = 96;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final pinPath = _recapMapPinPath(const Size(96.0, 96.0));
  final shadowPath = pinPath.shift(const Offset(0.0, 5.0));

  canvas.drawPath(
    shadowPath,
    Paint()
      ..color = Colors.black.withValues(alpha: .22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  );
  canvas.drawPath(pinPath, Paint()..color = fillColor);
  canvas.drawPath(
    pinPath,
    Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5,
  );
  canvas.drawCircle(
    const Offset(48, 35),
    18,
    Paint()..color = centerColor.withValues(alpha: .94),
  );
  canvas.drawCircle(
    const Offset(48, 35),
    18,
    Paint()
      ..color = ringColor.withValues(alpha: .52)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5,
  );
  canvas.drawCircle(const Offset(48, 35), 5.8, Paint()..color = glyphColor);
  canvas.drawLine(
    const Offset(35, 35),
    const Offset(61, 35),
    Paint()
      ..color = glyphColor.withValues(alpha: .72)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round,
  );

  final image =
      await recorder.endRecording().toImage(markerPixels, markerPixels);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  final bytes = byteData?.buffer.asUint8List() ?? Uint8List(0);
  return BitmapDescriptor.bytes(bytes, width: 44, height: 44);
}

Path _recapMapPinPath(Size size) {
  final width = size.width;
  return Path()
    ..moveTo(width * .5, size.height * .91)
    ..cubicTo(width * .33, size.height * .66, width * .18, size.height * .55,
        width * .18, size.height * .38)
    ..cubicTo(width * .18, size.height * .17, width * .32, size.height * .07,
        width * .5, size.height * .07)
    ..cubicTo(width * .68, size.height * .07, width * .82, size.height * .17,
        width * .82, size.height * .38)
    ..cubicTo(width * .82, size.height * .55, width * .67, size.height * .66,
        width * .5, size.height * .91)
    ..close();
}

CameraPosition _recapInitialCameraFor(List<_RecapMapPlace> places) {
  if (places.isNotEmpty) {
    return CameraPosition(target: places.first.position, zoom: 7);
  }
  return const CameraPosition(target: LatLng(40.4168, -3.7038), zoom: 4.6);
}

LatLngBounds _recapBoundsFor(List<_RecapMapPlace> places) {
  final first = places.first.position;
  var minLat = first.latitude;
  var maxLat = first.latitude;
  var minLng = first.longitude;
  var maxLng = first.longitude;
  for (final place in places.skip(1)) {
    final position = place.position;
    minLat = minLat < position.latitude ? minLat : position.latitude;
    maxLat = maxLat > position.latitude ? maxLat : position.latitude;
    minLng = minLng < position.longitude ? minLng : position.longitude;
    maxLng = maxLng > position.longitude ? maxLng : position.longitude;
  }
  return LatLngBounds(
    southwest: LatLng(minLat, minLng),
    northeast: LatLng(maxLat, maxLng),
  );
}

String _mapPlaceSignature(List<_RecapMapPlace> places) {
  return places
      .map(
        (place) =>
            '${place.label}:${place.count}:${place.latitude}:${place.longitude}',
      )
      .join('|');
}

_RememberedDay? _mostRememberedDay(
  List<_RecapMemory> photoMemories,
  Map<String, int> photoViews,
) {
  _RememberedDay? best;
  for (final memory in photoMemories) {
    final count = photoViews[memory.targetId] ?? 0;
    if (count <= 0) {
      continue;
    }
    if (best == null ||
        count > best.count ||
        (count == best.count && memory.date.isBefore(best.date))) {
      best = _RememberedDay(date: memory.date, count: count);
    }
  }
  return best;
}

_IntenseMonth? _mostIntenseMonth({
  required List<_RecapEvent> completedPlans,
  required List<_RecapMemory> memories,
}) {
  final counts = <DateTime, int>{};
  void add(DateTime date, int amount) {
    if (amount <= 0) {
      return;
    }
    final month = DateTime(date.year, date.month);
    counts[month] = (counts[month] ?? 0) + amount;
  }

  for (final event in completedPlans) {
    add(event.startDate, 1);
  }
  for (final memory in memories) {
    add(memory.date, (memory.hasPhoto ? 1 : 0) + (memory.hasSong ? 1 : 0));
  }

  if (counts.isEmpty) {
    return null;
  }

  final ranked = counts.entries.toList()
    ..sort((a, b) {
      final countCompare = b.value.compareTo(a.value);
      if (countCompare != 0) {
        return countCompare;
      }
      return a.key.compareTo(b.key);
    });
  final winner = ranked.first;
  return _IntenseMonth(date: winner.key, score: winner.value);
}

_MemoryStreak _longestMemoryStreak(List<_RecapMemory> memories) {
  final dates = memories
      .where((memory) => memory.hasAnyMemory)
      .map((memory) =>
          DateTime(memory.date.year, memory.date.month, memory.date.day))
      .toSet()
      .toList()
    ..sort();
  if (dates.isEmpty) {
    return _MemoryStreak.empty;
  }

  var bestStart = dates.first;
  var bestEnd = dates.first;
  var currentStart = dates.first;
  var previous = dates.first;

  for (final date in dates.skip(1)) {
    final expected = previous.add(const Duration(days: 1));
    if (date == expected) {
      previous = date;
    } else {
      if (previous.difference(currentStart).inDays >
          bestEnd.difference(bestStart).inDays) {
        bestStart = currentStart;
        bestEnd = previous;
      }
      currentStart = date;
      previous = date;
    }
  }

  if (previous.difference(currentStart).inDays >
      bestEnd.difference(bestStart).inDays) {
    bestStart = currentStart;
    bestEnd = previous;
  }

  return _MemoryStreak(
    start: bestStart,
    end: bestEnd,
    length: bestEnd.difference(bestStart).inDays + 1,
  );
}

_PhotographedPlan? _mostPhotographedPlan({
  required List<_RecapEvent> completedPlans,
  required List<_RecapMemory> memories,
  required List<_RecapEventPhoto> eventPhotos,
}) {
  _PhotographedPlan? best;
  for (final event in completedPlans) {
    final eventPhotoCount =
        eventPhotos.where((photo) => photo.eventId == event.id).length;
    final associatedMemoryPhotoCount = memories
        .where((memory) => memory.hasPhoto && event.containsDate(memory.date))
        .length;
    final count = eventPhotoCount + associatedMemoryPhotoCount;
    if (count <= 0) {
      continue;
    }
    if (best == null ||
        count > best.photoCount ||
        (count == best.photoCount &&
            event.startDate.isBefore(best.event.startDate))) {
      best = _PhotographedPlan(event: event, photoCount: count);
    }
  }
  return best;
}

List<_RecapLeader> _photoPlaceLeaders({
  required List<_RecapEvent> completedPlans,
  required List<_RecapMemory> memories,
  required List<_RecapEventPhoto> eventPhotos,
}) {
  final counters = <String, _CounterValue>{};
  for (final event in completedPlans) {
    final location = _trimmedOrNull(event.location);
    if (location == null) {
      continue;
    }
    final eventPhotoCount =
        eventPhotos.where((photo) => photo.eventId == event.id).length;
    final associatedMemoryPhotoCount = memories
        .where((memory) => memory.hasPhoto && event.containsDate(memory.date))
        .length;
    final count = eventPhotoCount + associatedMemoryPhotoCount;
    if (count <= 0) {
      continue;
    }
    final key = _normalizedCounterKey(location);
    final counter = counters[key];
    if (counter == null) {
      counters[key] = _CounterValue(label: location, count: count);
    } else {
      counter.count += count;
    }
  }
  return _leadersFromCounters(counters);
}

List<_RecapLeader> _leadersFor(Iterable<String> values) {
  final counters = <String, _CounterValue>{};
  for (final value in values) {
    final trimmed = _trimmedOrNull(value);
    if (trimmed == null) {
      continue;
    }
    final key = _normalizedCounterKey(trimmed);
    if (key.isEmpty) {
      continue;
    }
    final counter = counters[key];
    if (counter == null) {
      counters[key] = _CounterValue(label: trimmed, count: 1);
    } else {
      counter.count += 1;
    }
  }

  return _leadersFromCounters(counters);
}

List<_RecapLeader> _leadersFromCounters(Map<String, _CounterValue> counters) {
  if (counters.isEmpty) {
    return const <_RecapLeader>[];
  }
  final maxCount = counters.values
      .map((counter) => counter.count)
      .reduce((a, b) => a > b ? a : b);
  final leaders = counters.values
      .where((counter) => counter.count == maxCount)
      .map(
          (counter) => _RecapLeader(label: counter.label, count: counter.count))
      .toList()
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return leaders;
}

T? _pickStable<T>(List<T> values, String seedKey) {
  if (values.isEmpty) {
    return null;
  }
  final random = Random(_stableSeed(seedKey));
  return values[random.nextInt(values.length)];
}

T? _pickMostVisited<T>(
  List<T> values,
  int Function(T value) countFor, {
  required String fallbackSeedKey,
}) {
  if (values.isEmpty) {
    return null;
  }

  var bestCount = 0;
  final leaders = <T>[];
  for (final value in values) {
    final count = countFor(value);
    if (count <= 0) {
      continue;
    }
    if (count > bestCount) {
      bestCount = count;
      leaders
        ..clear()
        ..add(value);
    } else if (count == bestCount) {
      leaders.add(value);
    }
  }

  if (leaders.isEmpty) {
    return _pickStable(values, fallbackSeedKey);
  }
  return _pickStable(leaders, '$fallbackSeedKey-most-visited-$bestCount');
}

Map<String, int> _interactionCounts(
  List<Map<String, dynamic>> rows, {
  required String targetType,
}) {
  final counts = <String, int>{};
  for (final row in rows) {
    if (row['target_type'] != targetType) {
      continue;
    }
    final targetId = _trimmedOrNull(row['target_id'] as String?);
    if (targetId == null) {
      continue;
    }
    counts[targetId] =
        (counts[targetId] ?? 0) + _intOrZero(row['interaction_count']);
  }
  return counts;
}

int _stableSeed(String input) {
  var hash = 17;
  for (final unit in input.codeUnits) {
    hash = 0x1fffffff & (hash * 31 + unit);
  }
  return hash == 0 ? 1 : hash;
}

int _intOrZero(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? 0;
  }
  return 0;
}

String _normalizedCounterKey(String value) {
  return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

String? _legacyLocationFromNotes(String? notes) {
  final trimmed = notes?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  for (final line in trimmed.split(RegExp(r'\r?\n'))) {
    final separator = line.indexOf(':');
    if (separator <= 0) {
      continue;
    }
    final key = line.substring(0, separator).trim().toLowerCase();
    if (key != 'lugar') {
      continue;
    }
    return _trimmedOrNull(line.substring(separator + 1));
  }
  return null;
}

DateTime? _parseDate(Object? value) {
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

double? _doubleOrNull(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

String _capitalized(String value) {
  if (value.isEmpty) {
    return value;
  }
  return '${value[0].toUpperCase()}${value.substring(1)}';
}
