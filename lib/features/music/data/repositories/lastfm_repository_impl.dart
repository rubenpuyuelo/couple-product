import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/music_insights.dart';
import '../../domain/entities/track.dart';
import '../../domain/entities/weekly_compatibility.dart';
import '../../domain/repositories/lastfm_repository.dart';

class LastFmRepositoryImpl implements LastFmRepository {
  const LastFmRepositoryImpl({
    required String apiKey,
    required String listeningUsername,
    required String selfUsername,
    required http.Client httpClient,
  })  : _apiKey = apiKey,
        _listeningUsername = listeningUsername,
        _selfUsername = selfUsername,
        _httpClient = httpClient;

  final String _apiKey;
  final String _listeningUsername;
  final String _selfUsername;
  final http.Client _httpClient;

  @override
  Future<Track?> getCurrentTrack() async {
    _ensureApiKey();
    if (_listeningUsername.isEmpty) {
      throw StateError(
        'Define el usuario de Last.fm desde el cat coin.',
      );
    }

    return _fetchCurrentTrackForUser(_listeningUsername);
  }

  @override
  Future<CoupleNowListening?> getCoupleNowListening() async {
    _ensureApiKey();
    if (_selfUsername.isEmpty && _listeningUsername.isEmpty) {
      return null;
    }

    final tracks = await Future.wait<Track?>(<Future<Track?>>[
      _selfUsername.isEmpty
          ? Future<Track?>.value()
          : _fetchCurrentTrackForUser(_selfUsername),
      _listeningUsername.isEmpty
          ? Future<Track?>.value()
          : _fetchCurrentTrackForUser(_listeningUsername),
    ]);

    final selfTrack = tracks[0];
    final partnerTrack = tracks[1];
    final sharedSignals = _currentSharedSignals(selfTrack, partnerTrack);

    return CoupleNowListening(
      selfUser: _selfUsername,
      partnerUser: _listeningUsername,
      selfTrack: selfTrack,
      partnerTrack: partnerTrack,
      vibeScore: _currentVibeScore(selfTrack, partnerTrack, sharedSignals),
      sharedSignals: sharedSignals,
      summary: _currentSummary(selfTrack, partnerTrack, sharedSignals),
    );
  }

  @override
  Future<WeeklyCompatibility?> getWeeklyCompatibility() async {
    final digest = await getWeeklyMusicDigest();
    return digest?.compatibility;
  }

  @override
  Future<WeeklyMusicDigest?> getWeeklyMusicDigest() async {
    _ensureApiKey();
    if (_selfUsername.isEmpty || _listeningUsername.isEmpty) {
      return null;
    }

    final profiles = await Future.wait<_MusicProfile>(<Future<_MusicProfile>>[
      _buildWeeklyProfile(_selfUsername),
      _buildWeeklyProfile(_listeningUsername),
    ]);

    final self = profiles[0];
    final partner = profiles[1];
    final compatibility = _buildCompatibility(self, partner);

    return WeeklyMusicDigest(
      compatibility: compatibility,
      crossings: _buildCrossings(self, partner, compatibility),
      recap: _buildRecap(self, partner, compatibility),
    );
  }

  Future<Track?> _fetchCurrentTrackForUser(String username) async {
    final json = await _readLastFmJson(
      queryParameters: <String, String>{
        'method': LastFmApiConstants.recentTracksMethod,
        'user': username,
        'limit': '1',
      },
      connectionErrorMessage:
          'No se pudo conectar con Last.fm. Revisa internet e intentalo de nuevo.',
    );

    final recentTracks = json['recenttracks'];
    if (recentTracks is! Map<String, dynamic>) {
      throw StateError('Last.fm no devolvio recenttracks.');
    }

    final firstTrack = _firstMap(recentTracks['track']);
    if (firstTrack == null) {
      return null;
    }

    final rawAttr = firstTrack['@attr'];
    final nowPlaying =
        rawAttr is Map<String, dynamic> && rawAttr['nowplaying'] == 'true';

    return Track.fromLastFmTrackJson(
      firstTrack,
      nowPlaying: nowPlaying,
    );
  }

  Future<_MusicProfile> _buildWeeklyProfile(String username) async {
    final artistsFuture = _fetchTopArtists7Day(username);
    final tracksFuture = _fetchTopTracks7Day(username);
    final albumsFuture = _fetchTopAlbums7Day(username);
    final recentFuture = _fetchRecentTracks(username);
    final userTagsFuture = _fetchUserTopTags(username);

    final artists = await artistsFuture;
    final tracks = await tracksFuture;
    final albums = await albumsFuture;
    final recentTracks = await recentFuture;
    final userTags = await userTagsFuture;
    final artistTags = await _fetchTagsForArtists(artists.take(8));

    return _MusicProfile(
      username: username,
      artists: artists,
      tracks: tracks,
      albums: albums,
      tags: _mergeWeightedItems(<Iterable<_WeightedItem>>[
        userTags,
        artistTags,
      ]),
      recentTracks: recentTracks,
    );
  }

  WeeklyCompatibility _buildCompatibility(
    _MusicProfile self,
    _MusicProfile partner,
  ) {
    final artistScore = _weightedJaccard(
      _weightMap(self.artists),
      _weightMap(partner.artists),
    );
    final trackScore = _weightedJaccard(
      _weightMap(self.tracks),
      _weightMap(partner.tracks),
    );
    final albumScore = _weightedJaccard(
      _weightMap(self.albums),
      _weightMap(partner.albums),
    );
    final tagScore = _weightedJaccard(
      _weightMap(self.tags),
      _weightMap(partner.tags),
    );
    final recencyScore = _recentScore(self.recentTracks, partner.recentTracks);

    final rawScore = (artistScore * .35) +
        (trackScore * .20) +
        (albumScore * .15) +
        (tagScore * .20) +
        (recencyScore * .10);
    final score = _percent(rawScore);

    final sharedArtistKeys = _sharedKeys(self.artists, partner.artists);
    final sharedTrackKeys = _sharedKeys(self.tracks, partner.tracks);
    final sharedAlbumKeys = _sharedKeys(self.albums, partner.albums);
    final sharedTagKeys = _sharedKeys(self.tags, partner.tags);

    final sharedArtists = _displayShared(
      sharedArtistKeys,
      self.artists,
      partner.artists,
      limit: 8,
    );
    final sharedTracks = _displayShared(
      sharedTrackKeys,
      self.tracks,
      partner.tracks,
      limit: 5,
    );
    final sharedAlbums = _displayShared(
      sharedAlbumKeys,
      self.albums,
      partner.albums,
      limit: 5,
    );
    final sharedTags = _displayShared(
      sharedTagKeys,
      self.tags,
      partner.tags,
      limit: 8,
    );

    return WeeklyCompatibility(
      selfUser: self.username,
      partnerUser: partner.username,
      score: score,
      artistScore: _percent(artistScore),
      trackScore: _percent(trackScore),
      albumScore: _percent(albumScore),
      tagScore: _percent(tagScore),
      recencyScore: _percent(recencyScore),
      sharedArtists: sharedArtists,
      selfArtistCount: self.artists.length,
      partnerArtistCount: partner.artists.length,
      sharedArtistCount: sharedArtistKeys.length,
      selfTrackCount: self.tracks.length,
      partnerTrackCount: partner.tracks.length,
      sharedTrackCount: sharedTrackKeys.length,
      sharedTracks: sharedTracks,
      selfAlbumCount: self.albums.length,
      partnerAlbumCount: partner.albums.length,
      sharedAlbumCount: sharedAlbumKeys.length,
      sharedAlbums: sharedAlbums,
      sharedTagCount: sharedTagKeys.length,
      sharedTags: sharedTags,
      factors: <CompatibilityFactor>[
        CompatibilityFactor(
          label: 'Artistas',
          score: _percent(artistScore),
          detail: '${sharedArtistKeys.length} en comun',
        ),
        CompatibilityFactor(
          label: 'Canciones',
          score: _percent(trackScore),
          detail: '${sharedTrackKeys.length} repetidas por los dos',
        ),
        CompatibilityFactor(
          label: 'Albumes',
          score: _percent(albumScore),
          detail: '${sharedAlbumKeys.length} coincidencias',
        ),
        CompatibilityFactor(
          label: 'Vibes',
          score: _percent(tagScore),
          detail: '${sharedTagKeys.length} tags compatibles',
        ),
        CompatibilityFactor(
          label: 'Cruces',
          score: _percent(recencyScore),
          detail: 'senales recientes',
        ),
      ],
      summary: _compatibilitySummary(
        score: score,
        sharedArtists: sharedArtists,
        sharedTracks: sharedTracks,
        sharedTags: sharedTags,
      ),
    );
  }

  List<MusicalCrossing> _buildCrossings(
    _MusicProfile self,
    _MusicProfile partner,
    WeeklyCompatibility compatibility,
  ) {
    final crossings = <MusicalCrossing>[];
    final recentTrackKeys = _recentTrackKeys(self.recentTracks)
        .intersection(_recentTrackKeys(partner.recentTracks));
    final recentArtistKeys = _recentArtistKeys(self.recentTracks)
        .intersection(_recentArtistKeys(partner.recentTracks));

    final recentTracks = _displayRecentShared(
      recentTrackKeys,
      self.recentTracks,
      partner.recentTracks,
      trackMode: true,
      limit: 3,
    );
    final recentArtists = _displayRecentShared(
      recentArtistKeys,
      self.recentTracks,
      partner.recentTracks,
      trackMode: false,
      limit: 3,
    );

    if (recentTracks.isNotEmpty) {
      crossings.add(
        MusicalCrossing(
          title: 'Canciones cruzadas',
          detail: 'Han aparecido en las dos escuchas recientes.',
          items: recentTracks,
        ),
      );
    }
    if (recentArtists.isNotEmpty) {
      crossings.add(
        MusicalCrossing(
          title: 'Artistas en el radar',
          detail: 'Los dos habeis pasado por ellos estos dias.',
          items: recentArtists,
        ),
      );
    }
    if (compatibility.sharedAlbums.isNotEmpty) {
      crossings.add(
        MusicalCrossing(
          title: 'Albumes compartidos',
          detail: 'Aqui hay escucha de fondo parecida, no solo canciones.',
          items: compatibility.sharedAlbums.take(3).toList(),
        ),
      );
    }

    if (crossings.isNotEmpty) {
      return crossings.take(4).toList();
    }

    final discoveries = <String>[
      ..._oneWayDiscoveries(partner.artists, self.artists).take(2),
      ..._oneWayDiscoveries(self.artists, partner.artists).take(2),
    ];
    if (discoveries.isEmpty) {
      return const <MusicalCrossing>[];
    }

    return <MusicalCrossing>[
      MusicalCrossing(
        title: 'Caminos separados',
        detail: 'No hay cruce claro, pero si pistas para descubrir.',
        items: discoveries,
      ),
    ];
  }

  WeeklyMusicRecap _buildRecap(
    _MusicProfile self,
    _MusicProfile partner,
    WeeklyCompatibility compatibility,
  ) {
    final sharedHighlight = compatibility.sharedTracks.isNotEmpty
        ? compatibility.sharedTracks.first
        : compatibility.sharedArtists.isNotEmpty
            ? compatibility.sharedArtists.first
            : null;
    final sharedMood = compatibility.sharedTags.isNotEmpty
        ? compatibility.sharedTags.first
        : null;
    final discoveryForSelf =
        _oneWayDiscoveries(partner.artists, self.artists).firstOrNull;
    final discoveryForPartner =
        _oneWayDiscoveries(self.artists, partner.artists).firstOrNull;

    return WeeklyMusicRecap(
      summary: _recapSummary(
        sharedHighlight: sharedHighlight,
        sharedMood: sharedMood,
        score: compatibility.score,
      ),
      selfTopArtist: self.artists.firstOrNull?.name,
      partnerTopArtist: partner.artists.firstOrNull?.name,
      sharedHighlight: sharedHighlight,
      sharedMood: sharedMood,
      discoveryForSelf: discoveryForSelf,
      discoveryForPartner: discoveryForPartner,
      selfScrobbles: self.weeklyScrobbles,
      partnerScrobbles: partner.weeklyScrobbles,
    );
  }

  Future<List<_WeightedItem>> _fetchTopArtists7Day(String username) async {
    final json = await _readLastFmJson(
      queryParameters: <String, String>{
        'method': LastFmApiConstants.topArtistsMethod,
        'user': username,
        'period': '7day',
        'limit': '60',
      },
      connectionErrorMessage:
          'No se pudo cargar la compatibilidad semanal de Last.fm.',
    );

    final topArtistsNode = json['topartists'];
    if (topArtistsNode is! Map<String, dynamic>) {
      return const <_WeightedItem>[];
    }

    final artists = _asMapList(topArtistsNode['artist']);
    return _parseWeightedItems(
      artists,
      labelBuilder: (item) => (item['name'] as String?)?.trim(),
      keyBuilder: (label, _) => _comparisonKey(label),
    );
  }

  Future<List<_WeightedItem>> _fetchTopTracks7Day(String username) async {
    final json = await _readLastFmJson(
      queryParameters: <String, String>{
        'method': LastFmApiConstants.topTracksMethod,
        'user': username,
        'period': '7day',
        'limit': '60',
      },
      connectionErrorMessage:
          'No se pudo cargar la compatibilidad semanal de Last.fm.',
    );

    final topTracksNode = json['toptracks'];
    if (topTracksNode is! Map<String, dynamic>) {
      return const <_WeightedItem>[];
    }

    final tracks = _asMapList(topTracksNode['track']);
    return _parseWeightedItems(
      tracks,
      labelBuilder: (item) {
        final name = (item['name'] as String?)?.trim();
        if (name == null || name.isEmpty) {
          return null;
        }
        final artist = _artistName(item['artist']);
        return artist == null || artist.isEmpty ? name : '$name - $artist';
      },
      keyBuilder: (_, item) {
        final name = (item['name'] as String?)?.trim() ?? '';
        final artist = _artistName(item['artist']) ?? '';
        return _trackKey(name, artist);
      },
    );
  }

  Future<List<_WeightedItem>> _fetchTopAlbums7Day(String username) async {
    final json = await _readLastFmJson(
      queryParameters: <String, String>{
        'method': LastFmApiConstants.topAlbumsMethod,
        'user': username,
        'period': '7day',
        'limit': '40',
      },
      connectionErrorMessage:
          'No se pudo cargar la compatibilidad semanal de Last.fm.',
    );

    final topAlbumsNode = json['topalbums'];
    if (topAlbumsNode is! Map<String, dynamic>) {
      return const <_WeightedItem>[];
    }

    final albums = _asMapList(topAlbumsNode['album']);
    return _parseWeightedItems(
      albums,
      labelBuilder: (item) {
        final name = (item['name'] as String?)?.trim();
        if (name == null || name.isEmpty) {
          return null;
        }
        final artist = _artistName(item['artist']);
        return artist == null || artist.isEmpty ? name : '$name - $artist';
      },
      keyBuilder: (_, item) {
        final name = (item['name'] as String?)?.trim() ?? '';
        final artist = _artistName(item['artist']) ?? '';
        return _comparisonKey('$name $artist');
      },
    );
  }

  Future<List<_WeightedItem>> _fetchUserTopTags(String username) async {
    try {
      final json = await _readLastFmJson(
        queryParameters: <String, String>{
          'method': LastFmApiConstants.topTagsMethod,
          'user': username,
          'limit': '30',
        },
        connectionErrorMessage:
            'No se pudo cargar la compatibilidad semanal de Last.fm.',
      );

      final topTagsNode = json['toptags'];
      if (topTagsNode is! Map<String, dynamic>) {
        return const <_WeightedItem>[];
      }

      final tags = _asMapList(topTagsNode['tag']);
      return _parseWeightedItems(
        tags,
        labelBuilder: (item) => (item['name'] as String?)?.trim(),
        keyBuilder: (label, _) => _tagKey(label),
        countKey: 'count',
      );
    } catch (_) {
      return const <_WeightedItem>[];
    }
  }

  Future<List<_WeightedItem>> _fetchTagsForArtists(
    Iterable<_WeightedItem> artists,
  ) async {
    final tags = <_WeightedItem>[];
    final seen = <String>{};
    for (final artist in artists) {
      if (!seen.add(artist.key)) {
        continue;
      }
      try {
        final json = await _readLastFmJson(
          queryParameters: <String, String>{
            'method': LastFmApiConstants.artistTopTagsMethod,
            'artist': artist.name,
            'autocorrect': '1',
          },
          connectionErrorMessage:
              'No se pudo cargar la compatibilidad semanal de Last.fm.',
        );

        final topTagsNode = json['toptags'];
        if (topTagsNode is! Map<String, dynamic>) {
          continue;
        }
        final tagNodes = _asMapList(topTagsNode['tag']);
        for (var index = 0; index < min(tagNodes.length, 4); index++) {
          final tagName = (tagNodes[index]['name'] as String?)?.trim();
          if (tagName == null || tagName.isEmpty) {
            continue;
          }
          final key = _tagKey(tagName);
          if (key.isEmpty || _ignoredTagKeys.contains(key)) {
            continue;
          }
          final tagCount = _parseInt(tagNodes[index]['count']);
          final rankWeight = (4 - index) / 4;
          final tagWeight = tagCount > 0 ? tagCount / 100 : rankWeight;
          tags.add(
            _WeightedItem(
              name: tagName,
              key: key,
              weight: artist.weight * tagWeight,
              playcount: tagCount,
            ),
          );
        }
      } catch (_) {
        continue;
      }
    }
    return _mergeWeightedItems(<Iterable<_WeightedItem>>[tags]);
  }

  Future<List<_RecentTrack>> _fetchRecentTracks(String username) async {
    final json = await _readLastFmJson(
      queryParameters: <String, String>{
        'method': LastFmApiConstants.recentTracksMethod,
        'user': username,
        'limit': '100',
      },
      connectionErrorMessage:
          'No se pudo cargar la compatibilidad semanal de Last.fm.',
    );

    final recentTracksNode = json['recenttracks'];
    if (recentTracksNode is! Map<String, dynamic>) {
      return const <_RecentTrack>[];
    }

    final tracks = <_RecentTrack>[];
    for (final item in _asMapList(recentTracksNode['track'])) {
      final name = (item['name'] as String?)?.trim();
      final artist = _artistName(item['artist']);
      if (name == null || name.isEmpty || artist == null || artist.isEmpty) {
        continue;
      }
      tracks.add(
        _RecentTrack(
          name: name,
          artist: artist,
          trackKey: _trackKey(name, artist),
          artistKey: _comparisonKey(artist),
        ),
      );
    }
    return tracks;
  }

  Future<Map<String, dynamic>> _readLastFmJson({
    required Map<String, String> queryParameters,
    required String connectionErrorMessage,
  }) async {
    final uri = Uri.parse(LastFmApiConstants.baseUrl).replace(
      queryParameters: <String, String>{
        ...queryParameters,
        'api_key': _apiKey,
        'format': 'json',
      },
    );

    late final http.Response response;
    try {
      response =
          await _httpClient.get(uri).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw StateError(connectionErrorMessage);
    }

    if (response.statusCode != 200) {
      throw StateError(
        'Last.fm devolvio estado ${response.statusCode}.',
      );
    }

    late final Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException();
      }
      json = decoded;
    } catch (_) {
      throw StateError(
        'La respuesta de Last.fm no es valida.',
      );
    }

    if (json['error'] != null) {
      final message = (json['message'] as String?)?.trim();
      throw StateError(
        message == null || message.isEmpty
            ? 'Last.fm devolvio un error.'
            : 'Last.fm: $message',
      );
    }

    return json;
  }

  List<_WeightedItem> _parseWeightedItems(
    List<Map<String, dynamic>> nodes, {
    required String? Function(Map<String, dynamic> item) labelBuilder,
    required String Function(String label, Map<String, dynamic> item)
        keyBuilder,
    String countKey = 'playcount',
  }) {
    final items = <_WeightedItem>[];
    for (var index = 0; index < nodes.length; index++) {
      final node = nodes[index];
      final label = labelBuilder(node);
      if (label == null || label.isEmpty) {
        continue;
      }
      final key = keyBuilder(label, node);
      if (key.isEmpty) {
        continue;
      }
      final playcount = _parseInt(node[countKey]);
      final fallbackWeight = max(1, nodes.length - index).toDouble();
      items.add(
        _WeightedItem(
          name: label,
          key: key,
          weight: playcount > 0 ? playcount.toDouble() : fallbackWeight,
          playcount: playcount,
        ),
      );
    }
    return _mergeWeightedItems(<Iterable<_WeightedItem>>[items]);
  }

  List<_WeightedItem> _mergeWeightedItems(
      Iterable<Iterable<_WeightedItem>> all) {
    final merged = <String, _MutableWeightedItem>{};
    for (final items in all) {
      for (final item in items) {
        final current = merged[item.key];
        if (current == null) {
          merged[item.key] = _MutableWeightedItem(
            name: item.name,
            weight: item.weight,
            playcount: item.playcount,
          );
        } else {
          current.weight += item.weight;
          current.playcount += item.playcount;
          if (item.weight > current.bestWeight) {
            current.name = item.name;
            current.bestWeight = item.weight;
          }
        }
      }
    }

    final items = merged.entries
        .map(
          (entry) => _WeightedItem(
            name: entry.value.name,
            key: entry.key,
            weight: entry.value.weight,
            playcount: entry.value.playcount,
          ),
        )
        .toList()
      ..sort((a, b) => b.weight.compareTo(a.weight));
    return items;
  }

  Map<String, double> _weightMap(List<_WeightedItem> items) {
    return <String, double>{
      for (final item in items) item.key: item.weight,
    };
  }

  double _weightedJaccard(Map<String, double> a, Map<String, double> b) {
    final keys = <String>{...a.keys, ...b.keys};
    if (keys.isEmpty) {
      return 0;
    }

    var shared = 0.0;
    var total = 0.0;
    for (final key in keys) {
      final av = a[key] ?? 0;
      final bv = b[key] ?? 0;
      shared += min(av, bv);
      total += max(av, bv);
    }
    return total == 0 ? 0 : shared / total;
  }

  double _recentScore(List<_RecentTrack> self, List<_RecentTrack> partner) {
    final trackScore = _setJaccard(
      _recentTrackKeys(self),
      _recentTrackKeys(partner),
    );
    final artistScore = _setJaccard(
      _recentArtistKeys(self),
      _recentArtistKeys(partner),
    );
    return (trackScore * .65) + (artistScore * .35);
  }

  double _setJaccard(Set<String> a, Set<String> b) {
    final union = <String>{...a, ...b};
    if (union.isEmpty) {
      return 0;
    }
    return a.intersection(b).length / union.length;
  }

  Set<String> _sharedKeys(List<_WeightedItem> a, List<_WeightedItem> b) {
    return a.map((item) => item.key).toSet().intersection(
          b.map((item) => item.key).toSet(),
        );
  }

  List<String> _displayShared(
    Set<String> keys,
    List<_WeightedItem> a,
    List<_WeightedItem> b, {
    required int limit,
  }) {
    final mapA = <String, _WeightedItem>{for (final item in a) item.key: item};
    final mapB = <String, _WeightedItem>{for (final item in b) item.key: item};
    final ranked = keys.toList()
      ..sort((left, right) {
        final leftScore = (mapA[left]?.weight ?? 0) + (mapB[left]?.weight ?? 0);
        final rightScore =
            (mapA[right]?.weight ?? 0) + (mapB[right]?.weight ?? 0);
        return rightScore.compareTo(leftScore);
      });

    return ranked
        .take(limit)
        .map((key) => mapA[key]?.name ?? mapB[key]?.name ?? key)
        .toList();
  }

  List<String> _displayRecentShared(
    Set<String> keys,
    List<_RecentTrack> a,
    List<_RecentTrack> b, {
    required bool trackMode,
    required int limit,
  }) {
    final labels = <String, String>{};
    for (final track in <_RecentTrack>[...a, ...b]) {
      labels.putIfAbsent(
        trackMode ? track.trackKey : track.artistKey,
        () => trackMode ? track.label : track.artist,
      );
    }
    return keys.take(limit).map((key) => labels[key] ?? key).toList();
  }

  Set<String> _recentTrackKeys(List<_RecentTrack> tracks) {
    return tracks.map((track) => track.trackKey).toSet();
  }

  Set<String> _recentArtistKeys(List<_RecentTrack> tracks) {
    return tracks.map((track) => track.artistKey).toSet();
  }

  Iterable<String> _oneWayDiscoveries(
    List<_WeightedItem> source,
    List<_WeightedItem> known,
  ) sync* {
    final knownKeys = known.map((item) => item.key).toSet();
    for (final item in source) {
      if (!knownKeys.contains(item.key)) {
        yield item.name;
      }
    }
  }

  List<String> _currentSharedSignals(Track? self, Track? partner) {
    if (self == null || partner == null) {
      return const <String>[];
    }

    final signals = <String>[];
    if (_trackKey(self.name, self.artist) ==
        _trackKey(partner.name, partner.artist)) {
      signals.add('Misma cancion');
    }
    if (_comparisonKey(self.artist) == _comparisonKey(partner.artist)) {
      signals.add('Mismo artista');
    }
    if (self.nowPlaying && partner.nowPlaying) {
      signals.add('Los dos en directo');
    }
    return signals;
  }

  int _currentVibeScore(
    Track? self,
    Track? partner,
    List<String> sharedSignals,
  ) {
    if (self == null || partner == null) {
      return 0;
    }
    if (sharedSignals.contains('Misma cancion')) {
      return 100;
    }
    if (sharedSignals.contains('Mismo artista')) {
      return 76;
    }
    if (sharedSignals.contains('Los dos en directo')) {
      return 46;
    }
    return 24;
  }

  String _currentSummary(
    Track? self,
    Track? partner,
    List<String> sharedSignals,
  ) {
    if (self == null && partner == null) {
      return 'No hay scrobbles recientes para comparar ahora mismo.';
    }
    if (self == null) {
      return 'Solo aparece la escucha de tu pareja ahora mismo.';
    }
    if (partner == null) {
      return 'Solo aparece tu escucha ahora mismo.';
    }
    if (sharedSignals.contains('Misma cancion')) {
      return 'Estais en la misma cancion. Esto cuenta doble.';
    }
    if (sharedSignals.contains('Mismo artista')) {
      return 'Distinta cancion, mismo artista: cruce bonito.';
    }
    if (sharedSignals.contains('Los dos en directo')) {
      return 'Los dos teneis musica sonando a la vez.';
    }
    return 'Dos escuchas distintas, pero ya hay material para cruzar.';
  }

  String _compatibilitySummary({
    required int score,
    required List<String> sharedArtists,
    required List<String> sharedTracks,
    required List<String> sharedTags,
  }) {
    if (sharedTracks.isNotEmpty) {
      return 'La afinidad sube por canciones repetidas por los dos.';
    }
    if (sharedArtists.isNotEmpty) {
      return 'La semana conecta sobre todo por artistas compartidos.';
    }
    if (sharedTags.isNotEmpty) {
      return 'No repetis tanto nombre, pero si una vibe parecida.';
    }
    if (score >= 45) {
      return 'Hay compatibilidad repartida, aunque sin una coincidencia dominante.';
    }
    return 'Esta semana vais por caminos musicales bastante distintos.';
  }

  String _recapSummary({
    required String? sharedHighlight,
    required String? sharedMood,
    required int score,
  }) {
    if (sharedHighlight != null) {
      return 'El punto comun de la semana ha sido $sharedHighlight.';
    }
    if (sharedMood != null) {
      return 'La semana no repite canciones, pero comparte mood: $sharedMood.';
    }
    if (score >= 45) {
      return 'Semana compatible por acumulacion de pequenas senales.';
    }
    return 'Semana de exploraciones separadas, buena para recomendaros cosas.';
  }

  String? _artistName(Object? rawArtist) {
    if (rawArtist is Map<String, dynamic>) {
      return (rawArtist['name'] as String?)?.trim() ??
          (rawArtist['#text'] as String?)?.trim();
    }
    if (rawArtist is String) {
      return rawArtist.trim();
    }
    return null;
  }

  Map<String, dynamic>? _firstMap(Object? node) {
    if (node is Map<String, dynamic>) {
      return node;
    }
    if (node is List && node.isNotEmpty) {
      final first = node.first;
      if (first is Map<String, dynamic>) {
        return first;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _asMapList(Object? node) {
    if (node is Map<String, dynamic>) {
      return <Map<String, dynamic>>[node];
    }
    if (node is! List) {
      return const <Map<String, dynamic>>[];
    }
    return node.whereType<Map<String, dynamic>>().toList();
  }

  int _parseInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  int _percent(double value) {
    return (value.clamp(0.0, 1.0) * 100).round().clamp(0, 100);
  }

  String _trackKey(String name, String artist) {
    return _comparisonKey('$name $artist');
  }

  String _tagKey(String value) {
    return _comparisonKey(value);
  }

  void _ensureApiKey() {
    if (_apiKey.isEmpty) {
      throw StateError(
        'Falta LASTFM_API_KEY. Arranca la app con --dart-define=LASTFM_API_KEY=...',
      );
    }
  }

  String _comparisonKey(String value) {
    var normalized = value.toLowerCase().trim();
    normalized = _foldAscii(normalized);
    normalized = normalized
        .replaceAll(RegExp(r'\b(feat|ft|featuring)\.?\b.*'), '')
        .replaceAll(
            RegExp(
                r'\([^)]*(remaster|remastered|live|version|edit|mix|acoustic)[^)]*\)'),
            '')
        .replaceAll(
            RegExp(
                r'\[[^\]]*(remaster|remastered|live|version|edit|mix|acoustic)[^\]]*\]'),
            '')
        .replaceAll(
            RegExp(
                r'\s+-\s+(remaster|remastered|live|version|edit|mix|acoustic).*$'),
            '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return normalized;
  }

  String _foldAscii(String value) {
    const replacements = <String, String>{
      '\u00e1': 'a',
      '\u00e0': 'a',
      '\u00e4': 'a',
      '\u00e2': 'a',
      '\u00e3': 'a',
      '\u00e5': 'a',
      '\u00e9': 'e',
      '\u00e8': 'e',
      '\u00eb': 'e',
      '\u00ea': 'e',
      '\u00ed': 'i',
      '\u00ec': 'i',
      '\u00ef': 'i',
      '\u00ee': 'i',
      '\u00f3': 'o',
      '\u00f2': 'o',
      '\u00f6': 'o',
      '\u00f4': 'o',
      '\u00f5': 'o',
      '\u00fa': 'u',
      '\u00f9': 'u',
      '\u00fc': 'u',
      '\u00fb': 'u',
      '\u00f1': 'n',
      '\u00e7': 'c',
    };
    final buffer = StringBuffer();
    for (final unit in value.runes) {
      final char = String.fromCharCode(unit);
      buffer.write(replacements[char] ?? char);
    }
    return buffer.toString();
  }
}

class _MusicProfile {
  const _MusicProfile({
    required this.username,
    required this.artists,
    required this.tracks,
    required this.albums,
    required this.tags,
    required this.recentTracks,
  });

  final String username;
  final List<_WeightedItem> artists;
  final List<_WeightedItem> tracks;
  final List<_WeightedItem> albums;
  final List<_WeightedItem> tags;
  final List<_RecentTrack> recentTracks;

  int get weeklyScrobbles {
    var total = 0;
    for (final track in tracks) {
      total += max(0, track.playcount);
    }
    return total;
  }
}

class _WeightedItem {
  const _WeightedItem({
    required this.name,
    required this.key,
    required this.weight,
    required this.playcount,
  });

  final String name;
  final String key;
  final double weight;
  final int playcount;
}

class _MutableWeightedItem {
  _MutableWeightedItem({
    required this.name,
    required this.weight,
    required this.playcount,
  }) : bestWeight = weight;

  String name;
  double weight;
  int playcount;
  double bestWeight;
}

class _RecentTrack {
  const _RecentTrack({
    required this.name,
    required this.artist,
    required this.trackKey,
    required this.artistKey,
  });

  final String name;
  final String artist;
  final String trackKey;
  final String artistKey;

  String get label => '$name - $artist';
}

const _ignoredTagKeys = <String>{
  'seen live',
  'favorites',
  'favourites',
  'favorite',
  'favourite',
  'spotify',
  'lastfm',
};
