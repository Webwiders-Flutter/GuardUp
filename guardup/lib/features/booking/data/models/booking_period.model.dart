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
    this.startMinute = 0,
    this.endMinute = 0,
  });

  /// Longest range of days one booking can cover.
  static const int maxDays = 90;

  final DateTime startDate;

  /// The day the last shift starts.
  final DateTime endDate;

  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;

  /// Minutes worked each day; an end time before start time is the next day.
  static int minutesBetween(
    int startHour,
    int startMinute,
    int endHour,
    int endMinute,
  ) =>
      ((endHour * 60 + endMinute) - (startHour * 60 + startMinute)) % (24 * 60);

  /// Hours worked each day; an [endHour] before [startHour] is the next day.
  static int hoursBetween(int startHour, int endHour) =>
      (endHour - startHour) % 24;

  int get dailyMinutes =>
      minutesBetween(startHour, startMinute, endHour, endMinute);

  int get dailyHours => dailyMinutes == 0 ? 0 : (dailyMinutes + 59) ~/ 60;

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
      start: DateTime(date.year, date.month, date.day, startHour, startMinute),
      // Minute overflow rolls over to the next hour/day.
      end: DateTime(
        date.year,
        date.month,
        date.day,
        startHour,
        startMinute + dailyMinutes,
      ),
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
  List<Object?> get props => [
    startDate,
    endDate,
    startHour,
    startMinute,
    endHour,
    endMinute,
  ];
}
