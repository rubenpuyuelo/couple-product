import 'package:equatable/equatable.dart';

import 'track.dart';
import 'weekly_compatibility.dart';

class CoupleNowListening extends Equatable {
  const CoupleNowListening({
    required this.selfUser,
    required this.partnerUser,
    required this.selfTrack,
    required this.partnerTrack,
    required this.vibeScore,
    required this.sharedSignals,
    required this.summary,
  });

  final String selfUser;
  final String partnerUser;
  final Track? selfTrack;
  final Track? partnerTrack;
  final int vibeScore;
  final List<String> sharedSignals;
  final String summary;

  bool get hasAnyTrack => selfTrack != null || partnerTrack != null;

  @override
  List<Object?> get props => <Object?>[
        selfUser,
        partnerUser,
        selfTrack,
        partnerTrack,
        vibeScore,
        sharedSignals,
        summary,
      ];
}

class MusicalCrossing extends Equatable {
  const MusicalCrossing({
    required this.title,
    required this.detail,
    required this.items,
  });

  final String title;
  final String detail;
  final List<String> items;

  @override
  List<Object?> get props => <Object?>[
        title,
        detail,
        items,
      ];
}

class WeeklyMusicRecap extends Equatable {
  const WeeklyMusicRecap({
    required this.summary,
    required this.selfTopArtist,
    required this.partnerTopArtist,
    required this.sharedHighlight,
    required this.sharedMood,
    required this.discoveryForSelf,
    required this.discoveryForPartner,
    required this.selfScrobbles,
    required this.partnerScrobbles,
  });

  final String summary;
  final String? selfTopArtist;
  final String? partnerTopArtist;
  final String? sharedHighlight;
  final String? sharedMood;
  final String? discoveryForSelf;
  final String? discoveryForPartner;
  final int selfScrobbles;
  final int partnerScrobbles;

  @override
  List<Object?> get props => <Object?>[
        summary,
        selfTopArtist,
        partnerTopArtist,
        sharedHighlight,
        sharedMood,
        discoveryForSelf,
        discoveryForPartner,
        selfScrobbles,
        partnerScrobbles,
      ];
}

class WeeklyMusicDigest extends Equatable {
  const WeeklyMusicDigest({
    required this.compatibility,
    required this.crossings,
    required this.recap,
  });

  final WeeklyCompatibility compatibility;
  final List<MusicalCrossing> crossings;
  final WeeklyMusicRecap recap;

  @override
  List<Object?> get props => <Object?>[
        compatibility,
        crossings,
        recap,
      ];
}
