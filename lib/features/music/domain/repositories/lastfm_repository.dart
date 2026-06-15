import '../entities/track.dart';
import '../entities/weekly_compatibility.dart';
import '../entities/music_insights.dart';

abstract class LastFmRepository {
  Future<Track?> getCurrentTrack();

  Future<CoupleNowListening?> getCoupleNowListening();

  Future<WeeklyCompatibility?> getWeeklyCompatibility();

  Future<WeeklyMusicDigest?> getWeeklyMusicDigest();
}
