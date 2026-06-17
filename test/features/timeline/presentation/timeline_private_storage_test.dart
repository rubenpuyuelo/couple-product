import 'dart:io';

import 'package:couple_product/features/timeline/presentation/timeline_entries_mapper.dart';
import 'package:couple_product/supabase/supabase_tables.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('buildTimelineEntries', () {
    test('maps private event photos to bucket/path references', () {
      final entries = buildTimelineEntries(
        memoryRows: const <Map<String, dynamic>>[],
        eventRows: <Map<String, dynamic>>[
          _eventRow(id: 'event-1'),
        ],
        eventPhotoRows: <Map<String, dynamic>>[
          _eventPhotoRow(
            eventId: 'event-1',
            photoPath: 'couple/events/event-1/photo-a.jpg',
          ),
        ],
      );

      expect(entries, hasLength(1));
      expect(entries.single.kind, TimelineKind.event);
      expect(entries.single.imageReferences, hasLength(1));
      expect(
        entries.single.imageReferences.single.bucketId,
        SupabaseTables.calendarEventPhotosBucket,
      );
      expect(
        entries.single.imageReferences.single.objectPath,
        'couple/events/event-1/photo-a.jpg',
      );
      expect(entries.single.externalImageUrls, isEmpty);
    });

    test('maps private day memories to bucket/path references', () {
      final entries = buildTimelineEntries(
        memoryRows: <Map<String, dynamic>>[
          _memoryRow(
            photoPath: 'couple/days/memory-1/photo-a.jpg',
            note: 'Un dia bonito',
          ),
        ],
        eventRows: const <Map<String, dynamic>>[],
        eventPhotoRows: const <Map<String, dynamic>>[],
      );

      expect(entries, hasLength(1));
      expect(entries.single.kind, TimelineKind.photo);
      expect(entries.single.title, 'Un dia bonito');
      expect(entries.single.imageReferences.single.bucketId,
          SupabaseTables.calendarDayPhotosBucket);
      expect(entries.single.imageReferences.single.objectPath,
          'couple/days/memory-1/photo-a.jpg');
    });

    test('keeps events without photos image-free', () {
      final entries = buildTimelineEntries(
        memoryRows: const <Map<String, dynamic>>[],
        eventRows: <Map<String, dynamic>>[
          _eventRow(id: 'event-1'),
        ],
        eventPhotoRows: const <Map<String, dynamic>>[],
      );

      expect(entries, hasLength(1));
      expect(entries.single.imageReferences, isEmpty);
      expect(entries.single.externalImageUrls, isEmpty);
    });

    test('keeps external music covers as external URLs', () {
      final entries = buildTimelineEntries(
        memoryRows: <Map<String, dynamic>>[
          _memoryRow(
            songTitle: 'Cancion',
            songArtist: 'Artista',
            songCoverUrl: 'https://cdn.example.test/cover.jpg',
          ),
        ],
        eventRows: const <Map<String, dynamic>>[],
        eventPhotoRows: const <Map<String, dynamic>>[],
      );

      expect(entries, hasLength(1));
      expect(entries.single.kind, TimelineKind.song);
      expect(entries.single.externalImageUrls,
          <String>['https://cdn.example.test/cover.jpg']);
      expect(entries.single.imageReferences, isEmpty);
    });

    test('does not interpret external URLs as private Storage paths', () {
      final reference = timelineImageReferenceFromRow(
        bucketId: SupabaseTables.calendarDayPhotosBucket,
        objectPath: 'https://cdn.example.test/photo.jpg',
        expectedBucketId: SupabaseTables.calendarDayPhotosBucket,
      );

      expect(reference, isNull);
    });

    test('requires bucket and path before creating a private reference', () {
      expect(
        timelineImageReferenceFromRow(
          bucketId: null,
          objectPath: 'couple/days/memory-1/photo-a.jpg',
          expectedBucketId: SupabaseTables.calendarDayPhotosBucket,
        ),
        isNull,
      );
      expect(
        timelineImageReferenceFromRow(
          bucketId: SupabaseTables.calendarDayPhotosBucket,
          objectPath: null,
          expectedBucketId: SupabaseTables.calendarDayPhotosBucket,
        ),
        isNull,
      );
    });

    test('rejects unexpected legacy bucket values', () {
      final reference = timelineImageReferenceFromRow(
        bucketId: SupabaseTables.calendarEventPhotosBucket,
        objectPath: 'couple/days/memory-1/photo-a.jpg',
        expectedBucketId: SupabaseTables.calendarDayPhotosBucket,
      );

      expect(reference, isNull);
    });

    test('reference changes produce different entries', () {
      final first = buildTimelineEntries(
        memoryRows: const <Map<String, dynamic>>[],
        eventRows: <Map<String, dynamic>>[
          _eventRow(id: 'event-1'),
        ],
        eventPhotoRows: <Map<String, dynamic>>[
          _eventPhotoRow(
            eventId: 'event-1',
            photoPath: 'couple/events/event-1/photo-a.jpg',
          ),
        ],
      ).single;
      final second = buildTimelineEntries(
        memoryRows: const <Map<String, dynamic>>[],
        eventRows: <Map<String, dynamic>>[
          _eventRow(id: 'event-1'),
        ],
        eventPhotoRows: <Map<String, dynamic>>[
          _eventPhotoRow(
            eventId: 'event-1',
            photoPath: 'couple/events/event-1/photo-b.jpg',
          ),
        ],
      ).single;

      expect(first.imageReferences.single.objectPath,
          isNot(second.imageReferences.single.objectPath));
    });

    test('keeps multiple event photos separated and ordered', () {
      final entries = buildTimelineEntries(
        memoryRows: const <Map<String, dynamic>>[],
        eventRows: <Map<String, dynamic>>[
          _eventRow(id: 'event-1'),
        ],
        eventPhotoRows: <Map<String, dynamic>>[
          _eventPhotoRow(
            eventId: 'event-1',
            photoPath: 'couple/events/event-1/photo-a.jpg',
          ),
          _eventPhotoRow(
            eventId: 'event-1',
            photoPath: 'couple/events/event-1/photo-b.jpg',
          ),
        ],
      );

      expect(entries, hasLength(1));
      expect(
        entries.single.imageReferences.map((reference) => reference.objectPath),
        <String>[
          'couple/events/event-1/photo-a.jpg',
          'couple/events/event-1/photo-b.jpg',
        ],
      );
    });
  });

  test('Timeline production code does not create public Storage URLs', () {
    final timelineFiles = Directory('lib/features/timeline')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    final source = timelineFiles.map((file) => file.readAsStringSync()).join();

    expect(source, isNot(contains('getPublicUrl')));
    expect(source, isNot(contains('createSignedUrl')));
    expect(source, contains('CalendarPrivateImage'));
  });
}

Map<String, dynamic> _eventRow({required String id}) {
  return <String, dynamic>{
    'id': id,
    'event_date': '2026-07-01',
    'updated_at': '2026-07-01T10:00:00Z',
    'title': 'Plan',
  };
}

Map<String, dynamic> _eventPhotoRow({
  required String eventId,
  required String photoPath,
}) {
  return <String, dynamic>{
    'event_id': eventId,
    'photo_bucket_id': SupabaseTables.calendarEventPhotosBucket,
    'photo_path': photoPath,
    'photo_date': '2026-07-01',
    'updated_at': '2026-07-01T10:00:00Z',
  };
}

Map<String, dynamic> _memoryRow({
  String? photoPath,
  String? note,
  String? songTitle,
  String? songArtist,
  String? songCoverUrl,
}) {
  return <String, dynamic>{
    'memory_date': '2026-07-01',
    'updated_at': '2026-07-01T10:00:00Z',
    'photo_bucket_id':
        photoPath == null ? null : SupabaseTables.calendarDayPhotosBucket,
    'photo_path': photoPath,
    'memory_note': note,
    'song_title': songTitle,
    'song_artist': songArtist,
    'song_cover_url': songCoverUrl,
  };
}
