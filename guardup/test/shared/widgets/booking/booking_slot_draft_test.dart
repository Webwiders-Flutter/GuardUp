import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/shared/widgets/booking/booking_slot_draft.dart';

BookingSlotDraft _slot(int day, int hour, int hours) => BookingSlotDraft(
  date: DateTime(2026, 12, day),
  startTime: TimeOfDay(hour: hour, minute: 0),
  durationHours: hours,
);

void main() {
  group('BookingSlotDraft.mergeContiguous', () {
    test('merges a slot added right after an existing one', () {
      final result = BookingSlotDraft.mergeContiguous([
        _slot(5, 13, 1),
        _slot(5, 14, 1),
      ]);
      expect(result, hasLength(1));
      expect(result.single.startTime, const TimeOfDay(hour: 13, minute: 0));
      expect(result.single.durationHours, 2);
    });

    test('merges a slot added right before an existing one', () {
      final result = BookingSlotDraft.mergeContiguous([
        _slot(5, 14, 2),
        _slot(5, 12, 2),
      ]);
      expect(result, hasLength(1));
      expect(result.single.startTime, const TimeOfDay(hour: 12, minute: 0));
      expect(result.single.durationHours, 4);
    });

    test('bridges two slots when the gap between them is filled', () {
      final result = BookingSlotDraft.mergeContiguous([
        _slot(5, 9, 1),
        _slot(5, 11, 1),
        _slot(5, 10, 1),
      ]);
      expect(result, hasLength(1));
      expect(result.single.startTime, const TimeOfDay(hour: 9, minute: 0));
      expect(result.single.durationHours, 3);
    });

    test('keeps slots with a gap or on different days separate', () {
      final result = BookingSlotDraft.mergeContiguous([
        _slot(5, 9, 1),
        _slot(5, 11, 1),
        _slot(6, 10, 1),
      ]);
      expect(result, hasLength(3));
    });
  });
}
