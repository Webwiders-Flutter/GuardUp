import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/constants/api/json_keys.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';

void main() {
  Map<String, dynamic> payload({double? latitude, double? longitude}) =>
      buildCreateBookingRequest(
        customerId: 'customer',
        bodyguards: const [],
        slots: const [],
        latitude: latitude,
        longitude: longitude,
      ).toJson();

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
