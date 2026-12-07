class AppRoutes {
  const AppRoutes._();

  static const home = '/';
  static const configurationRequired = '/configuracion-requerida';
  static const bootstrapping = '/iniciando';
  static const login = '/auth/login';
  static const register = '/auth/registro';
  static const emailConfirmation = '/auth/confirmar-email';
  static const pairing = '/pairing';
  static const pairingCreate = '/pairing/crear';
  static const pairingJoin = '/pairing/unirse';
  static const pairingInvite = '/pairing/invitacion';
  static const pairingError = '/pairing/error';
  static const account = '/cuenta';
  static const countdown = '/contador';
  static const music = '/musica';
  static const calendar = '/calendario';
  static const timeline = '/historia';
  static const storyMap = '/mapa-historia';
  static const whiteboard = '/pizarra';
  static const wishlist = '/wishlist';
}

class LastFmApiConstants {
  const LastFmApiConstants._();

  static const baseUrl = 'https://ws.audioscrobbler.com/2.0/';
  static const recentTracksMethod = 'user.getrecenttracks';
  static const topArtistsMethod = 'user.gettopartists';
  static const topTracksMethod = 'user.gettoptracks';
  static const topAlbumsMethod = 'user.gettopalbums';
  static const topTagsMethod = 'user.gettoptags';
  static const artistTopTagsMethod = 'artist.gettoptags';
}

class AppEnv {
  const AppEnv._();

  /// Pass using: --dart-define=LASTFM_API_KEY=your_key
  static const lastfmApiKey = String.fromEnvironment('LASTFM_API_KEY');

  /// Optional startup default. The app setting overrides this value.
  static const partnerLastfmUser =
      String.fromEnvironment('PARTNER_LASTFM_USER');

  /// Optional startup default. The app setting overrides this value.
  static const selfLastfmUser = String.fromEnvironment('SELF_LASTFM_USER');

  /// Pass using: --dart-define=GOOGLE_MAPS_API_KEY=your_key
  static const googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  /// Pass using: --dart-define=SUPABASE_URL=https://your-project.supabase.co
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Preferred current Supabase key name.
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Backwards-compatible name for projects still using the legacy anon key.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get supabaseKey {
    if (supabasePublishableKey.isNotEmpty) {
      return supabasePublishableKey;
    }
    return supabaseAnonKey;
  }

  static bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  static bool get hasGoogleMapsApiKey => googleMapsApiKey.isNotEmpty;
}
