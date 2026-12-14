import 'package:guardup/core/extensions/availability.extension.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/utils/booking_coverage.dart';
import 'package:guardup/features/body_guard/data/enums/week_day.enum.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';
import 'package:guardup/features/booking/data/models/booking_period.model.dart';
import 'package:guardup/features/booking/data/models/booking_slot.model.dart';

UserAvailabilityModel _day(WeekDay day, String from, String to) =>
    UserAvailabilityModel(
      id: day.name,
      userId: 'guard',
      dayOfWeek: day,
      isAvailable: true,
      fromTime: from,
      toTime: to,
    );

final _officeWeek = [
  for (final day in WeekDay.values)
    if (day != WeekDay.sunday) _day(day, '09:00 AM', '06:00 PM'),
];

/// 14 Dec 2026 is a Monday.
BookingPeriod _period(int startHour, int endHour, {int lastDay = 14}) =>
    BookingPeriod(
      startDate: DateTime(2026, 12, 14),
      endDate: DateTime(2026, 12, lastDay),
      startHour: startHour,
      endHour: endHour,
    );

List<int> _failingDays(
  List<UserAvailabilityModel> days,
  BookingPeriod period, {
  List<BookingSlotModel> busy = const [],
}) => [
  for (final problem in BookingCoverage.problems(
    period: period,
    availabilities: days,
    busy: busy,
  ))
    problem.shift.date.day,
];

void main() {
  test('uses the default hours while no day is marked as working', () {
    const offAllWeek = [
      UserAvailabilityModel(id: 'd', userId: 'u', dayOfWeek: WeekDay.monday),
    ];
    expect(offAllWeek.hasNoWorkingDay, isTrue);

    final days = offAllWeek.withDefaultHours(10, 19);
    expect(_failingDays(days, _period(10, 19, lastDay: 20)), isEmpty);
    expect(_failingDays(days, _period(9, 19)), [14]);
    expect(
      _failingDays(offAllWeek.withDefaultHours(0, 24), _period(22, 6)),
      isEmpty,
    );
    expect(_officeWeek.withDefaultHours(10, 19), _officeWeek);
  });

  test('reports the day off inside the range', () {
    expect(_failingDays(_officeWeek, _period(9, 17, lastDay: 20)), [20]);
  });

  test('needs the whole daily window inside working hours', () {
    expect(_failingDays(_officeWeek, _period(9, 18)), isEmpty);
    expect(_failingDays(_officeWeek, _period(8, 12)), [14]);
    expect(_failingDays(_officeWeek, _period(17, 19)), [14]);
  });

  test('tells a day off from the hours that are missing', () {
    final problems = BookingCoverage.problems(
      period: _period(8, 20, lastDay: 20),
      availabilities: _officeWeek,
    );
    String hours(ShiftProblem problem) => problem.gaps
        .map((gap) => '${gap.start.hour}-${gap.end.hour}')
        .join(' ');

    expect(problems.first.isDayOff, isFalse);
    expect(hours(problems.first), '8-9 18-20');
    expect(problems.last.shift.date.day, 20);
    expect(problems.last.isDayOff, isTrue);
  });

  test('reports the whole window of a working day as missing hours', () {
    final problem = BookingCoverage.problems(
      period: _period(19, 22),
      availabilities: _officeWeek,
    ).single;

    expect(problem.isDayOff, isFalse);
    expect(problem.gaps.single.start.hour, 19);
    expect(problem.gaps.single.end.hour, 22);
  });

  test('lets an overnight working day run into the next one', () {
    final nights = [_day(WeekDay.monday, '10:00 PM', '06:00 AM')];

    expect(_failingDays(nights, _period(23, 5)), isEmpty);
    expect(_failingDays(nights, _period(1, 5, lastDay: 15)), [
      14,
    ], reason: 'only the early hours of Tuesday belong to Monday night');
  });

  test('joins days that are open around the clock', () {
    final always = [
      for (final day in WeekDay.values) _day(day, '12:00 AM', '11:59 PM'),
    ];

    expect(_failingDays(always, _period(22, 6, lastDay: 20)), isEmpty);
  });

  test('reports a confirmed booking on the day it clashes', () {
    final busy = BookingSlotModel(
      id: 's',
      bookingId: 'b',
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 16),
      startTime: const TimeOfDay(hour: 12, minute: 0),
      endTime: const TimeOfDay(hour: 14, minute: 0),
    );

    expect(
      _failingDays(_officeWeek, _period(9, 17, lastDay: 18), busy: [busy]),
      [16],
    );
    expect(
      _failingDays(_officeWeek, _period(14, 17, lastDay: 18), busy: [busy]),
      isEmpty,
      reason: 'hours that only touch do not clash',
    );
  });
}
