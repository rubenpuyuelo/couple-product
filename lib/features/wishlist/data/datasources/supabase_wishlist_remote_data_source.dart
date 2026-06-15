import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../supabase/supabase_tables.dart';
import '../../domain/entities/wishlist_category.dart';
import '../../domain/entities/wishlist_item.dart';
import '../../domain/repositories/wishlist_repository.dart';
import '../models/wishlist_item_dto.dart';
import 'wishlist_remote_data_source.dart';

class SupabaseWishlistRemoteDataSource implements WishlistRemoteDataSource {
  const SupabaseWishlistRemoteDataSource({
    required SupabaseClient client,
    required String userId,
  })  : _client = client,
        _userId = userId;

  final SupabaseClient _client;
  final String _userId;

  @override
  Stream<List<WishlistItemDto>> observeItems() {
    return _client
        .from(SupabaseTables.wishlistItems)
        .stream(primaryKey: <String>['id'])
        .order('created_at')
        .map(
          (rows) =>
              rows.map(WishlistItemDto.fromSupabaseRow).toList(growable: false),
        );
  }

  @override
  Stream<WishlistCalendarSnapshotDto> observeCalendarSnapshot() {
    return _client
        .from(SupabaseTables.calendarEvents)
        .stream(primaryKey: <String>['id'])
        .order('event_date')
        .map(_calendarSnapshotFromRows);
  }

  @override
  Future<void> createItem({
    required WishlistCategory category,
    required String title,
    String? notes,
  }) async {
    await _client.from(SupabaseTables.wishlistItems).insert(
          WishlistItemDto.createPayload(
            userId: _userId,
            category: category,
            title: title,
            notes: notes,
          ),
        );
  }

  @override
  Future<void> deleteItem(String itemId) async {
    await _client.from(SupabaseTables.wishlistItems).delete().eq('id', itemId);
  }

  @override
  Future<void> scheduleItem({
    required WishlistItem item,
    required WishlistSchedule schedule,
  }) async {
    final eventDate = schedule.dateKey;
    final eventTime = schedule.timeKey;
    final location = schedule.location.trim();
    final description = schedule.description;
    final sourceKey = wishlistSourceKeyFor(item.id);
    final payload = <String, dynamic>{
      'user_id': _userId,
      'title': item.title,
      'notes': description.isEmpty ? null : description,
      'event_time': eventTime,
      'location': location.isEmpty ? null : location,
      'latitude': schedule.latitude,
      'longitude': schedule.longitude,
      'event_date': eventDate,
      'end_date': eventDate,
      'source_key': sourceKey,
    };

    Map<String, dynamic> inserted;
    try {
      final existing = await _client
          .from(SupabaseTables.calendarEvents)
          .select('id')
          .eq('source_key', sourceKey)
          .maybeSingle();

      if (existing == null) {
        inserted = await _client
            .from(SupabaseTables.calendarEvents)
            .insert(payload)
            .select('id')
            .single();
      } else {
        inserted = await _client
            .from(SupabaseTables.calendarEvents)
            .update(payload)
            .eq('id', existing['id'])
            .select('id')
            .single();
      }
    } catch (error) {
      final fallbackPayload = calendarFallbackPayload(
        payload: payload,
        error: error,
        timeLabel: eventTime,
        location: location,
        description: description,
      );
      if (fallbackPayload == null) {
        rethrow;
      }

      final plannedEventId = item.plannedEventId;
      if (plannedEventId != null && plannedEventId.isNotEmpty) {
        inserted = await _client
            .from(SupabaseTables.calendarEvents)
            .update(fallbackPayload)
            .eq('id', plannedEventId)
            .select('id')
            .single();
      } else {
        inserted = await _client
            .from(SupabaseTables.calendarEvents)
            .insert(fallbackPayload)
            .select('id')
            .single();
      }
    }

    await _client.from(SupabaseTables.wishlistItems).update(
      <String, dynamic>{
        'planned_event_id': inserted['id'],
        'planned_for': eventDate,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    ).eq('id', item.id);
  }
}

WishlistCalendarSnapshotDto calendarSnapshotFromSupabaseRowsForTest(
  List<Map<String, dynamic>> rows,
) {
  return _calendarSnapshotFromRows(rows);
}

Map<String, dynamic>? calendarFallbackPayload({
  required Map<String, dynamic> payload,
  required Object error,
  required String timeLabel,
  required String location,
  required String description,
}) {
  final errorText = error.toString().toLowerCase();
  final missingSourceKeyColumn = errorText.contains('source_key');
  final missingEndDateColumn = errorText.contains('end_date');
  final missingEventTimeColumn = errorText.contains('event_time');
  final missingLocationColumn = errorText.contains('location');
  final missingLatitudeColumn = errorText.contains('latitude');
  final missingLongitudeColumn = errorText.contains('longitude');
  if (!missingSourceKeyColumn &&
      !missingEndDateColumn &&
      !missingEventTimeColumn &&
      !missingLocationColumn &&
      !missingLatitudeColumn &&
      !missingLongitudeColumn) {
    return null;
  }

  final fallbackPayload = Map<String, dynamic>.from(payload);
  if (missingSourceKeyColumn) {
    fallbackPayload.remove('source_key');
  }
  if (missingEndDateColumn) {
    fallbackPayload.remove('end_date');
  }
  if (missingEventTimeColumn || missingLocationColumn) {
    fallbackPayload
      ..remove('event_time')
      ..remove('location');
    fallbackPayload['notes'] = legacyEventNotes(
      timeLabel: timeLabel,
      location: location,
      description: description,
    );
  }
  if (missingLatitudeColumn || missingLongitudeColumn) {
    fallbackPayload
      ..remove('latitude')
      ..remove('longitude');
  }
  return fallbackPayload;
}

String legacyEventNotes({
  required String timeLabel,
  required String location,
  required String description,
}) {
  final lines = <String>[
    'Hora: $timeLabel',
    'Lugar: ${location.trim()}',
  ];
  final trimmedDescription = description.trim();
  if (trimmedDescription.isNotEmpty) {
    lines.add('Notas: $trimmedDescription');
  }
  return lines.join('\n');
}

WishlistCalendarSnapshotDto _calendarSnapshotFromRows(
  List<Map<String, dynamic>> rows,
) {
  final eventIds = rows
      .map((row) => (row['id'] as String?)?.trim())
      .whereType<String>()
      .where((id) => id.isNotEmpty)
      .toSet();
  final sourceKeys = rows
      .map((row) => (row['source_key'] as String?)?.trim())
      .whereType<String>()
      .where((sourceKey) => sourceKey.isNotEmpty)
      .toSet();

  return WishlistCalendarSnapshotDto(
    eventIds: eventIds,
    sourceKeys: sourceKeys,
    savedLocations: _savedLocationsFromCalendarRows(rows),
  );
}

List<WishlistSavedLocation> _savedLocationsFromCalendarRows(
  List<Map<String, dynamic>> rows,
) {
  final byKey = <String, WishlistSavedLocation>{};
  for (final row in rows) {
    final latitude = _doubleOrNull(row['latitude']);
    final longitude = _doubleOrNull(row['longitude']);
    if (latitude == null || longitude == null) {
      continue;
    }

    final location = trimmedOrNull(row['location'] as String?);
    final title = trimmedOrNull(row['title'] as String?) ?? 'Plan';
    final label = location ?? title;
    final normalizedLabel = label.toLowerCase();
    final coordinateKey =
        '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}';
    final key = normalizedLabel.isEmpty ? coordinateKey : normalizedLabel;
    byKey.putIfAbsent(
      key,
      () => WishlistSavedLocation(
        label: label,
        detail: title == label ? null : title,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  final locations = byKey.values.toList()
    ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return locations;
}

double? _doubleOrNull(Object? value) {
  if (value is double) {
    return value;
  }
  if (value is int) {
    return value.toDouble();
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}
