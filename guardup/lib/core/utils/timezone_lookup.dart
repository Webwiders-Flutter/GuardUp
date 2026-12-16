import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart';

/// IANA time zone at the coordinates, or `null` when it cannot be determined
/// (the database then applies its default).
String? timezoneAt(double? latitude, double? longitude) {
  if (latitude == null || longitude == null) return null;
  final zone = latLngToTimezoneString(latitude, longitude);
  // The package returns "unknown" for points it does not cover.
  return zone.contains('/') ? zone : null;
}
