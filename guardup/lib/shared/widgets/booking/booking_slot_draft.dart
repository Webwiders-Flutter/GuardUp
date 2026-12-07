import 'package:flutter/material.dart';

import '/features/booking/data/models/booking_slot_window.model.dart';

/// Lightweight UI-only draft representing a single scheduled time slot.
class BookingSlotDraft {
  final DateTime date;
  final TimeOfDay startTime;
  final int durationHours;

  const BookingSlotDraft({
    required this.date,
    required this.startTime,
    required this.durationHours,
  });

  int get _totalEndMinutes =>
      startTime.hour * 60 + startTime.minute + durationHours * 60;

  TimeOfDay get endTime {
    final totalMinutes = _totalEndMinutes;
    if (totalMinutes >= 24 * 60) {
      return const TimeOfDay(hour: 23, minute: 59);
    }
    return TimeOfDay(hour: totalMinutes ~/ 60, minute: totalMinutes % 60);
  }

  String get startTimeSql => _formatSqlTime(startTime);

  String get endTimeSql =>
      _totalEndMinutes >= 24 * 60 ? '23:59:59' : _formatSqlTime(endTime);

  BookingSlotWindow toWindow() => BookingSlotWindow(
    date: date,
    startTime: startTimeSql,
    endTime: endTimeSql,
  );

  static String _formatSqlTime(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm:00';
  }

  double cost(double hourlyRate) => hourlyRate * durationHours;

  bool isSameDay(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;

  int get _startMinutes => startTime.hour * 60 + startTime.minute;

  /// Returns [slots] with back-to-back slots on the same day merged into one
  /// (e.g. 1 PM–2 PM + 2 PM–3 PM becomes 1 PM–3 PM). Merged slots take the
  /// position of the earliest slot they absorb; other slots keep their order.
  static List<BookingSlotDraft> mergeContiguous(List<BookingSlotDraft> slots) {
    final result = List<BookingSlotDraft>.from(slots);
    var merged = true;
    while (merged) {
      merged = false;
      outer:
      for (var i = 0; i < result.length; i++) {
        for (var j = 0; j < result.length; j++) {
          if (i == j) continue;
          final a = result[i];
          final b = result[j];
          if (!a.isSameDay(b.date) || a._totalEndMinutes != b._startMinutes) {
            continue;
          }
          final combined = BookingSlotDraft(
            date: a.date,
            startTime: a.startTime,
            durationHours: a.durationHours + b.durationHours,
          );
          final keep = i < j ? i : j;
          final drop = i < j ? j : i;
          result
            ..[keep] = combined
            ..removeAt(drop);
          merged = true;
          break outer;
        }
      }
    }
    return result;
  }
}
