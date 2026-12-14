import '/core/extensions/availability.extension.dart';
import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/features/booking/data/models/booking_period.model.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/core/extensions/booking.extension.dart';

/// Part of a shift.
typedef TimeRange = ({DateTime start, DateTime end});

/// Why a day of a booking cannot be worked: [booked] is the confirmed slot in
/// the way, otherwise the guard is off the whole day ([isDayOff]) or only
/// during [gaps].
typedef ShiftProblem = ({
  BookingShift shift,
  BookingSlotModel? booked,
  bool isDayOff,
  List<TimeRange> gaps,
});

/// Whether a guard can work a booking. The database function
/// `bodyguard_covers` applies the same availability rule to the guard search.
abstract final class BookingCoverage {
  static const int _day = 24 * 60;

  /// The days of [period] that cannot be worked, one entry per reason.
  static List<ShiftProblem> problems({
    required BookingPeriod period,
    required Iterable<UserAvailabilityModel>? availabilities,
    Iterable<BookingSlotModel> busy = const [],
  }) {
    final problems = <ShiftProblem>[];
    for (final shift in period.shifts) {
      final missing = availabilities == null
          ? const <TimeRange>[]
          : gaps(availabilities, period, shift);
      if (missing.isNotEmpty) {
        final isDayOff =
            !_worksOn(availabilities!, shift.date) &&
            missing.length == 1 &&
            missing.first.start == shift.start &&
            missing.first.end == shift.end;
        problems.add((
          shift: shift,
          booked: null,
          isDayOff: isDayOff,
          gaps: isDayOff ? const [] : missing,
        ));
      }
      for (final slot in busy) {
        if (slot.startsAt.isBefore(shift.end) &&
            slot.endsAt.isAfter(shift.start)) {
          problems.add((
            shift: shift,
            booked: slot,
            isDayOff: false,
            gaps: const [],
          ));
        }
      }
    }
    return problems;
  }

  /// The parts of [shift] outside the weekly availability. An overnight working
  /// day runs into the next one, and hours that touch are joined.
  static List<TimeRange> gaps(
    Iterable<UserAvailabilityModel> availabilities,
    BookingPeriod period,
    BookingShift shift,
  ) {
    // Minutes from the shift date's midnight, so clock changes do not matter.
    var reached = period.startHour * 60;
    final end = reached + period.dailyHours * 60;
    final date = shift.date;
    TimeRange range(int from, int to) => (
      start: DateTime(date.year, date.month, date.day, 0, from),
      end: DateTime(date.year, date.month, date.day, 0, to),
    );

    // From the day before: its night shift can cover the early morning.
    final windows = [
      for (var offset = -1; offset <= 1; offset++)
        ..._windows(availabilities, date, offset),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    final gaps = <TimeRange>[];
    for (final (opens, closes) in windows) {
      if (opens >= end) break;
      if (closes <= reached) continue;
      if (opens > reached) gaps.add(range(reached, opens));
      reached = closes;
      if (reached >= end) break;
    }
    if (reached < end) gaps.add(range(reached, end));
    return gaps;
  }

  static bool _worksOn(
    Iterable<UserAvailabilityModel> availabilities,
    DateTime date,
  ) => _windows(availabilities, date, 0).isNotEmpty;

  static Iterable<(int, int)> _windows(
    Iterable<UserAvailabilityModel> availabilities,
    DateTime date,
    int offset,
  ) sync* {
    final weekDay = WeekDay.fromDateTime(
      DateTime(date.year, date.month, date.day + offset),
    );
    for (final day in availabilities) {
      if (!day.isAvailable || day.dayOfWeek != weekDay) continue;
      final opens = BodyguardAvailabilityHelper.parseTimeToMinutes(
        day.fromTime,
      );
      var closes = BodyguardAvailabilityHelper.parseTimeToMinutes(day.toTime);
      if (opens == null || closes == null || opens == closes) continue;
      // "11:59 PM" means the end of the day.
      if (closes == _day - 1) closes = _day;
      if (closes < opens) closes += _day;
      yield (offset * _day + opens, offset * _day + closes);
    }
  }
}
