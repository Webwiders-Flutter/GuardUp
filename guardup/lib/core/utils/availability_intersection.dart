import 'dart:math' as math;

import '/core/extensions/availability.extension.dart';
import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';

/// Represents an intersecting availability hour range `[startHour, endHour]`.
class AvailabilityHourRange {
  final int startHour;
  final int endHour;

  const AvailabilityHourRange({required this.startHour, required this.endHour});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AvailabilityHourRange &&
          startHour == other.startHour &&
          endHour == other.endHour;

  @override
  int get hashCode => Object.hash(startHour, endHour);

  @override
  String toString() =>
      'AvailabilityHourRange(startHour: $startHour, endHour: $endHour)';
}

/// Utility for computing intersecting operating hours across multiple
/// [UserAvailabilityModel] entries.
abstract final class AvailabilityIntersectionUtil {
  /// Returns the intersecting `(startHour, endHour)` across [availabilities],
  /// optionally filtered by [dayOfWeek].
  ///
  /// Returns `null` when [availabilities] is empty, any entry is unavailable,
  /// any time string cannot be parsed, or the windows do not overlap by at
  /// least one full hour.
  static AvailabilityHourRange? intersectingHours(
    List<UserAvailabilityModel> availabilities, {
    WeekDay? dayOfWeek,
  }) {
    final targetSlots = dayOfWeek == null
        ? availabilities
        : availabilities.where((a) => a.dayOfWeek == dayOfWeek).toList();

    if (targetSlots.isEmpty) return null;

    int? maxStartMinutes;
    int? minEndMinutes;

    for (final slot in targetSlots) {
      if (!slot.isAvailable) return null;

      final fromMinutes = BodyguardAvailabilityHelper.parseTimeToMinutes(
        slot.fromTime,
      );
      final toMinutes = BodyguardAvailabilityHelper.parseTimeToMinutes(
        slot.toTime,
      );
      if (fromMinutes == null ||
          toMinutes == null ||
          fromMinutes >= toMinutes) {
        return null;
      }

      maxStartMinutes = maxStartMinutes == null
          ? fromMinutes
          : math.max(maxStartMinutes, fromMinutes);
      minEndMinutes = minEndMinutes == null
          ? toMinutes
          : math.min(minEndMinutes, toMinutes);
    }

    if (maxStartMinutes == null ||
        minEndMinutes == null ||
        maxStartMinutes >= minEndMinutes) {
      return null;
    }

    final startHour = (maxStartMinutes + 59) ~/ 60;
    final endHour = minEndMinutes ~/ 60;
    if (startHour >= endHour) return null;

    return AvailabilityHourRange(startHour: startHour, endHour: endHour);
  }
}
