import '/core/services/location/models/app_location.model.dart';

/// Unit conversions and quality checks for [AppLocation].
extension AppLocationX on AppLocation {
  /// Speed in km/h, or null when the device did not report it.
  double? get speedKmh => speed == null ? null : speed! * 3.6;

  /// Moving faster than [thresholdMps] (default ~2 km/h, filters GPS jitter).
  bool isMoving({double thresholdMps = 0.5}) =>
      speed != null && speed! > thresholdMps;

  /// Accuracy radius within [meters] (false when unknown).
  bool isAccurateWithin(double meters) =>
      accuracy != null && accuracy! <= meters;

  /// How old this fix is.
  Duration get age => DateTime.now().difference(timestamp);
}
