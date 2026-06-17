import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../countdown_time.dart';

class _CountdownStyle {
  const _CountdownStyle._();

  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const ink = Color(0xFF2E211B);
  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const mist = Color(0xFFD9E3E8);
  static const border = Color(0xFFE5D4B8);

  static const leatherGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      leather,
      leatherDark,
      Color(0xFF2B1710),
    ],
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

class _CountdownPickerTheme extends StatelessWidget {
  const _CountdownPickerTheme({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final baseTheme = Theme.of(context);
    return Theme(
      data: baseTheme.copyWith(
        colorScheme: baseTheme.colorScheme.copyWith(
          primary: _CountdownStyle.caramel,
          onPrimary: Colors.white,
          secondary: _CountdownStyle.gold,
          surface: _CountdownStyle.paper,
          onSurface: _CountdownStyle.ink,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: _CountdownStyle.leatherDark,
          ),
        ),
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}

const _countdownDefinitions = <_CountdownDefinition>[
  _CountdownDefinition(
    id: 'main',
    title: 'Proximo encuentro',
    subtitle: 'La proxima fecha compartida',
    icon: Icons.favorite_rounded,
    assetIcon: AppIconAssets.contador,
    accent: AppColors.accentRose,
    displayOrder: 0,
    isPinned: true,
  ),
  _CountdownDefinition(
    id: 'trip',
    title: 'Viaje',
    subtitle: 'Escapada, visita o plan grande',
    icon: Icons.flight_takeoff_rounded,
    assetIcon: AppIconAssets.viaje,
    accent: AppColors.accentBlue,
    displayOrder: 1,
  ),
  _CountdownDefinition(
    id: 'anniversary',
    title: 'Aniversario',
    subtitle: 'El día que merece aparecer siempre',
    icon: Icons.auto_awesome_rounded,
    assetIcon: AppIconAssets.aniversario,
    accent: AppColors.accentAmber,
    displayOrder: 2,
  ),
  _CountdownDefinition(
    id: 'birthday',
    title: 'Cumpleaños',
    subtitle: 'La próxima celebración',
    icon: Icons.cake_rounded,
    assetIcon: AppIconAssets.cumpleanos,
    accent: AppColors.accentMint,
    displayOrder: 3,
  ),
];

class CountdownPage extends StatefulWidget {
  const CountdownPage({super.key});

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  late final Future<_CountdownSession?> _sessionFuture;
  Timer? _timer;
  DateTime _now = DateTime.now();
  final Set<String> _savingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<_CountdownSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _CountdownSession(client: client, user: user);
  }

  List<_CountdownItem> _itemsFromRows(List<Map<String, dynamic>> rows) {
    final rowsById = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final id = (row['id'] as String?)?.trim();
      if (id != null && id.isNotEmpty) {
        rowsById[id] = row;
      }
    }

    return _countdownDefinitions.map((definition) {
      final row = rowsById[definition.id];
      return _CountdownItem(
        definition: definition,
        title: definition.id == 'main'
            ? definition.title
            : (row?['title'] as String?)?.trim().isNotEmpty == true
                ? (row!['title'] as String).trim()
                : definition.title,
        targetAt: countdownDateTimeFromSupabase(row?['target_at']),
        updatedAt: countdownDateTimeFromSupabase(row?['updated_at']),
      );
    }).toList()
      ..sort(
        (a, b) => a.definition.displayOrder.compareTo(
          b.definition.displayOrder,
        ),
      );
  }

  Future<void> _pickAndSaveDate(
    _CountdownSession session,
    _CountdownDefinition definition, {
    DateTime? currentTarget,
  }) async {
    final firstDate = DateTime.now();
    final initialDate =
        currentTarget != null && currentTarget.isAfter(firstDate)
            ? currentTarget
            : firstDate.add(const Duration(days: 7));

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
      lastDate: DateTime(firstDate.year + 5),
      builder: (context, child) => _CountdownPickerTheme(child: child),
    );
    if (date == null || !mounted) {
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: currentTarget == null
          ? const TimeOfDay(hour: 20, minute: 0)
          : TimeOfDay.fromDateTime(currentTarget),
      builder: (context, child) => _CountdownPickerTheme(child: child),
    );
    if (time == null || !mounted) {
      return;
    }

    final target = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    if (!target.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige una fecha futura.')),
      );
      return;
    }

    await _saveCountdown(
      session,
      definition: definition,
      targetAt: target,
    );
  }

  Future<void> _saveCountdown(
    _CountdownSession session, {
    required _CountdownDefinition definition,
    required DateTime targetAt,
  }) async {
    setState(() => _savingIds.add(definition.id));

    try {
      await session.client.from(SupabaseTables.sharedCountdowns).upsert(
        <String, dynamic>{
          'id': definition.id,
          'title': definition.title,
          'target_at': targetAt.toUtc().toIso8601String(),
          'countdown_type': definition.id,
          'icon_name': definition.iconName,
          'is_pinned': definition.isPinned,
          'display_order': definition.displayOrder,
          'updated_by': session.user.id,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'couple_id,id',
      );

      await _syncCountdownEventOnCalendar(
        session,
        definition: definition,
        targetAt: targetAt,
      );
      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.countdownChanged,
        title: 'Cuenta atras actualizada',
        body:
            '${definition.title}: ${DateFormat('dd/MM/yyyy HH:mm').format(targetAt)}',
        route: AppRoutes.countdown,
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _savingIds.remove(definition.id));
      }
    }
  }

  Future<void> _syncCountdownEventOnCalendar(
    _CountdownSession session, {
    required _CountdownDefinition definition,
    required DateTime targetAt,
  }) async {
    final safeTitle = definition.title.length > 140
        ? definition.title.substring(0, 140)
        : definition.title;
    final sourceKey = SupabaseTables.countdownSourceKeyFor(definition.id);
    final payload = <String, dynamic>{
      'user_id': session.user.id,
      'title': safeTitle,
      'notes': 'Sincronizado automaticamente desde el contador.',
      'event_date': DateFormat('yyyy-MM-dd').format(targetAt),
      'end_date': DateFormat('yyyy-MM-dd').format(targetAt),
      'source_key': sourceKey,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    try {
      final updatedRows = await _updateCountdownCalendarEvent(
        session,
        sourceKey: sourceKey,
        payload: payload,
      );
      if (updatedRows.isNotEmpty) {
        return;
      }

      try {
        await session.client
            .from(SupabaseTables.calendarEvents)
            .insert(payload);
      } on PostgrestException catch (error) {
        if (error.code != '23505') {
          rethrow;
        }

        await _updateCountdownCalendarEvent(
          session,
          sourceKey: sourceKey,
          payload: payload,
        );
      }
    } catch (_) {
      // Si la tabla no tiene aun source_key en Supabase, no bloqueamos el guardado del contador.
    }
  }

  Future<List<Map<String, dynamic>>> _updateCountdownCalendarEvent(
    _CountdownSession session, {
    required String sourceKey,
    required Map<String, dynamic> payload,
  }) {
    return session.client
        .from(SupabaseTables.calendarEvents)
        .update(payload)
        .eq('source_key', sourceKey)
        .select('id')
        .limit(1);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_CountdownSession?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SharedLoadingState(
            title: 'Conectando contador',
            message: 'Preparando vuestros hitos...',
            icon: Icons.hourglass_empty_rounded,
            accentColor: AppColors.accentOrange,
          );
        }

        if (snapshot.hasError) {
          return _CenteredState(
            icon: Icons.error_outline_rounded,
            title: 'Contador no disponible',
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
              .from(SupabaseTables.sharedCountdowns)
              .stream(primaryKey: <String>['couple_id', 'id'])
              .order('display_order')
              .order('target_at'),
          builder: (context, countdownSnapshot) {
            if (countdownSnapshot.hasError) {
              return const _CenteredState(
                icon: Icons.table_rows_outlined,
                title: 'Falta preparar la tabla',
                message:
                    'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
              );
            }

            final items = _itemsFromRows(
              countdownSnapshot.data ?? <Map<String, dynamic>>[],
            );
            final mainItem = items.firstWhere(
              (item) => item.definition.id == 'main',
            );
            final milestoneItems =
                items.where((item) => item.definition.id != 'main').toList();

            return _CountdownContent(
              now: _now,
              mainItem: mainItem,
              milestones: milestoneItems,
              isLoading: !countdownSnapshot.hasData,
              savingIds: _savingIds,
              onPickDate: (definition, currentTarget) => _pickAndSaveDate(
                session,
                definition,
                currentTarget: currentTarget,
              ),
            );
          },
        );
      },
    );
  }
}

class _CountdownContent extends StatelessWidget {
  const _CountdownContent({
    required this.now,
    required this.mainItem,
    required this.milestones,
    required this.isLoading,
    required this.savingIds,
    required this.onPickDate,
  });

  final DateTime now;
  final _CountdownItem mainItem;
  final List<_CountdownItem> milestones;
  final bool isLoading;
  final Set<String> savingIds;
  final void Function(_CountdownDefinition definition, DateTime? currentTarget)
      onPickDate;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const _CountdownScreenBackground(),
        ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: <Widget>[
            const _CountdownHeader(),
            const SizedBox(height: 18),
            _MainCountdownPanel(
              item: mainItem,
              now: now,
              isLoading: isLoading,
              isSaving: savingIds.contains(mainItem.definition.id),
              onPickDate: () => onPickDate(
                mainItem.definition,
                mainItem.targetAt,
              ),
            ),
            const SizedBox(height: 20),
            const _SectionHeader(
              title: 'Otros hitos',
              subtitle: 'Viajes, celebraciones y fechas que tambien importan.',
            ),
            const SizedBox(height: 12),
            ...milestones.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _MilestonePanel(
                  item: item,
                  now: now,
                  isSaving: savingIds.contains(item.definition.id),
                  onPickDate: () => onPickDate(
                    item.definition,
                    item.targetAt,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CountdownHeader extends StatelessWidget {
  const _CountdownHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Contador',
            textAlign: TextAlign.center,
            style: GoogleFonts.cormorantGaramond(
              color: _CountdownStyle.ink,
              fontSize: 42,
              fontWeight: FontWeight.w700,
              height: .92,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 10),
          const _CountdownTitleDivider(centered: true),
        ],
      ),
    );
  }
}

class _MainCountdownPanel extends StatelessWidget {
  const _MainCountdownPanel({
    required this.item,
    required this.now,
    required this.isLoading,
    required this.isSaving,
    required this.onPickDate,
  });

  final _CountdownItem item;
  final DateTime now;
  final bool isLoading;
  final bool isSaving;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final target = item.targetAt;
    final remaining = countdownRemaining(target, now);
    final isFinished = target != null && !target.isAfter(now);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: _CountdownStyle.leatherGradient,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .74,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _CountdownStyle.gold.withValues(alpha: .52),
          width: 1.3,
        ),
        boxShadow: _CountdownStyle.softShadow,
      ),
      child: Stack(
        children: <Widget>[
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _CountdownStitchPainter()),
            ),
          ),
          Positioned(
            right: -8,
            top: -10,
            child: AppAssetIcon(
              item.definition.assetIcon,
              size: 94,
              opacity: .16,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _LeatherBadge(
                      icon: item.definition.icon,
                      assetIcon: item.definition.assetIcon,
                      color: item.definition.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: GoogleFonts.cormorantGaramond(
                              color: _CountdownStyle.paperSoft,
                              fontSize: 31,
                              fontWeight: FontWeight.w700,
                              height: 1,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 5),
                          _DateChip(
                            label: target == null
                                ? 'Sin fecha compartida'
                                : DateFormat('dd/MM/yyyy HH:mm').format(target),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MainEditDateButton(
                      isSaving: isSaving,
                      hasTarget: target != null,
                      onPressed: onPickDate,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (isLoading)
                  const _InlineCountdownLoading()
                else if (target == null)
                  Text(
                    'Cuando pongais fecha, la cuenta atras aparecera aqui.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _CountdownStyle.mist.withValues(alpha: .88),
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                  )
                else
                  _CountdownTiles(remaining: remaining),
                if (isFinished) ...<Widget>[
                  const SizedBox(height: 14),
                  Text(
                    'La fecha ya ha llegado.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MainEditDateButton extends StatelessWidget {
  const _MainEditDateButton({
    required this.isSaving,
    required this.hasTarget,
    required this.onPressed,
  });

  final bool isSaving;
  final bool hasTarget;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hasTarget ? 'Cambiar fecha' : 'Elegir fecha',
      child: SizedBox.square(
        dimension: 38,
        child: IconButton(
          onPressed: isSaving ? null : onPressed,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: _CountdownStyle.paperSoft.withValues(alpha: .14),
            foregroundColor: _CountdownStyle.paperSoft,
            disabledForegroundColor:
                _CountdownStyle.paperSoft.withValues(alpha: .45),
            side: BorderSide(
              color: _CountdownStyle.gold.withValues(alpha: .36),
            ),
          ),
          icon: isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const AppAssetIcon(
                  AppIconAssets.elegirFecha,
                  size: 20,
                  fallback: Icon(Icons.edit_calendar_outlined, size: 20),
                ),
        ),
      ),
    );
  }
}

class _MilestonePanel extends StatelessWidget {
  const _MilestonePanel({
    required this.item,
    required this.now,
    required this.isSaving,
    required this.onPickDate,
  });

  final _CountdownItem item;
  final DateTime now;
  final bool isSaving;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final target = item.targetAt;
    final remaining = target?.difference(now);
    final effective =
        remaining == null || remaining.isNegative ? Duration.zero : remaining;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _CountdownStyle.paperSoft,
            _CountdownStyle.paper,
          ],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .42,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _CountdownStyle.border),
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _LeatherBadge(
              icon: item.definition.icon,
              assetIcon: item.definition.assetIcon,
              color: item.definition.accent,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.cormorantGaramond(
                                color: _CountdownStyle.ink,
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                height: 1.04,
                                letterSpacing: 0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.definition.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: _CountdownStyle.ink
                                        .withValues(alpha: .66),
                                    fontWeight: FontWeight.w800,
                                    height: 1.22,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _EditMilestoneButton(
                        isSaving: isSaving,
                        onPressed: onPickDate,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (target == null)
                    _MutedLeatherStrip(
                      label: 'Sin fecha todavia',
                      icon: Icons.event_busy_rounded,
                    )
                  else
                    _MilestoneRemainingStrip(
                      target: target,
                      remaining: effective,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MilestoneRemainingStrip extends StatelessWidget {
  const _MilestoneRemainingStrip({
    required this.target,
    required this.remaining,
  });

  final DateTime target;
  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24);
    final dateLabel = DateFormat('dd/MM/yyyy HH:mm').format(target);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CountdownStyle.leatherDark,
        borderRadius: BorderRadius.circular(8),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: _CountdownStyle.gold.withValues(alpha: .34)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: <Widget>[
            const AppAssetIcon(
              AppIconAssets.contador,
              size: 18,
              fallback: Icon(
                Icons.hourglass_bottom_rounded,
                color: _CountdownStyle.gold,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _CountdownStyle.mist,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$days d ${hours.toString().padLeft(2, '0')} h',
              style: GoogleFonts.cormorantGaramond(
                color: _CountdownStyle.paperSoft,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MutedLeatherStrip extends StatelessWidget {
  const _MutedLeatherStrip({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CountdownStyle.leather.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _CountdownStyle.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: <Widget>[
            Icon(icon, color: _CountdownStyle.caramel, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _CountdownStyle.ink.withValues(alpha: .7),
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditMilestoneButton extends StatelessWidget {
  const _EditMilestoneButton({
    required this.isSaving,
    required this.onPressed,
  });

  final bool isSaving;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Cambiar fecha',
      child: SizedBox.square(
        dimension: 38,
        child: IconButton(
          onPressed: isSaving ? null : onPressed,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: _CountdownStyle.leatherDark,
            foregroundColor: _CountdownStyle.paperSoft,
            disabledForegroundColor:
                _CountdownStyle.paperSoft.withValues(alpha: .45),
          ),
          icon: isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const AppAssetIcon(
                  AppIconAssets.elegirFecha,
                  size: 20,
                  fallback: Icon(Icons.edit_calendar_outlined, size: 20),
                ),
        ),
      ),
    );
  }
}

class _LeatherBadge extends StatelessWidget {
  const _LeatherBadge({
    required this.icon,
    required this.assetIcon,
    required this.color,
  });

  final IconData icon;
  final String assetIcon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (assetIcon == AppIconAssets.contador) {
      return AppAssetIcon(
        assetIcon,
        size: 46,
        padding: const EdgeInsets.all(5),
        fallback: Icon(icon, color: _CountdownStyle.paperSoft, size: 23),
      );
    }

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _CountdownStyle.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: color.withValues(alpha: .72)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 7,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: AppAssetIcon(
        assetIcon,
        size: 34,
        padding: const EdgeInsets.all(6),
        fallback: Icon(icon, color: _CountdownStyle.paperSoft, size: 23),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: GoogleFonts.cormorantGaramond(
            color: _CountdownStyle.ink,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _CountdownStyle.ink.withValues(alpha: .68),
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 9),
        const _CountdownTitleDivider(),
      ],
    );
  }
}

class _CountdownTitleDivider extends StatelessWidget {
  const _CountdownTitleDivider({this.centered = false});

  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment:
          centered ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: <Widget>[
        const _CountdownDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _CountdownStyle.gold.withValues(alpha: .72),
            shape: BoxShape.circle,
          ),
        ),
        const _CountdownDividerLine(reversed: true),
      ],
    );
  }
}

class _CountdownDividerLine extends StatelessWidget {
  const _CountdownDividerLine({this.reversed = false});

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
                    _CountdownStyle.gold.withValues(alpha: .48),
                    _CountdownStyle.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _CountdownStyle.gold.withValues(alpha: 0),
                    _CountdownStyle.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _CountdownScreenBackground extends StatelessWidget {
  const _CountdownScreenBackground();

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
              decoration: BoxDecoration(color: _CountdownStyle.paper),
            ),
          ),
        ),
        const CustomPaint(
          painter: _CountdownPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _CountdownPaperTexturePainter extends CustomPainter {
  const _CountdownPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 84; i++) {
      final dx = (i * 41.0) % size.width;
      final dy = (i * 83.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .62 : .36, speckPaint);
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

class _CountdownStitchPainter extends CustomPainter {
  const _CountdownStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 16 || size.height <= 16) {
      return;
    }

    final stitchPaint = Paint()
      ..color = _CountdownStyle.caramel.withValues(alpha: .52)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(8, 8, size.width - 16, size.height - 16),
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

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _CountdownStyle.paperSoft.withValues(alpha: .9),
        borderRadius: BorderRadius.circular(99),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .24,
        ),
        border: Border.all(color: _CountdownStyle.gold.withValues(alpha: .34)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const AppAssetIcon(
              AppIconAssets.eventoProgramado,
              size: 15,
              fallback: Icon(
                Icons.event_available_rounded,
                color: _CountdownStyle.leatherDark,
                size: 15,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: _CountdownStyle.leatherDark,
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

class _InlineCountdownLoading extends StatelessWidget {
  const _InlineCountdownLoading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 200,
      child: SharedLoadingState(
        title: 'Cargando fecha compartida...',
        message: 'Ordenando la cuenta atras principal.',
        icon: Icons.event_available_rounded,
        accentColor: AppColors.accentOrange,
      ),
    );
  }
}

class _CountdownTiles extends StatelessWidget {
  const _CountdownTiles({required this.remaining});

  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24);
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);

    return Row(
      children: <Widget>[
        Expanded(child: _TimeTile(value: days, label: 'Dias')),
        const SizedBox(width: 8),
        Expanded(child: _TimeTile(value: hours, label: 'Horas')),
        const SizedBox(width: 8),
        Expanded(child: _TimeTile(value: minutes, label: 'Min')),
        const SizedBox(width: 8),
        Expanded(child: _TimeTile(value: seconds, label: 'Seg')),
      ],
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.value,
    required this.label,
  });

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 88,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _CountdownStyle.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: _CountdownStyle.gold.withValues(alpha: .46)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x30000000),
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
              _CountdownStyle.paperSoft,
              _CountdownStyle.paper,
              Color(0xFFE4D4C4),
            ],
          ),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .26,
          ),
          border: Border.all(
            color: _CountdownStyle.leatherDark.withValues(alpha: 0.55),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned(
              left: 10,
              top: 10,
              child: Icon(
                Icons.pets_rounded,
                color: _CountdownStyle.ink.withValues(alpha: .06),
                size: 18,
              ),
            ),
            Positioned(
              right: 9,
              bottom: 12,
              child: Icon(
                Icons.pets_rounded,
                color: _CountdownStyle.ink.withValues(alpha: .05),
                size: 15,
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value.toString().padLeft(2, '0'),
                    style: GoogleFonts.cormorantGaramond(
                      color: _CountdownStyle.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      letterSpacing: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: _CountdownStyle.caramel,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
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

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 42, color: AppColors.accentOrange),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            if (message.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CountdownDefinition {
  const _CountdownDefinition({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.assetIcon,
    required this.accent,
    required this.displayOrder,
    this.isPinned = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String assetIcon;
  final Color accent;
  final int displayOrder;
  final bool isPinned;

  String get iconName {
    return switch (id) {
      'main' => 'favorite',
      'trip' => 'flight',
      'anniversary' => 'sparkles',
      'birthday' => 'cake',
      _ => 'hourglass',
    };
  }
}

class _CountdownItem {
  const _CountdownItem({
    required this.definition,
    required this.title,
    required this.targetAt,
    required this.updatedAt,
  });

  final _CountdownDefinition definition;
  final String title;
  final DateTime? targetAt;
  final DateTime? updatedAt;
}

class _CountdownSession {
  const _CountdownSession({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;
}
