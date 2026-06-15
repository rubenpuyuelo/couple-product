class SupabaseTables {
  const SupabaseTables._();

  static const sharedCountdowns = 'shared_countdowns';
  static const sharedWhiteboards = 'shared_whiteboards';
  static const sharedWhiteboardLayers = 'shared_whiteboard_layers';
  static const sharedWhiteboardArchives = 'shared_whiteboard_archives';
  static const sharedWhiteboardStickers = 'shared_whiteboard_stickers';
  static const calendarEvents = 'calendar_events';
  static const calendarInteractions = 'calendar_interactions';
  static const calendarEventPhotos = 'calendar_event_photos';
  static const calendarDayMemories = 'calendar_day_memories';
  static const pushDeviceTokens = 'push_device_tokens';
  static const wishlistItems = 'wishlist_items';
  static const profiles = 'profiles';
  static const couples = 'couples';
  static const coupleMembers = 'couple_members';
  static const coupleInvites = 'couple_invites';

  static const calendarDayPhotosBucket = 'calendar-day-photos';
  static const calendarEventPhotosBucket = 'calendar-event-photos';
  static const whiteboardStickersBucket = 'whiteboard-stickers';
  static const calendarCountdownSourceKey = 'countdown_main';

  static String countdownSourceKeyFor(String countdownId) {
    final normalized = countdownId.trim().isEmpty ? 'main' : countdownId.trim();
    return 'countdown_$normalized';
  }
}
