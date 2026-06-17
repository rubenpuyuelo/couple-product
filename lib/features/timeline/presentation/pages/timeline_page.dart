import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../calendar/presentation/widgets/calendar_private_image.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../timeline_entries_mapper.dart';

class _TimelineStyle {
  const _TimelineStyle._();

  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const border = Color(0xFFE5D4B8);
  static const ink = Color(0xFF2E211B);
  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);

  static TextStyle title(BuildContext context, {double size = 38}) {
    return GoogleFonts.cormorantGaramond(
      color: ink,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: .95,
      letterSpacing: 0,
    );
  }
}

class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key});

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  late final Future<_TimelineSession?> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
  }

  Future<_TimelineSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _TimelineSession(client: client, user: user);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TimelineSession?>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SharedLoadingState(
            title: 'Preparando historia',
            message: 'Ordenando recuerdos, canciones y planes...',
            icon: Icons.timeline_rounded,
            accentColor: _TimelineStyle.caramel,
          );
        }

        if (snapshot.hasError) {
          return _CenteredTimelineState(
            icon: Icons.error_outline_rounded,
            title: 'Historia no disponible',
            message: '${snapshot.error}',
          );
        }

        final session = snapshot.data;
        if (session == null) {
          return const _CenteredTimelineState(
            icon: Icons.cloud_off_outlined,
            title: 'Supabase no configurado',
            message:
                'Arranca la app con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY.',
          );
        }

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: session.client
              .from(SupabaseTables.calendarDayMemories)
              .stream(primaryKey: <String>['id']).order('memory_date'),
          builder: (context, memoriesSnapshot) {
            if (memoriesSnapshot.hasError) {
              return const _CenteredTimelineState(
                icon: Icons.table_rows_outlined,
                title: 'Falta preparar la tabla',
                message:
                    'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
              );
            }

            if (!memoriesSnapshot.hasData) {
              return const SharedLoadingState(
                title: 'Leyendo recuerdos',
                message: 'Buscando fotos y canciones guardadas...',
                icon: Icons.photo_library_rounded,
                accentColor: _TimelineStyle.caramel,
              );
            }

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: session.client
                  .from(SupabaseTables.calendarEvents)
                  .stream(primaryKey: <String>['id'])
                  .order('event_date')
                  .order('created_at'),
              builder: (context, eventsSnapshot) {
                if (eventsSnapshot.hasError) {
                  return const _CenteredTimelineState(
                    icon: Icons.table_rows_outlined,
                    title: 'Falta preparar la tabla',
                    message:
                        'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                  );
                }

                if (!eventsSnapshot.hasData) {
                  return const SharedLoadingState(
                    title: 'Ordenando planes',
                    message: 'Colocando los eventos en la historia...',
                    icon: Icons.event_note_rounded,
                    accentColor: _TimelineStyle.caramel,
                  );
                }

                return StreamBuilder<List<Map<String, dynamic>>>(
                  stream: session.client
                      .from(SupabaseTables.calendarEventPhotos)
                      .stream(primaryKey: <String>['id']).order('created_at'),
                  builder: (context, eventPhotosSnapshot) {
                    if (eventPhotosSnapshot.hasError) {
                      return const _CenteredTimelineState(
                        icon: Icons.table_rows_outlined,
                        title: 'Falta preparar la tabla',
                        message:
                            'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                      );
                    }

                    if (!eventPhotosSnapshot.hasData) {
                      return const SharedLoadingState(
                        title: 'Colocando fotos',
                        message: 'Preparando las imagenes de los eventos...',
                        icon: Icons.image_rounded,
                        accentColor: _TimelineStyle.caramel,
                      );
                    }

                    final entries = buildTimelineEntries(
                      memoryRows: memoriesSnapshot.data!,
                      eventRows: eventsSnapshot.data!,
                      eventPhotoRows: eventPhotosSnapshot.data!,
                    );

                    return _TimelineContent(
                      client: session.client,
                      entries: entries,
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _TimelineContent extends StatelessWidget {
  const _TimelineContent({
    required this.client,
    required this.entries,
  });

  final SupabaseClient client;
  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const _TimelineBackground(),
        ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: <Widget>[
            const _TimelineHeader(),
            const SizedBox(height: 20),
            if (entries.isEmpty)
              const _TimelineEmptyState()
            else
              _TimelineList(client: client, entries: entries),
          ],
        ),
      ],
    );
  }
}

class _TimelineHeader extends StatelessWidget {
  const _TimelineHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Nuestra historia',
            textAlign: TextAlign.center,
            style: _TimelineStyle.title(context, size: 42),
          ),
          const SizedBox(height: 10),
          const _TimelineTitleDivider(),
        ],
      ),
    );
  }
}

class _TimelineList extends StatelessWidget {
  const _TimelineList({
    required this.client,
    required this.entries,
  });

  final SupabaseClient client;
  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    DateTime? previousDate;
    int? previousYear;

    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (previousYear != entry.date.year) {
        children.add(_TimelineYearDivider(year: entry.date.year));
        previousYear = entry.date.year;
      }
      final showDate = previousDate == null ||
          previousDate.year != entry.date.year ||
          previousDate.month != entry.date.month ||
          previousDate.day != entry.date.day;
      children.add(
        _TimelineRow(
          client: client,
          entry: entry,
          showDate: showDate,
          isLast: index == entries.length - 1,
        ),
      );
      previousDate = entry.date;
    }

    return Column(children: children);
  }
}

class _TimelineYearDivider extends StatelessWidget {
  const _TimelineYearDivider({required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    _TimelineStyle.gold.withValues(alpha: 0),
                    _TimelineStyle.gold.withValues(alpha: .45),
                  ],
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: _TimelineStyle.leatherDark,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: _TimelineStyle.gold.withValues(alpha: .42),
              ),
              image: const DecorationImage(
                image: AssetImage('assets/images/LeatherBackground.png'),
                fit: BoxFit.cover,
                opacity: .72,
              ),
            ),
            child: Text(
              '$year',
              style: GoogleFonts.cormorantGaramond(
                color: _TimelineStyle.paperSoft,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    _TimelineStyle.gold.withValues(alpha: .45),
                    _TimelineStyle.gold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.client,
    required this.entry,
    required this.showDate,
    required this.isLast,
  });

  final SupabaseClient client;
  final TimelineEntry entry;
  final bool showDate;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 76,
          child: Column(
            children: <Widget>[
              if (showDate)
                _DateMedallion(date: entry.date)
              else
                const SizedBox(height: 22),
              Container(
                width: 2,
                height: isLast ? 26 : 112,
                decoration: BoxDecoration(
                  color: _TimelineStyle.caramel.withValues(alpha: .32),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: showDate ? 29 : 15),
          child: Container(
            width: 16,
            height: 1,
            decoration: BoxDecoration(
              color: _TimelineStyle.caramel.withValues(alpha: .3),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: isLast ? 0 : 14,
              top: showDate ? 0 : 4,
            ),
            child: _TimelineEntryPanel(client: client, entry: entry),
          ),
        ),
      ],
    );
  }
}

class _DateMedallion extends StatelessWidget {
  const _DateMedallion({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 58,
      height: 58,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _TimelineStyle.leatherDark,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .74,
        ),
        border: Border.all(color: _TimelineStyle.gold.withValues(alpha: .48)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x285A3425),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const IgnorePointer(
            child: CustomPaint(painter: _TimelineLeatherStitchPainter()),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                DateFormat('d').format(date),
                style: GoogleFonts.cormorantGaramond(
                  color: _TimelineStyle.paperSoft,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: .9,
                ),
              ),
              Text(
                DateFormat('MMM', 'es').format(date).toUpperCase(),
                style: TextStyle(
                  color: _TimelineStyle.gold.withValues(alpha: .9),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineLeatherStitchPainter extends CustomPainter {
  const _TimelineLeatherStitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 16 || size.height <= 16) {
      return;
    }

    final stitchPaint = Paint()
      ..color = _TimelineStyle.gold.withValues(alpha: .46)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..addOval(Rect.fromLTWH(6, 6, size.width - 12, size.height - 12));

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + 5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), stitchPaint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TimelineEntryPanel extends StatelessWidget {
  const _TimelineEntryPanel({
    required this.client,
    required this.entry,
  });

  final SupabaseClient client;
  final TimelineEntry entry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSong = entry.kind == TimelineKind.song;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _TimelineStyle.paperSoft,
            _TimelineStyle.paper,
          ],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .4,
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSong
              ? _TimelineStyle.border.withValues(alpha: .62)
              : _TimelineStyle.border,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: isSong ? Color(0x145A3425) : Color(0x245A3425),
            blurRadius: isSong ? 6 : 10,
            offset: Offset(0, isSong ? 3 : 6),
          ),
          const BoxShadow(
            color: Color(0x80FFFFFF),
            blurRadius: 1,
            offset: Offset(0, -1),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(isSong ? 10 : 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TimelineKindBadge(kind: entry.kind),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (entry.title.isNotEmpty) ...<Widget>[
                    Text(
                      entry.title,
                      style: GoogleFonts.cormorantGaramond(
                        color: _TimelineStyle.ink,
                        fontSize: isSong ? 18 : 22,
                        fontWeight: FontWeight.w700,
                        height: 1.03,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    DateFormat('EEEE, d MMMM yyyy', 'es').format(entry.date),
                    style: textTheme.bodySmall?.copyWith(
                      color: _TimelineStyle.caramel,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (entry.body != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      entry.body!,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: _TimelineStyle.ink.withValues(alpha: .76),
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ],
                  if (entry.allImageCount > 0) ...<Widget>[
                    const SizedBox(height: 10),
                    _TimelineImageGrid(
                      client: client,
                      imageReferences: entry.imageReferences,
                      externalImageUrls: entry.externalImageUrls,
                    ),
                  ],
                  if (entry.linkedSongTitle != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _TimelineLinkedSong(
                      title: entry.linkedSongTitle!,
                      coverUrl: entry.linkedSongCoverUrl,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineLinkedSong extends StatelessWidget {
  const _TimelineLinkedSong({
    required this.title,
    required this.coverUrl,
  });

  final String title;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox.square(
            dimension: 30,
            child: coverUrl == null
                ? const DecoratedBox(
                    decoration: BoxDecoration(
                      color: _TimelineStyle.leatherDark,
                      image: DecorationImage(
                        image: AssetImage(
                          'assets/images/LeatherBackground.png',
                        ),
                        fit: BoxFit.cover,
                        opacity: .72,
                      ),
                    ),
                    child: Center(
                      child: AppAssetIcon(
                        AppIconAssets.esCancion,
                        size: 18,
                        fallback: Icon(Icons.music_note_rounded, size: 16),
                      ),
                    ),
                  )
                : Image.network(
                    coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const DecoratedBox(
                      decoration: BoxDecoration(
                        color: _TimelineStyle.leatherDark,
                      ),
                      child: Center(
                        child: AppAssetIcon(
                          AppIconAssets.esCancion,
                          size: 18,
                          fallback: Icon(Icons.music_note_rounded, size: 16),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _TimelineStyle.ink.withValues(alpha: .72),
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ],
    );
  }
}

class _TimelineImageGrid extends StatelessWidget {
  const _TimelineImageGrid({
    required this.client,
    required this.imageReferences,
    required this.externalImageUrls,
  });

  final SupabaseClient client;
  final List<TimelineImageReference> imageReferences;
  final List<String> externalImageUrls;

  @override
  Widget build(BuildContext context) {
    final itemCount = imageReferences.length + externalImageUrls.length;
    if (itemCount == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: _TimelineImageTile(
            client: client,
            imageReference:
                imageReferences.isEmpty ? null : imageReferences.first,
            externalImageUrl:
                externalImageUrls.isEmpty ? null : externalImageUrls.first,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 6.0;
        final itemWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final imageReference in imageReferences)
              _TimelineImageGridItem(
                width: itemWidth,
                child: _TimelineImageTile(
                  client: client,
                  imageReference: imageReference,
                ),
              ),
            for (final externalImageUrl in externalImageUrls)
              _TimelineImageGridItem(
                width: itemWidth,
                child: _TimelineImageTile(
                  client: client,
                  externalImageUrl: externalImageUrl,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TimelineImageGridItem extends StatelessWidget {
  const _TimelineImageGridItem({
    required this.width,
    required this.child,
  });

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: AspectRatio(
          aspectRatio: 1,
          child: child,
        ),
      ),
    );
  }
}

class _TimelineImageTile extends StatelessWidget {
  const _TimelineImageTile({
    required this.client,
    this.imageReference,
    this.externalImageUrl,
  });

  final SupabaseClient client;
  final TimelineImageReference? imageReference;
  final String? externalImageUrl;

  @override
  Widget build(BuildContext context) {
    final imageReference = this.imageReference;
    if (imageReference != null) {
      return CalendarPrivateImage(
        client: client,
        bucketId: imageReference.bucketId,
        objectPath: imageReference.objectPath,
        fit: BoxFit.cover,
        errorBuilder: _timelineImageErrorBuilder,
      );
    }

    final imageUrl = externalImageUrl;
    if (imageUrl == null || imageUrl.isEmpty) {
      return _timelineImageErrorBuilder(context, Object(), StackTrace.current);
    }

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: _timelineImageErrorBuilder,
    );
  }
}

class _TimelineKindBadge extends StatelessWidget {
  const _TimelineKindBadge({required this.kind});

  final TimelineKind kind;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: kind.label,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _TimelineStyle.leatherDark,
          image: const DecorationImage(
            image: AssetImage('assets/images/LeatherBackground.png'),
            fit: BoxFit.cover,
            opacity: .72,
          ),
          border: Border.all(color: kind.color.withValues(alpha: .72)),
        ),
        child: kind.assetIcon == null
            ? Icon(kind.icon, color: _TimelineStyle.paperSoft, size: 21)
            : AppAssetIcon(
                kind.assetIcon!,
                size: 32,
                padding: const EdgeInsets.all(6),
                fallback: Icon(
                  kind.icon,
                  color: _TimelineStyle.paperSoft,
                  size: 21,
                ),
              ),
      ),
    );
  }
}

class _TimelineEmptyState extends StatelessWidget {
  const _TimelineEmptyState();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _TimelineStyle.paperSoft.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _TimelineStyle.border),
        image: const DecorationImage(
          image: AssetImage('assets/images/PaperTexture.png'),
          fit: BoxFit.cover,
          opacity: .36,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Row(
          children: <Widget>[
            SizedBox.square(
              dimension: 56,
              child: const Icon(
                Icons.auto_stories_rounded,
                color: _TimelineStyle.caramel,
                size: 40,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Cuando guardeis fotos, canciones o planes, apareceran aqui.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: _TimelineStyle.ink,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineTitleDivider extends StatelessWidget {
  const _TimelineTitleDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const _TimelineDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _TimelineStyle.gold.withValues(alpha: .72),
            shape: BoxShape.circle,
          ),
        ),
        const _TimelineDividerLine(reversed: true),
      ],
    );
  }
}

class _TimelineDividerLine extends StatelessWidget {
  const _TimelineDividerLine({this.reversed = false});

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
                    _TimelineStyle.gold.withValues(alpha: .48),
                    _TimelineStyle.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _TimelineStyle.gold.withValues(alpha: 0),
                    _TimelineStyle.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _TimelineBackground extends StatelessWidget {
  const _TimelineBackground();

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
              decoration: BoxDecoration(color: _TimelineStyle.paper),
            ),
          ),
        ),
        const CustomPaint(
          painter: _TimelinePaperPainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _TimelinePaperPainter extends CustomPainter {
  const _TimelinePaperPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 88; i++) {
      final dx = (i * 47.0) % size.width;
      final dy = (i * 73.0) % size.height;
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

class _CenteredTimelineState extends StatelessWidget {
  const _CenteredTimelineState({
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 42, color: _TimelineStyle.caramel),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            if (message.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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

class _TimelineSession {
  const _TimelineSession({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;
}

extension _TimelineKindPresentation on TimelineKind {
  IconData get icon {
    return switch (this) {
      TimelineKind.photo => Icons.photo_camera_back_rounded,
      TimelineKind.song => Icons.music_note_rounded,
      TimelineKind.event => Icons.event_available_rounded,
      TimelineKind.countdown => Icons.hourglass_bottom_rounded,
      TimelineKind.note => Icons.edit_note_rounded,
    };
  }

  String? get assetIcon {
    return switch (this) {
      TimelineKind.photo => AppIconAssets.esImagen,
      TimelineKind.song => AppIconAssets.esCancion,
      TimelineKind.event => AppIconAssets.eventoProgramado,
      TimelineKind.countdown => AppIconAssets.contador,
      TimelineKind.note => null,
    };
  }

  String get label {
    return switch (this) {
      TimelineKind.photo => 'Foto',
      TimelineKind.song => 'Cancion',
      TimelineKind.event => 'Plan',
      TimelineKind.countdown => 'Cuenta atras',
      TimelineKind.note => 'Nota',
    };
  }

  Color get color {
    return switch (this) {
      TimelineKind.photo => AppColors.accentBlue,
      TimelineKind.song => AppColors.accentRose,
      TimelineKind.event => AppColors.accentMint,
      TimelineKind.countdown => _TimelineStyle.gold,
      TimelineKind.note => AppColors.accentViolet,
    };
  }
}

Widget _timelineImageErrorBuilder(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
) {
  return DecoratedBox(
    decoration: BoxDecoration(
      color: _TimelineStyle.leather.withValues(alpha: .12),
    ),
    child: const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: _TimelineStyle.caramel,
      ),
    ),
  );
}
