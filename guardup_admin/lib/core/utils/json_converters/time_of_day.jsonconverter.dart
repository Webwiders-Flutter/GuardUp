import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

/// Converts PostgreSQL `TIME` strings (`'HH:mm:ss'`, `'HH:mm'`) to and from
/// Flutter [TimeOfDay].
class TimeOfDayConverter implements JsonConverter<TimeOfDay, String> {
  const TimeOfDayConverter();

  @override
  TimeOfDay fromJson(String json) {
    final parts = json.trim().split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      throw FormatException('Cannot parse "$json" into TimeOfDay.');
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  String toJson(TimeOfDay object) {
    final hh = object.hour.toString().padLeft(2, '0');
    final mm = object.minute.toString().padLeft(2, '0');
    return '$hh:$mm:00';
  }
}
