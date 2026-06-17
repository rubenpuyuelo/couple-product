import 'dart:math';

import '../../../supabase/supabase_tables.dart';

class CalendarStorageReference {
  const CalendarStorageReference({
    required this.bucketId,
    required this.objectPath,
  });

  final String bucketId;
  final String objectPath;
}

class CalendarStoragePaths {
  CalendarStoragePaths({
    Random? random,
    DateTime Function()? now,
  })  : _random = random ?? Random.secure(),
        _now = now ?? DateTime.now;

  final Random _random;
  final DateTime Function() _now;

  CalendarStorageReference dayPhoto({
    required String coupleId,
    required String memoryId,
    required String extension,
  }) {
    return CalendarStorageReference(
      bucketId: SupabaseTables.calendarDayPhotosBucket,
      objectPath:
          '${_cleanUuid(coupleId)}/days/${_cleanUuid(memoryId)}/${_fileName(extension)}',
    );
  }

  CalendarStorageReference eventPhoto({
    required String coupleId,
    required String eventId,
    String extension = 'jpg',
  }) {
    return CalendarStorageReference(
      bucketId: SupabaseTables.calendarEventPhotosBucket,
      objectPath:
          '${_cleanUuid(coupleId)}/events/${_cleanUuid(eventId)}/${_fileName(extension)}',
    );
  }

  String _fileName(String extension) {
    final normalizedExtension = normalizeExtension(extension);
    final micros = _now().toUtc().microsecondsSinceEpoch;
    final suffix = List<String>.generate(
      4,
      (_) => _random.nextInt(0x100000000).toRadixString(16).padLeft(8, '0'),
    ).join();
    return '${micros}_$suffix.$normalizedExtension';
  }

  static String normalizeExtension(String rawExtension) {
    final extension = rawExtension.trim().toLowerCase().replaceAll('.', '');
    if (extension == 'jpeg') {
      return 'jpg';
    }
    if (extension == 'png' || extension == 'webp' || extension == 'jpg') {
      return extension;
    }
    return 'jpg';
  }

  static bool isCalendarBucket(String bucketId) {
    return bucketId == SupabaseTables.calendarDayPhotosBucket ||
        bucketId == SupabaseTables.calendarEventPhotosBucket;
  }

  String _cleanUuid(String value) {
    final normalized = value.trim().toLowerCase();
    final uuidPattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    );
    if (!uuidPattern.hasMatch(normalized)) {
      throw ArgumentError.value(value, 'value', 'Expected a UUID.');
    }
    return normalized;
  }
}
