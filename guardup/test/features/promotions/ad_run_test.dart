import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/promotions/data/models/ad_run.model.dart';

void main() {
  DateTime day(int d) => DateTime(2026, 12, d);
  final runs = [(start: day(10), end: day(12)), (start: day(20), end: day(21))];

  test('both ends of a run are taken', () {
    expect(runs.isTaken(day(10)), isTrue);
    expect(runs.isTaken(day(12)), isTrue);
    expect(runs.isTaken(day(13)), isFalse);
    expect(runs.overlaps(day(13), day(19)), isFalse);
    expect(runs.overlaps(day(9), day(22)), isTrue);
  });

  test('finds the free days around runs', () {
    expect(runs.firstFreeDay(day(10), day(30)), day(13));
    expect(runs.firstFreeDay(day(10), day(12)), isNull);
    expect(runs.lastFreeEnd(day(13), day(30)), day(19));
    expect(runs.lastFreeEnd(day(22), day(30)), day(30));
  });
}
