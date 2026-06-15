import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_icon_assets.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';

final _storyMapGestureRecognizers = <Factory<OneSequenceGestureRecognizer>>{
  Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
};

class _StoryMapStyle {
  const _StoryMapStyle._();

  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const ink = Color(0xFF2E211B);
  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const border = Color(0xFFE5D4B8);
  static const blue = Color(0xFF4E6F89);

  static const leatherGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[leather, leatherDark, Color(0xFF2B1710)],
  );

  static const softShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x385A3425),
      offset: Offset(0, 8),
      blurRadius: 16,
    ),
    BoxShadow(
      color: Color(0x66FFFFFF),
      offset: Offset(-1, -1),
      blurRadius: 2,
    ),
  ];
}

const _storyMapStyleJson = '''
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

class StoryMapPage extends StatefulWidget {
  const StoryMapPage({super.key});

  @override
  State<StoryMapPage> createState() => _StoryMapPageState();
}

class _StoryMapPageState extends State<StoryMapPage> {
  late final Future<_StoryMapSession?> _sessionFuture;
  GoogleMapController? _mapController;
  BitmapDescriptor? _placeMarkerIcon;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadMarkerIcon();
  }

  Future<void> _loadMarkerIcon() async {
    if (_placeMarkerIcon != null) {
      return;
    }
    try {
      final icon = await _mapPinDescriptor(
        fillColor: _StoryMapStyle.blue,
        ringColor: _StoryMapStyle.gold,
        centerColor: _StoryMapStyle.paperSoft,
        glyphColor: _StoryMapStyle.leather,
      );
      if (mounted) {
        setState(() => _placeMarkerIcon = icon);
      }
    } catch (_) {}
  }

  Future<_StoryMapSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _StoryMapSession(client: client, user: user);
  }

  Future<void> _zoomMapBy(double amount) async {
    try {
      await _mapController?.animateCamera(CameraUpdate.zoomBy(amount));
    } catch (_) {}
  }

  Future<void> _fitMapToPlaces(List<_StoryPlace> places) async {
    final controller = _mapController;
    final positioned = places.where((place) => place.position != null).toList();
    if (controller == null || positioned.isEmpty) {
      return;
    }
    try {
      if (positioned.length == 1) {
        await controller.animateCamera(
          CameraUpdate.newCameraPosition(
            CameraPosition(target: positioned.first.position!, zoom: 13),
          ),
        );
        return;
      }
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(_boundsFor(positioned), 62),
      );
    } catch (_) {}
  }

  void _openPlace(
    SupabaseClient client,
    _StoryPlace place,
    List<_StoryEventPhoto> eventPhotos,
    List<_StoryMemory> memories,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _StoryPlaceSheet(
          client: client,
          place: place,
          eventPhotos: eventPhotos
              .where((photo) => photo.eventId == place.id)
              .toList(growable: false),
          memories: memories
              .where((memory) => place.containsDate(memory.memoryDate))
              .toList(growable: false),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const _StoryMapBackground(),
        FutureBuilder<_StoryMapSession?>(
          future: _sessionFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SharedLoadingState(
                title: 'Preparando historia',
                message: 'Buscando vuestros lugares...',
                icon: Icons.map_rounded,
                accentColor: _StoryMapStyle.caramel,
              );
            }

            if (snapshot.hasError) {
              return _StoryCenteredState(
                icon: Icons.error_outline_rounded,
                title: 'Historia no disponible',
                message: '${snapshot.error}',
              );
            }

            final session = snapshot.data;
            if (session == null) {
              return const _StoryCenteredState(
                icon: Icons.cloud_off_outlined,
                title: 'Supabase no configurado',
                message:
                    'Arranca la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.',
              );
            }

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.calendarEvents)
                  .stream(primaryKey: <String>['id']).order('event_date'),
              builder: (context, eventsSnapshot) {
                if (eventsSnapshot.hasError) {
                  return const _StoryCenteredState(
                    icon: Icons.table_rows_outlined,
                    title: 'Falta preparar la tabla',
                    message:
                        'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                  );
                }

                final places = (eventsSnapshot.data ??
                        const <Map<String, dynamic>>[])
                    .map((row) => _StoryPlace.fromMap(row))
                    .where((place) => place.hasPosition)
                    .toList()
                  ..sort((a, b) {
                    final aDate = a.eventDate;
                    final bDate = b.eventDate;
                    if (aDate == null && bDate == null) {
                      return a.title.compareTo(b.title);
                    }
                    if (aDate == null) {
                      return 1;
                    }
                    if (bDate == null) {
                      return -1;
                    }
                    return bDate.compareTo(aDate);
                  });

                return StreamBuilder<List<Map<String, dynamic>>>(
                  stream: session.client
                      .from(SupabaseTables.calendarEventPhotos)
                      .stream(primaryKey: <String>['id']).order('created_at'),
                  builder: (context, photosSnapshot) {
                    final eventPhotos =
                        (photosSnapshot.data ?? const <Map<String, dynamic>>[])
                            .map((row) => _StoryEventPhoto.fromMap(row))
                            .where((photo) => photo.photoPath.isNotEmpty)
                            .toList();

                    return StreamBuilder<List<Map<String, dynamic>>>(
                      stream: session.client
                          .from(SupabaseTables.calendarDayMemories)
                          .stream(
                              primaryKey: <String>['id']).order('memory_date'),
                      builder: (context, memoriesSnapshot) {
                        final memories = (memoriesSnapshot.data ??
                                const <Map<String, dynamic>>[])
                            .map((row) => _StoryMemory.fromMap(row))
                            .where((memory) => memory.memoryDate != null)
                            .toList();

                        return _StoryMapContent(
                          client: session.client,
                          places: places,
                          eventPhotos: eventPhotos,
                          memories: memories,
                          onOpenPlace: (place) => _openPlace(
                            session.client,
                            place,
                            eventPhotos,
                            memories,
                          ),
                          onMapCreated: (controller) {
                            _mapController = controller;
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => _fitMapToPlaces(places),
                            );
                          },
                          onFitMap: () => _fitMapToPlaces(places),
                          onZoomIn: () => _zoomMapBy(1),
                          onZoomOut: () => _zoomMapBy(-1),
                          markerIcon: _placeMarkerIcon,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _StoryMapContent extends StatelessWidget {
  const _StoryMapContent({
    required this.client,
    required this.places,
    required this.eventPhotos,
    required this.memories,
    required this.onOpenPlace,
    required this.onMapCreated,
    required this.onFitMap,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.markerIcon,
  });

  final SupabaseClient client;
  final List<_StoryPlace> places;
  final List<_StoryEventPhoto> eventPhotos;
  final List<_StoryMemory> memories;
  final ValueChanged<_StoryPlace> onOpenPlace;
  final ValueChanged<GoogleMapController> onMapCreated;
  final VoidCallback onFitMap;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final BitmapDescriptor? markerIcon;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              <Widget>[
                const _StoryHeader(),
                const SizedBox(height: 16),
                _StoryMapPanel(
                  places: places,
                  onOpenPlace: onOpenPlace,
                  onMapCreated: onMapCreated,
                  onFitMap: onFitMap,
                  onZoomIn: onZoomIn,
                  onZoomOut: onZoomOut,
                  markerIcon: markerIcon,
                ),
                const SizedBox(height: 14),
                _StoryPlacesPanel(
                  client: client,
                  places: places,
                  eventPhotos: eventPhotos,
                  memories: memories,
                  onOpenPlace: onOpenPlace,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StoryHeader extends StatelessWidget {
  const _StoryHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Nuestro mapa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cormorantGaramond(
              color: _StoryMapStyle.ink,
              fontSize: 46,
              fontWeight: FontWeight.w700,
              height: .92,
            ),
          ),
          const SizedBox(height: 10),
          const _StoryDivider(),
        ],
      ),
    );
  }
}

class _StoryMapPanel extends StatelessWidget {
  const _StoryMapPanel({
    required this.places,
    required this.onOpenPlace,
    required this.onMapCreated,
    required this.onFitMap,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.markerIcon,
  });

  final List<_StoryPlace> places;
  final ValueChanged<_StoryPlace> onOpenPlace;
  final ValueChanged<GoogleMapController> onMapCreated;
  final VoidCallback onFitMap;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final BitmapDescriptor? markerIcon;

  @override
  Widget build(BuildContext context) {
    final markers = _markersFor(places, onOpenPlace, markerIcon);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: _StoryMapStyle.leatherGradient,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _StoryMapStyle.gold.withValues(alpha: .5),
          width: 1.2,
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        boxShadow: _StoryMapStyle.softShadow,
      ),
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _StoryMapStyle.paperSoft,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xAAFFFFFF)),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .24,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                GoogleMap(
                  initialCameraPosition: _initialCameraFor(places),
                  style: _storyMapStyleJson,
                  onMapCreated: onMapCreated,
                  gestureRecognizers: _storyMapGestureRecognizers,
                  minMaxZoomPreference: const MinMaxZoomPreference(2.5, 18),
                  rotateGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  buildingsEnabled: false,
                  mapToolbarEnabled: false,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  compassEnabled: false,
                  markers: markers,
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/PaperTexture.png',
                      fit: BoxFit.cover,
                      opacity: const AlwaysStoppedAnimation<double>(.18),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _MapAgingPainter()),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: _MapControls(
                    onZoomIn: onZoomIn,
                    onZoomOut: onZoomOut,
                    onFitMap: onFitMap,
                  ),
                ),
                if (markers.isEmpty) const _EmptyMapOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapAgingPainter extends CustomPainter {
  const _MapAgingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final washPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0x20FFF8EA),
          Color(0x28C9A45C),
          Color(0x18A96E52),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, washPaint);

    final linePaint = Paint()
      ..color = const Color(0x18A96E52)
      ..strokeWidth = .8;
    for (var i = 0; i < 12; i++) {
      final y = size.height * i / 12;
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 4), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StoryPlacesPanel extends StatelessWidget {
  const _StoryPlacesPanel({
    required this.client,
    required this.places,
    required this.eventPhotos,
    required this.memories,
    required this.onOpenPlace,
  });

  final SupabaseClient client;
  final List<_StoryPlace> places;
  final List<_StoryEventPhoto> eventPhotos;
  final List<_StoryMemory> memories;
  final ValueChanged<_StoryPlace> onOpenPlace;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _StoryMapStyle.paperSoft.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _StoryMapStyle.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .34,
        ),
        boxShadow: _StoryMapStyle.softShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const _LeatherIconDisc(
                  icon: Icons.place_rounded,
                  assetIcon: AppIconAssets.viaje,
                  size: 46,
                  filledLeather: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Lugares',
                    style: GoogleFonts.cormorantGaramond(
                      color: _StoryMapStyle.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
                _StoryPill(
                  icon: Icons.location_on_rounded,
                  assetIcon: AppIconAssets.precisionUbicacion,
                  label: '${places.length}',
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (places.isEmpty)
              const _StoryEmptyNote()
            else
              ...places.map(
                (place) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _StoryPlaceTile(
                    place: place,
                    previewUrl: _firstPreviewUrlFor(
                      client,
                      place,
                      eventPhotos,
                      memories,
                    ),
                    onTap: () => onOpenPlace(place),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StoryPlaceTile extends StatelessWidget {
  const _StoryPlaceTile({
    required this.place,
    required this.previewUrl,
    required this.onTap,
  });

  final _StoryPlace place;
  final String? previewUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = _placeSubtitle(place);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: _StoryMapStyle.paper.withValues(alpha: .78),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _StoryMapStyle.border),
            image: const DecorationImage(
              image: AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: .22,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Row(
              children: <Widget>[
                _StoryThumb(url: previewUrl),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        place.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: _StoryMapStyle.ink,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: _StoryMapStyle.ink.withValues(alpha: .67),
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _StoryMapStyle.caramel,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryPlaceSheet extends StatelessWidget {
  const _StoryPlaceSheet({
    required this.client,
    required this.place,
    required this.eventPhotos,
    required this.memories,
  });

  final SupabaseClient client;
  final _StoryPlace place;
  final List<_StoryEventPhoto> eventPhotos;
  final List<_StoryMemory> memories;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * .88;
    final dateLabel = place.eventDate == null
        ? null
        : DateFormat('EEEE d MMMM yyyy', 'es').format(place.eventDate!);
    final planPhotoUrls = <String>{
      ...eventPhotos.map((photo) => photo.publicPhotoUrl(client)),
      ...memories
          .map((memory) => memory.publicPhotoUrl(client))
          .whereType<String>(),
    }.toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 760, maxHeight: maxHeight),
          child: Container(
            decoration: BoxDecoration(
              color: _StoryMapStyle.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _StoryMapStyle.border, width: 1.2),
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
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: _StoryMapStyle.border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            _StoryThumb(
                              url: _firstPreviewUrlFor(
                                client,
                                place,
                                eventPhotos,
                                memories,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    place.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.cormorantGaramond(
                                      color: _StoryMapStyle.ink,
                                      fontSize: 29,
                                      fontWeight: FontWeight.w700,
                                      height: 1,
                                    ),
                                  ),
                                  if (dateLabel != null)
                                    Text(
                                      dateLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: _StoryMapStyle.ink
                                                .withValues(alpha: .66),
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cerrar',
                              onPressed: () => Navigator.of(context).pop(),
                              color: _StoryMapStyle.caramel,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (place.location != null) ...<Widget>[
                          _StoryInfoRow(
                            icon: Icons.place_outlined,
                            assetIcon: AppIconAssets.precisionUbicacion,
                            text: place.location!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (place.notes != null) ...<Widget>[
                          _StoryNote(text: place.notes!),
                          const SizedBox(height: 14),
                        ],
                        if (planPhotoUrls.isNotEmpty) ...<Widget>[
                          const _StorySectionTitle(
                            icon: Icons.photo_library_outlined,
                            assetIcon: AppIconAssets.album,
                            title: 'Fotos del plan',
                          ),
                          const SizedBox(height: 9),
                          _StoryPhotoStrip(urls: planPhotoUrls),
                          const SizedBox(height: 16),
                        ],
                        if (planPhotoUrls.isEmpty) const _StoryEmptyNote(),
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

class _StoryThumb extends StatelessWidget {
  const _StoryThumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: _StoryMapStyle.leatherDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _StoryMapStyle.gold.withValues(alpha: .42)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: url == null
            ? const AppAssetIcon(
                AppIconAssets.viaje,
                size: 24,
                padding: EdgeInsets.all(10),
                fallback: Icon(
                  Icons.map_rounded,
                  color: _StoryMapStyle.paperSoft,
                  size: 23,
                ),
              )
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const AppAssetIcon(
                  AppIconAssets.viaje,
                  size: 24,
                  padding: EdgeInsets.all(10),
                  fallback: Icon(
                    Icons.map_rounded,
                    color: _StoryMapStyle.paperSoft,
                    size: 23,
                  ),
                ),
              ),
      ),
    );
  }
}

class _StoryInfoRow extends StatelessWidget {
  const _StoryInfoRow({
    required this.icon,
    required this.text,
    this.assetIcon,
  });

  final IconData icon;
  final String text;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          _StoryLeatherMiniIcon(icon, assetIcon: assetIcon),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _StoryMapStyle.ink,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryLeatherMiniIcon extends StatelessWidget {
  const _StoryLeatherMiniIcon(this.icon, {this.assetIcon});

  final IconData icon;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: _StoryMapStyle.leatherDark,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: _StoryMapStyle.gold.withValues(alpha: .36)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
      ),
      child: assetIcon == null
          ? Icon(icon, color: _StoryMapStyle.paperSoft, size: 17)
          : AppAssetIcon(
              assetIcon!,
              size: 20,
              padding: const EdgeInsets.all(3),
              fallback: Icon(icon, color: _StoryMapStyle.paperSoft, size: 17),
            ),
    );
  }
}

class _StoryNote extends StatelessWidget {
  const _StoryNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _StoryMapStyle.paper.withValues(alpha: .84),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _StoryMapStyle.border.withValues(alpha: .72),
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .3,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const _StoryLeatherMiniIcon(Icons.notes_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _StoryMapStyle.ink.withValues(alpha: .78),
                      fontWeight: FontWeight.w700,
                      height: 1.32,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StorySectionTitle extends StatelessWidget {
  const _StorySectionTitle({
    required this.icon,
    required this.title,
    this.assetIcon,
  });

  final IconData icon;
  final String title;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _StoryLeatherMiniIcon(icon, assetIcon: assetIcon),
        const SizedBox(width: 7),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: _StoryMapStyle.ink,
                fontWeight: FontWeight.w900,
              ),
        ),
      ],
    );
  }
}

class _StoryPhotoStrip extends StatelessWidget {
  const _StoryPhotoStrip({required this.urls});

  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: urls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: 1,
              child: Image.network(
                urls[index],
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: _StoryMapStyle.border,
                  child: Icon(Icons.image_not_supported_outlined),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StoryPill extends StatelessWidget {
  const _StoryPill({
    required this.icon,
    required this.label,
    this.assetIcon,
  });

  final IconData icon;
  final String label;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _StoryMapStyle.paperSoft.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _StoryMapStyle.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .26,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (assetIcon == null)
              Icon(icon, color: _StoryMapStyle.blue, size: 15)
            else
              AppAssetIcon(
                assetIcon!,
                size: 17,
                padding: const EdgeInsets.all(1),
                fallback: Icon(icon, color: _StoryMapStyle.blue, size: 15),
              ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: _StoryMapStyle.ink,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapControls extends StatelessWidget {
  const _MapControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFitMap,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFitMap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _MapControlButton(
          tooltip: 'Acercar',
          icon: Icons.add_rounded,
          assetIcon: AppIconAssets.suma,
          onTap: onZoomIn,
        ),
        const SizedBox(height: 7),
        _MapControlButton(
          tooltip: 'Alejar',
          icon: Icons.remove_rounded,
          assetIcon: AppIconAssets.resta,
          onTap: onZoomOut,
        ),
        const SizedBox(height: 7),
        _MapControlButton(
          tooltip: 'Centrar',
          icon: Icons.center_focus_strong_rounded,
          assetIcon: AppIconAssets.centrarMapa,
          onTap: onFitMap,
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.assetIcon,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Ink(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: _StoryMapStyle.leatherGradient,
              border: Border.all(
                color: _StoryMapStyle.gold.withValues(alpha: .48),
              ),
              image: const DecorationImage(
                image: AssetImage('assets/images/LeatherBackground.png'),
                fit: BoxFit.cover,
                opacity: .72,
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x3B000000),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: assetIcon == null
                ? Icon(icon, color: _StoryMapStyle.paperSoft, size: 20)
                : AppAssetIcon(
                    assetIcon!,
                    size: 24,
                    padding: const EdgeInsets.all(3),
                    fallback: Icon(
                      icon,
                      color: _StoryMapStyle.paperSoft,
                      size: 20,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LeatherIconDisc extends StatelessWidget {
  const _LeatherIconDisc({
    required this.icon,
    required this.size,
    this.assetIcon,
    this.filledLeather = false,
  });

  final IconData icon;
  final double size;
  final String? assetIcon;
  final bool filledLeather;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .07),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _StoryMapStyle.leatherDark,
        border: Border.all(color: _StoryMapStyle.gold.withValues(alpha: .45)),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .68,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2D000000),
            blurRadius: 9,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Container(
        padding: EdgeInsets.all(size * .06),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filledLeather
              ? _StoryMapStyle.leatherDark
              : _StoryMapStyle.paperSoft,
          border: Border.all(
            color: filledLeather
                ? _StoryMapStyle.gold.withValues(alpha: .34)
                : _StoryMapStyle.border,
          ),
          image: DecorationImage(
            image: AssetImage(
              filledLeather
                  ? 'assets/images/LeatherBackground.png'
                  : 'assets/images/PaperTexture.png',
            ),
            fit: BoxFit.cover,
            opacity: filledLeather ? .58 : .32,
          ),
        ),
        child: assetIcon == null
            ? Icon(icon, color: _StoryMapStyle.caramel, size: size * .44)
            : AppAssetIcon(
                assetIcon!,
                size: size * .5,
                padding: EdgeInsets.all(size * .02),
                fallback: Icon(
                  icon,
                  color: filledLeather
                      ? _StoryMapStyle.paperSoft
                      : _StoryMapStyle.caramel,
                  size: size * .44,
                ),
              ),
      ),
    );
  }
}

class _EmptyMapOverlay extends StatelessWidget {
  const _EmptyMapOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _StoryMapStyle.paper.withValues(alpha: .78),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .18,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Anade posicion a un plan para verlo aqui.',
              textAlign: TextAlign.center,
              style: GoogleFonts.cormorantGaramond(
                color: _StoryMapStyle.ink,
                fontSize: 26,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryEmptyNote extends StatelessWidget {
  const _StoryEmptyNote();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _StoryMapStyle.paper.withValues(alpha: .75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _StoryMapStyle.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .22,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Text(
          'Los planes con posicion apareceran aqui como puntos del mapa.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: _StoryMapStyle.ink.withValues(alpha: .72),
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
        ),
      ),
    );
  }
}

class _StoryMapBackground extends StatelessWidget {
  const _StoryMapBackground();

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
              decoration: BoxDecoration(color: _StoryMapStyle.paper),
            ),
          ),
        ),
        const CustomPaint(
          painter: _StoryPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _StoryPaperTexturePainter extends CustomPainter {
  const _StoryPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;
    for (var i = 0; i < 84; i++) {
      canvas.drawCircle(
        Offset((i * 41.0) % size.width, (i * 83.0) % size.height),
        i.isEven ? .62 : .36,
        speckPaint,
      );
    }
    for (var i = 0; i < 11; i++) {
      final y = (size.height / 11) * i;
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

class _StoryDivider extends StatelessWidget {
  const _StoryDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const _StoryDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _StoryMapStyle.gold.withValues(alpha: .7),
            shape: BoxShape.circle,
          ),
        ),
        const _StoryDividerLine(reversed: true),
      ],
    );
  }
}

class _StoryDividerLine extends StatelessWidget {
  const _StoryDividerLine({
    this.reversed = false,
  });

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    _StoryMapStyle.gold.withValues(alpha: .48),
                    _StoryMapStyle.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _StoryMapStyle.gold.withValues(alpha: 0),
                    _StoryMapStyle.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _StoryCenteredState extends StatelessWidget {
  const _StoryCenteredState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _StoryMapStyle.paperSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _StoryMapStyle.border),
            image: const DecorationImage(
              image: AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: .34,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, color: _StoryMapStyle.caramel, size: 38),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: _StoryMapStyle.ink,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _StoryMapStyle.ink.withValues(alpha: .72),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryPlace {
  const _StoryPlace({
    required this.id,
    required this.title,
    required this.notes,
    required this.location,
    required this.latitude,
    required this.longitude,
    required this.eventDate,
    required this.endDate,
  });

  final String id;
  final String title;
  final String? notes;
  final String? location;
  final double? latitude;
  final double? longitude;
  final DateTime? eventDate;
  final DateTime? endDate;

  bool get hasPosition => latitude != null && longitude != null;

  LatLng? get position {
    final lat = latitude;
    final lng = longitude;
    if (lat == null || lng == null) {
      return null;
    }
    return LatLng(lat, lng);
  }

  bool containsDate(DateTime? date) {
    final start = eventDate;
    if (date == null || start == null) {
      return false;
    }
    final cleanDate = DateTime(date.year, date.month, date.day);
    final cleanStart = DateTime(start.year, start.month, start.day);
    final rawEnd = endDate ?? start;
    final cleanEnd = DateTime(rawEnd.year, rawEnd.month, rawEnd.day);
    return !cleanDate.isBefore(cleanStart) && !cleanDate.isAfter(cleanEnd);
  }

  factory _StoryPlace.fromMap(Map<String, dynamic> row) {
    final rawNotes = (row['notes'] as String?)?.trim();
    final rawLocation = (row['location'] as String?)?.trim();
    final title = (row['title'] as String?)?.trim() ?? 'Lugar';
    return _StoryPlace(
      id: row['id'] as String? ?? '',
      title: title,
      notes: rawNotes == null || rawNotes.isEmpty ? null : rawNotes,
      location: rawLocation == null || rawLocation.isEmpty ? null : rawLocation,
      latitude: _doubleOrNull(row['latitude']),
      longitude: _doubleOrNull(row['longitude']),
      eventDate: _dateOrNull(row['event_date']),
      endDate: _dateOrNull(row['end_date']),
    );
  }
}

class _StoryEventPhoto {
  const _StoryEventPhoto({required this.eventId, required this.photoPath});

  final String eventId;
  final String photoPath;

  String publicPhotoUrl(SupabaseClient client) {
    return client.storage
        .from(SupabaseTables.calendarEventPhotosBucket)
        .getPublicUrl(photoPath);
  }

  factory _StoryEventPhoto.fromMap(Map<String, dynamic> row) {
    return _StoryEventPhoto(
      eventId: row['event_id'] as String? ?? '',
      photoPath: (row['photo_path'] as String?)?.trim() ?? '',
    );
  }
}

class _StoryMemory {
  const _StoryMemory({
    required this.memoryDate,
    required this.photoPath,
    required this.note,
    required this.song,
  });

  final DateTime? memoryDate;
  final String? photoPath;
  final String? note;
  final _StorySong? song;

  String? publicPhotoUrl(SupabaseClient client) {
    final path = photoPath;
    if (path == null || path.isEmpty) {
      return null;
    }
    return client.storage
        .from(SupabaseTables.calendarDayPhotosBucket)
        .getPublicUrl(path);
  }

  factory _StoryMemory.fromMap(Map<String, dynamic> row) {
    final songTitle = _trimmedOrNull(row['song_title'] as String?);
    return _StoryMemory(
      memoryDate: _dateOrNull(row['memory_date']),
      photoPath: _trimmedOrNull(row['photo_path'] as String?),
      note: _trimmedOrNull(row['memory_note'] as String?),
      song: songTitle == null
          ? null
          : _StorySong(
              title: songTitle,
              artist: _trimmedOrNull(row['song_artist'] as String?),
              coverUrl: _trimmedOrNull(row['song_cover_url'] as String?),
            ),
    );
  }
}

class _StorySong {
  const _StorySong({
    required this.title,
    required this.artist,
    required this.coverUrl,
  });

  final String title;
  final String? artist;
  final String? coverUrl;

  String get label => artist == null ? title : '$title - $artist';
}

class _StoryMapSession {
  const _StoryMapSession({required this.client, required this.user});

  final SupabaseClient client;
  final User user;
}

Set<Marker> _markersFor(
  List<_StoryPlace> places,
  ValueChanged<_StoryPlace> onOpenPlace,
  BitmapDescriptor? markerIcon,
) {
  final markers = <Marker>{};
  for (final place in places) {
    final position = place.position;
    if (position == null) {
      continue;
    }
    markers.add(
      Marker(
        markerId: MarkerId('story_${place.id}'),
        position: position,
        infoWindow: InfoWindow(
          title: place.title,
          snippet: _placeSubtitle(place),
        ),
        icon: markerIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueYellow),
        onTap: () => onOpenPlace(place),
      ),
    );
  }
  return markers;
}

Future<BitmapDescriptor> _mapPinDescriptor({
  required Color fillColor,
  required Color ringColor,
  required Color centerColor,
  required Color glyphColor,
}) async {
  const markerPixels = 96;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final pinPath = _mapPinPath(const Size(96.0, 96.0));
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

Path _mapPinPath(Size size) {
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

CameraPosition _initialCameraFor(List<_StoryPlace> places) {
  for (final place in places) {
    final position = place.position;
    if (position != null) {
      return CameraPosition(target: position, zoom: 7);
    }
  }
  return const CameraPosition(target: LatLng(40.4168, -3.7038), zoom: 4.6);
}

LatLngBounds _boundsFor(List<_StoryPlace> places) {
  final first = places.first.position!;
  var minLat = first.latitude;
  var maxLat = first.latitude;
  var minLng = first.longitude;
  var maxLng = first.longitude;
  for (final place in places.skip(1)) {
    final position = place.position!;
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

String? _firstPreviewUrlFor(
  SupabaseClient client,
  _StoryPlace place,
  List<_StoryEventPhoto> eventPhotos,
  List<_StoryMemory> memories,
) {
  for (final photo in eventPhotos) {
    if (photo.eventId == place.id && photo.photoPath.isNotEmpty) {
      return photo.publicPhotoUrl(client);
    }
  }
  for (final memory in memories) {
    if (!place.containsDate(memory.memoryDate)) {
      continue;
    }
    final photoUrl = memory.publicPhotoUrl(client);
    if (photoUrl != null) {
      return photoUrl;
    }
    final coverUrl = memory.song?.coverUrl;
    if (coverUrl != null && coverUrl.isNotEmpty) {
      return coverUrl;
    }
  }
  return null;
}

String _placeSubtitle(_StoryPlace place) {
  final parts = <String>[];
  final location = place.location?.trim();
  if (location != null && location.isNotEmpty && location != place.title) {
    parts.add(location);
  }
  final date = place.eventDate;
  if (date != null) {
    parts.add(DateFormat('d MMM yyyy', 'es').format(date));
  }
  if (parts.isEmpty) {
    return 'Plan con posicion guardada';
  }
  return parts.join(' - ');
}

DateTime? _dateOrNull(Object? value) {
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
  if (value is int) {
    return value.toDouble();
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
