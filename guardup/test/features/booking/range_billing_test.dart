import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/booking/data/models/billing_window.model.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/booking_slot.model.dart';
import 'package:guardup/features/booking/presentation/widgets/range_billing_sheet.widget.dart';

void main() {
  final window = BillingWindow(
    start: DateTime(2026, 12, 14, 10),
    end: DateTime(2026, 12, 14, 18),
    minutes: 480,
  );

  test('billing windows survive the slot JSON', () {
    final slot = BookingSlotModel.fromJson({
      'id': 's',
      'booking_id': 'b',
      'bodyguard_id': 'g',
      'start_date': '2026-12-14',
      'end_date': '2026-12-16',
      'start_time': '08:00:00',
      'end_time': '20:00:00',
      'hours': 8,
      'billing_windows': [window.toJson()],
    });

    expect(slot.billingWindows, [window]);
    expect(slot.billingWindows.billedHours, 8);
  });

  test('slots from before the windows were stored have none', () {
    final slot = BookingSlotModel.fromJson({
      'id': 's',
      'booking_id': 'b',
      'start_date': '2026-12-14',
      'end_date': '2026-12-14',
      'start_time': '08:00:00',
      'end_time': '20:00:00',
    });

    expect(slot.billingWindows, isEmpty);
  });

  BookingModel booking(List<BookingSlotModel> slots) => BookingModel(
    id: 'b',
    bookingNumber: 'BK-1',
    customerId: 'c',
    bodyguardIds: const ['g1', 'g2'],
    hourlyRates: const [20, 30],
    createdAt: DateTime(2026, 12, 1),
    bodyguards: const [
      BodyGuardModel(id: 'g1', name: 'Alex'),
      BodyGuardModel(id: 'g2', name: 'Sam'),
    ],
    slots: slots,
  );

  BookingSlotModel slot(String guard, List<BillingWindow> windows) =>
      BookingSlotModel(
        id: 's$guard',
        bookingId: 'b',
        bodyguardId: guard,
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 16),
        startTime: const TimeOfDay(hour: 8, minute: 0),
        endTime: const TimeOfDay(hour: 20, minute: 0),
        billingWindows: windows,
      );

  test('billingOf lists each guard with name, rate and windows', () {
    final result = billingOf(
      booking([
        slot('g1', [window]),
        slot('g2', [window]),
      ]),
    )!;

    expect(result.start, DateTime(2026, 12, 14, 8));
    expect(result.end, DateTime(2026, 12, 16, 20));
    expect(result.entries.map((e) => (e.name, e.rate)), [
      ('Alex', 20.0),
      ('Sam', 30.0),
    ]);
  });

  test('billingOf is null when nothing was stored', () {
    expect(billingOf(booking([slot('g1', const [])])), isNull);
  });
}
