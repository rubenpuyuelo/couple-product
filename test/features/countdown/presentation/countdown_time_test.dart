import 'package:couple_product/features/countdown/presentation/countdown_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('countdownDateTimeFromSupabase', () {
    test('returns null for null and invalid values', () {
      expect(countdownDateTimeFromSupabase(null), isNull);
      expect(countdownDateTimeFromSupabase(''), isNull);
      expect(countdownDateTimeFromSupabase('not-a-date'), isNull);
      expect(countdownDateTimeFromSupabase(42), isNull);
    });

    test('keeps DateTime values in local time', () {
      final value = DateTime.utc(2026, 7, 1, 20);

      expect(countdownDateTimeFromSupabase(value), value.toLocal());
    });

    test('parses UTC strings as local instants', () {
      final parsed = countdownDateTimeFromSupabase('2026-07-01T20:00:00Z');

      expect(parsed, DateTime.utc(2026, 7, 1, 20).toLocal());
    });

    test('parses explicit positive and negative offsets as instants', () {
      expect(
        countdownDateTimeFromSupabase('2026-07-01T22:00:00+02:00'),
        DateTime.utc(2026, 7, 1, 20).toLocal(),
      );
      expect(
        countdownDateTimeFromSupabase('2026-07-01T15:00:00-05:00'),
        DateTime.utc(2026, 7, 1, 20).toLocal(),
      );
    });

    test('parses local strings as local date times', () {
      final parsed = countdownDateTimeFromSupabase('2026-07-01T20:15:00');

      expect(parsed, DateTime(2026, 7, 1, 20, 15));
    });

    test('parses midnight dates without shifting through string slicing', () {
      final parsed = countdownDateTimeFromSupabase('2026-10-25T00:00:00Z');

      expect(parsed, DateTime.utc(2026, 10, 25).toLocal());
    });

    test('handles DST boundary instants without timezone-dependent math', () {
      final before = countdownDateTimeFromSupabase('2026-03-29T00:30:00Z');
      final after = countdownDateTimeFromSupabase('2026-03-29T01:30:00Z');

      expect(after!.difference(before!), const Duration(hours: 1));
    });
  });

  group('countdownRemaining', () {
    test('returns zero when there is no target', () {
      final now = DateTime(2026, 7, 1, 20);

      expect(countdownRemaining(null, now), Duration.zero);
    });

    test('returns positive difference for a future target', () {
      final now = DateTime(2026, 7, 1, 20);
      final target = DateTime(2026, 7, 2, 22, 30);

      expect(
        countdownRemaining(target, now),
        const Duration(days: 1, hours: 2, minutes: 30),
      );
    });

    test('clamps past targets to zero', () {
      final now = DateTime(2026, 7, 1, 20);
      final target = DateTime(2026, 7, 1, 19, 59, 59);

      expect(countdownRemaining(target, now), Duration.zero);
    });

    test('keeps exactly zero as zero', () {
      final now = DateTime(2026, 7, 1, 20);

      expect(countdownRemaining(now, now), Duration.zero);
    });
  });

  group('countdown row selection', () {
    test('selects the first row with a valid target', () {
      final firstValid = <String, dynamic>{
        'id': 'main',
        'target_at': '2026-07-01T20:00:00Z',
      };
      final rows = <Map<String, dynamic>>[
        <String, dynamic>{'id': 'empty', 'target_at': null},
        firstValid,
        <String, dynamic>{'id': 'trip', 'target_at': '2026-08-01T20:00:00Z'},
      ];

      expect(countdownRowWithTarget(rows), same(firstValid));
    });

    test('uses cached row only while stream rows are unavailable', () {
      final cached = <String, dynamic>{
        'id': 'main',
        'target_at': '2026-07-01T20:00:00Z',
      };

      expect(
        visibleCountdownRow(streamRows: null, cachedRow: cached),
        same(cached),
      );
    });

    test('clears cached row when the stream emits no accessible target', () {
      final cached = <String, dynamic>{
        'id': 'main',
        'target_at': '2026-07-01T20:00:00Z',
      };

      expect(
        visibleCountdownRow(
          streamRows: const <Map<String, dynamic>>[],
          cachedRow: cached,
        ),
        isNull,
      );
    });
  });
}
