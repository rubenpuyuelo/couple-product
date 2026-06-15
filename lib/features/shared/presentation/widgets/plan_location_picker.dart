import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PlanMapSelection {
  const PlanMapSelection({
    required this.latitude,
    required this.longitude,
    this.label,
  });

  final double latitude;
  final double longitude;
  final String? label;

  LatLng get latLng => LatLng(latitude, longitude);
}

class PlanSavedLocation {
  const PlanSavedLocation({
    required this.label,
    required this.selection,
    this.detail,
  });

  final String label;
  final String? detail;
  final PlanMapSelection selection;
}

class PlanLocationPickerSheet extends StatefulWidget {
  const PlanLocationPickerSheet({
    super.key,
    required this.title,
    this.initialSelection,
    this.savedLocations = const <PlanSavedLocation>[],
  });

  final String title;
  final PlanMapSelection? initialSelection;
  final List<PlanSavedLocation> savedLocations;

  @override
  State<PlanLocationPickerSheet> createState() =>
      _PlanLocationPickerSheetState();
}

class _PlanLocationPickerSheetState extends State<PlanLocationPickerSheet> {
  static const _paper = Color(0xFFFFF8EA);
  static const _paperSoft = Color(0xFFFFFCF4);
  static const _ink = Color(0xFF2E211B);
  static const _leatherDark = Color(0xFF3A2118);
  static const _leather = Color(0xFF5A3425);
  static const _caramel = Color(0xFFA96E52);
  static const _gold = Color(0xFFC9A45C);
  static const _border = Color(0xFFE5D4B8);

  static final _gestureRecognizers = <Factory<OneSequenceGestureRecognizer>>{
    Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
  };

  static const _mapStyle = '''
[
  {"featureType":"poi","stylers":[{"visibility":"off"}]},
  {"featureType":"road","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#D9E3E8"}]},
  {"featureType":"landscape","elementType":"geometry","stylers":[{"color":"#FFF8EA"}]}
]
''';

  late LatLng _selected;
  PlanSavedLocation? _selectedSavedLocation;
  GoogleMapController? _controller;

  @override
  void initState() {
    super.initState();
    _selected =
        widget.initialSelection?.latLng ?? const LatLng(40.4168, -3.7038);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _setSelection(LatLng value) {
    setState(() {
      _selected = value;
      _selectedSavedLocation = null;
    });
  }

  Future<void> _useSavedLocation(PlanSavedLocation location) async {
    final next = location.selection.latLng;
    setState(() {
      _selected = next;
      _selectedSavedLocation = location;
    });
    try {
      await _controller?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: next, zoom: 15),
        ),
      );
    } catch (_) {}
  }

  Future<void> _zoomBy(double amount) async {
    try {
      await _controller?.animateCamera(CameraUpdate.zoomBy(amount));
    } catch (_) {}
  }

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
              color: _paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border, width: 1.2),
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
                              color: _border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                widget.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cormorantGaramond(
                                  color: _ink,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cancelar',
                              onPressed: () => Navigator.of(context).pop(),
                              color: _caramel,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (widget.savedLocations.isNotEmpty) ...<Widget>[
                          _SavedLocationsList(
                            locations: widget.savedLocations,
                            selected: _selected,
                            onTap: _useSavedLocation,
                          ),
                          const SizedBox(height: 14),
                        ],
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[_leather, _leatherDark],
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _gold.withValues(alpha: .5),
                            ),
                            image: const DecorationImage(
                              image: AssetImage(
                                'assets/images/LeatherBackground.png',
                              ),
                              fit: BoxFit.cover,
                              opacity: .72,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: Stack(
                                  children: <Widget>[
                                    GoogleMap(
                                      initialCameraPosition: CameraPosition(
                                        target: _selected,
                                        zoom: widget.initialSelection == null
                                            ? 5.2
                                            : 14,
                                      ),
                                      style: _mapStyle,
                                      gestureRecognizers: _gestureRecognizers,
                                      onMapCreated: (controller) {
                                        _controller = controller;
                                      },
                                      onTap: _setSelection,
                                      minMaxZoomPreference:
                                          const MinMaxZoomPreference(2.5, 18),
                                      rotateGesturesEnabled: false,
                                      tiltGesturesEnabled: false,
                                      buildingsEnabled: false,
                                      mapToolbarEnabled: false,
                                      zoomControlsEnabled: false,
                                      myLocationButtonEnabled: false,
                                      markers: <Marker>{
                                        Marker(
                                          markerId:
                                              const MarkerId('selected_place'),
                                          position: _selected,
                                          infoWindow: const InfoWindow(
                                            title: 'Posicion del plan',
                                          ),
                                          icon: BitmapDescriptor
                                              .defaultMarkerWithHue(
                                            BitmapDescriptor.hueOrange,
                                          ),
                                        ),
                                      },
                                    ),
                                    Positioned(
                                      right: 10,
                                      top: 10,
                                      child: Column(
                                        children: <Widget>[
                                          _MapButton(
                                            tooltip: 'Acercar',
                                            icon: Icons.add_rounded,
                                            onTap: () => _zoomBy(1),
                                          ),
                                          const SizedBox(height: 7),
                                          _MapButton(
                                            tooltip: 'Alejar',
                                            icon: Icons.remove_rounded,
                                            onTap: () => _zoomBy(-1),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      left: 10,
                                      right: 10,
                                      bottom: 10,
                                      child: _CoordinateStrip(
                                        selected: _selected,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(
                            PlanMapSelection(
                              latitude: _selected.latitude,
                              longitude: _selected.longitude,
                              label: _selectedSavedLocation?.label,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: _caramel,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.place_rounded),
                          label: const Text('Guardar posicion'),
                        ),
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

class _SavedLocationsList extends StatelessWidget {
  const _SavedLocationsList({
    required this.locations,
    required this.selected,
    required this.onTap,
  });

  final List<PlanSavedLocation> locations;
  final LatLng selected;
  final ValueChanged<PlanSavedLocation> onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _PlanLocationPickerSheetState._paperSoft.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _PlanLocationPickerSheetState._border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .25,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.history_rounded,
                  color: _PlanLocationPickerSheetState._caramel,
                  size: 18,
                ),
                const SizedBox(width: 7),
                Text(
                  'Ubicaciones usadas',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: _PlanLocationPickerSheetState._ink,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            SizedBox(
              height: 86,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: locations.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final location = locations[index];
                  final isSelected = _sameLatLng(
                    selected,
                    location.selection.latLng,
                  );
                  return _SavedLocationChip(
                    location: location,
                    selected: isSelected,
                    onTap: () => onTap(location),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedLocationChip extends StatelessWidget {
  const _SavedLocationChip({
    required this.location,
    required this.selected,
    required this.onTap,
  });

  final PlanSavedLocation location;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Ink(
          width: 178,
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: BoxDecoration(
            color: selected
                ? _PlanLocationPickerSheetState._leatherDark
                : _PlanLocationPickerSheetState._paper.withValues(alpha: .84),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? _PlanLocationPickerSheetState._gold.withValues(alpha: .52)
                  : _PlanLocationPickerSheetState._border,
            ),
            image: DecorationImage(
              image: const AssetImage('assets/images/PaperTexture.png'),
              fit: BoxFit.cover,
              opacity: selected ? .08 : .22,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.place_outlined,
                    color: selected
                        ? _PlanLocationPickerSheetState._gold
                        : _PlanLocationPickerSheetState._caramel,
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      location.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: selected
                                ? _PlanLocationPickerSheetState._paperSoft
                                : _PlanLocationPickerSheetState._ink,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0,
                          ),
                    ),
                  ),
                ],
              ),
              if (location.detail != null) ...<Widget>[
                const SizedBox(height: 5),
                Text(
                  location.detail!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: selected
                            ? _PlanLocationPickerSheetState._paperSoft
                                .withValues(alpha: .72)
                            : _PlanLocationPickerSheetState._ink
                                .withValues(alpha: .62),
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

bool _sameLatLng(LatLng a, LatLng b) {
  return (a.latitude - b.latitude).abs() < .00001 &&
      (a.longitude - b.longitude).abs() < .00001;
}

class _CoordinateStrip extends StatelessWidget {
  const _CoordinateStrip({
    required this.selected,
  });

  final LatLng selected;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _PlanLocationPickerSheetState._paperSoft.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _PlanLocationPickerSheetState._border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .25,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          '${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: _PlanLocationPickerSheetState._ink,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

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
              color: _PlanLocationPickerSheetState._leatherDark,
              border: Border.all(
                color: _PlanLocationPickerSheetState._gold.withValues(
                  alpha: .48,
                ),
              ),
              image: const DecorationImage(
                image: AssetImage('assets/images/LeatherBackground.png'),
                fit: BoxFit.cover,
                opacity: .72,
              ),
            ),
            child: Icon(
              icon,
              color: _PlanLocationPickerSheetState._paperSoft,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}
