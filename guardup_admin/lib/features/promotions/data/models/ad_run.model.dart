/// The days one advertisement runs, both inclusive.
typedef AdRun = ({DateTime start, DateTime end});

/// Days a company has already taken: its advertisements must not share one.
extension AdRunsX on List<AdRun> {
  bool overlaps(DateTime start, DateTime end) =>
      any((run) => !run.start.isAfter(end) && !run.end.isBefore(start));

  bool isTaken(DateTime day) => overlaps(day, day);

  /// The first free day from [from] to [last], or `null` when all are taken.
  DateTime? firstFreeDay(DateTime from, DateTime last) {
    for (
      var day = from;
      !day.isAfter(last);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      if (!isTaken(day)) return day;
    }
    return null;
  }

  /// The latest day a run starting on the free day [start] can end, at most
  /// [last].
  DateTime lastFreeEnd(DateTime start, DateTime last) {
    var end = last;
    for (final run in this) {
      if (!run.start.isAfter(start)) continue;
      final before = DateTime(
        run.start.year,
        run.start.month,
        run.start.day - 1,
      );
      if (before.isBefore(end)) end = before;
    }
    return end;
  }
}
