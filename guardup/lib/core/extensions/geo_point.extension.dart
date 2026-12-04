import 'dart:math' as math;

import '/shared/models/geo_point.model.dart';

/// Client-side geometry for [GeoPoint].
extension GeoPointX on GeoPoint {
  static const _earthRadiusKm = 6371.0088;

  /// Great-circle (haversine) distance to [other] in kilometres.
  double distanceKmTo(GeoPoint other) {
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(other.latitude - latitude);
    final dLng = rad(other.longitude - longitude);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(latitude)) *
            math.cos(rad(other.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadiusKm * math.asin(math.min(1, math.sqrt(a)));
  }
}

/// Display helper for a distance in kilometres.
extension DistanceKmFormatX on double {
  /// `0.4` → `<1`, `3.24` → `3.2`, `18.6` → `19` (number only, no unit).
  String get toDistanceKmText {
    if (this < 1) return '<1';
    if (this < 10) return toStringAsFixed(1);
    return toStringAsFixed(0);
  }
}
