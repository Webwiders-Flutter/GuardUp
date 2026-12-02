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
}
