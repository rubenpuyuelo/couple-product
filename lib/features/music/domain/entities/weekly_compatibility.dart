import 'package:equatable/equatable.dart';

class WeeklyCompatibility extends Equatable {
  const WeeklyCompatibility({
    required this.selfUser,
    required this.partnerUser,
    required this.score,
    required this.artistScore,
    required this.trackScore,
    required this.albumScore,
    required this.tagScore,
    required this.recencyScore,
    required this.sharedArtists,
    required this.selfArtistCount,
    required this.partnerArtistCount,
    required this.sharedArtistCount,
    required this.selfTrackCount,
    required this.partnerTrackCount,
    required this.sharedTrackCount,
    required this.sharedTracks,
    required this.selfAlbumCount,
    required this.partnerAlbumCount,
    required this.sharedAlbumCount,
    required this.sharedAlbums,
    required this.sharedTagCount,
    required this.sharedTags,
    required this.factors,
    required this.summary,
  });

  final String selfUser;
  final String partnerUser;
  final int score;
  final int artistScore;
  final int trackScore;
  final int albumScore;
  final int tagScore;
  final int recencyScore;
  final List<String> sharedArtists;
  final int selfArtistCount;
  final int partnerArtistCount;
  final int sharedArtistCount;
  final int selfTrackCount;
  final int partnerTrackCount;
  final int sharedTrackCount;
  final List<String> sharedTracks;
  final int selfAlbumCount;
  final int partnerAlbumCount;
  final int sharedAlbumCount;
  final List<String> sharedAlbums;
  final int sharedTagCount;
  final List<String> sharedTags;
  final List<CompatibilityFactor> factors;
  final String summary;

  @override
  List<Object?> get props => <Object?>[
        selfUser,
        partnerUser,
        score,
        artistScore,
        trackScore,
        albumScore,
        tagScore,
        recencyScore,
        sharedArtists,
        selfArtistCount,
        partnerArtistCount,
        sharedArtistCount,
        selfTrackCount,
        partnerTrackCount,
        sharedTrackCount,
        sharedTracks,
        selfAlbumCount,
        partnerAlbumCount,
        sharedAlbumCount,
        sharedAlbums,
        sharedTagCount,
        sharedTags,
        factors,
        summary,
      ];
}

class CompatibilityFactor extends Equatable {
  const CompatibilityFactor({
    required this.label,
    required this.score,
    required this.detail,
  });

  final String label;
  final int score;
  final String detail;

  @override
  List<Object?> get props => <Object?>[
        label,
        score,
        detail,
      ];
}
