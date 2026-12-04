import 'package:equatable/equatable.dart';

/// A latitude / longitude pair (WGS84 degrees).
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// `lat,lng` for the `x-search-origin` header (`ApiHeaders.searchOrigin`).
  String toHeaderValue() =>
      '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';

  @override
  List<Object?> get props => [latitude, longitude];
}

/// A named place the user picked (e.g. a service area in search).
class GeoPlace extends Equatable {
  const GeoPlace({required this.label, required this.point});

  /// Address as shown to the user.
  final String label;
  final GeoPoint point;

  @override
  List<Object?> get props => [label, point];
}
