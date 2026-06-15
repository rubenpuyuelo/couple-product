import 'package:flutter/material.dart';

import '../../../shared/presentation/widgets/plan_location_picker.dart';

class WishlistScheduleFormResult {
  const WishlistScheduleFormResult({
    required this.date,
    required this.eventTime,
    required this.location,
    required this.notes,
    required this.mapSelection,
  });

  final DateTime date;
  final TimeOfDay eventTime;
  final String location;
  final String notes;
  final PlanMapSelection? mapSelection;
}
