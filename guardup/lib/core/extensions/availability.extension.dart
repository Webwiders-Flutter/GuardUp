import '/features/body_guard/data/enums/bodyguard_availability_status.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';

/// Helper and extension methods for evaluating bodyguard availability schedules
/// and dynamic operational statuses.
abstract final class BodyguardAvailabilityHelper {
  /// Converts a formatted time string (e.g. "09:00 AM", "05:00 PM") into minutes from midnight.
  static int? parseTimeToMinutes(String timeStr) {
    final clean = timeStr.trim().toUpperCase();
    if (clean.isEmpty) return null;

    final isPm = clean.endsWith('PM');
    final isAm = clean.endsWith('AM');
    final rawTime = clean.replaceAll('AM', '').replaceAll('PM', '').trim();
    final parts = rawTime.split(':');
    if (parts.isEmpty) return null;

    int? hours = int.tryParse(parts[0]);
    final minutes = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    if (hours == null) return null;

    if (isPm && hours < 12) {
      hours += 12;
    } else if (isAm && hours == 12) {
      hours = 0;
    }

    return hours * 60 + minutes;
  }
}

/// Domain extensions on [UserAvailabilityModel] for schedule evaluation.
extension UserAvailabilityModelX on UserAvailabilityModel {
  /// Checks whether this availability window covers the specified [dateTime].
  bool isAvailableAt(DateTime dateTime) {
    if (!isAvailable || dayOfWeek == null) return false;
    if (dateTime.weekday != dayOfWeek!.weekdayNumber) return false;

    final fromMinutes = BodyguardAvailabilityHelper.parseTimeToMinutes(
      fromTime,
    );
    final toMinutes = BodyguardAvailabilityHelper.parseTimeToMinutes(toTime);
    if (fromMinutes == null || toMinutes == null) return false;

    final currentMinutes = dateTime.hour * 60 + dateTime.minute;
    if (fromMinutes <= toMinutes) {
      return currentMinutes >= fromMinutes && currentMinutes <= toMinutes;
    } else {
      // Overnight working shift spanning midnight
      return currentMinutes >= fromMinutes || currentMinutes <= toMinutes;
    }
  }

  /// Whether this day's working hours fully cover [startMinutes]–[endMinutes]
  /// (minutes from midnight on the same day; `endMinutes` may be 1440).
  bool coversRange(int startMinutes, int endMinutes) {
    if (!isAvailable || dayOfWeek == null) return false;
    final from = BodyguardAvailabilityHelper.parseTimeToMinutes(fromTime);
    var to = BodyguardAvailabilityHelper.parseTimeToMinutes(toTime);
    if (from == null || to == null) return false;
    // "11:59 PM" means the shift runs to the end of the day.
    if (to == 24 * 60 - 1) to = 24 * 60;

    if (from <= to) return startMinutes >= from && endMinutes <= to;
    // Overnight shift: the slot must sit in the evening or the morning part.
    return startMinutes >= from || endMinutes <= to;
  }

  /// Dynamic operational status for this specific day slot.
  BodyguardAvailabilityStatus get currentStatus {
    if (dayOfWeek == null) return BodyguardAvailabilityStatus.notSet;
    if (!isAvailable) return BodyguardAvailabilityStatus.notAvailable;
    return isAvailableAt(DateTime.now())
        ? BodyguardAvailabilityStatus.available
        : BodyguardAvailabilityStatus.notAvailable;
  }
}

/// Domain extensions on availability collections.
extension UserAvailabilityListX on Iterable<UserAvailabilityModel>? {
  /// Evaluates the dynamic operational availability status across all slots.
  BodyguardAvailabilityStatus evaluateAvailabilityStatus({DateTime? at}) {
    final slots = this;
    if (slots == null || slots.isEmpty) {
      return BodyguardAvailabilityStatus.notSet;
    }

    final target = at ?? DateTime.now();
    final currentDayNumber = target.weekday;

    final todaySlot = slots.cast<UserAvailabilityModel?>().firstWhere(
      (slot) => slot?.dayOfWeek?.weekdayNumber == currentDayNumber,
      orElse: () => null,
    );

    if (todaySlot == null) {
      return BodyguardAvailabilityStatus.notSet;
    }

    if (!todaySlot.isAvailable) {
      return BodyguardAvailabilityStatus.notAvailable;
    }

    return todaySlot.isAvailableAt(target)
        ? BodyguardAvailabilityStatus.available
        : BodyguardAvailabilityStatus.notAvailable;
  }

  /// Status for a booking: [BodyguardAvailabilityStatus.available] only when
  /// the weekly hours cover every one of [slots]. Falls back to
  /// [evaluateAvailabilityStatus] (now) when [slots] is empty.
  BodyguardAvailabilityStatus evaluateAvailabilityForSlots(
    List<BookingSlotDraft> slots,
  ) {
    if (slots.isEmpty) return evaluateAvailabilityStatus();
    final days = this;
    if (days == null || days.isEmpty) {
      return BodyguardAvailabilityStatus.notSet;
    }

    for (final slot in slots) {
      final day = days.cast<UserAvailabilityModel?>().firstWhere(
        (d) => d?.dayOfWeek?.weekdayNumber == slot.date.weekday,
        orElse: () => null,
      );
      final start = slot.startTime.hour * 60 + slot.startTime.minute;
      final end = start + slot.durationHours * 60;
      if (day == null || !day.coversRange(start, end)) {
        return BodyguardAvailabilityStatus.notAvailable;
      }
    }
    return BodyguardAvailabilityStatus.available;
  }
}
