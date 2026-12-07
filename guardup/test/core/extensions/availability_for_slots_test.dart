import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/availability.extension.dart';
import 'package:guardup/features/body_guard/data/enums/bodyguard_availability_status.enum.dart';
import 'package:guardup/features/body_guard/data/enums/week_day.enum.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';
import 'package:guardup/shared/widgets/booking/booking_slot_draft.dart';

// 2026-12-07 is a Monday.
BookingSlotDraft _slot(int hour, int hours, {int day = 7}) => BookingSlotDraft(
  date: DateTime(2026, 12, day),
  startTime: TimeOfDay(hour: hour, minute: 0),
  durationHours: hours,
);

final _monday = WeekDay.values.firstWhere(
  (d) => d.weekdayNumber == DateTime.monday,
);

UserAvailabilityModel _monday9to5({bool isAvailable = true}) =>
    UserAvailabilityModel(
      id: 'mon',
      dayOfWeek: _monday,
      isAvailable: isAvailable,
      fromTime: '09:00 AM',
      toTime: '05:00 PM',
    );

void main() {
  group('evaluateAvailabilityForSlots', () {
    test('available when the day covers every slot', () {
      expect(
        [_monday9to5()]
            .evaluateAvailabilityForSlots([_slot(9, 2), _slot(14, 3)]),
        BodyguardAvailabilityStatus.available,
      );
    });

    test('not available when a slot runs past the shift', () {
      expect(
        [_monday9to5()].evaluateAvailabilityForSlots([_slot(16, 2)]),
        BodyguardAvailabilityStatus.notAvailable,
      );
    });

    test('not available when the slot day is off or has no hours', () {
      expect(
        [_monday9to5(isAvailable: false)]
            .evaluateAvailabilityForSlots([_slot(10, 1)]),
        BodyguardAvailabilityStatus.notAvailable,
      );
      expect(
        [_monday9to5()].evaluateAvailabilityForSlots([_slot(10, 1, day: 8)]),
        BodyguardAvailabilityStatus.notAvailable,
      );
    });

    test('a shift ending 11:59 PM covers a slot ending at midnight', () {
      final evening = UserAvailabilityModel(
        id: 'mon',
        dayOfWeek: _monday,
        isAvailable: true,
        fromTime: '06:00 PM',
        toTime: '11:59 PM',
      );
      expect(
        [evening].evaluateAvailabilityForSlots([_slot(22, 2)]),
        BodyguardAvailabilityStatus.available,
      );
    });

    test('not set when the guard has no hours', () {
      expect(
        <UserAvailabilityModel>[].evaluateAvailabilityForSlots([_slot(9, 1)]),
        BodyguardAvailabilityStatus.notSet,
      );
    });
  });
}
