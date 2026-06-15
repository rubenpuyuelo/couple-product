import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../data/repositories/lastfm_repository_impl.dart';
import '../../domain/entities/lastfm_settings.dart';
import '../../domain/entities/music_insights.dart';
import '../../domain/entities/track.dart';
import '../../domain/entities/weekly_compatibility.dart';
import '../../domain/repositories/lastfm_repository.dart';

final lastFmHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final lastFmSettingsProvider =
    AsyncNotifierProvider<LastFmSettingsNotifier, LastFmSettings>(
  LastFmSettingsNotifier.new,
);

class LastFmSettingsNotifier extends AsyncNotifier<LastFmSettings> {
  static const _listeningUsernameKey = 'music.lastfm.listening_username';
  static const _selfUsernameKey = 'music.lastfm.self_username';

  @override
  Future<LastFmSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    return LastFmSettings(
      listeningUsername: _storedOrDefault(
        prefs,
        _listeningUsernameKey,
        AppEnv.partnerLastfmUser,
      ),
      selfUsername: _storedOrDefault(
        prefs,
        _selfUsernameKey,
        AppEnv.selfLastfmUser,
      ),
    ).normalized();
  }

  Future<void> save(LastFmSettings settings) async {
    final next = settings.normalized();
    state = AsyncValue.data(next);

    final prefs = await SharedPreferences.getInstance();
    await Future.wait<bool>(<Future<bool>>[
      prefs.setString(_listeningUsernameKey, next.listeningUsername),
      prefs.setString(_selfUsernameKey, next.selfUsername),
    ]);

    state = AsyncValue.data(next);
  }

  String _storedOrDefault(
    SharedPreferences prefs,
    String key,
    String fallback,
  ) {
    if (prefs.containsKey(key)) {
      return (prefs.getString(key) ?? '').trim();
    }
    return fallback.trim();
  }
}

final lastFmRepositoryProvider = Provider<LastFmRepository>((ref) {
  final fallbackSettings = LastFmSettings(
    listeningUsername: AppEnv.partnerLastfmUser,
    selfUsername: AppEnv.selfLastfmUser,
  ).normalized();
  final settings = ref.watch(lastFmSettingsProvider).when(
        data: (settings) => settings,
        error: (_, __) => fallbackSettings,
        loading: () => fallbackSettings,
      );

  return LastFmRepositoryImpl(
    apiKey: AppEnv.lastfmApiKey,
    listeningUsername: settings.listeningUsername,
    selfUsername: settings.selfUsername,
    httpClient: ref.watch(lastFmHttpClientProvider),
  );
});

final musicProvider = AsyncNotifierProvider<MusicNotifier, Track?>(
  MusicNotifier.new,
);

class MusicNotifier extends AsyncNotifier<Track?> {
  Timer? _timer;

  @override
  Future<Track?> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => fetchCurrentTrack(silent: true),
    );
    ref.onDispose(() => _timer?.cancel());

    await ref.watch(lastFmSettingsProvider.future);
    return _fetchCurrentTrack();
  }

  Future<void> fetchCurrentTrack({
    bool silent = false,
  }) async {
    if (!silent) {
      state = const AsyncValue.loading();
    }
    await ref.read(lastFmSettingsProvider.future);
    state = await AsyncValue.guard(_fetchCurrentTrack);
  }

  Future<Track?> _fetchCurrentTrack() {
    return ref.read(lastFmRepositoryProvider).getCurrentTrack();
  }
}

final compatibilityProvider =
    AsyncNotifierProvider<CompatibilityNotifier, WeeklyCompatibility?>(
  CompatibilityNotifier.new,
);

class CompatibilityNotifier extends AsyncNotifier<WeeklyCompatibility?> {
  Timer? _timer;

  @override
  Future<WeeklyCompatibility?> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => fetchCompatibility(silent: true),
    );
    ref.onDispose(() => _timer?.cancel());

    await ref.watch(lastFmSettingsProvider.future);
    return _fetchCompatibility();
  }

  Future<void> fetchCompatibility({
    bool silent = false,
  }) async {
    if (!silent) {
      state = const AsyncValue.loading();
    }
    await ref.read(lastFmSettingsProvider.future);
    state = await AsyncValue.guard(_fetchCompatibility);
  }

  Future<WeeklyCompatibility?> _fetchCompatibility() {
    return ref.read(lastFmRepositoryProvider).getWeeklyCompatibility();
  }
}

final coupleNowListeningProvider =
    AsyncNotifierProvider<CoupleNowListeningNotifier, CoupleNowListening?>(
  CoupleNowListeningNotifier.new,
);

class CoupleNowListeningNotifier extends AsyncNotifier<CoupleNowListening?> {
  Timer? _timer;

  @override
  Future<CoupleNowListening?> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => fetchCoupleNowListening(silent: true),
    );
    ref.onDispose(() => _timer?.cancel());

    await ref.watch(lastFmSettingsProvider.future);
    return _fetchCoupleNowListening();
  }

  Future<void> fetchCoupleNowListening({
    bool silent = false,
  }) async {
    if (!silent) {
      state = const AsyncValue.loading();
    }
    await ref.read(lastFmSettingsProvider.future);
    state = await AsyncValue.guard(_fetchCoupleNowListening);
  }

  Future<CoupleNowListening?> _fetchCoupleNowListening() {
    return ref.read(lastFmRepositoryProvider).getCoupleNowListening();
  }
}

final weeklyMusicDigestProvider =
    AsyncNotifierProvider<WeeklyMusicDigestNotifier, WeeklyMusicDigest?>(
  WeeklyMusicDigestNotifier.new,
);

class WeeklyMusicDigestNotifier extends AsyncNotifier<WeeklyMusicDigest?> {
  Timer? _timer;

  @override
  Future<WeeklyMusicDigest?> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => fetchWeeklyMusicDigest(silent: true),
    );
    ref.onDispose(() => _timer?.cancel());

    await ref.watch(lastFmSettingsProvider.future);
    return _fetchWeeklyMusicDigest();
  }

  Future<void> fetchWeeklyMusicDigest({
    bool silent = false,
  }) async {
    if (!silent) {
      state = const AsyncValue.loading();
    }
    await ref.read(lastFmSettingsProvider.future);
    state = await AsyncValue.guard(_fetchWeeklyMusicDigest);
  }

  Future<WeeklyMusicDigest?> _fetchWeeklyMusicDigest() {
    return ref.read(lastFmRepositoryProvider).getWeeklyMusicDigest();
  }
}
