import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/features/booking/data/models/billing_window.model.dart';
import '/features/booking/data/models/booking_range.model.dart';
import '/core/extensions/availability.extension.dart';

/// Part of one working window of a guard that falls inside a booking.
/// [start]–[end] is the part inside the booking; [opens]–[closes] is the whole
/// window it belongs to.
typedef WorkedWindow = ({
  DateTime start,
  DateTime end,
  DateTime opens,
  DateTime closes,
  int minutes,
});

/// The hours billed for one guard.
class GuardHours {
  const GuardHours(this.windows);

  final List<WorkedWindow> windows;

  int get minutes => windows.fold(0, (sum, window) => sum + window.minutes);

  /// Billed hours: the worked time rounded up to a whole hour.
  int get billedHours => billingWindows.billedHours;

  /// Whether the billed hours are more than the worked time.
  bool get isRounded => billingWindows.isRounded;

  /// The windows as stored with the booking slot.
  List<BillingWindow> get billingWindows => [
    for (final window in windows)
      BillingWindow(
        start: window.start,
        end: window.end,
        minutes: window.minutes,
      ),
  ];
}

/// How many hours of a booking a guard is paid for.
///
/// The booking runs from start to end without a break, but the weekly
/// availability decides the hours that count: only the time inside the
/// guard's working windows is billed. A window that runs past midnight
/// belongs to the day it starts. Busy periods (confirmed bookings) are not
/// part of this: they decide whether the guard can be booked at all.
abstract final class BookingHours {
  static const int _day = 24 * 60;

  static GuardHours of(
    BookingRange range,
    Iterable<UserAvailabilityModel> availabilities,
  ) {
    final windows = <WorkedWindow>[];
    final first = DateTime(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    // From the day before: its night shift can reach into the first morning.
    for (var offset = -1; offset < range.dayCount; offset++) {
      final day = DateTime(first.year, first.month, first.day + offset);
      final weekDay = WeekDay.fromDateTime(day);
      for (final entry in availabilities) {
        if (!entry.isAvailable || entry.dayOfWeek != weekDay) continue;
        final opens = BodyguardAvailabilityHelper.parseTimeToMinutes(
          entry.fromTime,
        );
        var closes = BodyguardAvailabilityHelper.parseTimeToMinutes(
          entry.toTime,
        );
        if (opens == null || closes == null || opens == closes) continue;
        // "11:59 PM" means the end of the day.
        if (closes == _day - 1) closes = _day;
        if (closes < opens) closes += _day;

        final opensAt = DateTime(day.year, day.month, day.day, 0, opens);
        final closesAt = DateTime(day.year, day.month, day.day, 0, closes);
        final from = opensAt.isAfter(range.start) ? opensAt : range.start;
        final to = closesAt.isBefore(range.end) ? closesAt : range.end;
        final minutes = _wall(to) - _wall(from);
        if (minutes <= 0) continue;
        windows.add((
          start: from,
          end: to,
          opens: opensAt,
          closes: closesAt,
          minutes: minutes,
        ));
      }
    }
    windows.sort((a, b) => a.start.compareTo(b.start));
    return GuardHours(windows);
  }

  /// Wall clock minutes, so a clock change does not add or remove an hour.
  static int _wall(DateTime time) =>
      DateTime.utc(
        time.year,
        time.month,
        time.day,
        time.hour,
        time.minute,
      ).millisecondsSinceEpoch ~/
      Duration.millisecondsPerMinute;
}
