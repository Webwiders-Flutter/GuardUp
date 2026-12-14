import 'package:equatable/equatable.dart';

import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';

/// One day of a booking. [end] is on the next day for a night shift.
typedef BookingShift = ({DateTime date, DateTime start, DateTime end});

/// What a customer books: the same hours on every day from [startDate] to
/// [endDate], in the booking location's wall clock time.
class BookingPeriod extends Equatable {
  const BookingPeriod({
    required this.startDate,
    required this.endDate,
    required this.startHour,
    required this.endHour,
  });

  /// Longest range of days one booking can cover.
  static const int maxDays = 90;

  final DateTime startDate;

  /// The day the last shift starts.
  final DateTime endDate;

  final int startHour;
  final int endHour;

  /// Hours worked each day; an [endHour] before [startHour] is the next day.
  static int hoursBetween(int startHour, int endHour) =>
      (endHour - startHour) % 24;

  int get dailyHours => hoursBetween(startHour, endHour);

  int get dayCount =>
      DateTime.utc(endDate.year, endDate.month, endDate.day)
          .difference(
            DateTime.utc(startDate.year, startDate.month, startDate.day),
          )
          .inDays +
      1;

  int get totalHours => dayCount * dailyHours;

  List<BookingShift> get shifts => [
    for (var i = 0; i < dayCount; i++) _shift(i),
  ];

  BookingShift _shift(int index) {
    final date = DateTime(
      startDate.year,
      startDate.month,
      startDate.day + index,
    );
    return (
      date: date,
      start: DateTime(date.year, date.month, date.day, startHour),
      // Hour 24 and beyond rolls over to the next day.
      end: DateTime(date.year, date.month, date.day, startHour + dailyHours),
    );
  }

  /// `p_slots` of `bodyguards_available_for_slots`.
  List<Map<String, dynamic>> toSlotsJson() => [
    for (final shift in shifts)
      {
        JsonKeys.date: shift.date.yyyyMMdd,
        JsonKeys.startTime: shift.start.time24h,
        JsonKeys.endTime: shift.end.time24h,
      },
  ];

  @override
  List<Object?> get props => [startDate, endDate, startHour, endHour];
}
