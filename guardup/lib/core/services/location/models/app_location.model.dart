import 'package:equatable/equatable.dart';

/// One location fix, independent of the location plugin.
///
/// Optional readings are `null` when the device did not report them (instead
/// of the plugin's `0.0`), so "standing still" and "unknown" stay different.
/// Units: meters, meters/second, degrees. Display helpers (km/h, …) live in
/// `core/extensions/app_location.extension.dart`.
class AppLocation extends Equatable {
  const AppLocation({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.accuracy,
    this.altitude,
    this.altitudeAccuracy,
    this.speed,
    this.speedAccuracy,
    this.heading,
    this.headingAccuracy,
    this.floor,
    this.isMocked = false,
  });

  final double latitude;
  final double longitude;

  /// When the fix was taken (device clock).
  final DateTime timestamp;

  /// Horizontal accuracy radius, meters (68% confidence).
  final double? accuracy;

  /// Meters above the WGS84 ellipsoid.
  final double? altitude;
  final double? altitudeAccuracy;

  /// Ground speed, meters/second.
  final double? speed;
  final double? speedAccuracy;

  /// Direction of travel, degrees clockwise from true north (0–360).
  final double? heading;
  final double? headingAccuracy;

  /// Building floor (iOS only).
  final int? floor;

  /// Android: produced by a mock-location app (developer options).
  final bool isMocked;

  @override
  List<Object?> get props => [
    latitude,
    longitude,
    timestamp,
    accuracy,
    altitude,
    altitudeAccuracy,
    speed,
    speedAccuracy,
    heading,
    headingAccuracy,
    floor,
    isMocked,
  ];
}
