import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/api/json_keys.dart';
import 'package:guardup/core/utils/booking_hours.dart';
import 'package:guardup/features/body_guard/data/enums/week_day.enum.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';
import 'package:guardup/features/booking/data/models/booking_range.model.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';

UserAvailabilityModel _day(WeekDay day, String from, String to) =>
    UserAvailabilityModel(
      id: day.name,
      userId: 'guard',
      dayOfWeek: day,
      isAvailable: true,
      fromTime: from,
      toTime: to,
    );

/// Monday to Saturday, 09:00 AM - 06:00 PM (9 hrs). Sunday off.
final _officeWeek = [
  for (final day in WeekDay.values)
    if (day != WeekDay.sunday) _day(day, '09:00 AM', '06:00 PM'),
];

/// 14 Dec 2026 is a Monday.
BookingRange _range(DateTime start, DateTime end) =>
    BookingRange(start: start, end: end);

void main() {
  group('BookingHours', () {
    test('counts only the available hours inside the range', () {
      // Mon 10:00 -> Mon 20:00: 10:00-18:00 is available.
      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 14, 10), DateTime(2026, 12, 14, 20)),
        _officeWeek,
      );

      expect(hours.minutes, 8 * 60);
      expect(hours.billedHours, 8);
      expect(hours.windows, hasLength(1));
    });

    test('books the whole stretch, one window per working day', () {
      // Mon 08:00 -> Wed 20:00: Mon, Tue and Wed, 9 hrs each.
      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 14, 8), DateTime(2026, 12, 16, 20)),
        _officeWeek,
      );

      expect(hours.windows, hasLength(3));
      expect(hours.billedHours, 27);
    });

    test('a day off adds nothing', () {
      // Sat 08:00 -> Mon 20:00: Saturday 9 + Sunday 0 + Monday 9.
      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 19, 8), DateTime(2026, 12, 21, 20)),
        _officeWeek,
      );

      expect(hours.billedHours, 18);
    });

    test('a range outside every window has no hours', () {
      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 14, 19), DateTime(2026, 12, 14, 23)),
        _officeWeek,
      );

      expect(hours.windows, isEmpty);
      expect(hours.billedHours, 0);
    });

    test('rounds partial hours up', () {
      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 14, 9), DateTime(2026, 12, 14, 10, 20)),
        _officeWeek,
      );

      expect(hours.minutes, 80);
      expect(hours.billedHours, 2);
      expect(hours.isRounded, isTrue);
    });

    test(
      'a night shift counts on the day it starts, into the next morning',
      () {
        final night = [_day(WeekDay.monday, '10:00 PM', '06:00 AM')];

        // Mon 20:00 -> Tue 08:00: 22:00-06:00 = 8 hrs.
        final hours = BookingHours.of(
          _range(DateTime(2026, 12, 14, 20), DateTime(2026, 12, 15, 8)),
          night,
        );
        expect(hours.billedHours, 8);

        // Starting after midnight still counts Monday's shift.
        final morning = BookingHours.of(
          _range(DateTime(2026, 12, 15, 1), DateTime(2026, 12, 15, 8)),
          night,
        );
        expect(morning.billedHours, 5);
      },
    );

    test('"11:59 PM" is the end of the day', () {
      final all = [_day(WeekDay.monday, '12:00 AM', '11:59 PM')];

      final hours = BookingHours.of(
        _range(DateTime(2026, 12, 14, 0), DateTime(2026, 12, 15, 0)),
        all,
      );

      expect(hours.billedHours, 24);
    });
  });

  group('buildCreateBookingRequestForRange', () {
    test('charges each guard for their own hours', () {
      final range = _range(
        DateTime(2026, 12, 14, 8),
        DateTime(2026, 12, 16, 20),
      );
      const a = BodyGuardModel(id: 'a', hourlyRate: 20);
      const b = BodyGuardModel(id: 'b', hourlyRate: 30);
      final request = buildCreateBookingRequestForRange(
        customerId: 'customer',
        guards: [
          (
            guard: a,
            windows: BookingHours.of(range, _officeWeek).billingWindows,
          ), // 27 hrs
          (
            guard: b,
            windows: BookingHours.of(range, [
              _day(WeekDay.monday, '09:00 AM', '01:00 PM'), // 4 hrs
            ]).billingWindows,
          ),
        ],
        range: range,
        taxPercent: 10,
      );

      expect(request.subtotalAmount, 20 * 27 + 30 * 4);
      expect(request.totalAmount, closeTo((20 * 27 + 30 * 4) * 1.1, 0.001));
      expect(
        request.calculatedDuration,
        closeTo((20 * 27 + 30 * 4) / 50, 1e-9),
      );
    });

    test('saves one slot per guard from the start to the end', () {
      final range = _range(
        DateTime(2026, 12, 14, 8, 30),
        DateTime(2026, 12, 16, 20),
      );
      final request = buildCreateBookingRequestForRange(
        customerId: 'customer',
        guards: [
          (
            guard: const BodyGuardModel(id: 'a', hourlyRate: 20),
            windows: BookingHours.of(range, _officeWeek).billingWindows,
          ),
        ],
        range: range,
      );

      final slot = request.slots.single.toJson('booking');
      expect(slot[JsonKeys.bodyguardId], 'a');
      expect(slot[JsonKeys.startDate], '2026-12-14');
      expect(slot[JsonKeys.startTime], '08:30:00');
      expect(slot[JsonKeys.endDate], '2026-12-16');
      expect(slot[JsonKeys.endTime], '20:00:00');
      expect(slot[JsonKeys.hours], 27);
      final windows = slot[JsonKeys.billingWindows] as List<dynamic>;
      expect(windows, hasLength(3));
      expect((windows.first as Map)['minutes'], 9 * 60);
    });
  });
}
