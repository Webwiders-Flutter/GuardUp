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

  double cost(double hourlyRate) => hourlyRate * durationHours;

  bool isSameDay(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}
