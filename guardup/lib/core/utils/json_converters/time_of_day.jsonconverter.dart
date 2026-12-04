import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/availability.extension.dart';

/// Converts PostgreSQL `TIME` strings (`'HH:mm:ss'`, `'HH:mm'`, `'hh:mm a'`)
/// to and from Flutter [TimeOfDay].
class TimeOfDayConverter implements JsonConverter<TimeOfDay, String> {
  const TimeOfDayConverter();

  @override
  TimeOfDay fromJson(String json) {
    final totalMinutes = BodyguardAvailabilityHelper.parseTimeToMinutes(json);
    if (totalMinutes == null) {
      throw FormatException('Cannot parse "$json" into TimeOfDay.');
    }
    return TimeOfDay(hour: totalMinutes ~/ 60, minute: totalMinutes % 60);
  }

  @override
  String toJson(TimeOfDay object) {
    final hh = object.hour.toString().padLeft(2, '0');
    final mm = object.minute.toString().padLeft(2, '0');
    return '$hh:$mm:00';
  }
}
