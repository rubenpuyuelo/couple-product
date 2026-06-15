import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';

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

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) {
      return DateTime(value.year, value.month, value.day);
    }
    if (value is String) {
      final parsed = DateTime.tryParse(value);
      if (parsed != null) {
        return DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    return null;
  }

  DateTime _parseUpdatedAt(Object? value) {
    if (value is DateTime) {
      return value.toUtc();
    }
    if (value is String) {
      return DateTime.tryParse(value)?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  List<_TimelineEntry> _buildEntries({
    required SupabaseClient client,
    required List<Map<String, dynamic>> memoryRows,
    required List<Map<String, dynamic>> eventRows,
    required List<Map<String, dynamic>> eventPhotoRows,
  }) {
    final entries = <_TimelineEntry>[];

    for (final row in memoryRows) {
      final date = _parseDate(row['memory_date']);
      if (date == null) {
        continue;
      }

      final updatedAt = _parseUpdatedAt(row['updated_at']);
      final photoPath = _trimmedOrNull(row['photo_path'] as String?);
      final note = _trimmedOrNull(row['memory_note'] as String?);
      final songTitle = _trimmedOrNull(row['song_title'] as String?);
      final songArtist = _trimmedOrNull(row['song_artist'] as String?);
      final songCoverUrl = _trimmedOrNull(row['song_cover_url'] as String?);

      if (photoPath != null) {
        entries.add(
          _TimelineEntry(
            date: date,
            updatedAt: updatedAt,
            kind: _TimelineKind.photo,
            title: note ?? '',
            linkedSongTitle: songTitle == null
                ? null
                : songArtist == null
                    ? songTitle
                    : '$songTitle - $songArtist',
            linkedSongCoverUrl: songCoverUrl,
            imageUrls: <String>[
              client.storage
                  .from(SupabaseTables.calendarDayPhotosBucket)
                  .getPublicUrl(photoPath),
            ],
          ),
        );
      }

      if (songTitle != null && photoPath == null) {
        entries.add(
          _TimelineEntry(
            date: date,
            updatedAt: updatedAt,
            kind: _TimelineKind.song,
            title: songArtist == null ? songTitle : '$songTitle - $songArtist',
            imageUrls: songCoverUrl == null
                ? const <String>[]
                : <String>[songCoverUrl],
          ),
        );
      }

      if (note != null && photoPath == null) {
        entries.add(
          _TimelineEntry(
            date: date,
            updatedAt: updatedAt,
            kind: _TimelineKind.note,
            title: note,
          ),
        );
      }
    }

    for (final row in eventRows) {
      final date = _parseDate(row['event_date']);
      if (date == null) {
        continue;
      }

      final endDate = _parseDate(row['end_date']);
      final effectiveEndDate =
          endDate == null || endDate.isBefore(date) ? date : endDate;
      final title =
          _trimmedOrNull(row['title'] as String?) ?? 'Fecha compartida';
      final notes = _trimmedOrNull(row['notes'] as String?);
      final location = _trimmedOrNull(row['location'] as String?);
      final sourceKey = _trimmedOrNull(row['source_key'] as String?);
      final isCountdown =
          sourceKey != null && sourceKey.startsWith('countdown_');
      final bodyParts = <String>[
        if (location != null) location,
        if (notes != null && !notes.startsWith('Sincronizado')) notes,
      ];

      entries.add(
        _TimelineEntry(
          date: date,
          endDate: effectiveEndDate,
          updatedAt: _parseUpdatedAt(row['updated_at']),
          kind: isCountdown ? _TimelineKind.countdown : _TimelineKind.event,
          title: title,
          eventId: row['id'] as String?,
          body: bodyParts.isEmpty ? null : bodyParts.join(' · '),
        ),
      );
    }

    for (final row in eventPhotoRows) {
      final photoPath = _trimmedOrNull(row['photo_path'] as String?);
      if (photoPath == null) {
        continue;
      }

      final fallbackDate = _parseDate(row['photo_date']) ??
          _parseDate(row['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      entries.add(
        _TimelineEntry(
          date: fallbackDate,
          updatedAt: _parseUpdatedAt(row['updated_at']),
          kind: _TimelineKind.photo,
          title: 'Foto de evento',
          eventId: row['event_id'] as String?,
          imageUrls: <String>[
            client.storage
                .from(SupabaseTables.calendarEventPhotosBucket)
                .getPublicUrl(photoPath),
          ],
        ),
      );
    }

    final groupedEntries = _groupPhotosWithEvents(entries);

    groupedEntries.sort((a, b) {
      final dateCompare = a.date.compareTo(b.date);
      if (dateCompare != 0) {
        return dateCompare;
      }
      final kindCompare = a.kind.sortOrder.compareTo(b.kind.sortOrder);
      if (kindCompare != 0) {
        return kindCompare;
      }
      return a.updatedAt.compareTo(b.updatedAt);
    });

    return groupedEntries;
  }

  List<_TimelineEntry> _groupPhotosWithEvents(List<_TimelineEntry> entries) {
    final eventEntries =
        entries.where((entry) => entry.isEventGroup).toList(growable: false);
    if (eventEntries.isEmpty) {
      return entries;
    }

    final photosByEvent = <_TimelineEntry, List<String>>{};
    final absorbedPhotos = <_TimelineEntry>{};

    for (final entry in entries) {
      if (entry.kind != _TimelineKind.photo || entry.imageUrls.isEmpty) {
        continue;
      }

      final eventEntry = _eventEntryForPhoto(entry, eventEntries);
      if (eventEntry == null) {
        continue;
      }

      (photosByEvent[eventEntry] ??= <String>[]).addAll(entry.imageUrls);
      absorbedPhotos.add(entry);
    }

    final groupedEntries = <_TimelineEntry>[];
    for (final entry in entries) {
      if (absorbedPhotos.contains(entry)) {
        continue;
      }

      final eventPhotos = photosByEvent[entry];
      if (eventPhotos == null || eventPhotos.isEmpty) {
        groupedEntries.add(entry);
        continue;
      }

      groupedEntries.add(
        entry.copyWith(
          imageUrls: <String>[
            ...entry.imageUrls,
            ...eventPhotos,
          ],
        ),
      );
    }

    return groupedEntries;
  }

  _TimelineEntry? _eventEntryForPhoto(
    _TimelineEntry photo,
    List<_TimelineEntry> eventEntries,
  ) {
    final eventId = photo.eventId;
    if (eventId != null && eventId.isNotEmpty) {
      for (final eventEntry in eventEntries) {
        if (eventEntry.eventId == eventId) {
          return eventEntry;
        }
      }
    }

    for (final eventEntry in eventEntries) {
      if (!photo.date.isBefore(eventEntry.date) &&
          !photo.date.isAfter(eventEntry.effectiveEndDate)) {
        return eventEntry;
      }
    }

    return null;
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

                    final entries = _buildEntries(
                      client: session.client,
                      memoryRows: memoriesSnapshot.data!,
                      eventRows: eventsSnapshot.data!,
                      eventPhotoRows: eventPhotosSnapshot.data!,
                    );

                    return _TimelineContent(entries: entries);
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
  const _TimelineContent({required this.entries});

  final List<_TimelineEntry> entries;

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
              _TimelineList(entries: entries),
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
  const _TimelineList({required this.entries});

  final List<_TimelineEntry> entries;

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
    required this.entry,
    required this.showDate,
    required this.isLast,
  });

  final _TimelineEntry entry;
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
            child: _TimelineEntryPanel(entry: entry),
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
  const _TimelineEntryPanel({required this.entry});

  final _TimelineEntry entry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSong = entry.kind == _TimelineKind.song;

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
                  if (entry.imageUrls.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    _TimelineImageGrid(imageUrls: entry.imageUrls),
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
  const _TimelineImageGrid({required this.imageUrls});

  final List<String> imageUrls;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: _TimelineNetworkImage(imageUrl: imageUrls.first),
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
          children: imageUrls.map((imageUrl) {
            return SizedBox(
              width: itemWidth,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _TimelineNetworkImage(imageUrl: imageUrl),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _TimelineNetworkImage extends StatelessWidget {
  const _TimelineNetworkImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => DecoratedBox(
        decoration: BoxDecoration(
          color: _TimelineStyle.leather.withValues(alpha: .12),
        ),
        child: const Center(
          child: Icon(
            Icons.image_not_supported_outlined,
            color: _TimelineStyle.caramel,
          ),
        ),
      ),
    );
  }
}

class _TimelineKindBadge extends StatelessWidget {
  const _TimelineKindBadge({required this.kind});

  final _TimelineKind kind;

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

class _TimelineEntry {
  const _TimelineEntry({
    required this.date,
    required this.updatedAt,
    required this.kind,
    required this.title,
    this.endDate,
    this.eventId,
    this.body,
    this.imageUrls = const <String>[],
    this.linkedSongTitle,
    this.linkedSongCoverUrl,
  });

  final DateTime date;
  final DateTime? endDate;
  final DateTime updatedAt;
  final _TimelineKind kind;
  final String title;
  final String? eventId;
  final String? body;
  final List<String> imageUrls;
  final String? linkedSongTitle;
  final String? linkedSongCoverUrl;

  DateTime get effectiveEndDate {
    final parsedEndDate = endDate;
    if (parsedEndDate == null || parsedEndDate.isBefore(date)) {
      return date;
    }
    return parsedEndDate;
  }

  bool get isEventGroup =>
      kind == _TimelineKind.event || kind == _TimelineKind.countdown;

  _TimelineEntry copyWith({
    DateTime? updatedAt,
    List<String>? imageUrls,
  }) {
    return _TimelineEntry(
      date: date,
      endDate: endDate,
      updatedAt: updatedAt ?? this.updatedAt,
      kind: kind,
      title: title,
      eventId: eventId,
      body: body,
      imageUrls: imageUrls ?? this.imageUrls,
      linkedSongTitle: linkedSongTitle,
      linkedSongCoverUrl: linkedSongCoverUrl,
    );
  }
}

enum _TimelineKind {
  photo,
  song,
  event,
  countdown,
  note;

  IconData get icon {
    return switch (this) {
      _TimelineKind.photo => Icons.photo_camera_back_rounded,
      _TimelineKind.song => Icons.music_note_rounded,
      _TimelineKind.event => Icons.event_available_rounded,
      _TimelineKind.countdown => Icons.hourglass_bottom_rounded,
      _TimelineKind.note => Icons.edit_note_rounded,
    };
  }

  String? get assetIcon {
    return switch (this) {
      _TimelineKind.photo => AppIconAssets.esImagen,
      _TimelineKind.song => AppIconAssets.esCancion,
      _TimelineKind.event => AppIconAssets.eventoProgramado,
      _TimelineKind.countdown => AppIconAssets.contador,
      _TimelineKind.note => null,
    };
  }

  String get label {
    return switch (this) {
      _TimelineKind.photo => 'Foto',
      _TimelineKind.song => 'Cancion',
      _TimelineKind.event => 'Plan',
      _TimelineKind.countdown => 'Cuenta atras',
      _TimelineKind.note => 'Nota',
    };
  }

  Color get color {
    return switch (this) {
      _TimelineKind.photo => AppColors.accentBlue,
      _TimelineKind.song => AppColors.accentRose,
      _TimelineKind.event => AppColors.accentMint,
      _TimelineKind.countdown => _TimelineStyle.gold,
      _TimelineKind.note => AppColors.accentViolet,
    };
  }

  int get sortOrder {
    return switch (this) {
      _TimelineKind.photo => 0,
      _TimelineKind.song => 1,
      _TimelineKind.countdown => 2,
      _TimelineKind.event => 3,
      _TimelineKind.note => 4,
    };
  }
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}
