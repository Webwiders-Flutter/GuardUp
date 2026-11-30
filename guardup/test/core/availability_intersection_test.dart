import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/utils/availability_intersection.dart';
import 'package:guardup/features/body_guard/data/enums/week_day.enum.dart';
import 'package:guardup/features/body_guard/data/models/user_availability.model.dart';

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
}
