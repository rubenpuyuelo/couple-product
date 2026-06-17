import '../../../supabase/supabase_tables.dart';
import '../../calendar/data/calendar_storage_paths.dart';

List<TimelineEntry> buildTimelineEntries({
  required List<Map<String, dynamic>> memoryRows,
  required List<Map<String, dynamic>> eventRows,
  required List<Map<String, dynamic>> eventPhotoRows,
}) {
  final entries = <TimelineEntry>[];

  for (final row in memoryRows) {
    final date = _parseDate(row['memory_date']);
    if (date == null) {
      continue;
    }

    final updatedAt = _parseUpdatedAt(row['updated_at']);
    final photoReference = timelineImageReferenceFromRow(
      bucketId: row['photo_bucket_id'] as String?,
      objectPath: row['photo_path'] as String?,
      expectedBucketId: SupabaseTables.calendarDayPhotosBucket,
    );
    final note = _trimmedOrNull(row['memory_note'] as String?);
    final songTitle = _trimmedOrNull(row['song_title'] as String?);
    final songArtist = _trimmedOrNull(row['song_artist'] as String?);
    final songCoverUrl = _trimmedOrNull(row['song_cover_url'] as String?);

    if (photoReference != null) {
      entries.add(
        TimelineEntry(
          date: date,
          updatedAt: updatedAt,
          kind: TimelineKind.photo,
          title: note ?? '',
          linkedSongTitle: songTitle == null
              ? null
              : songArtist == null
                  ? songTitle
                  : '$songTitle - $songArtist',
          linkedSongCoverUrl: songCoverUrl,
          imageReferences: <TimelineImageReference>[photoReference],
        ),
      );
    }

    if (songTitle != null && photoReference == null) {
      entries.add(
        TimelineEntry(
          date: date,
          updatedAt: updatedAt,
          kind: TimelineKind.song,
          title: songArtist == null ? songTitle : '$songTitle - $songArtist',
          externalImageUrls:
              songCoverUrl == null ? const <String>[] : <String>[songCoverUrl],
        ),
      );
    }

    if (note != null && photoReference == null) {
      entries.add(
        TimelineEntry(
          date: date,
          updatedAt: updatedAt,
          kind: TimelineKind.note,
          title: note,
        ),
      );
    }
  }

  for (final row in eventRows) {
    final date = _parseDate(row['event_date']);
    if (date == null) {
      continue;
    }

    final endDate = _parseDate(row['end_date']);
    final effectiveEndDate =
        endDate == null || endDate.isBefore(date) ? date : endDate;
    final title = _trimmedOrNull(row['title'] as String?) ?? 'Fecha compartida';
    final notes = _trimmedOrNull(row['notes'] as String?);
    final location = _trimmedOrNull(row['location'] as String?);
    final sourceKey = _trimmedOrNull(row['source_key'] as String?);
    final isCountdown = sourceKey != null && sourceKey.startsWith('countdown_');
    final bodyParts = <String>[
      if (location != null) location,
      if (notes != null && !notes.startsWith('Sincronizado')) notes,
    ];

    entries.add(
      TimelineEntry(
        date: date,
        endDate: effectiveEndDate,
        updatedAt: _parseUpdatedAt(row['updated_at']),
        kind: isCountdown ? TimelineKind.countdown : TimelineKind.event,
        title: title,
        eventId: row['id'] as String?,
        body: bodyParts.isEmpty ? null : bodyParts.join(' - '),
      ),
    );
  }

  for (final row in eventPhotoRows) {
    final photoReference = timelineImageReferenceFromRow(
      bucketId: row['photo_bucket_id'] as String?,
      objectPath: row['photo_path'] as String?,
      expectedBucketId: SupabaseTables.calendarEventPhotosBucket,
    );
    if (photoReference == null) {
      continue;
    }

    final fallbackDate = _parseDate(row['photo_date']) ??
        _parseDate(row['created_at']) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    entries.add(
      TimelineEntry(
        date: fallbackDate,
        updatedAt: _parseUpdatedAt(row['updated_at']),
        kind: TimelineKind.photo,
        title: 'Foto de evento',
        eventId: row['event_id'] as String?,
        imageReferences: <TimelineImageReference>[photoReference],
      ),
    );
  }

  final groupedEntries = groupTimelinePhotosWithEvents(entries);

  groupedEntries.sort((a, b) {
    final dateCompare = a.date.compareTo(b.date);
    if (dateCompare != 0) {
      return dateCompare;
    }
    final kindCompare = a.kind.sortOrder.compareTo(b.kind.sortOrder);
    if (kindCompare != 0) {
      return kindCompare;
    }
    return a.updatedAt.compareTo(b.updatedAt);
  });

  return groupedEntries;
}

TimelineImageReference? timelineImageReferenceFromRow({
  required String? bucketId,
  required String? objectPath,
  required String expectedBucketId,
}) {
  final trimmedBucketId = _trimmedOrNull(bucketId);
  final trimmedObjectPath = _trimmedOrNull(objectPath);
  if (trimmedBucketId == null ||
      trimmedBucketId != expectedBucketId ||
      trimmedObjectPath == null) {
    return null;
  }
  final validBucketId = trimmedBucketId;
  if (!CalendarStoragePaths.isCalendarBucket(validBucketId) ||
      _looksLikeUrl(trimmedObjectPath)) {
    return null;
  }
  return TimelineImageReference(
    bucketId: validBucketId,
    objectPath: trimmedObjectPath,
  );
}

List<TimelineEntry> groupTimelinePhotosWithEvents(List<TimelineEntry> entries) {
  final eventEntries =
      entries.where((entry) => entry.isEventGroup).toList(growable: false);
  if (eventEntries.isEmpty) {
    return entries;
  }

  final photosByEvent = <TimelineEntry, List<TimelineImageReference>>{};
  final absorbedPhotos = <TimelineEntry>{};

  for (final entry in entries) {
    if (entry.kind != TimelineKind.photo || entry.imageReferences.isEmpty) {
      continue;
    }

    final eventEntry = _eventEntryForPhoto(entry, eventEntries);
    if (eventEntry == null) {
      continue;
    }

    (photosByEvent[eventEntry] ??= <TimelineImageReference>[])
        .addAll(entry.imageReferences);
    absorbedPhotos.add(entry);
  }

  final groupedEntries = <TimelineEntry>[];
  for (final entry in entries) {
    if (absorbedPhotos.contains(entry)) {
      continue;
    }

    final eventPhotos = photosByEvent[entry];
    if (eventPhotos == null || eventPhotos.isEmpty) {
      groupedEntries.add(entry);
      continue;
    }

    groupedEntries.add(
      entry.copyWith(
        imageReferences: <TimelineImageReference>[
          ...entry.imageReferences,
          ...eventPhotos,
        ],
      ),
    );
  }

  return groupedEntries;
}

class TimelineEntry {
  const TimelineEntry({
    required this.date,
    required this.updatedAt,
    required this.kind,
    required this.title,
    this.endDate,
    this.eventId,
    this.body,
    this.imageReferences = const <TimelineImageReference>[],
    this.externalImageUrls = const <String>[],
    this.linkedSongTitle,
    this.linkedSongCoverUrl,
  });

  final DateTime date;
  final DateTime? endDate;
  final DateTime updatedAt;
  final TimelineKind kind;
  final String title;
  final String? eventId;
  final String? body;
  final List<TimelineImageReference> imageReferences;
  final List<String> externalImageUrls;
  final String? linkedSongTitle;
  final String? linkedSongCoverUrl;

  DateTime get effectiveEndDate {
    final parsedEndDate = endDate;
    if (parsedEndDate == null || parsedEndDate.isBefore(date)) {
      return date;
    }
    return parsedEndDate;
  }

  bool get isEventGroup =>
      kind == TimelineKind.event || kind == TimelineKind.countdown;

  int get allImageCount => imageReferences.length + externalImageUrls.length;

  TimelineEntry copyWith({
    DateTime? updatedAt,
    List<TimelineImageReference>? imageReferences,
  }) {
    return TimelineEntry(
      date: date,
      endDate: endDate,
      updatedAt: updatedAt ?? this.updatedAt,
      kind: kind,
      title: title,
      eventId: eventId,
      body: body,
      imageReferences: imageReferences ?? this.imageReferences,
      externalImageUrls: externalImageUrls,
      linkedSongTitle: linkedSongTitle,
      linkedSongCoverUrl: linkedSongCoverUrl,
    );
  }
}

class TimelineImageReference {
  const TimelineImageReference({
    required this.bucketId,
    required this.objectPath,
  });

  final String bucketId;
  final String objectPath;
}

enum TimelineKind {
  photo,
  song,
  event,
  countdown,
  note;

  int get sortOrder {
    return switch (this) {
      TimelineKind.photo => 0,
      TimelineKind.song => 1,
      TimelineKind.countdown => 2,
      TimelineKind.event => 3,
      TimelineKind.note => 4,
    };
  }
}

TimelineEntry? _eventEntryForPhoto(
  TimelineEntry photo,
  List<TimelineEntry> eventEntries,
) {
  final eventId = photo.eventId;
  if (eventId != null && eventId.isNotEmpty) {
    for (final eventEntry in eventEntries) {
      if (eventEntry.eventId == eventId) {
        return eventEntry;
      }
    }
  }

  for (final eventEntry in eventEntries) {
    if (!photo.date.isBefore(eventEntry.date) &&
        !photo.date.isAfter(eventEntry.effectiveEndDate)) {
      return eventEntry;
    }
  }

  return null;
}

DateTime? _parseDate(Object? value) {
  if (value is DateTime) {
    return DateTime(value.year, value.month, value.day);
  }
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return DateTime(parsed.year, parsed.month, parsed.day);
    }
  }
  return null;
}

DateTime _parseUpdatedAt(Object? value) {
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

String? _trimmedOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

bool _looksLikeUrl(String value) {
  final lower = value.trimLeft().toLowerCase();
  return lower.startsWith('http://') || lower.startsWith('https://');
}
