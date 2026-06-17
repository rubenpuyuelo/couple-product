import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../../core/services/push_notification_service.dart';
import '../../../../supabase/supabase_access.dart';
import '../../../../supabase/supabase_tables.dart';
import '../widgets/calendar_private_image.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';

typedef MemoryNoteSaver = Future<bool> Function(String? note);
typedef _MemorySongSaver = Future<bool> Function(_AlbumSongDraft song);

const Color _albumBg = Color(0xFFF6EFE2);
const Color _albumCream = Color(0xFFF6EFE2);
const Color _albumPaper = Color(0xFFFFFAEF);
const Color _albumInk = Color(0xFF2A211C);
const Color _albumLeather = Color(0xFF2B1710);
const Color _albumGold = Color(0xFFC2A15C);
const Color _albumMuted = Color(0xFF8A7565);
const Color _albumCopper = Color(0xFF9A6B55);
const Color _albumCopperLight = Color(0xFFC4A081);
const Color _albumMusicTeal = _albumLeather;
const Color _albumMusicMist = Color(0xFFF4EAD8);
const int _songPreviewDurationMs = 30000;
const int _songDefaultClipEndMs = 15000;
const int _songMinClipLengthMs = 3000;

const DecorationImage _albumPaperTexture = DecorationImage(
  image: AssetImage('assets/images/PaperTexture.png'),
  fit: BoxFit.cover,
  opacity: .34,
);

const DecorationImage _albumPaperTextureSoft = DecorationImage(
  image: AssetImage('assets/images/PaperTexture.png'),
  fit: BoxFit.cover,
  opacity: .16,
);

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

String? _normalizePlaybackUrl(String? value) {
  final trimmed = _trimmedOrNull(value);
  if (trimmed == null) {
    return null;
  }

  final uri = Uri.tryParse(trimmed);
  if (uri != null && uri.hasScheme) {
    return trimmed;
  }

  if (!trimmed.contains(' ') && trimmed.contains('.')) {
    return 'https://$trimmed';
  }

  return trimmed;
}

String? _normalizeCoverUrl(String? value) {
  final normalized = _normalizePlaybackUrl(value);
  if (normalized == null) {
    return null;
  }

  final uri = Uri.tryParse(normalized);
  if (uri == null ||
      !uri.hasScheme ||
      (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }

  return normalized;
}

Uri? _playbackUriFromText(String? value) {
  final normalized = _normalizePlaybackUrl(value);
  if (normalized == null) {
    return null;
  }

  final uri = Uri.tryParse(normalized);
  if (uri == null || !uri.hasScheme) {
    return null;
  }

  return uri;
}

int? _intOrNull(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

String _formatClipTime(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  final minutes = duration.inMinutes.remainder(60).toString();
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

int _normalizedClipStartMs(int? value, int? endMs) {
  final maxStart = max(
    0,
    (endMs ?? _songPreviewDurationMs) - _songMinClipLengthMs,
  );
  return (value ?? 0).clamp(0, maxStart);
}

int _normalizedClipEndMs(int? value, int startMs) {
  final minEnd = min(_songPreviewDurationMs, startMs + _songMinClipLengthMs);
  return (value ?? _songDefaultClipEndMs).clamp(
    minEnd,
    _songPreviewDurationMs,
  );
}

String? _highResolutionArtworkUrl(String? value) {
  final normalized = _normalizeCoverUrl(value);
  if (normalized == null) {
    return null;
  }

  final artworkPattern = RegExp(
    r'/\d+x\d+[^/]*\.(jpg|jpeg|png)$',
    caseSensitive: false,
  );
  return normalized.replaceAllMapped(artworkPattern, (match) {
    final matched = match.group(0)!;
    final extension = matched.substring(matched.lastIndexOf('.') + 1);
    return '/600x600bb.$extension';
  });
}

String? _deezerTrackIdFromUrl(String? value) {
  final normalized = _normalizePlaybackUrl(value);
  if (normalized == null) {
    return null;
  }

  final uri = Uri.tryParse(normalized);
  if (uri == null || !uri.host.toLowerCase().contains('deezer.com')) {
    return null;
  }

  for (var index = 0; index < uri.pathSegments.length; index++) {
    final segment = uri.pathSegments[index].toLowerCase();
    if (segment == 'track' && index + 1 < uri.pathSegments.length) {
      final candidate = uri.pathSegments[index + 1];
      if (RegExp(r'^\d+$').hasMatch(candidate)) {
        return candidate;
      }
    }
  }

  final lastSegment = uri.pathSegments.isEmpty ? null : uri.pathSegments.last;
  if (lastSegment != null && RegExp(r'^\d+$').hasMatch(lastSegment)) {
    return lastSegment;
  }

  return null;
}

Future<String?> _fetchDeezerTrackPreviewUrl(
  http.Client client,
  String trackId,
) async {
  final uri = Uri.https('api.deezer.com', '/track/$trackId');

  late final http.Response response;
  try {
    response = await client.get(uri).timeout(const Duration(seconds: 8));
  } catch (_) {
    return null;
  }

  if (response.statusCode != 200) {
    return null;
  }

  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    return _normalizeCoverUrl(decoded['preview'] as String?);
  } catch (_) {
    return null;
  }
}

Future<List<_SongSearchResult>> _fetchSongSearchResults(
  http.Client client,
  String query,
) async {
  final normalizedQuery = query.trim();
  if (normalizedQuery.length < 2) {
    return const <_SongSearchResult>[];
  }

  final sources = await Future.wait<List<_SongSearchResult>>(
    <Future<List<_SongSearchResult>>>[
      _fetchAppleSongSearchResults(client, normalizedQuery, country: 'ES'),
      _fetchAppleSongSearchResults(client, normalizedQuery, country: 'US'),
      _fetchDeezerSongSearchResults(client, normalizedQuery),
    ],
    eagerError: false,
  );

  final merged = _mergeSongSearchResults(
    sources.expand((results) => results).toList(),
  );
  if (merged.isNotEmpty) {
    return merged.take(12).toList();
  }

  return const <_SongSearchResult>[];
}

Future<List<_SongSearchResult>> _fetchAppleSongSearchResults(
  http.Client client,
  String query, {
  required String country,
}) async {
  final uri = Uri.https(
    'itunes.apple.com',
    '/search',
    <String, String>{
      'term': query,
      'media': 'music',
      'entity': 'song',
      'country': country,
      'limit': '8',
    },
  );

  late final http.Response response;
  try {
    response = await client.get(uri).timeout(const Duration(seconds: 10));
  } catch (_) {
    return const <_SongSearchResult>[];
  }

  if (response.statusCode != 200) {
    return const <_SongSearchResult>[];
  }

  late final Map<String, dynamic> json;
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException();
    }
    json = decoded;
  } catch (_) {
    return const <_SongSearchResult>[];
  }

  final rawResults = json['results'];
  if (rawResults is! List) {
    return const <_SongSearchResult>[];
  }

  final results = <_SongSearchResult>[];
  for (final item in rawResults) {
    if (item is! Map<String, dynamic>) {
      continue;
    }

    final title = _trimmedOrNull(item['trackName'] as String?);
    if (title == null) {
      continue;
    }

    results.add(
      _SongSearchResult(
        title: title,
        artist: _trimmedOrNull(item['artistName'] as String?),
        album: _trimmedOrNull(item['collectionName'] as String?),
        url: _normalizePlaybackUrl(
          (item['trackViewUrl'] as String?) ??
              (item['collectionViewUrl'] as String?),
        ),
        previewUrl: _normalizeCoverUrl(item['previewUrl'] as String?),
        coverUrl: _highResolutionArtworkUrl(item['artworkUrl100'] as String?),
        source: 'Apple Music',
      ),
    );
  }

  return results;
}

Future<List<_SongSearchResult>> _fetchDeezerSongSearchResults(
  http.Client client,
  String query,
) async {
  final uri = Uri.https(
    'api.deezer.com',
    '/search/track',
    <String, String>{
      'q': query,
      'limit': '10',
    },
  );

  late final http.Response response;
  try {
    response = await client.get(uri).timeout(const Duration(seconds: 10));
  } catch (_) {
    return const <_SongSearchResult>[];
  }

  if (response.statusCode != 200) {
    return const <_SongSearchResult>[];
  }

  late final Map<String, dynamic> json;
  try {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException();
    }
    json = decoded;
  } catch (_) {
    return const <_SongSearchResult>[];
  }

  final rawResults = json['data'];
  if (rawResults is! List) {
    return const <_SongSearchResult>[];
  }

  final results = <_SongSearchResult>[];
  for (final item in rawResults) {
    if (item is! Map<String, dynamic>) {
      continue;
    }

    final title = _trimmedOrNull(
      (item['title_short'] as String?) ?? (item['title'] as String?),
    );
    if (title == null) {
      continue;
    }

    final artistNode = item['artist'];
    final albumNode = item['album'];
    final artist = artistNode is Map<String, dynamic>
        ? _trimmedOrNull(artistNode['name'] as String?)
        : null;
    final album = albumNode is Map<String, dynamic>
        ? _trimmedOrNull(albumNode['title'] as String?)
        : null;
    final coverUrl = albumNode is Map<String, dynamic>
        ? _normalizeCoverUrl(
            (albumNode['cover_big'] as String?) ??
                (albumNode['cover_medium'] as String?) ??
                (albumNode['cover'] as String?),
          )
        : null;

    results.add(
      _SongSearchResult(
        title: title,
        artist: artist,
        album: album,
        url: _normalizePlaybackUrl(item['link'] as String?),
        previewUrl: _normalizeCoverUrl(item['preview'] as String?),
        coverUrl: coverUrl,
        source: 'Deezer',
      ),
    );
  }

  return results;
}

List<_SongSearchResult> _mergeSongSearchResults(
  List<_SongSearchResult> results,
) {
  final merged = <String, _SongSearchResult>{};
  for (final result in results) {
    final key = '${result.title.toLowerCase()}|${result.artist?.toLowerCase()}';
    final existing = merged[key];
    if (existing == null) {
      merged[key] = result;
      continue;
    }

    merged[key] = existing.mergeWith(result);
  }

  final sorted = merged.values.toList()
    ..sort((a, b) {
      final previewScore =
          (b.hasPreview ? 1 : 0).compareTo(a.hasPreview ? 1 : 0);
      if (previewScore != 0) {
        return previewScore;
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  return sorted;
}

class CalendarAlbumPage extends StatefulWidget {
  const CalendarAlbumPage({super.key});

  @override
  State<CalendarAlbumPage> createState() => _CalendarAlbumPageState();
}

class _CalendarAlbumPageState extends State<CalendarAlbumPage> {
  late final Future<_CalendarAlbumSession?> _sessionFuture;
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _createSession();
    _pageController = PageController(viewportFraction: 0.92);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<_CalendarAlbumSession?> _createSession() async {
    final client = SupabaseAccess.clientOrNull;
    if (client == null) {
      return null;
    }

    final user = await SupabaseAccess.ensureUser(client);
    return _CalendarAlbumSession(client: client, user: user);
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

  Future<bool> _saveMemoryNote(
    _CalendarAlbumSession session,
    _AlbumMemory memory,
    String? note,
  ) async {
    final normalized = (note ?? '').trim();
    final date = memory.memoryDate;
    if (date == null || memory.id.isEmpty) {
      return false;
    }

    try {
      await session.client.from(SupabaseTables.calendarDayMemories).update(
        <String, dynamic>{
          'memory_note': normalized.isEmpty ? null : normalized,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      ).eq('id', memory.id);
      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.noteSaved,
        title: normalized.isEmpty ? 'Nota borrada' : 'Nota nueva',
        body: 'Recuerdo del ${DateFormat('d MMM', 'es').format(date)}',
        route: AppRoutes.calendar,
      );
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar la nota: $error')),
        );
      }
      return false;
    }
  }

  Future<bool> _saveMemorySong(
    _CalendarAlbumSession session,
    _AlbumMemory memory,
    _AlbumSongDraft song,
  ) async {
    final normalized = song.normalized();
    final date = memory.memoryDate;
    if (date == null || memory.id.isEmpty) {
      return false;
    }

    try {
      await session.client.from(SupabaseTables.calendarDayMemories).update(
        <String, dynamic>{
          ...normalized.toDatabasePayload(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      ).eq('id', memory.id);
      await PushNotificationService.instance.notifyPartner(
        kind: PartnerNotificationKind.songSaved,
        title: normalized.isEmpty ? 'Canción quitada' : 'Canción guardada',
        body: normalized.isEmpty
            ? 'Recuerdo del ${DateFormat('d MMM', 'es').format(date)}'
            : normalized.title ?? 'Canción actualizada',
        route: AppRoutes.calendar,
      );
      return true;
    } catch (error) {
      if (mounted) {
        final message = error.toString().contains('song_')
            ? 'Ejecuta supabase/schema.sql para activar canciones en el album.'
            : 'No se pudo guardar la canción: $error';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: _albumBg,
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: Colors.transparent,
        foregroundColor: _albumInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        surfaceTintColor: Colors.transparent,
        flexibleSpace: const _AlbumHeaderBackground(),
        titleSpacing: 18,
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            const _AlbumHeaderIcon(),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  'Álbum de recuerdos',
                  maxLines: 1,
                  style: GoogleFonts.cormorantGaramond(
                    color: _albumInk,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(10),
          child: SizedBox(
            width: 190,
            height: 10,
            child: _AlbumDateDivider(),
          ),
        ),
      ),
      body: Stack(
        children: <Widget>[
          const _AlbumScreenBackground(),
          FutureBuilder<_CalendarAlbumSession?>(
            future: _sessionFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const _CenteredState(
                  icon: Icons.menu_book_outlined,
                  title: 'Preparando álbum',
                  message: 'Conectando con tus recuerdos...',
                );
              }

              if (snapshot.hasError) {
                return _CenteredState(
                  icon: Icons.error_outline_rounded,
                  title: 'Álbum no disponible',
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
                    .from(SupabaseTables.calendarDayMemories)
                    .stream(primaryKey: <String>['id']).order('memory_date'),
                builder: (context, memoriesSnapshot) {
                  if (memoriesSnapshot.hasError) {
                    return const _CenteredState(
                      icon: Icons.table_rows_outlined,
                      title: 'Falta preparar la tabla',
                      message:
                          'Ejecuta supabase/schema.sql en el SQL Editor de Supabase.',
                    );
                  }

                  if (!memoriesSnapshot.hasData) {
                    return const _CenteredState(
                      icon: Icons.more_horiz_rounded,
                      title: 'Cargando fotos',
                      message: '',
                    );
                  }

                  final allPhotos = memoriesSnapshot.data!
                      .map((row) => _AlbumMemory.fromMap(row, _parseDate))
                      .where(
                        (memory) =>
                            memory.memoryDate != null && memory.hasPhoto,
                      )
                      .toList()
                    ..sort((a, b) => a.memoryDate!.compareTo(b.memoryDate!));

                  if (allPhotos.isEmpty) {
                    return const _EmptyAlbumState();
                  }

                  if (_currentIndex >= allPhotos.length) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) {
                        return;
                      }
                      setState(() => _currentIndex = allPhotos.length - 1);
                    });
                  }

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Expanded(
                          child: PageView.builder(
                            clipBehavior: Clip.none,
                            controller: _pageController,
                            physics: const BouncingScrollPhysics(
                              parent: PageScrollPhysics(),
                            ),
                            itemCount: allPhotos.length,
                            onPageChanged: (index) {
                              setState(() => _currentIndex = index);
                            },
                            itemBuilder: (context, index) {
                              final memory = allPhotos[index];

                              return AnimatedBuilder(
                                animation: _pageController,
                                builder: (context, child) {
                                  var page = _currentIndex.toDouble();
                                  if (_pageController.hasClients) {
                                    final candidate = _pageController.page;
                                    if (candidate != null) {
                                      page = candidate;
                                    }
                                  }

                                  final delta = index - page;
                                  final normalized = delta.clamp(-1.0, 1.0);
                                  final rotation = normalized * 0.045;
                                  final scale = 1 - (normalized.abs() * 0.025);
                                  final slide = normalized * 8;

                                  return Transform(
                                    alignment: normalized > 0
                                        ? Alignment.centerLeft
                                        : Alignment.centerRight,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.001)
                                      ..translateByDouble(slide, 0, 0, 1)
                                      ..rotateY(rotation)
                                      ..scaleByDouble(scale, scale, 1, 1),
                                    child: child,
                                  );
                                },
                                child: _AlbumPageCard(
                                  client: session.client,
                                  photoBucketId: memory.photoBucketId,
                                  photoPath: memory.photoPath,
                                  song: memory.song,
                                  date: memory.memoryDate!,
                                  pageNumber: index + 1,
                                  totalPages: allPhotos.length,
                                  isCurrentUser: true,
                                  initialNote: memory.memoryNote,
                                  onSaveNote: (note) => _saveMemoryNote(
                                    session,
                                    memory,
                                    note,
                                  ),
                                  onSaveSong: (song) => _saveMemorySong(
                                    session,
                                    memory,
                                    song,
                                  ),
                                  onPageSelected: (pageIndex) {
                                    _pageController.animateToPage(
                                      pageIndex,
                                      duration:
                                          const Duration(milliseconds: 360),
                                      curve: Curves.easeOutCubic,
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ClosedBookMark extends StatelessWidget {
  const _ClosedBookMark();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 38,
      height: 44,
      child: CustomPaint(painter: _ClosedBookPainter()),
    );
  }
}

class _AlbumHeaderIcon extends StatelessWidget {
  const _AlbumHeaderIcon();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 38,
      height: 44,
      child: Image.asset(
        AppIconAssets.album,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const _ClosedBookMark(),
      ),
    );
  }
}

class _ClosedBookPainter extends CustomPainter {
  const _ClosedBookPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shadowRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * .18, 4, size.width * .7, size.height - 6),
      const Radius.circular(4),
    );
    canvas.drawShadow(Path()..addRRect(shadowRect), Colors.black, 4, false);

    final pagePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Color(0xFFF5DFBA),
          Color(0xFFE0BE91),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    final pages = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * .28, 3, size.width * .58, size.height - 7),
      const Radius.circular(3),
    );
    canvas.drawRRect(pages, pagePaint);

    final coverRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * .12, 2, size.width * .66, size.height - 6),
      const Radius.circular(4),
    );
    final coverPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFFC08A66),
          Color(0xFF8D5239),
          Color(0xFF603423),
        ],
      ).createShader(coverRect.outerRect);
    canvas.drawRRect(coverRect, coverPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFF5C2F20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(coverRect, borderPaint);

    final spinePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFF6D3524),
          Color(0xFFB27454),
          Color(0xFF5B2C1E),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    final spine = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * .12, 2, size.width * .18, size.height - 6),
      const Radius.circular(4),
    );
    canvas.drawRRect(spine, spinePaint);

    final detailPaint = Paint()
      ..color = const Color(0xFFE8C58F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    final inset = Rect.fromLTWH(
      size.width * .38,
      size.height * .22,
      size.width * .26,
      size.height * .34,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(inset, const Radius.circular(1.5)),
      detailPaint,
    );
    canvas.drawLine(
      Offset(inset.left + inset.width * .5, inset.top + 2),
      Offset(inset.left + inset.width * .5, inset.bottom - 2),
      detailPaint,
    );

    final pageLinePaint = Paint()
      ..color = const Color(0xAA8A5A3F)
      ..strokeWidth = .6;
    for (var i = 0; i < 5; i++) {
      final y = size.height * .2 + i * 5;
      canvas.drawLine(
        Offset(size.width * .78, y),
        Offset(size.width * .88, y + 1),
        pageLinePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AlbumScreenBackground extends StatelessWidget {
  const _AlbumScreenBackground();

  @override
  Widget build(BuildContext context) {
    return const _WoodPanel();
  }
}

class _AlbumHeaderBackground extends StatelessWidget {
  const _AlbumHeaderBackground();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/PaperTexture.png',
      fit: BoxFit.cover,
      opacity: const AlwaysStoppedAnimation<double>(.68),
      errorBuilder: (_, __, ___) => const DecoratedBox(
        decoration: BoxDecoration(color: _albumBg),
      ),
    );
  }
}

class _WoodPanel extends StatelessWidget {
  const _WoodPanel();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/PaperTexture.png',
      fit: BoxFit.cover,
      opacity: const AlwaysStoppedAnimation<double>(.68),
      errorBuilder: (_, __, ___) => const DecoratedBox(
        decoration: BoxDecoration(color: _albumBg),
      ),
    );
  }
}

class _AlbumPageCard extends StatefulWidget {
  const _AlbumPageCard({
    required this.client,
    required this.photoBucketId,
    required this.photoPath,
    required this.song,
    required this.date,
    required this.pageNumber,
    required this.totalPages,
    required this.isCurrentUser,
    required this.initialNote,
    required this.onSaveNote,
    required this.onSaveSong,
    required this.onPageSelected,
  });

  final SupabaseClient client;
  final String? photoBucketId;
  final String? photoPath;
  final _AlbumSong? song;
  final DateTime date;
  final int pageNumber;
  final int totalPages;
  final bool isCurrentUser;
  final String? initialNote;
  final MemoryNoteSaver? onSaveNote;
  final _MemorySongSaver? onSaveSong;
  final ValueChanged<int> onPageSelected;

  @override
  State<_AlbumPageCard> createState() => _AlbumPageCardState();
}

class _AlbumPageCardState extends State<_AlbumPageCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final AudioPlayer _songPlayer;
  late final TextEditingController _noteController;
  StreamSubscription<Duration>? _songPositionSubscription;

  bool _showBack = false;
  bool _editingNote = false;
  bool _saving = false;
  bool _savingSong = false;
  bool _playingSongPreview = false;
  String? _loadedPreviewUrl;
  String? _resolvedPreviewKey;
  String? _resolvedPreviewUrl;
  int _activePreviewClipStartMs = 0;
  int _activePreviewClipEndMs = _songDefaultClipEndMs;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _songPlayer = AudioPlayer();
    _songPositionSubscription = _songPlayer.positionStream.listen(
      _handleSongPreviewPosition,
    );
    _noteController = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void didUpdateWidget(covariant _AlbumPageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialNote != widget.initialNote && !_editingNote) {
      _noteController.text = widget.initialNote ?? '';
    }
    if (oldWidget.song?.previewUrl != widget.song?.previewUrl ||
        oldWidget.song?.clipStartMs != widget.song?.clipStartMs ||
        oldWidget.song?.clipEndMs != widget.song?.clipEndMs ||
        oldWidget.song?.title != widget.song?.title ||
        oldWidget.song?.artist != widget.song?.artist ||
        oldWidget.song?.url != widget.song?.url) {
      final refreshedPreviewUrl = _normalizeCoverUrl(widget.song?.previewUrl);
      final keepCurrentPlayback = _playingSongPreview &&
          refreshedPreviewUrl != null &&
          refreshedPreviewUrl == _loadedPreviewUrl;
      _resolvedPreviewKey = null;
      _resolvedPreviewUrl = null;
      if (!keepCurrentPlayback) {
        _stopSongPreview();
      }
    }
  }

  @override
  void dispose() {
    _songPositionSubscription?.cancel();
    _songPlayer.dispose();
    _flipController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _handleSongPreviewPosition(Duration position) {
    if (!_playingSongPreview || _loadedPreviewUrl == null) {
      return;
    }

    if (position.inMilliseconds >= _activePreviewClipEndMs) {
      _songPlayer.pause();
      _songPlayer.seek(Duration(milliseconds: _activePreviewClipStartMs));
      if (mounted) {
        setState(() => _playingSongPreview = false);
      }
    }
  }

  Future<void> _stopSongPreview() async {
    if (!_playingSongPreview && _loadedPreviewUrl == null) {
      return;
    }

    await _songPlayer.pause();
    if (mounted) {
      setState(() => _playingSongPreview = false);
    } else {
      _playingSongPreview = false;
    }
  }

  void _flipToBack() {
    if (_showBack) {
      return;
    }
    _editingNote = false;
    setState(() => _showBack = true);
    _flipController.forward();
  }

  void _flipToFront() {
    if (!_showBack) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _showBack = false;
      _editingNote = false;
      _noteController.text = widget.initialNote ?? '';
    });
    _flipController.reverse();
  }

  void _startEditingNote() {
    if (!widget.isCurrentUser) {
      return;
    }
    setState(() => _editingNote = true);
  }

  void _cancelEditingNote() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _editingNote = false;
      _noteController.text = widget.initialNote ?? '';
    });
  }

  Future<void> _saveNote() async {
    final callback = widget.onSaveNote;
    if (callback == null || _saving) {
      return;
    }

    setState(() => _saving = true);
    final ok = await callback(_noteController.text);
    if (!mounted) {
      return;
    }

    setState(() => _saving = false);
    if (ok) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _editingNote = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nota guardada.')),
      );
    }
  }

  String _songPreviewCacheKey(_AlbumSong song) {
    return <String>[
      song.title.trim().toLowerCase(),
      song.artist?.trim().toLowerCase() ?? '',
      song.url?.trim().toLowerCase() ?? '',
    ].join('|');
  }

  _SongSearchResult? _bestPreviewResultForSong(
    _AlbumSong song,
    List<_SongSearchResult> results,
  ) {
    final songTitle = _searchMatchText(song.title);
    final songArtist = _searchMatchText(song.artist ?? '');
    final songUrl = song.url?.toLowerCase() ?? '';
    final prefersDeezer = songUrl.contains('deezer');
    final candidates = results.where((result) => result.hasPreview).toList();
    if (candidates.isEmpty) {
      return null;
    }

    var bestResult = candidates.first;
    var bestScore = -1;
    for (final result in candidates) {
      final resultTitle = _searchMatchText(result.title);
      final resultArtist = _searchMatchText(result.artist ?? '');
      final source = result.source.toLowerCase();
      var score = 0;

      if (resultTitle == songTitle) {
        score += 40;
      } else if (resultTitle.contains(songTitle) ||
          songTitle.contains(resultTitle)) {
        score += 18;
      }

      if (songArtist.isNotEmpty && resultArtist == songArtist) {
        score += 30;
      } else if (songArtist.isNotEmpty &&
          (resultArtist.contains(songArtist) ||
              songArtist.contains(resultArtist))) {
        score += 12;
      }

      if (prefersDeezer && source.contains('deezer')) {
        score += 28;
      } else if (source.contains('deezer')) {
        score += 4;
      }

      if (score > bestScore) {
        bestScore = score;
        bestResult = result;
      }
    }

    return bestResult;
  }

  String _searchMatchText(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+'), ' ')
        .trim();
  }

  Future<String?> _resolveSongPreviewUrl(
    _AlbumSong song, {
    bool useStoredPreview = true,
  }) async {
    final directPreviewUrl = _normalizeCoverUrl(song.previewUrl);
    if (useStoredPreview && directPreviewUrl != null) {
      return directPreviewUrl;
    }

    final cacheKey = _songPreviewCacheKey(song);
    if (_resolvedPreviewKey == cacheKey) {
      return _resolvedPreviewUrl;
    }

    final client = http.Client();
    try {
      final deezerTrackId = _deezerTrackIdFromUrl(song.url);
      if (deezerTrackId != null) {
        final previewUrl = await _fetchDeezerTrackPreviewUrl(
          client,
          deezerTrackId,
        );
        if (previewUrl != null) {
          _resolvedPreviewKey = cacheKey;
          _resolvedPreviewUrl = previewUrl;
          return previewUrl;
        }
      }

      final query = <String>[
        song.title,
        if (song.artist != null) song.artist!,
      ].join(' ');
      final results = await _fetchSongSearchResults(client, query);
      final bestResult = _bestPreviewResultForSong(song, results);
      if (bestResult != null) {
        _resolvedPreviewKey = cacheKey;
        _resolvedPreviewUrl = bestResult.previewUrl;
        return bestResult.previewUrl;
      }
    } finally {
      client.close();
    }

    _resolvedPreviewKey = cacheKey;
    _resolvedPreviewUrl = null;
    return null;
  }

  void _persistResolvedPreviewIfNeeded(_AlbumSong song, String previewUrl) {
    final callback = widget.onSaveSong;
    final normalizedPreviewUrl = _normalizeCoverUrl(previewUrl);
    if (callback == null ||
        normalizedPreviewUrl == null ||
        normalizedPreviewUrl == _normalizeCoverUrl(song.previewUrl)) {
      return;
    }

    unawaited(
      callback(
        _AlbumSongDraft(
          title: song.title,
          artist: song.artist,
          url: song.url,
          previewUrl: normalizedPreviewUrl,
          coverUrl: song.coverUrl,
          clipStartMs: song.hasPreview ? song.clipStartMs : 0,
          clipEndMs: song.hasPreview ? song.clipEndMs : _songDefaultClipEndMs,
        ),
      ),
    );
  }

  Future<void> _startSongPreviewPlayback(
    _AlbumSong song,
    String previewUrl,
  ) async {
    if (_loadedPreviewUrl != previewUrl) {
      await _songPlayer.setUrl(previewUrl);
      _loadedPreviewUrl = previewUrl;
    }

    final usesStoredPreview = _normalizeCoverUrl(song.previewUrl) == previewUrl;
    final clipStartMs = usesStoredPreview ? song.clipStartMs : 0;
    final clipEndMs =
        usesStoredPreview ? song.clipEndMs : _songDefaultClipEndMs;
    _activePreviewClipStartMs = clipStartMs;
    _activePreviewClipEndMs = clipEndMs;
    await _songPlayer.seek(Duration(milliseconds: clipStartMs));
    if (mounted) {
      setState(() => _playingSongPreview = true);
    }
    _persistResolvedPreviewIfNeeded(song, previewUrl);
    unawaited(
      _songPlayer.play().catchError((_) {
        if (!mounted) {
          return;
        }
        setState(() => _playingSongPreview = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo reproducir este preview.')),
        );
      }),
    );
  }

  Future<void> _playSongPreview() async {
    final song = widget.song;
    if (song == null) {
      return;
    }

    try {
      final previewUrl = await _resolveSongPreviewUrl(song);
      if (previewUrl == null || previewUrl.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Esta canción no tiene preview reproducible.'),
            ),
          );
        }
        return;
      }

      if (_playingSongPreview && _loadedPreviewUrl == previewUrl) {
        await _songPlayer.pause();
        if (mounted) {
          setState(() => _playingSongPreview = false);
        }
        return;
      }

      try {
        await _startSongPreviewPlayback(song, previewUrl);
      } catch (_) {
        final repairedPreviewUrl = await _resolveSongPreviewUrl(
          song,
          useStoredPreview: false,
        );
        if (repairedPreviewUrl != null && repairedPreviewUrl != previewUrl) {
          await _startSongPreviewPlayback(song, repairedPreviewUrl);
          return;
        }
        rethrow;
      }
    } catch (_) {
      try {
        await _songPlayer.stop();
      } catch (_) {
        // If the native player is already in an error state, just fall back.
      }
      _loadedPreviewUrl = null;
      if (!mounted) {
        return;
      }
      setState(() => _playingSongPreview = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo reproducir este preview.')),
      );
    }
  }

  Future<void> _openSongEditor() async {
    final callback = widget.onSaveSong;
    if (callback == null || _savingSong) {
      return;
    }

    final draft = await showModalBottomSheet<_AlbumSongDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _SongEditorSheet(initialSong: widget.song);
      },
    );
    if (draft == null) {
      return;
    }
    if (!mounted) {
      return;
    }

    final normalized = draft.normalized();
    setState(() => _savingSong = true);
    final ok = await callback(normalized);
    if (!mounted) {
      return;
    }

    setState(() => _savingSong = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            normalized.isEmpty ? 'Canción quitada.' : 'Canción guardada.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayLabel = DateFormat('d', 'es').format(widget.date);
    final month = DateFormat.MMMM('es').format(widget.date);
    final weekdayLabel =
        DateFormat.EEEE('es').format(widget.date).toUpperCase();
    final dateLabel = '$dayLabel de $month';
    final yearLabel = 'de ${widget.date.year}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: _OpenBookFrame(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                weekdayLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.cormorantGaramond(
                  color: _albumGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.cormorantGaramond(
                  color: _albumInk,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: .95,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                yearLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.cormorantGaramond(
                  color: _albumInk,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  height: .95,
                ),
              ),
              const SizedBox(
                height: 22,
                child: Center(child: _AlbumDateDivider()),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: _flipController,
                  builder: (context, _) {
                    final angle = _flipController.value * pi;
                    final showFront = angle <= pi / 2;

                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateY(angle),
                      child: showFront
                          ? _buildFrontFace()
                          : Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()..rotateY(pi),
                              child: _buildBackFace(context),
                            ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              _AlbumPageFooter(
                pageNumber: widget.pageNumber,
                totalPages: widget.totalPages,
                onPageSelected: widget.onPageSelected,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFrontFace() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const photoAspectRatio = 0.76;
        const photoFrameChromeHeight = 30.0;
        const noteBlockHeight = 58.0;
        const songSpacing = 10.0;
        final hasSongPanel = widget.song != null || widget.onSaveSong != null;
        final songPanelHeight = widget.song != null ? 72.0 : 50.0;
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height * .55;
        final noteValue = _noteController.text.trim();
        final hasNote = noteValue.isNotEmpty;
        final reservedSongHeight =
            hasSongPanel ? songPanelHeight + songSpacing : 0.0;
        final photoMaxHeight = max(
          0.0,
          maxHeight -
              reservedSongHeight -
              noteBlockHeight -
              photoFrameChromeHeight,
        );
        final frameWidth = min(
          maxWidth * .86,
          photoMaxHeight * photoAspectRatio,
        ).toDouble();
        final photoHeight = frameWidth <= 0
            ? 0.0
            : min(photoMaxHeight, frameWidth / photoAspectRatio);
        final songWidth = min(maxWidth, max(frameWidth + 42, maxWidth * .82));

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: frameWidth,
                child: _AlbumPhotoMemoryFrame(
                  client: widget.client,
                  photoBucketId: widget.photoBucketId,
                  photoPath: widget.photoPath,
                  photoHeight: photoHeight,
                  onTap: _flipToBack,
                ),
              ),
              SizedBox(
                height: noteBlockHeight,
                child: hasNote
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
                        child: Text(
                          noteValue,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cormorantGaramond(
                            color: _albumMuted,
                            fontSize: 15,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              if (hasSongPanel) ...<Widget>[
                const SizedBox(height: songSpacing),
                SizedBox(
                  width: songWidth,
                  height: songPanelHeight,
                  child: widget.song != null
                      ? _AlbumSongRibbon(
                          song: widget.song!,
                          playing: _playingSongPreview,
                          onTap: _playSongPreview,
                          onLongPress: widget.onSaveSong == null
                              ? null
                              : _openSongEditor,
                        )
                      : _AlbumAddSongRibbon(
                          saving: _savingSong,
                          onTap: _openSongEditor,
                        ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildBackFace(BuildContext context) {
    final noteValue = _noteController.text.trim();
    final hasNote = noteValue.isNotEmpty;
    final hasSongPanel =
        !_editingNote && (widget.song != null || widget.onSaveSong != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: _AlbumPaperFrame(
            innerPadding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_editingNote && !widget.isCurrentUser)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: !_editingNote && widget.isCurrentUser
                              ? _startEditingNote
                              : null,
                          child: Text(
                            _editingNote ? 'Editando nota' : '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cormorantGaramond(
                              color: _albumInk,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox.shrink(),
                Expanded(
                  child: _editingNote
                      ? _buildNoteEditor()
                      : _buildReadableNote(noteValue, hasNote),
                ),
                if (widget.isCurrentUser && _editingNote) ...<Widget>[
                  const SizedBox(height: 8),
                  _buildNoteActions(),
                ],
              ],
            ),
          ),
        ),
        if (hasSongPanel) ...<Widget>[
          const SizedBox(height: 12),
          SizedBox(
            height: widget.song != null ? 74 : 52,
            child: widget.song != null
                ? _AlbumSongRibbon(
                    song: widget.song!,
                    playing: _playingSongPreview,
                    onTap: _playSongPreview,
                    onLongPress:
                        widget.onSaveSong == null ? null : _openSongEditor,
                  )
                : _AlbumAddSongRibbon(
                    saving: _savingSong,
                    onTap: _openSongEditor,
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildReadableNote(String noteValue, bool hasNote) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _flipToFront,
      onLongPress: widget.isCurrentUser ? _startEditingNote : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.zero,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFFFFBF0),
              Color(0xFFFFF4E1),
            ],
          ),
        ),
        child: CustomPaint(
          painter: const _NotePaperLinesPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: SingleChildScrollView(
              child: Text(
                hasNote ? noteValue : 'Esta foto no tiene nota todavía.',
                style: GoogleFonts.caveat(
                  fontSize: hasNote ? 29 : 27,
                  color: hasNote
                      ? const Color(0xFF4F3728)
                      : const Color(0xFFB79B7E),
                  fontWeight: FontWeight.w700,
                  height: 1.18,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoteEditor() {
    return TextField(
      controller: _noteController,
      maxLines: null,
      expands: true,
      textAlignVertical: TextAlignVertical.top,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(1200),
      ],
      style: GoogleFonts.caveat(
        fontSize: 27,
        color: const Color(0xFF59422E),
        fontWeight: FontWeight.w700,
        height: 1.18,
      ),
      decoration: InputDecoration(
        hintText: 'Escribe algo bonito de este momento...',
        hintStyle: GoogleFonts.caveat(
          fontSize: 25,
          color: const Color(0xFFB79B7E),
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: const Color(0xFFFFF7E8),
        contentPadding: const EdgeInsets.all(12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: const BorderSide(color: Color(0xFFE6D1B7)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: const BorderSide(color: Color(0xFFE6D1B7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: const BorderSide(color: _albumCopperLight, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildNoteActions() {
    return OverflowBar(
      alignment: MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: 8,
      overflowSpacing: 6,
      children: <Widget>[
        TextButton(
          onPressed: _saving ? null : _cancelEditingNote,
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF7B5E44),
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _saveNote,
          style: FilledButton.styleFrom(
            backgroundColor: _albumCopper,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 34),
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Guardar'),
        ),
      ],
    );
  }
}

class _AlbumDateDivider extends StatelessWidget {
  const _AlbumDateDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const _AlbumDividerLine(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: Icon(
            Icons.favorite_border_rounded,
            size: 15,
            color: _albumGold.withValues(alpha: .78),
          ),
        ),
        const _AlbumDividerLine(reversed: true),
      ],
    );
  }
}

class _AlbumDividerLine extends StatelessWidget {
  const _AlbumDividerLine({this.reversed = false});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: reversed
              ? <Color>[
                  _albumGold.withValues(alpha: .45),
                  _albumGold.withValues(alpha: 0),
                ]
              : <Color>[
                  _albumGold.withValues(alpha: 0),
                  _albumGold.withValues(alpha: .45),
                ],
        ),
      ),
    );
  }
}

class _AlbumPhotoMemoryFrame extends StatelessWidget {
  const _AlbumPhotoMemoryFrame({
    required this.client,
    required this.photoBucketId,
    required this.photoPath,
    required this.photoHeight,
    required this.onTap,
  });

  final SupabaseClient client;
  final String? photoBucketId;
  final String? photoPath;
  final double photoHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final image = photoPath == null || photoPath!.isEmpty
        ? const _AlbumImagePlaceholder()
        : CalendarPrivateImage(
            client: client,
            bucketId: photoBucketId ?? SupabaseTables.calendarDayPhotosBucket,
            objectPath: photoPath!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => const _AlbumImagePlaceholder(),
          );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: <Widget>[
          CustomPaint(
            foregroundPainter: const _WornPhotoFramePainter(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFCF4),
                image: _albumPaperTextureSoft,
                border: Border.all(
                  color: _albumGold.withValues(alpha: .28),
                  width: 1,
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1F000000),
                    blurRadius: 9,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: SizedBox(
                  height: photoHeight,
                  width: double.infinity,
                  child: image,
                ),
              ),
            ),
          ),
          const Positioned(
            top: 1,
            left: 1,
            child: _LeatherPhotoCorner(),
          ),
          const Positioned(
            top: 1,
            right: 1,
            child: _LeatherPhotoCorner(mirrored: true),
          ),
          Positioned(
            bottom: -11,
            child: const _CaptionHeartMark(),
          ),
        ],
      ),
    );
  }
}

class _WornPhotoFramePainter extends CustomPainter {
  const _WornPhotoFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final chipPaint = Paint()
      ..color = const Color(0x26A98766)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(16, 4), const Offset(42, 3), chipPaint);
    canvas.drawLine(
      Offset(size.width - 48, size.height - 4),
      Offset(size.width - 18, size.height - 5),
      chipPaint,
    );
    canvas.drawLine(
      Offset(4, size.height * .36),
      Offset(4, size.height * .52),
      chipPaint,
    );

    final stainPaint = Paint()
      ..color = const Color(0x129A6B55)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromLTWH(size.width - 34, 10, 20, 9),
      stainPaint,
    );
    canvas.drawOval(
      Rect.fromLTWH(14, size.height - 18, 24, 7),
      stainPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LeatherPhotoCorner extends StatelessWidget {
  const _LeatherPhotoCorner({this.mirrored = false});

  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final corner = Image.asset(
      'assets/images/MarcoEsquinaFoto.png',
      width: 20,
      height: 19,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        Icons.photo_size_select_large_rounded,
        color: _albumLeather,
        size: 13,
      ),
    );

    return SizedBox(
      width: 20,
      height: 19,
      child: mirrored
          ? Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..scaleByDouble(-1.0, 1.0, 1.0, 1.0),
              child: corner,
            )
          : corner,
    );
  }
}

class _CaptionHeartMark extends StatelessWidget {
  const _CaptionHeartMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 23,
      height: 23,
      child: Image.asset(
        'assets/images/CorazonPieFoto.png',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.favorite_rounded,
          color: _albumGold,
          size: 16,
        ),
      ),
    );
  }
}

class _AlbumPaperFrame extends StatelessWidget {
  const _AlbumPaperFrame({
    required this.child,
    this.innerPadding = const EdgeInsets.all(7),
  });

  final Widget child;
  final EdgeInsetsGeometry innerPadding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _albumPaper,
        image: _albumPaperTextureSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _albumGold.withValues(alpha: .42),
          width: 1,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF4),
            image: _albumPaperTexture,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _albumGold.withValues(alpha: .26),
              width: 1,
            ),
          ),
          child: Padding(
            padding: innerPadding,
            child: child,
          ),
        ),
      ),
    );
  }
}

class _AlbumSongRibbon extends StatelessWidget {
  const _AlbumSongRibbon({
    required this.song,
    required this.playing,
    required this.onTap,
    required this.onLongPress,
  });

  final _AlbumSong song;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final canPlay = song.title.trim().isNotEmpty;
    final borderRadius = BorderRadius.circular(8);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: canPlay ? onTap : null,
        onLongPress: onLongPress,
        borderRadius: borderRadius,
        child: Ink(
          decoration: BoxDecoration(
            color: _albumPaper.withValues(alpha: .82),
            image: _albumPaperTextureSoft,
            borderRadius: borderRadius,
            border: Border.all(
              color: _albumGold.withValues(alpha: .28),
              width: 1,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x16000000),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
          child: Row(
            children: <Widget>[
              _SongCoverTile(
                coverUrl: song.coverUrl,
                size: 48,
                radius: 9,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'BANDA SONORA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: _albumGold,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0,
                            height: 1,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cormorantGaramond(
                        color: _albumInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        letterSpacing: 0,
                      ),
                    ),
                    if (song.artist != null) ...<Widget>[
                      const SizedBox(height: 3),
                      Text(
                        song.artist!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: _albumMuted,
                              fontWeight: FontWeight.w600,
                              height: 1.1,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _AlbumSongIconPill(
                tooltip: playing ? 'Pausar preview' : 'Reproducir preview',
                icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                enabled: canPlay,
                onTap: onTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlbumAddSongRibbon extends StatelessWidget {
  const _AlbumAddSongRibbon({
    required this.saving,
    required this.onTap,
  });

  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(8);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: saving ? null : onTap,
        borderRadius: borderRadius,
        child: Ink(
          decoration: BoxDecoration(
            color: _albumPaper.withValues(alpha: .76),
            image: _albumPaperTextureSoft,
            borderRadius: borderRadius,
            border: Border.all(color: _albumGold.withValues(alpha: .24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (saving)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.library_music_outlined,
                  color: _albumLeather,
                  size: 20,
                ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Añadir canción',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cormorantGaramond(
                    color: _albumInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    letterSpacing: 0,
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

class _AlbumSongIconPill extends StatelessWidget {
  const _AlbumSongIconPill({
    required this.tooltip,
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color:
                  enabled ? _albumLeather : _albumMuted.withValues(alpha: .56),
              shape: BoxShape.circle,
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x28000000),
                  blurRadius: 7,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

class _SongCoverTile extends StatelessWidget {
  const _SongCoverTile({
    required this.coverUrl,
    required this.size,
    required this.radius,
  });

  final String? coverUrl;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = _SongCoverFallback(size: size);

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _albumPaper,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0x99D4AF37)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: coverUrl == null
            ? fallback
            : Image.network(
                coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

class _SongCoverFallback extends StatelessWidget {
  const _SongCoverFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _albumMusicTeal,
            Color(0xFF203940),
            _albumCopper,
          ],
        ),
      ),
      child: Center(
        child: Image.asset(
          AppIconAssets.esCancion,
          width: size * .62,
          height: size * .62,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.music_note_rounded,
            color: Colors.white,
            size: size * .48,
          ),
        ),
      ),
    );
  }
}

class _SongEditorSheet extends StatefulWidget {
  const _SongEditorSheet({required this.initialSong});

  final _AlbumSong? initialSong;

  @override
  State<_SongEditorSheet> createState() => _SongEditorSheetState();
}

class _SongEditorSheetState extends State<_SongEditorSheet> {
  late final http.Client _httpClient;
  late final AudioPlayer _previewPlayer;
  late final TextEditingController _searchController;
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _urlController;
  late final TextEditingController _coverController;
  StreamSubscription<Duration>? _previewPositionSubscription;

  Timer? _searchDebounce;
  var _searchSerial = 0;
  var _searchResults = const <_SongSearchResult>[];
  bool _searchingSongs = false;
  bool _playingEditorPreview = false;
  String? _selectedPreviewUrl;
  String? _loadedEditorPreviewUrl;
  int _clipStartMs = 0;
  int _clipEndMs = _songDefaultClipEndMs;
  String? _searchError;
  String? _error;

  @override
  void initState() {
    super.initState();
    final song = widget.initialSong;
    _httpClient = http.Client();
    _previewPlayer = AudioPlayer();
    _selectedPreviewUrl = song?.previewUrl;
    _clipStartMs = _normalizedClipStartMs(
      song?.clipStartMs,
      song?.clipEndMs,
    );
    _clipEndMs = _normalizedClipEndMs(song?.clipEndMs, _clipStartMs);
    _previewPositionSubscription = _previewPlayer.positionStream.listen(
      _handleEditorPreviewPosition,
    );
    _searchController = TextEditingController();
    _titleController = TextEditingController(text: song?.title ?? '');
    _artistController = TextEditingController(text: song?.artist ?? '');
    _urlController = TextEditingController(text: song?.url ?? '');
    _coverController = TextEditingController(text: song?.coverUrl ?? '');
    _searchController.addListener(_scheduleSongSearch);

    for (final controller in <TextEditingController>[
      _titleController,
      _artistController,
      _urlController,
      _coverController,
    ]) {
      controller.addListener(_refreshPreview);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _previewPositionSubscription?.cancel();
    _previewPlayer.dispose();
    _httpClient.close();
    _searchController.dispose();
    _titleController.dispose();
    _artistController.dispose();
    _urlController.dispose();
    _coverController.dispose();
    super.dispose();
  }

  void _refreshPreview() {
    if (!mounted) {
      return;
    }
    setState(() => _error = null);
  }

  void _handleEditorPreviewPosition(Duration position) {
    if (!_playingEditorPreview) {
      return;
    }

    if (position.inMilliseconds >= _clipEndMs) {
      _previewPlayer.pause();
      _previewPlayer.seek(Duration(milliseconds: _clipStartMs));
      if (mounted) {
        setState(() => _playingEditorPreview = false);
      }
    }
  }

  Future<void> _toggleEditorPreview() async {
    final previewUrl = _normalizeCoverUrl(_selectedPreviewUrl);
    if (previewUrl == null) {
      return;
    }

    try {
      if (_playingEditorPreview && _loadedEditorPreviewUrl == previewUrl) {
        await _previewPlayer.pause();
        if (mounted) {
          setState(() => _playingEditorPreview = false);
        }
        return;
      }

      if (_loadedEditorPreviewUrl != previewUrl) {
        await _previewPlayer.setUrl(previewUrl);
        _loadedEditorPreviewUrl = previewUrl;
      }
      await _previewPlayer.seek(Duration(milliseconds: _clipStartMs));
      if (mounted) {
        setState(() => _playingEditorPreview = true);
      }
      await _previewPlayer.play();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _playingEditorPreview = false;
        _error = 'No se pudo reproducir el preview: $error';
      });
    }
  }

  void _updateClipRange(RangeValues values) {
    final startMs = (values.start * 1000).round();
    final endMs = (values.end * 1000).round();
    final normalizedStartMs = _normalizedClipStartMs(startMs, endMs);
    final normalizedEndMs = _normalizedClipEndMs(endMs, normalizedStartMs);
    setState(() {
      _clipStartMs = normalizedStartMs;
      _clipEndMs = normalizedEndMs;
      _error = null;
    });
  }

  void _scheduleSongSearch() {
    final query = _searchController.text.trim();
    _searchDebounce?.cancel();
    if (query.length < 2) {
      _searchSerial++;
      if (!mounted) {
        return;
      }
      setState(() {
        _searchResults = const <_SongSearchResult>[];
        _searchingSongs = false;
        _searchError = null;
      });
      return;
    }

    if (mounted) {
      setState(() => _searchError = null);
    }
    _searchDebounce = Timer(
      const Duration(milliseconds: 450),
      () => _searchSongs(query),
    );
  }

  Future<void> _searchSongs(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.length < 2) {
      return;
    }

    final serial = ++_searchSerial;
    setState(() {
      _searchingSongs = true;
      _searchError = null;
    });

    try {
      final results = await _fetchSongSearchResults(_httpClient, query);
      if (!mounted || serial != _searchSerial) {
        return;
      }

      setState(() {
        _searchResults = results;
        _searchingSongs = false;
      });
    } catch (error) {
      if (!mounted || serial != _searchSerial) {
        return;
      }

      setState(() {
        _searchResults = const <_SongSearchResult>[];
        _searchingSongs = false;
        _searchError = error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  void _applySearchResult(_SongSearchResult result) {
    _searchDebounce?.cancel();
    _searchSerial++;
    _titleController.text = result.title;
    _artistController.text = result.artist ?? '';
    _urlController.text = result.url ?? '';
    _coverController.text = result.coverUrl ?? '';
    _selectedPreviewUrl = result.previewUrl;
    _clipStartMs = 0;
    _clipEndMs = _songDefaultClipEndMs;
    _previewPlayer.pause();
    _loadedEditorPreviewUrl = null;
    _searchController.clear();
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _searchResults = const <_SongSearchResult>[];
      _searchingSongs = false;
      _playingEditorPreview = false;
      _searchError = null;
      _error = null;
    });
  }

  _AlbumSong get _previewSong {
    return _AlbumSong(
      title: _trimmedOrNull(_titleController.text) ?? 'Título de la canción',
      artist: _trimmedOrNull(_artistController.text) ?? 'Artista',
      url: _normalizePlaybackUrl(_urlController.text),
      previewUrl: _normalizeCoverUrl(_selectedPreviewUrl),
      coverUrl: _normalizeCoverUrl(_coverController.text),
      clipStartMs: _clipStartMs,
      clipEndMs: _clipEndMs,
    );
  }

  void _save() {
    final title = _trimmedOrNull(_titleController.text);
    final url = _normalizePlaybackUrl(_urlController.text);
    final previewUrl = _normalizeCoverUrl(_selectedPreviewUrl);
    final coverInput = _trimmedOrNull(_coverController.text);
    final coverUrl = _normalizeCoverUrl(coverInput);

    if (title == null) {
      setState(() => _error = 'Pon el título de la canción.');
      return;
    }

    if (_playbackUriFromText(url) == null) {
      setState(() => _error = 'Añade un enlace válido para reproducirla.');
      return;
    }

    if (coverInput != null && coverUrl == null) {
      setState(() => _error = 'La portada debe ser una URL http o https.');
      return;
    }

    Navigator.of(context).pop(
      _AlbumSongDraft(
        title: title,
        artist: _trimmedOrNull(_artistController.text),
        url: url,
        previewUrl: previewUrl,
        coverUrl: coverUrl,
        clipStartMs: previewUrl == null ? null : _clipStartMs,
        clipEndMs: previewUrl == null ? null : _clipEndMs,
      ),
    );
  }

  void _removeSong() {
    Navigator.of(context).pop(const _AlbumSongDraft.empty());
  }

  Widget _buildSearchFeedback() {
    final query = _searchController.text.trim();
    if (_searchError != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: _SongEditorError(message: _searchError!),
      );
    }

    if (_searchResults.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: _SongSearchResultsPanel(
          results: _searchResults,
          onSelected: _applySearchResult,
        ),
      );
    }

    if (!_searchingSongs && query.length >= 2) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: _SongSearchEmptyState(query: query),
      );
    }

    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final availableHeight =
        mediaQuery.size.height - bottomInset - mediaQuery.padding.top - 12;
    final maxHeight = max(
      160.0,
      min(availableHeight, mediaQuery.size.height * .92),
    );

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: _albumCream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 18,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const _SheetHandleIcon(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Canción del recuerdo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cormorantGaramond(
                              color: _albumInk,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SongSearchTextField(
                      controller: _searchController,
                      searching: _searchingSongs,
                      onSubmitted: (query) => _searchSongs(query),
                      onClear: _searchController.clear,
                    ),
                    _buildSearchFeedback(),
                    const SizedBox(height: 14),
                    _SongEditorPreview(
                      song: _previewSong,
                      playing: _playingEditorPreview,
                      onPlayPreview:
                          _previewSong.hasPreview ? _toggleEditorPreview : null,
                    ),
                    const SizedBox(height: 10),
                    _SongClipPicker(
                      enabled: _previewSong.hasPreview,
                      clipStartMs: _clipStartMs,
                      clipEndMs: _clipEndMs,
                      onChanged: _updateClipRange,
                    ),
                    const SizedBox(height: 14),
                    _SongEditorTextField(
                      controller: _titleController,
                      label: 'Título',
                      icon: Icons.music_note_rounded,
                      assetIcon: AppIconAssets.esCancion,
                      maxLength: 160,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    _SongEditorTextField(
                      controller: _artistController,
                      label: 'Artista',
                      icon: Icons.person_outline_rounded,
                      maxLength: 160,
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    _SongEditorTextField(
                      controller: _urlController,
                      label: 'Enlace',
                      icon: Icons.link_rounded,
                      keyboardType: TextInputType.url,
                      maxLength: 1000,
                    ),
                    const SizedBox(height: 10),
                    _SongEditorTextField(
                      controller: _coverController,
                      label: 'URL de portada',
                      icon: Icons.album_outlined,
                      assetIcon: AppIconAssets.album,
                      keyboardType: TextInputType.url,
                      maxLength: 1000,
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      _SongEditorError(message: _error!),
                    ],
                    const SizedBox(height: 14),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 8,
                      overflowSpacing: 8,
                      children: <Widget>[
                        if (widget.initialSong != null)
                          TextButton.icon(
                            onPressed: _removeSong,
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF7B4634),
                            ),
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('Quitar'),
                          ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF72543D),
                          ),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton.icon(
                          onPressed: _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: _albumMusicTeal,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Guardar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHandleIcon extends StatelessWidget {
  const _SheetHandleIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: _albumMusicMist,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x552D5D62)),
      ),
      child: const AppAssetIcon(
        AppIconAssets.esCancion,
        size: 28,
        padding: EdgeInsets.all(4),
        fallback: Icon(
          Icons.library_music_outlined,
          color: _albumMusicTeal,
        ),
      ),
    );
  }
}

class _SongEditorPreview extends StatelessWidget {
  const _SongEditorPreview({
    required this.song,
    required this.playing,
    required this.onPlayPreview,
  });

  final _AlbumSong song;
  final bool playing;
  final VoidCallback? onPlayPreview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _albumPaper,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x80BC8F75)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          _SongCoverTile(
            coverUrl: song.coverUrl,
            size: 72,
            radius: 8,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  song.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cormorantGaramond(
                    color: _albumInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  song.artist ?? 'Artista',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF72543D),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _AlbumSongIconPill(
            tooltip: song.hasPreview
                ? (playing ? 'Pausar tramo' : 'Probar tramo')
                : 'Sin preview',
            icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            enabled: onPlayPreview != null,
            onTap: onPlayPreview ?? () {},
          ),
        ],
      ),
    );
  }
}

class _SongClipPicker extends StatelessWidget {
  const _SongClipPicker({
    required this.enabled,
    required this.clipStartMs,
    required this.clipEndMs,
    required this.onChanged,
  });

  final bool enabled;
  final int clipStartMs;
  final int clipEndMs;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final label = enabled
        ? '${_formatClipTime(clipStartMs)} - ${_formatClipTime(clipEndMs)}'
        : 'Sin preview';

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF6),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x80BC8F75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.graphic_eq_rounded,
                color: enabled ? _albumMusicTeal : const Color(0xFFB9AAA0),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tramo del preview',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: _albumInk,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0,
                      ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF72543D),
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor:
                  enabled ? _albumMusicTeal : const Color(0xFFB9AAA0),
              inactiveTrackColor: const Color(0x332D5D62),
              thumbColor: enabled ? _albumMusicTeal : const Color(0xFFB9AAA0),
              overlayColor: const Color(0x222D5D62),
              valueIndicatorColor: _albumMusicTeal,
            ),
            child: RangeSlider(
              min: 0,
              max: 30,
              divisions: 30,
              labels: RangeLabels(
                _formatClipTime(clipStartMs),
                _formatClipTime(clipEndMs),
              ),
              values: RangeValues(clipStartMs / 1000, clipEndMs / 1000),
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _SongSearchTextField extends StatelessWidget {
  const _SongSearchTextField({
    required this.controller,
    required this.searching,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool searching;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.trim().isNotEmpty;

    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      textCapitalization: TextCapitalization.words,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: 'Buscar canción',
        hintText: 'Título o artista',
        prefixIcon: const Icon(Icons.search_rounded, color: _albumMusicTeal),
        suffixIcon: searching
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : hasText
                ? IconButton(
                    tooltip: 'Limpiar búsqueda',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
        filled: true,
        fillColor: const Color(0xFFF4FBF7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFBFD6CD)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFBFD6CD)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _albumMusicTeal, width: 1.4),
        ),
      ),
    );
  }
}

class _SongSearchResultsPanel extends StatelessWidget {
  const _SongSearchResultsPanel({
    required this.results,
    required this.onSelected,
  });

  final List<_SongSearchResult> results;
  final ValueChanged<_SongSearchResult> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF6),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x80BC8F75)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var index = 0; index < results.length; index++) ...<Widget>[
            _SongSearchResultTile(
              result: results[index],
              onTap: () => onSelected(results[index]),
            ),
            if (index != results.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0x33BC8F75),
              ),
          ],
        ],
      ),
    );
  }
}

class _SongSearchResultTile extends StatelessWidget {
  const _SongSearchResultTile({
    required this.result,
    required this.onTap,
  });

  final _SongSearchResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if (result.artist != null) result.artist!,
      if (result.album != null) result.album!,
      result.hasPreview ? 'preview' : result.source,
    ];
    final subtitle = subtitleParts.join(' - ');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: <Widget>[
              _SongCoverTile(
                coverUrl: result.coverUrl,
                size: 48,
                radius: 7,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      result.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: _albumInk,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0,
                          ),
                    ),
                    if (subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF72543D),
                              height: 1.1,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.add_circle_outline_rounded,
                color: _albumMusicTeal,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SongSearchEmptyState extends StatelessWidget {
  const _SongSearchEmptyState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x80BC8F75)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.search_off_rounded,
            color: _albumMusicTeal,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Sin resultados para "$query"',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF72543D),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SongEditorTextField extends StatelessWidget {
  const _SongEditorTextField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.maxLength,
    this.assetIcon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? assetIcon;
  final TextInputType? keyboardType;
  final int maxLength;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(maxLength),
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: assetIcon == null
            ? Icon(icon, color: _albumMusicTeal)
            : Padding(
                padding: const EdgeInsets.all(13),
                child: AppAssetIcon(
                  assetIcon!,
                  size: 20,
                  fallback: Icon(icon, color: _albumMusicTeal),
                ),
              ),
        filled: true,
        fillColor: const Color(0xFFFFFCF6),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFE2CDB6)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFE2CDB6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _albumMusicTeal, width: 1.4),
        ),
      ),
    );
  }
}

class _SongEditorError extends StatelessWidget {
  const _SongEditorError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEE6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD3987E)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFF9A4F38),
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF633022),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotePaperLinesPainter extends CustomPainter {
  const _NotePaperLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0x24B79B7E)
      ..strokeWidth = 1;
    for (var y = 28.0; y < size.height; y += 30) {
      canvas.drawLine(
        Offset(10, y),
        Offset(size.width - 10, y),
        linePaint,
      );
    }

    final marginPaint = Paint()
      ..color = const Color(0x18B07056)
      ..strokeWidth = 1;
    canvas.drawLine(
      const Offset(30, 8),
      Offset(30, size.height - 8),
      marginPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OpenBookFrame extends StatelessWidget {
  const _OpenBookFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: <Widget>[
        const Positioned.fill(
          left: 11,
          top: 11,
          right: -6,
          bottom: -8,
          child: _BookPageStackLayer(
            color: Color(0xFFE9DDC9),
            edgeColor: Color(0x55C2A15C),
          ),
        ),
        const Positioned.fill(
          left: 6,
          top: 6,
          right: -3,
          bottom: -4,
          child: _BookPageStackLayer(
            color: Color(0xFFF7EEDC),
            edgeColor: Color(0x44C2A15C),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _albumPaper,
              image: _albumPaperTextureSoft,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: _albumGold.withValues(alpha: .58),
                width: 1.1,
              ),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x2B000000),
                  blurRadius: 24,
                  spreadRadius: 1,
                  offset: Offset(0, 14),
                ),
                BoxShadow(
                  color: Color(0x12C2A15C),
                  blurRadius: 18,
                  offset: Offset(0, -3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _albumGold.withValues(alpha: .16),
                    width: 1,
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BookPageStackLayer extends StatelessWidget {
  const _BookPageStackLayer({
    required this.color,
    required this.edgeColor,
  });

  final Color color;
  final Color edgeColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        image: _albumPaperTextureSoft,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: edgeColor),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x16000000),
            blurRadius: 10,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _AlbumPageFooter extends StatelessWidget {
  const _AlbumPageFooter({
    required this.pageNumber,
    required this.totalPages,
    required this.onPageSelected,
  });

  final int pageNumber;
  final int totalPages;
  final ValueChanged<int> onPageSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          '$pageNumber de $totalPages',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.cormorantGaramond(
            color: _albumInk,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
        const SizedBox(width: 11),
        Flexible(
          child: _AlbumPageDots(
            pageNumber: pageNumber,
            totalPages: totalPages,
            onPageSelected: onPageSelected,
          ),
        ),
      ],
    );
  }
}

class _AlbumPageDots extends StatelessWidget {
  const _AlbumPageDots({
    required this.pageNumber,
    required this.totalPages,
    required this.onPageSelected,
  });

  final int pageNumber;
  final int totalPages;
  final ValueChanged<int> onPageSelected;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(totalPages, (index) {
          final active = index == pageNumber - 1;

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => onPageSelected(index),
            child: Container(
              width: active ? 7 : 5,
              height: active ? 7 : 5,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(
                color: active ? _albumGold : _albumGold.withValues(alpha: .22),
                shape: BoxShape.circle,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _AlbumImagePlaceholder extends StatelessWidget {
  const _AlbumImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFF6EBDD),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.photo_outlined,
            color: Color(0xFF9B7B60),
          ),
          const SizedBox(height: 8),
          Text(
            'No se pudo cargar la imagen',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF9B7B60),
                ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAlbumState extends StatelessWidget {
  const _EmptyAlbumState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.menu_book_outlined,
                  color: AppColors.accentOrange,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Tu album esta vacio',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Cuando subas una foto en cualquier dia del calendario, aparecera aqui automaticamente.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            ],
          ),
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

class _AlbumMemory {
  const _AlbumMemory({
    required this.id,
    required this.userId,
    required this.memoryDate,
    required this.photoBucketId,
    required this.photoPath,
    required this.memoryNote,
    required this.song,
  });

  final String id;
  final String userId;
  final DateTime? memoryDate;
  final String? photoBucketId;
  final String? photoPath;
  final String? memoryNote;
  final _AlbumSong? song;

  bool get hasPhoto => photoPath != null && photoPath!.isNotEmpty;

  factory _AlbumMemory.fromMap(
    Map<String, dynamic> row,
    DateTime? Function(Object?) parseDate,
  ) {
    final rawPhotoPath = (row['photo_path'] as String?)?.trim();
    final rawMemoryNote = (row['memory_note'] as String?)?.trim();
    final songTitle = _trimmedOrNull(row['song_title'] as String?);
    final rawClipStartMs = _intOrNull(row['song_clip_start_ms']);
    final rawClipEndMs = _intOrNull(row['song_clip_end_ms']);
    final clipStartMs = _normalizedClipStartMs(rawClipStartMs, rawClipEndMs);
    final clipEndMs = _normalizedClipEndMs(rawClipEndMs, clipStartMs);
    return _AlbumMemory(
      id: row['id'] as String? ?? '',
      userId: row['user_id'] as String? ?? '',
      memoryDate: parseDate(row['memory_date']),
      photoBucketId: (row['photo_bucket_id'] as String?)?.trim(),
      photoPath:
          rawPhotoPath == null || rawPhotoPath.isEmpty ? null : rawPhotoPath,
      memoryNote:
          rawMemoryNote == null || rawMemoryNote.isEmpty ? null : rawMemoryNote,
      song: songTitle == null
          ? null
          : _AlbumSong(
              title: songTitle,
              artist: _trimmedOrNull(row['song_artist'] as String?),
              url: _trimmedOrNull(row['song_url'] as String?),
              previewUrl: _trimmedOrNull(row['song_preview_url'] as String?),
              coverUrl: _trimmedOrNull(row['song_cover_url'] as String?),
              clipStartMs: clipStartMs,
              clipEndMs: clipEndMs,
            ),
    );
  }
}

class _SongSearchResult {
  const _SongSearchResult({
    required this.title,
    required this.artist,
    required this.album,
    required this.url,
    required this.previewUrl,
    required this.coverUrl,
    required this.source,
  });

  final String title;
  final String? artist;
  final String? album;
  final String? url;
  final String? previewUrl;
  final String? coverUrl;
  final String source;

  bool get hasPreview => previewUrl != null && previewUrl!.isNotEmpty;

  _SongSearchResult mergeWith(_SongSearchResult other) {
    return _SongSearchResult(
      title: title,
      artist: artist ?? other.artist,
      album: album ?? other.album,
      url: url ?? other.url,
      previewUrl: previewUrl ?? other.previewUrl,
      coverUrl: coverUrl ?? other.coverUrl,
      source: source == other.source ? source : '$source + ${other.source}',
    );
  }
}

class _AlbumSong {
  const _AlbumSong({
    required this.title,
    required this.artist,
    required this.url,
    required this.previewUrl,
    required this.coverUrl,
    required this.clipStartMs,
    required this.clipEndMs,
  });

  final String title;
  final String? artist;
  final String? url;
  final String? previewUrl;
  final String? coverUrl;
  final int clipStartMs;
  final int clipEndMs;

  bool get hasPreview => previewUrl != null && previewUrl!.isNotEmpty;
}

class _AlbumSongDraft {
  const _AlbumSongDraft({
    required this.title,
    required this.artist,
    required this.url,
    required this.previewUrl,
    required this.coverUrl,
    required this.clipStartMs,
    required this.clipEndMs,
  });

  const _AlbumSongDraft.empty()
      : title = null,
        artist = null,
        url = null,
        previewUrl = null,
        coverUrl = null,
        clipStartMs = null,
        clipEndMs = null;

  final String? title;
  final String? artist;
  final String? url;
  final String? previewUrl;
  final String? coverUrl;
  final int? clipStartMs;
  final int? clipEndMs;

  bool get isEmpty =>
      title == null &&
      artist == null &&
      url == null &&
      previewUrl == null &&
      coverUrl == null;

  _AlbumSongDraft normalized() {
    final normalizedTitle = _trimmedOrNull(title);
    final normalizedArtist = _trimmedOrNull(artist);
    final normalizedUrl = _normalizePlaybackUrl(url);
    final normalizedPreviewUrl = _normalizeCoverUrl(previewUrl);
    final normalizedCoverUrl = _normalizeCoverUrl(coverUrl);
    final normalizedClipStartMs = normalizedPreviewUrl == null
        ? null
        : _normalizedClipStartMs(clipStartMs, clipEndMs);
    final normalizedClipEndMs = normalizedPreviewUrl == null
        ? null
        : _normalizedClipEndMs(clipEndMs, normalizedClipStartMs!);

    if (normalizedTitle == null &&
        normalizedArtist == null &&
        normalizedUrl == null &&
        normalizedPreviewUrl == null &&
        normalizedCoverUrl == null) {
      return const _AlbumSongDraft.empty();
    }

    return _AlbumSongDraft(
      title: normalizedTitle,
      artist: normalizedArtist,
      url: normalizedUrl,
      previewUrl: normalizedPreviewUrl,
      coverUrl: normalizedCoverUrl,
      clipStartMs: normalizedClipStartMs,
      clipEndMs: normalizedClipEndMs,
    );
  }

  Map<String, dynamic> toDatabasePayload() {
    return <String, dynamic>{
      'song_title': title,
      'song_artist': artist,
      'song_url': url,
      'song_preview_url': previewUrl,
      'song_cover_url': coverUrl,
      'song_clip_start_ms': clipStartMs,
      'song_clip_end_ms': clipEndMs,
    };
  }
}

class _CalendarAlbumSession {
  const _CalendarAlbumSession({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;
}
