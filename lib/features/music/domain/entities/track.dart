import 'package:equatable/equatable.dart';

class Track extends Equatable {
  const Track({
    required this.name,
    required this.artist,
    required this.coverUrl,
    required this.nowPlaying,
  });

  final String name;
  final String artist;
  final String? coverUrl;
  final bool nowPlaying;

  static Track fromLastFmTrackJson(
    Map<String, dynamic> map, {
    required bool nowPlaying,
  }) {
    final rawArtist = map['artist'];
    String artistName = 'Artista desconocido';
    if (rawArtist is Map<String, dynamic>) {
      artistName = (rawArtist['name'] as String?)?.trim() ??
          (rawArtist['#text'] as String?)?.trim() ??
          artistName;
    } else if (rawArtist is String && rawArtist.trim().isNotEmpty) {
      artistName = rawArtist.trim();
    }

    final images = map['image'];
    String? extralargeCoverUrl;
    String? fallbackCoverUrl;
    if (images is List) {
      for (final item in images) {
        if (item is! Map<String, dynamic>) {
          continue;
        }
        final size = (item['size'] as String?)?.toLowerCase() ?? '';
        final imageUrl = (item['#text'] as String?)?.trim();
        if (imageUrl == null || imageUrl.isEmpty) {
          continue;
        }
        fallbackCoverUrl ??= imageUrl;
        if (size == 'extralarge') {
          extralargeCoverUrl = imageUrl;
          break;
        }
      }
    }

    return Track(
      name: (map['name'] as String?)?.trim().isNotEmpty == true
          ? (map['name'] as String).trim()
          : 'Cancion desconocida',
      artist: artistName,
      coverUrl: extralargeCoverUrl ?? fallbackCoverUrl,
      nowPlaying: nowPlaying,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        name,
        artist,
        coverUrl,
        nowPlaying,
      ];
}
