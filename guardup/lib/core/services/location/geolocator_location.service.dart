import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'location_exception.dart';
import 'models/app_location.model.dart';
import 'models/location_types.dart';

export 'location_exception.dart';
export 'models/app_location.model.dart';
export 'models/location_types.dart';

/// Device location through the `geolocator` plugin: GPS switch, permissions,
/// one-off fixes and live tracking. Registered in `core/di/injection_container.dart`;
/// state holders take it through their constructor, widgets never call it.
///
/// Plugin types never leave this file: callers get [AppLocation],
/// [LocationPermissionLevel], [LocationAccess] and [LocationException].
/// Imports nothing from the host app, so the folder can be reused elsewhere.
class GeolocatorLocationService {
  const GeolocatorLocationService({this.log});

  /// Optional hook for recovered problems.
  final LocationLog? log;

  // ---------------------------------------------------------------------------
  // STATUS
  // ---------------------------------------------------------------------------

  /// Whether location services (GPS) are switched on.
  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();

  /// Emits when the user toggles location services (GPS) on or off.
  /// Not supported on web.
  Stream<bool> watchServiceEnabled() => Geolocator.getServiceStatusStream()
      .map((status) => status == ServiceStatus.enabled)
      .distinct();

  /// The current permission, without asking.
  Future<LocationPermissionLevel> checkPermission() async =>
      _level(await Geolocator.checkPermission());

  /// GPS switch + permission in one answer.
  Future<LocationAccess> checkAccess() async {
    if (!await isServiceEnabled()) return LocationAccess.serviceDisabled;
    return _access(await checkPermission());
  }

  /// Precise or approximate, as allowed by the user.
  Future<LocationPrecision> checkPrecision() async =>
      _precision(await Geolocator.getLocationAccuracy());

  // ---------------------------------------------------------------------------
  // REQUESTS
  // ---------------------------------------------------------------------------

  /// Asks for foreground ("while in use") permission. Returns the result
  /// without a dialog when it is already granted or permanently denied.
  ///
  /// Throws [LocationException] with [LocationFailure.permissionNotConfigured]
  /// or [LocationFailure.requestInProgress].
  Future<LocationPermissionLevel> requestPermission() async {
    try {
      return _level(await Geolocator.requestPermission());
    } on Exception catch (e, st) {
      throw _failure(e, st);
    }
  }

  /// Asks for background ("always") permission, getting foreground permission
  /// first when needed (both platforms require that order).
  ///
  /// - iOS shows the "Change to Always Allow" prompt once; later calls return
  ///   the current level.
  /// - Android 11+ shows no dialog for "always": it may return
  ///   [LocationPermissionLevel.whileInUse], and the user has to pick
  ///   "Allow all the time" in [openAppSettings].
  ///
  /// Needs the background setup in documentation/location_service.md.
  Future<LocationPermissionLevel> requestAlwaysPermission() async {
    var level = await checkPermission();
    if (level.isAlways || level.isDeniedForever) return level;

    // Both platforms only offer "always" after "while in use".
    if (!level.isGranted) {
      level = await requestPermission();
      if (!level.isGranted || level.isAlways) return level;
    }
    return requestPermission();
  }

  /// iOS 14+: asks for precise location once, when the user chose
  /// approximate. [purposeKey] must exist in Info.plist
  /// `NSLocationTemporaryUsageDescriptionDictionary`. Other platforms return
  /// the current precision.
  Future<LocationPrecision> requestPrecise({required String purposeKey}) async {
    try {
      return _precision(
        await Geolocator.requestTemporaryFullAccuracy(purposeKey: purposeKey),
      );
    } on Exception catch (e, st) {
      throw _failure(e, st);
    }
  }

  /// The whole "can I read location?" flow: checks the GPS switch, asks for
  /// permission when it can still be asked ([request] `true`), and asks for
  /// "always" when [always] is `true`.
  ///
  /// Never throws for a refusal; read the returned [LocationAccess].
  Future<LocationAccess> ensureAccess({
    bool always = false,
    bool request = true,
  }) async {
    if (!await isServiceEnabled()) return LocationAccess.serviceDisabled;

    var level = await checkPermission();
    if (request) {
      if (level == LocationPermissionLevel.denied ||
          level == LocationPermissionLevel.unknown) {
        level = await requestPermission();
      }
      if (always && level == LocationPermissionLevel.whileInUse) {
        level = await requestAlwaysPermission();
      }
    }
    return _access(level);
  }

  /// Like [ensureAccess] with `always: true`, but throws unless location can
  /// be read in the background too: GPS on and "always" permission.
  ///
  /// Throws [LocationException]: [LocationFailure.serviceDisabled],
  /// [LocationFailure.permissionDenied], [LocationFailure.permissionDeniedForever]
  /// or [LocationFailure.backgroundPermissionRequired] (only "while in use").
  Future<void> ensureAlwaysAccess() async {
    final access = await ensureAccess(always: true);
    if (access == LocationAccess.granted) {
      throw const LocationException(
        LocationFailure.backgroundPermissionRequired,
      );
    }
    _throwUnlessGranted(access);
  }

  // ---------------------------------------------------------------------------
  // SETTINGS
  // ---------------------------------------------------------------------------

  /// Opens the device location (GPS) settings. Returns whether it opened.
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  /// Opens this app's settings page (permissions). Returns whether it opened.
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  // ---------------------------------------------------------------------------
  // POSITION
  // ---------------------------------------------------------------------------

  /// A fresh fix. Checks access first (asks for permission when it can).
  ///
  /// Throws [LocationException] (service disabled, denied, timeout, …).
  Future<AppLocation> getCurrentLocation({
    LocationRequestConfig config = LocationRequestConfig.currentFix,
  }) async {
    _throwUnlessGranted(await ensureAccess());
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: _settings(config),
      );
      return _location(position);
    } on Exception catch (e, st) {
      throw _failure(e, st);
    }
  }

  /// The last fix the device cached, instantly and without GPS. Can be old or
  /// `null`. Never asks for permission (returns `null` when not granted).
  Future<AppLocation?> getLastKnownLocation() async {
    if (!(await checkPermission()).isGranted) return null;
    try {
      final position = await Geolocator.getLastKnownPosition();
      return position == null ? null : _location(position);
    } on Exception catch (e) {
      // A missing cache is not an error for callers: they fall back to a fix.
      log?.call('getLastKnownLocation failed', error: e);
      return null;
    }
  }

  /// The cached fix when it is newer than [maxAge] (and, when given, at
  /// least as accurate as [maxAccuracyMeters]); otherwise a fresh fix.
  /// Fast for screens that only need an approximate position.
  ///
  /// Throws like [getCurrentLocation].
  Future<AppLocation> getBestLocation({
    Duration maxAge = const Duration(minutes: 2),
    double? maxAccuracyMeters,
    LocationRequestConfig config = LocationRequestConfig.currentFix,
  }) async {
    final cached = await getLastKnownLocation();
    if (cached != null) {
      final fresh = DateTime.now().difference(cached.timestamp) <= maxAge;
      final accurate =
          maxAccuracyMeters == null ||
          (cached.accuracy != null && cached.accuracy! <= maxAccuracyMeters);
      if (fresh && accurate) return cached;
    }
    return getCurrentLocation(config: config);
  }

  /// Live fixes. Access must be granted first ([ensureAccess]); errors arrive
  /// on the stream as [LocationException]. Cancel the subscription to stop
  /// (and to remove the Android background notification).
  Stream<AppLocation> watchLocation({
    LocationRequestConfig config = LocationRequestConfig.tracking,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: _settings(config),
    ).transform(
      StreamTransformer<Position, AppLocation>.fromHandlers(
        handleData: (position, sink) => sink.add(_location(position)),
        handleError: (error, st, sink) =>
            sink.addError(error is Exception ? _failure(error, st) : error, st),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // GEOMETRY
  // ---------------------------------------------------------------------------

  /// Straight-line distance in meters.
  double distanceBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) => Geolocator.distanceBetween(
    startLatitude,
    startLongitude,
    endLatitude,
    endLongitude,
  );

  /// Initial bearing in degrees (-180…180) from start to end.
  double bearingBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) => Geolocator.bearingBetween(
    startLatitude,
    startLongitude,
    endLatitude,
    endLongitude,
  );

  // ---------------------------------------------------------------------------
  // MAPPING
  // ---------------------------------------------------------------------------

  void _throwUnlessGranted(LocationAccess access) {
    final reason = switch (access) {
      LocationAccess.granted || LocationAccess.grantedAlways => null,
      LocationAccess.serviceDisabled => LocationFailure.serviceDisabled,
      LocationAccess.denied => LocationFailure.permissionDenied,
      LocationAccess.deniedForever => LocationFailure.permissionDeniedForever,
    };
    if (reason != null) throw LocationException(reason);
  }

  LocationException _failure(Exception e, StackTrace st) {
    if (e is LocationException) return e;
    final reason = switch (e) {
      LocationServiceDisabledException() => LocationFailure.serviceDisabled,
      PermissionDeniedException() => LocationFailure.permissionDenied,
      PermissionDefinitionsNotFoundException() =>
        LocationFailure.permissionNotConfigured,
      PermissionRequestInProgressException() =>
        LocationFailure.requestInProgress,
      TimeoutException() => LocationFailure.timeout,
      _ => LocationFailure.unavailable,
    };
    log?.call('Location failed: $reason', error: e);
    return LocationException(reason, cause: e, stackTrace: st);
  }

  static LocationPermissionLevel _level(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.denied => LocationPermissionLevel.denied,
        LocationPermission.deniedForever =>
          LocationPermissionLevel.deniedForever,
        LocationPermission.whileInUse => LocationPermissionLevel.whileInUse,
        LocationPermission.always => LocationPermissionLevel.always,
        LocationPermission.unableToDetermine => LocationPermissionLevel.unknown,
      };

  static LocationAccess _access(LocationPermissionLevel level) =>
      switch (level) {
        LocationPermissionLevel.always => LocationAccess.grantedAlways,
        LocationPermissionLevel.whileInUse => LocationAccess.granted,
        LocationPermissionLevel.deniedForever => LocationAccess.deniedForever,
        LocationPermissionLevel.denied ||
        LocationPermissionLevel.unknown => LocationAccess.denied,
      };

  static LocationPrecision _precision(LocationAccuracyStatus status) =>
      status == LocationAccuracyStatus.reduced
      ? LocationPrecision.approximate
      : LocationPrecision.precise;

  static LocationAccuracy _accuracy(LocationAccuracyLevel level) =>
      switch (level) {
        LocationAccuracyLevel.lowest => LocationAccuracy.lowest,
        LocationAccuracyLevel.low => LocationAccuracy.low,
        LocationAccuracyLevel.medium => LocationAccuracy.medium,
        LocationAccuracyLevel.high => LocationAccuracy.high,
        LocationAccuracyLevel.best => LocationAccuracy.best,
        LocationAccuracyLevel.bestForNavigation =>
          LocationAccuracy.bestForNavigation,
      };

  static LocationSettings _settings(LocationRequestConfig config) {
    final accuracy = _accuracy(config.accuracy);
    final background = config.background;

    if (kIsWeb) {
      return LocationSettings(
        accuracy: accuracy,
        distanceFilter: config.distanceFilterMeters,
        timeLimit: config.timeLimit,
      );
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        accuracy: accuracy,
        distanceFilter: config.distanceFilterMeters,
        timeLimit: config.timeLimit,
        intervalDuration: config.interval,
        foregroundNotificationConfig: background == null
            ? null
            : ForegroundNotificationConfig(
                notificationTitle: background.notificationTitle,
                notificationText: background.notificationText,
                setOngoing: true,
                enableWakeLock: true,
              ),
      ),
      TargetPlatform.iOS || TargetPlatform.macOS => AppleSettings(
        accuracy: accuracy,
        distanceFilter: config.distanceFilterMeters,
        timeLimit: config.timeLimit,
        // The plugin defaults this to true, which crashes iOS unless
        // UIBackgroundModes contains `location`. Opt in only on request.
        allowBackgroundLocationUpdates: background != null,
        showBackgroundLocationIndicator: background?.showIosIndicator ?? false,
      ),
      _ => LocationSettings(
        accuracy: accuracy,
        distanceFilter: config.distanceFilterMeters,
        timeLimit: config.timeLimit,
      ),
    };
  }

  static AppLocation _location(Position p) => AppLocation(
    latitude: p.latitude,
    longitude: p.longitude,
    timestamp: p.timestamp,
    accuracy: p.hasAccuracy ? p.accuracy : null,
    altitude: p.hasAltitude ? p.altitude : null,
    altitudeAccuracy: p.hasAltitudeAccuracy ? p.altitudeAccuracy : null,
    speed: p.hasSpeed && p.speed >= 0 ? p.speed : null,
    speedAccuracy: p.hasSpeedAccuracy ? p.speedAccuracy : null,
    heading: p.hasHeading && p.heading >= 0 ? p.heading : null,
    headingAccuracy: p.hasHeadingAccuracy ? p.headingAccuracy : null,
    floor: p.floor,
    isMocked: p.isMocked,
  );
}
