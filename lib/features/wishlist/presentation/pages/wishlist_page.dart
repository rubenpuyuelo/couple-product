import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../../../shared/presentation/widgets/plan_location_picker.dart';

class _WishlistPalette {
  const _WishlistPalette._();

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

enum _WishlistCategory {
  food(
    'comidas',
    'Comidas',
    Icons.restaurant_menu_rounded,
    AppIconAssets.comidas,
  ),
  movies(
    'peliculas_series',
    'Peliculas/series',
    Icons.movie_creation_rounded,
    AppIconAssets.pelis,
  ),
  plans(
    'planes',
    'Planes',
    Icons.map_rounded,
    AppIconAssets.planes,
  );

  const _WishlistCategory(this.key, this.title, this.icon, this.assetIcon);

  final String key;
  final String title;
  final IconData icon;
  final String assetIcon;

  Color get accent {
    return switch (this) {
      _WishlistCategory.food => _WishlistPalette.rose,
      _WishlistCategory.movies => _WishlistPalette.blue,
      _WishlistCategory.plans => _WishlistPalette.mint,
    };
  }

  String get addLabel {
    return switch (this) {
      _WishlistCategory.food => 'Nueva comida',
      _WishlistCategory.movies => 'Nueva peli/serie',
      _WishlistCategory.plans => 'Nuevo plan',
    };
  }

  String get emptyLabel {
    return switch (this) {
      _WishlistCategory.food => 'Aun no hay comidas guardadas.',
      _WishlistCategory.movies => 'Aun no hay pelis o series guardadas.',
      _WishlistCategory.plans => 'Aun no hay planes guardados.',
    };
  }

  static _WishlistCategory fromKey(String? key) {
    for (final category in values) {
      if (category.key == key) {
        return category;
      }
    }
    return _WishlistCategory.plans;
  }
}

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  late final Future<_WishlistSession?> _sessionFuture;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
  }

  Future<_WishlistSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _WishlistSession(client: client, user: user);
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

  Future<void> _openAddSheet(
    _WishlistSession session,
    _WishlistCategory category,
  ) async {
    final draft = await showModalBottomSheet<_WishlistDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _WishlistItemSheet(category: category),
    );

    if (draft == null) {
      return;
    }

    await _createWishlistItem(session, draft);
  }

  Future<void> _createWishlistItem(
    _WishlistSession session,
    _WishlistDraft draft,
  ) async {
    final title = draft.title.trim();
    if (title.isEmpty) {
      return;
    }

    setState(() => _saving = true);
    try {
      await session.client.from(SupabaseTables.wishlistItems).insert(
        <String, dynamic>{
          'user_id': session.user.id,
          'category': draft.category.key,
          'title': title,
          'notes': _trimmedOrNull(draft.notes),
        },
      );
    } catch (error) {
      _showError('No se pudo guardar: $error');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _deleteWishlistItem(
    _WishlistSession session,
    _WishlistItem item,
  ) async {
    try {
      await session.client
          .from(SupabaseTables.wishlistItems)
          .delete()
          .eq('id', item.id);
    } catch (error) {
      _showError('No se pudo borrar: $error');
    }
  }

  Future<void> _openScheduleSheet(
    _WishlistSession session,
    _WishlistItem item,
    List<PlanSavedLocation> savedLocations,
  ) async {
    final draft = await showModalBottomSheet<_WishlistScheduleDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ScheduleWishlistSheet(
        item: item,
        savedLocations: savedLocations,
      ),
    );

    if (draft == null) {
      return;
    }

    await _scheduleWishlistItem(session, item, draft);
  }

  Future<void> _scheduleWishlistItem(
    _WishlistSession session,
    _WishlistItem item,
    _WishlistScheduleDraft draft,
  ) async {
    setState(() => _saving = true);
    final description = _calendarDescriptionFor(item, draft);
    final location = draft.location.trim();
    final eventTime = _formatEventTimeKey(draft.eventTime);
    final eventDate = _formatDateKey(draft.date);
    final sourceKey = _wishlistSourceKey(item.id);

    try {
      final payload = <String, dynamic>{
        'user_id': session.user.id,
        'title': item.title,
        'notes': description.isEmpty ? null : description,
        'event_time': eventTime,
        'location': location.isEmpty ? null : location,
        'latitude': draft.mapSelection?.latitude,
        'longitude': draft.mapSelection?.longitude,
        'event_date': eventDate,
        'end_date': eventDate,
        'source_key': sourceKey,
      };

      Map<String, dynamic> inserted;
      try {
        final existing = await session.client
            .from(SupabaseTables.calendarEvents)
            .select('id')
            .eq('source_key', sourceKey)
            .maybeSingle();

        if (existing == null) {
          inserted = await session.client
              .from(SupabaseTables.calendarEvents)
              .insert(payload)
              .select('id')
              .single();
        } else {
          inserted = await session.client
              .from(SupabaseTables.calendarEvents)
              .update(payload)
              .eq('id', existing['id'])
              .select('id')
              .single();
        }
      } catch (error) {
        final errorText = error.toString().toLowerCase();
        final missingSourceKeyColumn = errorText.contains('source_key');
        final missingEndDateColumn = errorText.contains('end_date');
        final missingEventTimeColumn = errorText.contains('event_time');
        final missingLocationColumn = errorText.contains('location');
        final missingLatitudeColumn = errorText.contains('latitude');
        final missingLongitudeColumn = errorText.contains('longitude');
        if (!missingSourceKeyColumn &&
            !missingEndDateColumn &&
            !missingEventTimeColumn &&
            !missingLocationColumn &&
            !missingLatitudeColumn &&
            !missingLongitudeColumn) {
          rethrow;
        }

        final fallbackPayload = Map<String, dynamic>.from(payload);
        if (missingSourceKeyColumn) {
          fallbackPayload.remove('source_key');
        }
        if (missingEndDateColumn) {
          fallbackPayload.remove('end_date');
        }
        if (missingEventTimeColumn || missingLocationColumn) {
          fallbackPayload
            ..remove('event_time')
            ..remove('location');
          fallbackPayload['notes'] = _legacyEventNotes(
            timeLabel: eventTime,
            location: location,
            description: description,
          );
        }
        if (missingLatitudeColumn || missingLongitudeColumn) {
          fallbackPayload
            ..remove('latitude')
            ..remove('longitude');
        }

        final plannedEventId = item.plannedEventId;
        if (plannedEventId != null && plannedEventId.isNotEmpty) {
          inserted = await session.client
              .from(SupabaseTables.calendarEvents)
              .update(fallbackPayload)
              .eq('id', plannedEventId)
              .select('id')
              .single();
        } else {
          inserted = await session.client
              .from(SupabaseTables.calendarEvents)
              .insert(fallbackPayload)
              .select('id')
              .single();
        }
      }

      await session.client.from(SupabaseTables.wishlistItems).update(
        <String, dynamic>{
          'planned_event_id': inserted['id'],
          'planned_for': eventDate,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      ).eq('id', item.id);

      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.planCreated,
        title: 'Nuevo plan',
        body: '${item.title} - ${DateFormat('d MMM', 'es').format(draft.date)}',
        route: AppRoutes.calendar,
      );
    } catch (error) {
      _showError('No se pudo anadir al calendario: $error');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_WishlistSession?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SharedLoadingState(
            title: 'Cargando wishlist',
            message: 'Preparando vuestras ideas...',
            icon: Icons.favorite_border_rounded,
            accentColor: _WishlistPalette.caramel,
          );
        }

        if (snapshot.hasError) {
          return _CenteredState(
            icon: Icons.error_outline_rounded,
            title: 'Wishlist no disponible',
            message: '${snapshot.error}',
          );
        }

        final session = snapshot.data;
        if (session == null) {
          return const _CenteredState(
            icon: Icons.cloud_off_outlined,
            title: 'Supabase no configurado',
            message:
                'Arranca la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.',
          );
        }

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: session.client
              .from(SupabaseTables.wishlistItems)
              .stream(primaryKey: <String>['id']).order('created_at'),
          builder: (context, wishlistSnapshot) {
            if (wishlistSnapshot.hasError) {
              return const _CenteredState(
                icon: Icons.table_rows_outlined,
                title: 'Falta preparar la wishlist',
                message:
                    'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
              );
            }

            if (!wishlistSnapshot.hasData) {
              return const SharedLoadingState(
                title: 'Cargando wishlist',
                message: 'Ordenando comidas, pelis y planes...',
                icon: Icons.playlist_add_rounded,
                accentColor: _WishlistPalette.caramel,
              );
            }

            final items = wishlistSnapshot.data!
                .map((row) => _WishlistItem.fromMap(row, _parseDate))
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.calendarEvents)
                  .stream(primaryKey: <String>['id']).order('event_date'),
              builder: (context, calendarSnapshot) {
                final calendarRows =
                    calendarSnapshot.data ?? const <Map<String, dynamic>>[];
                final calendarEventIds = calendarRows
                    .map((row) => (row['id'] as String?)?.trim())
                    .whereType<String>()
                    .where((id) => id.isNotEmpty)
                    .toSet();
                final calendarSourceKeys = calendarRows
                    .map((row) => (row['source_key'] as String?)?.trim())
                    .whereType<String>()
                    .where((sourceKey) => sourceKey.isNotEmpty)
                    .toSet();
                final savedLocations =
                    _savedLocationsFromCalendarRows(calendarRows);

                bool isPlanned(_WishlistItem item) {
                  final plannedEventId = item.plannedEventId;
                  return (plannedEventId != null &&
                          calendarEventIds.contains(plannedEventId)) ||
                      calendarSourceKeys.contains(_wishlistSourceKey(item.id));
                }

                return Stack(
                  children: <Widget>[
                    const _WishlistBackground(),
                    SafeArea(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const _WishlistHeader(),
                                const SizedBox(height: 22),
                                _WishlistPlanJar(items: items),
                                const SizedBox(height: 18),
                                for (final category in _WishlistCategory.values)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 18),
                                    child: _WishlistSection(
                                      category: category,
                                      isSaving: _saving,
                                      isPlanned: isPlanned,
                                      items: items
                                          .where((item) =>
                                              item.category == category)
                                          .toList(),
                                      onAdd: () => _openAddSheet(
                                        session,
                                        category,
                                      ),
                                      onSchedule: (item) => _openScheduleSheet(
                                        session,
                                        item,
                                        savedLocations,
                                      ),
                                      onDelete: (item) => _deleteWishlistItem(
                                        session,
                                        item,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _WishlistHeader extends StatelessWidget {
  const _WishlistHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Wishlist',
          textAlign: TextAlign.center,
          style: GoogleFonts.cormorantGaramond(
            color: _WishlistPalette.ink,
            fontSize: 44,
            fontWeight: FontWeight.w700,
            height: .92,
          ),
        ),
        const SizedBox(height: 10),
        const _WishlistDivider(),
      ],
    );
  }
}

class _WishlistPlanJar extends StatefulWidget {
  const _WishlistPlanJar({
    required this.items,
  });

  final List<_WishlistItem> items;

  @override
  State<_WishlistPlanJar> createState() => _WishlistPlanJarState();
}

class _WishlistPlanJarState extends State<_WishlistPlanJar> {
  final math.Random _random = math.Random();
  _WishlistCategory _category = _WishlistCategory.food;
  _WishlistItem? _selectedItem;
  _WishlistItem? _rollingItem;
  Timer? _rollTimer;
  bool _rolling = false;

  @override
  void dispose() {
    _rollTimer?.cancel();
    super.dispose();
  }

  void _selectCategory(_WishlistCategory category) {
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
      _WishlistCategory.food => 'No hay comidas en el bote.',
      _WishlistCategory.movies => 'No hay series o pelis en el bote.',
      _WishlistCategory.plans => 'No hay planes en el bote.',
    };
  }

  String get _drawLabel {
    return switch (_category) {
      _WishlistCategory.food => 'Sacar comida',
      _WishlistCategory.movies => 'Sacar serie',
      _WishlistCategory.plans => 'Sacar plan',
    };
  }

  String get _titleLabel {
    return switch (_category) {
      _WishlistCategory.food => 'Bote de comidas',
      _WishlistCategory.movies => 'Bote de series/pelis',
      _WishlistCategory.plans => 'Bote de planes',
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
            _WishlistPalette.leather,
            _WishlistPalette.leatherDark,
            Color(0xFF2B1710),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _WishlistPalette.gold.withValues(alpha: .5),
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
              child: CustomPaint(painter: _WishlistLeatherStitchPainter()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _LeatherIconBadge(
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
                          color: _WishlistPalette.paperSoft,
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
                    for (final category in _WishlistCategory.values)
                      _JarCategoryChip(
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
                      color: _WishlistPalette.paper.withValues(alpha: .94),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _WishlistPalette.border),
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
                                        color: _WishlistPalette.ink,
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
                                          color: _WishlistPalette.muted,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _RoundLeatherButton(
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

class _WishlistLeatherStitchPainter extends CustomPainter {
  const _WishlistLeatherStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 16 || size.height <= 16) {
      return;
    }

    final stitchPaint = Paint()
      ..color = _WishlistPalette.caramel.withValues(alpha: .5)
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

class _JarCategoryChip extends StatelessWidget {
  const _JarCategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final _WishlistCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? _WishlistPalette.gold
        : _WishlistPalette.paperSoft.withValues(alpha: .78);
    final foreground =
        selected ? _WishlistPalette.leatherDark : _WishlistPalette.paperSoft;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? _WishlistPalette.gold.withValues(alpha: .9)
                : _WishlistPalette.paperSoft.withValues(alpha: .12),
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
                category == _WishlistCategory.movies ? 'Serie' : category.title,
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

class _WishlistSection extends StatelessWidget {
  const _WishlistSection({
    required this.category,
    required this.items,
    required this.isSaving,
    required this.isPlanned,
    required this.onAdd,
    required this.onSchedule,
    required this.onDelete,
  });

  final _WishlistCategory category;
  final List<_WishlistItem> items;
  final bool isSaving;
  final bool Function(_WishlistItem item) isPlanned;
  final VoidCallback onAdd;
  final ValueChanged<_WishlistItem> onSchedule;
  final ValueChanged<_WishlistItem> onDelete;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: _WishlistPalette.paperSoft.withValues(alpha: .7),
        border: Border.all(color: _WishlistPalette.border),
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
                _LeatherIconBadge(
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
                      color: _WishlistPalette.ink,
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
                _RoundLeatherButton(
                  tooltip: category.addLabel,
                  onPressed: isSaving ? null : onAdd,
                  assetIcon: AppIconAssets.suma,
                  fallbackIcon: Icons.add_rounded,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              _EmptyWishlistCard(label: category.emptyLabel)
            else
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _WishlistCard(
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

class _WishlistCard extends StatelessWidget {
  const _WishlistCard({
    required this.item,
    required this.isSaving,
    required this.isPlanned,
    required this.onSchedule,
    required this.onDelete,
  });

  final _WishlistItem item;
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
                        color: _WishlistPalette.ink,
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
                          color: _WishlistPalette.muted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0,
                        ),
                  ),
                ],
                if (plannedLabel != null) ...<Widget>[
                  const SizedBox(height: 6),
                  _PlannedPill(label: 'En calendario: $plannedLabel'),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _WishlistActionButton(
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
          _WishlistActionButton(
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

class _WishlistActionButton extends StatelessWidget {
  const _WishlistActionButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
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
        color: _WishlistPalette.leatherDark,
        disabledColor: _WishlistPalette.muted.withValues(alpha: .45),
        icon: child,
      ),
    );
  }
}

class _LeatherWideButton extends StatelessWidget {
  const _LeatherWideButton({
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback? onPressed;
  final Widget icon;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _WishlistPalette.leatherDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _WishlistPalette.gold.withValues(alpha: .44)),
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
              ? _WishlistPalette.paperSoft
              : _WishlistPalette.paperSoft.withValues(alpha: .45),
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

class _WishlistItemSheet extends StatefulWidget {
  const _WishlistItemSheet({required this.category});

  final _WishlistCategory category;

  @override
  State<_WishlistItemSheet> createState() => _WishlistItemSheetState();
}

class _WishlistItemSheetState extends State<_WishlistItemSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (_submitting) {
      return;
    }
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El titulo es obligatorio.')),
      );
      return;
    }

    setState(() => _submitting = true);
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _WishlistDraft(
        category: widget.category,
        title: title,
        notes: _notesController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _LeatherPaperSheet(
      title: widget.category.addLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _WishlistTextField(
            controller: _titleController,
            label: 'Titulo',
            icon: widget.category.icon,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 12),
          _WishlistTextField(
            controller: _notesController,
            label: 'Notas opcionales',
            icon: Icons.notes_rounded,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 18),
          _LeatherWideButton(
            onPressed: _submitting ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

class _ScheduleWishlistSheet extends StatefulWidget {
  const _ScheduleWishlistSheet({
    required this.item,
    required this.savedLocations,
  });

  final _WishlistItem item;
  final List<PlanSavedLocation> savedLocations;

  @override
  State<_ScheduleWishlistSheet> createState() => _ScheduleWishlistSheetState();
}

class _ScheduleWishlistSheetState extends State<_ScheduleWishlistSheet> {
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  PlanMapSelection? _mapSelection;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController();
    _notesController = TextEditingController(text: widget.item.notes ?? '');
    _selectedDate = DateTime.now();
    final now = TimeOfDay.now();
    _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
  }

  @override
  void dispose() {
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2025, 12),
      lastDate: DateTime(DateTime.now().year + 10, 12, 31),
      builder: (context, child) => _WishlistPickerTheme(child: child),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) => _WishlistPickerTheme(child: child),
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() => _selectedTime = picked);
  }

  Future<void> _pickMapPosition() async {
    final picked = await showModalBottomSheet<PlanMapSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return PlanLocationPickerSheet(
          title: 'Posicion del plan',
          initialSelection: _mapSelection,
          savedLocations: widget.savedLocations,
        );
      },
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      _mapSelection = picked;
      final label = picked.label;
      if (label != null && label.isNotEmpty) {
        _locationController.text = label;
      }
    });
  }

  void _save() {
    if (_submitting) {
      return;
    }
    if (_locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El lugar es obligatorio.')),
      );
      return;
    }

    setState(() => _submitting = true);
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(
      _WishlistScheduleDraft(
        date: _selectedDate,
        eventTime: _selectedTime,
        location: _locationController.text,
        notes: _notesController.text,
        mapSelection: _mapSelection,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _LeatherPaperSheet(
      title: widget.item.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _PickerButton(
                  icon: Icons.date_range_outlined,
                  assetIcon: AppIconAssets.elegirFecha,
                  label: DateFormat('dd/MM/yyyy').format(_selectedDate),
                  onPressed: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerButton(
                  icon: Icons.schedule_rounded,
                  label: _selectedTime.format(context),
                  onPressed: _pickTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _WishlistTextField(
            controller: _locationController,
            label: 'Lugar',
            icon: Icons.place_outlined,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          _PickerButton(
            icon: Icons.add_location_alt_outlined,
            assetIcon: AppIconAssets.precisionUbicacion,
            label: _mapSelection == null
                ? 'Elegir posicion en mapa'
                : 'Posicion guardada',
            onPressed: _pickMapPosition,
          ),
          const SizedBox(height: 12),
          _WishlistTextField(
            controller: _notesController,
            label: 'Descripcion opcional',
            icon: Icons.notes_outlined,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 18),
          _LeatherWideButton(
            onPressed: _submitting ? null : _save,
            icon: const Icon(Icons.event_available_rounded),
            label: const Text('Anadir al calendario'),
          ),
        ],
      ),
    );
  }
}

class _LeatherPaperSheet extends StatelessWidget {
  const _LeatherPaperSheet({
    required this.title,
    required this.child,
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
              color: _WishlistPalette.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _WishlistPalette.border, width: 1.2),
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
                              color: _WishlistPalette.border,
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
                                  color: _WishlistPalette.ink,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cancelar',
                              onPressed: () => Navigator.of(context).pop(),
                              color: _WishlistPalette.caramel,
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

class _WishlistTextField extends StatelessWidget {
  const _WishlistTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.minLines,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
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
      cursorColor: _WishlistPalette.caramel,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _WishlistPalette.caramel),
        filled: true,
        fillColor: _WishlistPalette.paper.withValues(alpha: .45),
        labelStyle: const TextStyle(color: _WishlistPalette.muted),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _WishlistPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: _WishlistPalette.caramel,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.assetIcon,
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
        foregroundColor: _WishlistPalette.leather,
        side: const BorderSide(color: _WishlistPalette.border),
        minimumSize: const Size(0, 45),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class _WishlistPickerTheme extends StatelessWidget {
  const _WishlistPickerTheme({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: _WishlistPalette.caramel,
          onPrimary: Colors.white,
          secondary: _WishlistPalette.gold,
          surface: _WishlistPalette.paper,
          onSurface: _WishlistPalette.ink,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: _WishlistPalette.leather,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

class _LeatherIconBadge extends StatelessWidget {
  const _LeatherIconBadge({
    required this.icon,
    required this.assetIcon,
    required this.accent,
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
        color: _WishlistPalette.leatherDark,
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
        fallback: Icon(icon, color: _WishlistPalette.paperSoft, size: 20),
      ),
    );
  }
}

class _RoundLeatherButton extends StatelessWidget {
  const _RoundLeatherButton({
    required this.tooltip,
    required this.onPressed,
    required this.assetIcon,
    required this.fallbackIcon,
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
        color: _WishlistPalette.leatherDark,
        border: Border.all(color: _WishlistPalette.gold.withValues(alpha: .44)),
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
        color: _WishlistPalette.paperSoft,
        disabledColor: _WishlistPalette.paperSoft.withValues(alpha: .52),
        icon: AppAssetIcon(
          assetIcon,
          size: 22,
          fallback: Icon(fallbackIcon, size: 22),
        ),
      ),
    );
  }
}

class _EmptyWishlistCard extends StatelessWidget {
  const _EmptyWishlistCard({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: _WishlistPalette.paper.withValues(alpha: .68),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _WishlistPalette.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .2,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: _WishlistPalette.muted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
      ),
    );
  }
}

class _PlannedPill extends StatelessWidget {
  const _PlannedPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: _WishlistPalette.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .65,
        ),
        border: Border.all(color: _WishlistPalette.gold.withValues(alpha: .34)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _WishlistPalette.paperSoft,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0,
              ),
        ),
      ),
    );
  }
}

class _WishlistDivider extends StatelessWidget {
  const _WishlistDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const _WishlistDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _WishlistPalette.gold.withValues(alpha: .7),
            shape: BoxShape.circle,
          ),
        ),
        const _WishlistDividerLine(reversed: true),
      ],
    );
  }
}

class _WishlistDividerLine extends StatelessWidget {
  const _WishlistDividerLine({this.reversed = false});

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
                    _WishlistPalette.gold.withValues(alpha: .48),
                    _WishlistPalette.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _WishlistPalette.gold.withValues(alpha: 0),
                    _WishlistPalette.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _WishlistBackground extends StatelessWidget {
  const _WishlistBackground();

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
              decoration: BoxDecoration(color: _WishlistPalette.paperSoft),
            ),
          ),
        ),
        const CustomPaint(
          painter: _WishlistPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _WishlistPaperTexturePainter extends CustomPainter {
  const _WishlistPaperTexturePainter();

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

class _CenteredState extends StatelessWidget {
  const _CenteredState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: <Widget>[
        const _WishlistBackground(),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 42, color: _WishlistPalette.caramel),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    color: _WishlistPalette.ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (message.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: _WishlistPalette.muted,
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

String _formatDateKey(DateTime date) {
  return DateFormat('yyyy-MM-dd').format(date);
}

String _formatEventTimeKey(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _wishlistSourceKey(String itemId) {
  return 'wishlist_$itemId';
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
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

List<PlanSavedLocation> _savedLocationsFromCalendarRows(
  List<Map<String, dynamic>> rows,
) {
  final byKey = <String, PlanSavedLocation>{};
  for (final row in rows) {
    final latitude = _doubleOrNull(row['latitude']);
    final longitude = _doubleOrNull(row['longitude']);
    if (latitude == null || longitude == null) {
      continue;
    }

    final location = _trimmedOrNull(row['location'] as String?);
    final title = _trimmedOrNull(row['title'] as String?) ?? 'Plan';
    final label = location ?? title;
    final normalizedLabel = label.toLowerCase();
    final coordinateKey =
        '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}';
    final key = normalizedLabel.isEmpty ? coordinateKey : normalizedLabel;
    byKey.putIfAbsent(
      key,
      () => PlanSavedLocation(
        label: label,
        detail: title == label ? null : title,
        selection: PlanMapSelection(
          latitude: latitude,
          longitude: longitude,
        ),
      ),
    );
  }

  final locations = byKey.values.toList()
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return locations;
}

String _calendarDescriptionFor(
  _WishlistItem item,
  _WishlistScheduleDraft draft,
) {
  final lines = <String>['Wishlist: ${item.category.title}'];
  final originalNotes = item.notes?.trim();
  if (originalNotes != null && originalNotes.isNotEmpty) {
    lines.add(originalNotes);
  }
  final draftNotes = draft.notes.trim();
  if (draftNotes.isNotEmpty && draftNotes != originalNotes) {
    lines.add(draftNotes);
  }
  return lines.join('\n');
}

String _legacyEventNotes({
  required String timeLabel,
  required String location,
  required String description,
}) {
  final lines = <String>[
    'Hora: $timeLabel',
    'Lugar: ${location.trim()}',
  ];
  final trimmedDescription = description.trim();
  if (trimmedDescription.isNotEmpty) {
    lines.add('Notas: $trimmedDescription');
  }
  return lines.join('\n');
}

class _WishlistItem {
  const _WishlistItem({
    required this.id,
    required this.userId,
    required this.category,
    required this.title,
    required this.notes,
    required this.plannedEventId,
    required this.plannedFor,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final _WishlistCategory category;
  final String title;
  final String? notes;
  final String? plannedEventId;
  final DateTime? plannedFor;
  final DateTime createdAt;

  factory _WishlistItem.fromMap(
    Map<String, dynamic> row,
    DateTime? Function(Object?) parseDate,
  ) {
    final createdAtRaw = row['created_at'] as String?;
    final createdAt = DateTime.tryParse(createdAtRaw ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return _WishlistItem(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      category: _WishlistCategory.fromKey(row['category'] as String?),
      title: row['title'] as String? ?? 'Wishlist',
      notes: _trimmedOrNull(row['notes'] as String?),
      plannedEventId: _trimmedOrNull(row['planned_event_id'] as String?),
      plannedFor: parseDate(row['planned_for']),
      createdAt: createdAt,
    );
  }
}

class _WishlistDraft {
  const _WishlistDraft({
    required this.category,
    required this.title,
    required this.notes,
  });

  final _WishlistCategory category;
  final String title;
  final String notes;
}

class _WishlistScheduleDraft {
  const _WishlistScheduleDraft({
    required this.date,
    required this.eventTime,
    required this.location,
    required this.notes,
    required this.mapSelection,
  });

  final DateTime date;
  final TimeOfDay eventTime;
  final String location;
  final String notes;
  final PlanMapSelection? mapSelection;
}

class _WishlistSession {
  const _WishlistSession({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;
}
