import '/features/body_guard/data/enums/bodyguard_availability_status.enum.dart';
import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';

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
}

/// A bodyguard who has not marked any day as working has not set up their
/// availability; bookings then use the admin's default hours on every day.
/// `effective_availability` in the database applies the same rule.
extension UnsetAvailabilityX on Iterable<UserAvailabilityModel>? {
  bool get hasNoWorkingDay => !(this?.any((day) => day.isAvailable) ?? false);

  /// The set schedule, or [startHour]–[endHour] (0-24) on every day.
  List<UserAvailabilityModel> withDefaultHours(int startHour, int endHour) {
    if (!hasNoWorkingDay) return this!.toList();
    String clock(int hour) {
      if (hour == 24) return '11:59 PM';
      final twelve = hour % 12 == 0 ? 12 : hour % 12;
      return '${twelve.toString().padLeft(2, '0')}:00 '
          '${hour < 12 ? 'AM' : 'PM'}';
    }

    return [
      for (final day in WeekDay.values)
        UserAvailabilityModel(
          id: '',
          userId: '',
          dayOfWeek: day,
          isAvailable: true,
          fromTime: clock(startHour),
          toTime: clock(endHour),
        ),
    ];
  }
}
