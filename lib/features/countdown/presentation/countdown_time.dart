DateTime? countdownDateTimeFromSupabase(Object? value) {
  if (value is DateTime) {
    return value.toLocal();
  }

  if (value is String) {
    return DateTime.tryParse(value)?.toLocal();
  }

  return null;
}

Duration countdownRemaining(DateTime? target, DateTime now) {
  if (target == null) {
    return Duration.zero;
  }

  final remaining = target.difference(now);
  return remaining.isNegative ? Duration.zero : remaining;
}

Map<String, dynamic>? countdownRowWithTarget(
  List<Map<String, dynamic>>? rows,
) {
  if (rows == null) {
    return null;
  }

  for (final row in rows) {
    if (countdownDateTimeFromSupabase(row['target_at']) != null) {
      return row;
    }
  }

  return null;
}

Map<String, dynamic>? visibleCountdownRow({
  required List<Map<String, dynamic>>? streamRows,
  required Map<String, dynamic>? cachedRow,
}) {
  if (streamRows == null) {
    return cachedRow;
  }

  return countdownRowWithTarget(streamRows);
}
