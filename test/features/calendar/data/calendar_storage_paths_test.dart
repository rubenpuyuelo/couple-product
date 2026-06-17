import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:couple_product/features/calendar/data/calendar_storage_paths.dart';
import 'package:couple_product/supabase/supabase_tables.dart';

void main() {
  group('CalendarStoragePaths', () {
    const coupleId = '10000000-0000-0000-0000-000000000001';
    const eventId = '20000000-0000-0000-0000-000000000002';
    const memoryId = '30000000-0000-0000-0000-000000000003';

    CalendarStoragePaths paths() {
      var tick = 0;
      return CalendarStoragePaths(
        random: Random(7),
        now: () => DateTime.utc(2026, 7, 1, 12, 0, tick++),
      );
    }

    test('builds event paths tied to couple and event ids', () {
      final reference = paths().eventPhoto(
        coupleId: coupleId,
        eventId: eventId,
      );

      expect(reference.bucketId, SupabaseTables.calendarEventPhotosBucket);
      expect(reference.objectPath, startsWith('$coupleId/events/$eventId/'));
      expect(reference.objectPath, endsWith('.jpg'));
      expect(reference.objectPath.split('/'), hasLength(4));
    });

    test('builds day paths tied to couple and memory ids', () {
      final reference = paths().dayPhoto(
        coupleId: coupleId,
        memoryId: memoryId,
        extension: '.JPEG',
      );

      expect(reference.bucketId, SupabaseTables.calendarDayPhotosBucket);
      expect(reference.objectPath, startsWith('$coupleId/days/$memoryId/'));
      expect(reference.objectPath, endsWith('.jpg'));
      expect(reference.objectPath.split('/'), hasLength(4));
    });

    test('generates distinct object names for repeated paths', () {
      final builder = paths();
      final first = builder.eventPhoto(coupleId: coupleId, eventId: eventId);
      final second = builder.eventPhoto(coupleId: coupleId, eventId: eventId);

      expect(first.objectPath, isNot(second.objectPath));
    });

    test('normalizes supported and unsupported extensions', () {
      expect(CalendarStoragePaths.normalizeExtension('JPEG'), 'jpg');
      expect(CalendarStoragePaths.normalizeExtension('.png'), 'png');
      expect(CalendarStoragePaths.normalizeExtension('webp'), 'webp');
      expect(CalendarStoragePaths.normalizeExtension('gif'), 'jpg');
      expect(CalendarStoragePaths.normalizeExtension(''), 'jpg');
      expect(CalendarStoragePaths.normalizeExtension('tar.gz'), 'jpg');
      expect(CalendarStoragePaths.normalizeExtension('../png'), 'jpg');
      expect(CalendarStoragePaths.normalizeExtension(r'jpg\evil'), 'jpg');
    });

    test('rejects invalid ids before building paths', () {
      expect(
        () => paths().eventPhoto(coupleId: 'not-a-uuid', eventId: eventId),
        throwsArgumentError,
      );
      expect(
        () => paths().dayPhoto(
          coupleId: coupleId,
          memoryId: 'not-a-uuid',
          extension: 'jpg',
        ),
        throwsArgumentError,
      );
    });

    test('recognizes only Calendar buckets', () {
      expect(
        CalendarStoragePaths.isCalendarBucket(
          SupabaseTables.calendarDayPhotosBucket,
        ),
        isTrue,
      );
      expect(CalendarStoragePaths.isCalendarBucket('whiteboard-stickers'),
          isFalse);
    });

    test('does not place raw extension text in object names', () {
      final reference = paths().dayPhoto(
        coupleId: coupleId,
        memoryId: memoryId,
        extension: '../png',
      );

      final fileName = reference.objectPath.split('/').last;
      expect(fileName, endsWith('.jpg'));
      expect(fileName, isNot(contains('..')));
      expect(fileName, isNot(contains('/')));
      expect(fileName, isNot(contains(r'\')));
    });

    test('keeps double extensions out of the final file name', () {
      final reference = paths().eventPhoto(
        coupleId: coupleId,
        eventId: eventId,
        extension: 'photo.jpg.png',
      );

      final fileName = reference.objectPath.split('/').last;
      expect(fileName, endsWith('.jpg'));
      expect(fileName, isNot(contains('photo')));
      expect(fileName, isNot(contains('.png')));
    });
  });
}
