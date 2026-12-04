import 'dart:math' as math;

import '/core/extensions/availability.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';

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

/// Utility for computing intersecting operating hours and remaining open
/// windows across [UserAvailabilityModel], [BookingSlotModel], and
/// [BookingSlotDraft] entries.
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

  /// Returns the remaining open hour windows on [date] by intersecting
  /// [availabilities] (or using [fallbackRange] when [availabilities] is empty)
  /// and subtracting any overlapping [bookedSlots] and [draftSlots].
  static List<AvailabilityHourRange> openHourWindows({
    required List<UserAvailabilityModel> availabilities,
    required DateTime date,
    List<BookingSlotModel> bookedSlots = const [],
    List<BookingSlotDraft> draftSlots = const [],
    AvailabilityHourRange? fallbackRange,
  }) {
    final baseWindow = availabilities.isEmpty
        ? fallbackRange
        : intersectingHours(
            availabilities,
            dayOfWeek: WeekDay.fromDateTime(date),
          );

    if (baseWindow == null || baseWindow.startHour >= baseWindow.endHour) {
      return const [];
    }

    final occupied = <AvailabilityHourRange>[];

    for (final slot in bookedSlots) {
      if (!slot.startDate.isSameDay(date)) continue;
      final fromMinutes = slot.startTime.hour * 60 + slot.startTime.minute;
      final toMinutes = slot.endTime.hour * 60 + slot.endTime.minute;
      if (fromMinutes >= toMinutes) {
        continue;
      }
      occupied.add(
        AvailabilityHourRange(
          startHour: fromMinutes ~/ 60,
          endHour: (toMinutes + 59) ~/ 60,
        ),
      );
    }

    for (final draft in draftSlots) {
      if (!draft.isSameDay(date) || draft.durationHours <= 0) continue;
      occupied.add(
        AvailabilityHourRange(
          startHour: draft.startTime.hour,
          endHour: draft.startTime.hour + draft.durationHours,
        ),
      );
    }

    var windows = <AvailabilityHourRange>[baseWindow];
    for (final occ in occupied) {
      final next = <AvailabilityHourRange>[];
      for (final win in windows) {
        if (occ.endHour <= win.startHour || occ.startHour >= win.endHour) {
          next.add(win);
        } else {
          if (occ.startHour > win.startHour) {
            next.add(
              AvailabilityHourRange(
                startHour: win.startHour,
                endHour: occ.startHour,
              ),
            );
          }
          if (occ.endHour < win.endHour) {
            next.add(
              AvailabilityHourRange(
                startHour: occ.endHour,
                endHour: win.endHour,
              ),
            );
          }
        }
      }
      windows = next;
    }

    return windows;
  }
}
