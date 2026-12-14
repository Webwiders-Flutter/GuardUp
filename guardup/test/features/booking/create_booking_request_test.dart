import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/api/json_keys.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/booking/data/models/booking_period.model.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';

void main() {
  Map<String, dynamic> payload({double? latitude, double? longitude}) =>
      buildCreateBookingRequest(
        customerId: 'customer',
        bodyguards: const [],
        period: BookingPeriod(
          startDate: DateTime(2026, 12, 14),
          endDate: DateTime(2026, 12, 20),
          startHour: 9,
          endHour: 17,
        ),
        latitude: latitude,
        longitude: longitude,
      ).toJson();

  group('daily window', () {
    CreateBookingRequest request(int startHour, int endHour) =>
        buildCreateBookingRequest(
          customerId: 'customer',
          bodyguards: const [
            BodyGuardModel(id: 'a', hourlyRate: 20),
            BodyGuardModel(id: 'b', hourlyRate: 30),
          ],
          period: BookingPeriod(
            startDate: DateTime(2026, 12, 14),
            endDate: DateTime(2026, 12, 20),
            startHour: startHour,
            endHour: endHour,
          ),
          taxPercent: 10,
        );

    test('charges every day of the range', () {
      final day = request(9, 17);

      expect(day.calculatedDuration, 56);
      expect(day.subtotalAmount, 56 * 50);
      expect(day.totalAmount, closeTo(56 * 50 * 1.1, 0.001));
    });

    test('saves one row per guard and day', () {
      final rows = request(9, 17).slots;

      expect(rows, hasLength(14));
      final last = rows.last.toJson('booking');
      expect(last[JsonKeys.startDate], '2026-12-20');
      expect(last[JsonKeys.endDate], '2026-12-20');
      expect(last[JsonKeys.startTime], '09:00:00');
      expect(last[JsonKeys.endTime], '17:00:00');
      expect(last[JsonKeys.hours], 8);
    });

    test('ends a night shift on the next day', () {
      final night = request(22, 6).slots.first.toJson('booking');

      expect(night[JsonKeys.startDate], '2026-12-14');
      expect(night[JsonKeys.endDate], '2026-12-15');
      expect(night[JsonKeys.hours], 8);
    });
  });

  group('booking time zone', () {
    test('comes from the booking location', () {
      expect(
        payload(latitude: 28.6139, longitude: 77.2090)[JsonKeys.timezone],
        anyOf('Asia/Kolkata', 'Asia/Calcutta'),
      );
      expect(
        payload(latitude: 51.5074, longitude: -0.1278)[JsonKeys.timezone],
        'Europe/London',
      );
      expect(
        payload(latitude: 40.7128, longitude: -74.0060)[JsonKeys.timezone],
        'America/New_York',
      );
    });

    test('is left to the database default without coordinates', () {
      expect(payload().containsKey(JsonKeys.timezone), isFalse);
    });
  });
}
