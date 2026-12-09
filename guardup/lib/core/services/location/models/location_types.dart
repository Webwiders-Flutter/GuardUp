import 'package:equatable/equatable.dart';

/// Where the location code reports problems it recovers from. Pass the host
/// app's logger; without one nothing is logged.
typedef LocationLog = void Function(String message, {Object? error});

/// What the user allowed the app to do with location (OS permission only;
/// says nothing about whether GPS is switched on).
enum LocationPermissionLevel {
  /// Not asked yet, or refused once. Asking again shows the system dialog.
  denied,

  /// Refused permanently ("Don't ask again" / iOS after the first refusal).
  /// Only the app settings page can change it.
  deniedForever,

  /// Allowed while the app is in use (foreground).
  whileInUse,

  /// Allowed all the time, including in the background.
  always,

  /// The platform could not tell (web, some older devices).
  unknown;

  bool get isGranted => this == whileInUse || this == always;
  bool get isAlways => this == always;
  bool get isDeniedForever => this == deniedForever;
}

/// Whether location can be read right now: GPS switch + permission together.
/// Use this for UI decisions ("turn on GPS", "allow location", "open settings").
enum LocationAccess {
  /// Location services (GPS) are switched off on the device.
  serviceDisabled,

  /// Permission not granted yet; asking again can still work.
  denied,

  /// Permission permanently refused; send the user to app settings.
  deniedForever,

  /// Ready in the foreground.
  granted,

  /// Ready in the foreground and the background.
  grantedAlways;

  bool get isGranted => this == granted || this == grantedAlways;

  /// Fixed by [GeolocatorLocationService.openLocationSettings].
  bool get needsLocationSettings => this == serviceDisabled;

  /// Fixed by [GeolocatorLocationService.openAppSettings].
  bool get needsAppSettings => this == deniedForever;
}

/// Precise vs approximate location (Android 12+ "Approximate", iOS 14+
/// "Precise Location" switch).
enum LocationPrecision {
  precise,
  approximate;

  bool get isPrecise => this == precise;
}

/// How hard the device works for a fix. Higher = more battery.
enum LocationAccuracyLevel {
  /// ~3 km. Passive: only fixes other apps requested.
  lowest,

  /// ~1 km. Cell / Wi-Fi.
  low,

  /// ~100 m. Balanced.
  medium,

  /// ~10 m. GPS.
  high,

  /// Best the hardware can do.
  best,

  /// Best + extra sensors; for turn-by-turn style tracking.
  bestForNavigation,
}

/// Why a location read failed ([LocationException.reason]).
enum LocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,

  /// Granted only while the app is in use, but "always" is needed. Only the
  /// app settings page can grant it on Android 11+.
  backgroundPermissionRequired,

  /// AndroidManifest.xml / Info.plist is missing the location keys.
  permissionNotConfigured,

  /// Another permission dialog is still open.
  requestInProgress,

  /// No fix within [LocationRequestConfig.timeLimit].
  timeout,

  /// The platform returned an error or no position.
  unavailable,
}

/// Settings for one read ([GeolocatorLocationService.getCurrentLocation]) or a stream
/// ([GeolocatorLocationService.watchLocation]).
class LocationRequestConfig extends Equatable {
  const LocationRequestConfig({
    this.accuracy = LocationAccuracyLevel.high,
    this.distanceFilterMeters = 0,
    this.timeLimit,
    this.interval,
    this.background,
  });

  /// One fresh, precise fix (e.g. "use my current location").
  static const currentFix = LocationRequestConfig(
    timeLimit: Duration(seconds: 15),
  );

  /// Foreground tracking that only reports real movement.
  static const tracking = LocationRequestConfig(
    distanceFilterMeters: 10,
    interval: Duration(seconds: 5),
  );

  final LocationAccuracyLevel accuracy;

  /// Streams only: minimum movement (meters) before a new update. 0 = every update.
  final int distanceFilterMeters;

  /// Give up after this long (throws [LocationFailure.timeout]). Applies to
  /// one-off reads and to the gap between stream updates.
  final Duration? timeLimit;

  /// Android streams: desired time between updates.
  final Duration? interval;

  /// Keep streaming while the app is in the background. Null = foreground only.
  final BackgroundLocationConfig? background;

  LocationRequestConfig copyWith({
    LocationAccuracyLevel? accuracy,
    int? distanceFilterMeters,
    Duration? timeLimit,
    Duration? interval,
    BackgroundLocationConfig? background,
  }) => LocationRequestConfig(
    accuracy: accuracy ?? this.accuracy,
    distanceFilterMeters: distanceFilterMeters ?? this.distanceFilterMeters,
    timeLimit: timeLimit ?? this.timeLimit,
    interval: interval ?? this.interval,
    background: background ?? this.background,
  );

  @override
  List<Object?> get props => [
    accuracy,
    distanceFilterMeters,
    timeLimit,
    interval,
    background,
  ];
}

/// Background streaming. Needs [LocationPermissionLevel.always] plus platform
/// setup: Android `ACCESS_BACKGROUND_LOCATION` + `FOREGROUND_SERVICE_LOCATION`,
/// iOS `UIBackgroundModes: location`. See documentation/location_service.md.
class BackgroundLocationConfig extends Equatable {
  const BackgroundLocationConfig({
    required this.notificationTitle,
    required this.notificationText,
    this.showIosIndicator = true,
  });

  /// Android: the ongoing notification the OS requires while tracking.
  /// Pass localized text.
  final String notificationTitle;
  final String notificationText;

  /// iOS: show the blue status-bar pill while tracking in the background.
  final bool showIosIndicator;

  @override
  List<Object?> get props => [
    notificationTitle,
    notificationText,
    showIosIndicator,
  ];
}
