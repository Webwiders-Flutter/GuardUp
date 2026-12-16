import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

bool _timezonesLoaded = false;

/// Display helpers for an IANA time zone name (e.g. `Asia/Kolkata`).
extension TimezoneLabelX on String {
  /// "GMT+5:30 · Kolkata": the zone's offset on [wallClock] (so daylight saving
  /// is right for that date) and its city. `null` for a name the database does
  /// not know.
  String? timezoneLabelAt(DateTime wallClock) {
    if (!_timezonesLoaded) {
      tz_data.initializeTimeZones();
      _timezonesLoaded = true;
    }
    final tz.Location location;
    try {
      location = tz.getLocation(this);
    } on tz.LocationNotFoundException {
      return null;
    }
    final offset = tz.TZDateTime(
      location,
      wallClock.year,
      wallClock.month,
      wallClock.day,
      wallClock.hour,
      wallClock.minute,
    ).timeZoneOffset;
    final minutes = offset.inMinutes.abs();
    final sign = offset.isNegative ? '-' : '+';
    final remainder = minutes % 60;
    final time =
        '${minutes ~/ 60}${remainder == 0 ? '' : ':${remainder.toString().padLeft(2, '0')}'}';
    final city = split('/').last.replaceAll('_', ' ');
    return 'GMT$sign$time · $city';
  }
}

/// "Today" on a company's clock.
extension TimezoneTodayX on String? {
  /// The calendar day it is now in this zone, as a date at midnight. The
  /// phone's own day when the zone is missing or unknown.
  DateTime todayIn([DateTime? now]) {
    final instant = now ?? DateTime.now();
    final name = this;
    if (name != null) {
      if (!_timezonesLoaded) {
        tz_data.initializeTimeZones();
        _timezonesLoaded = true;
      }
      try {
        final local = tz.TZDateTime.from(instant, tz.getLocation(name));
        return DateTime(local.year, local.month, local.day);
      } on tz.LocationNotFoundException {
        // Falls through to the phone's day.
      }
    }
    final local = instant.toLocal();
    return DateTime(local.year, local.month, local.day);
  }
}
