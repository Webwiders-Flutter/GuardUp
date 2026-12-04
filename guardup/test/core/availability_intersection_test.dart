import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/utils/availability_intersection.dart';
import 'package:guardup/features/body_guard/data/enums/week_day.enum.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';
import 'package:guardup/features/booking/data/models/booking_slot.model.dart';
import 'package:guardup/shared/widgets/booking/booking_slot_draft.dart';

void main() {
  UserAvailabilityModel slot({
    required String id,
    WeekDay day = WeekDay.monday,
    bool isAvailable = true,
    String fromTime = '09:00 AM',
    String toTime = '05:00 PM',
  }) => UserAvailabilityModel(
    id: id,
    dayOfWeek: day,
    isAvailable: isAvailable,
    fromTime: fromTime,
    toTime: toTime,
  );

  group('AvailabilityIntersectionUtil.intersectingHours', () {
    test('returns null for empty list', () {
      expect(AvailabilityIntersectionUtil.intersectingHours(const []), isNull);
    });

    test('returns start and end hour for a single availability', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(id: '1', fromTime: '09:00 AM', toTime: '05:00 PM'),
      ]);

      expect(result, const AvailabilityHourRange(startHour: 9, endHour: 17));
    });

    test('returns intersection across multiple availabilities', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(id: '1', fromTime: '09:00 AM', toTime: '06:00 PM'),
        slot(id: '2', fromTime: '11:00 AM', toTime: '04:00 PM'),
        slot(id: '3', fromTime: '10:00 AM', toTime: '05:00 PM'),
      ]);

      expect(result, const AvailabilityHourRange(startHour: 11, endHour: 16));
    });

    test('returns null when any entry is unavailable', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(id: '1', fromTime: '09:00 AM', toTime: '06:00 PM'),
        slot(id: '2', isAvailable: false),
      ]);

      expect(result, isNull);
    });

    test('returns null when windows do not overlap', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(id: '1', fromTime: '09:00 AM', toTime: '12:00 PM'),
        slot(id: '2', fromTime: '01:00 PM', toTime: '05:00 PM'),
      ]);

      expect(result, isNull);
    });

    test('rounds partial minutes conservatively inward', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(id: '1', fromTime: '09:30 AM', toTime: '04:45 PM'),
      ]);

      expect(result, const AvailabilityHourRange(startHour: 10, endHour: 16));
    });

    test('filters by dayOfWeek when provided', () {
      final result = AvailabilityIntersectionUtil.intersectingHours([
        slot(
          id: '1',
          day: WeekDay.monday,
          fromTime: '09:00 AM',
          toTime: '05:00 PM',
        ),
        slot(
          id: '2',
          day: WeekDay.tuesday,
          fromTime: '01:00 PM',
          toTime: '03:00 PM',
        ),
      ], dayOfWeek: WeekDay.monday);

      expect(result, const AvailabilityHourRange(startHour: 9, endHour: 17));
    });
  });

  group('AvailabilityIntersectionUtil.openHourWindows', () {
    final monday = DateTime(2026, 11, 30); // Monday

    test('subtracts bookedSlots and draftSlots from availability', () {
      final result = AvailabilityIntersectionUtil.openHourWindows(
        availabilities: [
          slot(
            id: '1',
            day: WeekDay.monday,
            fromTime: '10:00 AM',
            toTime: '08:00 PM',
          ),
        ],
        date: monday,
        bookedSlots: [
          BookingSlotModel(
            id: 'bs_1',
            bookingId: 'bk_1',
            startDate: monday,
            endDate: monday,
            startTime: const TimeOfDay(hour: 12, minute: 0),
            endTime: const TimeOfDay(hour: 14, minute: 0),
            hours: 2,
          ),
        ],
        draftSlots: [
          BookingSlotDraft(
            date: monday,
            startTime: const TimeOfDay(hour: 18, minute: 0),
            durationHours: 2,
          ),
        ],
      );

      expect(result, const [
        AvailabilityHourRange(startHour: 10, endHour: 12),
        AvailabilityHourRange(startHour: 14, endHour: 18),
      ]);
    });
    test('caps endTime at 23:59 and does not wrap past midnight', () {
      final atMidnight = BookingSlotDraft(
        date: monday,
        startTime: const TimeOfDay(hour: 22, minute: 0),
        durationHours: 2,
      );
      expect(atMidnight.endTime, const TimeOfDay(hour: 23, minute: 59));
      expect(atMidnight.endTimeSql, '23:59:59');

      final pastMidnight = BookingSlotDraft(
        date: monday,
        startTime: const TimeOfDay(hour: 23, minute: 0),
        durationHours: 2,
      );
      expect(pastMidnight.endTime, const TimeOfDay(hour: 23, minute: 59));
      expect(pastMidnight.endTimeSql, '23:59:59');

      final window = atMidnight.toWindow();
      expect(window.toJson(), {
        'date': '2026-11-30',
        'start_time': '22:00:00',
        'end_time': '23:59:59',
      });
    });
  });
}
