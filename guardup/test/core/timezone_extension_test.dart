import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/timezone.extension.dart';

void main() {
  // 2026-12-20 20:00 UTC.
  final instant = DateTime.utc(2026, 12, 20, 20);

  test('today is the calendar day on the company clock', () {
    // Kolkata (+5:30) is already on the 21st, New York (-5) is still on the 20th.
    expect('Asia/Kolkata'.todayIn(instant), DateTime(2026, 12, 21));
    expect('America/New_York'.todayIn(instant), DateTime(2026, 12, 20));
    expect('Europe/London'.todayIn(instant), DateTime(2026, 12, 20));
  });

  test('a missing or unknown zone falls back to the phone day', () {
    final local = instant.toLocal();
    final expected = DateTime(local.year, local.month, local.day);
    expect(null.todayIn(instant), expected);
    expect('Not/AZone'.todayIn(instant), expected);
  });

  test('label shows the offset on the given date', () {
    expect(
      'Asia/Kolkata'.timezoneLabelAt(DateTime(2026, 12, 20)),
      'GMT+5:30 · Kolkata',
    );
    expect(
      'Europe/London'.timezoneLabelAt(DateTime(2026, 7, 1)),
      'GMT+1 · London',
    );
    expect('Not/AZone'.timezoneLabelAt(DateTime(2026, 7, 1)), isNull);
  });
}
