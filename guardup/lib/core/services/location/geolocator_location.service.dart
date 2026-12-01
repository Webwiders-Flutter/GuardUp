import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '/core/logger/app_logger.dart';
import 'location.service.dart';

/// [LocationService] backed by the `geolocator` plugin.
///
/// Plugin types never leave this file: callers get [AppLocation],
/// [LocationPermissionLevel], [LocationAccess] and [LocationException].
final class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  static const _tag = 'LocationService';

  // ---------------------------------------------------------------------------
  // STATUS
  // ---------------------------------------------------------------------------

  @override
  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();

  @override
  Stream<bool> watchServiceEnabled() => Geolocator.getServiceStatusStream()
      .map((status) => status == ServiceStatus.enabled)
      .distinct();

  @override
  Future<LocationPermissionLevel> checkPermission() async =>
      _level(await Geolocator.checkPermission());

  @override
  Future<LocationAccess> checkAccess() async {
    if (!await isServiceEnabled()) return LocationAccess.serviceDisabled;
    return _access(await checkPermission());
  }

  @override
  Future<LocationPrecision> checkPrecision() async =>
      _precision(await Geolocator.getLocationAccuracy());

  // ---------------------------------------------------------------------------
  // REQUESTS
  // ---------------------------------------------------------------------------

  @override
  Future<LocationPermissionLevel> requestPermission() async {
    try {
      return _level(await Geolocator.requestPermission());
    } on Exception catch (e, st) {
      throw _failure(e, st);
    }
  }

  @override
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

  @override
  Future<LocationPrecision> requestPrecise({required String purposeKey}) async {
    try {
      return _precision(
        await Geolocator.requestTemporaryFullAccuracy(purposeKey: purposeKey),
      );
    } on Exception catch (e, st) {
      throw _failure(e, st);
    }
  }

  @override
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

  // ---------------------------------------------------------------------------
  // SETTINGS
  // ---------------------------------------------------------------------------

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  // ---------------------------------------------------------------------------
  // POSITION
  // ---------------------------------------------------------------------------

  @override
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

  @override
  Future<AppLocation?> getLastKnownLocation() async {
    if (!(await checkPermission()).isGranted) return null;
    try {
      final position = await Geolocator.getLastKnownPosition();
      return position == null ? null : _location(position);
    } on Exception catch (e) {
      // A missing cache is not an error for callers: they fall back to a fix.
      AppLogger.w('getLastKnownLocation failed: $e', tag: _tag);
      return null;
    }
  }

  @override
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

  @override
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

  @override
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

  @override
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
    AppLogger.e('Location failed: $reason', tag: _tag, error: e);
    return LocationException(reason, raw: e, stackTrace: st);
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
