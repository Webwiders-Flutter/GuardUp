import 'package:flutter/material.dart';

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

  TimeOfDay get endTime {
    final totalMinutes =
        startTime.hour * 60 + startTime.minute + durationHours * 60;
    return TimeOfDay(
      hour: (totalMinutes ~/ 60) % 24,
      minute: totalMinutes % 60,
    );
  }

  String get startTimeSql => _formatSqlTime(startTime);

  String get endTimeSql => _formatSqlTime(endTime);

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
