import 'dart:math' as math;

import '/core/config/config.dart';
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

/// A static map picture of a point, from the Google Static Maps API.
extension GeoPointStaticMapX on GeoPoint {
  /// The Static Maps API must be enabled on the app's Google key; without it
  /// the request fails and callers show a placeholder.
  String staticMapUrl({int width = 400, int height = 240, int zoom = 15}) {
    final point =
        '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
    return Uri.https('maps.googleapis.com', '/maps/api/staticmap', {
      'center': point,
      'zoom': '$zoom',
      'size': '${width}x$height',
      'scale': '2',
      'markers': 'color:red|$point',
      'key': AppEnvironment.config.googlePlacesApiKey,
    }).toString();
  }
}
