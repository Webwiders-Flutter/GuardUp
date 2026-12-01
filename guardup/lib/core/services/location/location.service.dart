import 'location_exception.dart';
import 'models/app_location.model.dart';
import 'models/location_types.dart';

export 'location_exception.dart';
export 'models/app_location.model.dart';
export 'models/location_types.dart';

/// Device location: GPS switch, permissions, one-off fixes and live tracking.
///
/// Implemented by `GeolocatorLocationService`; registered in
/// `core/di/injection_container.dart`. State holders take it through their
/// constructor (mock it in tests); widgets never call it directly.
///
/// Typical flows:
/// ```dart
/// // "Use my current location"
/// final access = await location.ensureAccess();
/// if (access.isGranted) {
///   final here = await location.getCurrentLocation();
/// } else if (access.needsLocationSettings) {
///   await location.openLocationSettings();
/// } else if (access.needsAppSettings) {
///   await location.openAppSettings();
/// }
///
/// // Live tracking (foreground)
/// final sub = location.watchLocation(config: LocationRequestConfig.tracking)
///     .listen(onFix, onError: onLocationError);
/// ```
abstract interface class LocationService {
  // ---------------------------------------------------------------------------
  // STATUS (never shows a dialog)
  // ---------------------------------------------------------------------------

  /// Whether location services (GPS) are switched on.
  Future<bool> isServiceEnabled();

  /// Emits when the user toggles location services (GPS) on or off.
  /// Not supported on web.
  Stream<bool> watchServiceEnabled();

  /// The current permission, without asking.
  Future<LocationPermissionLevel> checkPermission();

  /// GPS switch + permission in one answer.
  Future<LocationAccess> checkAccess();

  /// Precise or approximate, as allowed by the user.
  Future<LocationPrecision> checkPrecision();

  // ---------------------------------------------------------------------------
  // REQUESTS (may show a system dialog)
  // ---------------------------------------------------------------------------

  /// Asks for foreground ("while in use") permission. Returns the result
  /// without a dialog when it is already granted or permanently denied.
  ///
  /// Throws [LocationException] with [LocationFailure.permissionNotConfigured]
  /// or [LocationFailure.requestInProgress].
  Future<LocationPermissionLevel> requestPermission();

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
  Future<LocationPermissionLevel> requestAlwaysPermission();

  /// iOS 14+: asks for precise location once, when the user chose
  /// approximate. [purposeKey] must exist in Info.plist
  /// `NSLocationTemporaryUsageDescriptionDictionary`. Other platforms return
  /// the current precision.
  Future<LocationPrecision> requestPrecise({required String purposeKey});

  /// The whole "can I read location?" flow: checks the GPS switch, asks for
  /// permission when it can still be asked ([request] `true`), and asks for
  /// "always" when [always] is `true`.
  ///
  /// Never throws for a refusal; read the returned [LocationAccess].
  Future<LocationAccess> ensureAccess({
    bool always = false,
    bool request = true,
  });

  // ---------------------------------------------------------------------------
  // SETTINGS
  // ---------------------------------------------------------------------------

  /// Opens the device location (GPS) settings. Returns whether it opened.
  Future<bool> openLocationSettings();

  /// Opens this app's settings page (permissions). Returns whether it opened.
  Future<bool> openAppSettings();

  // ---------------------------------------------------------------------------
  // POSITION
  // ---------------------------------------------------------------------------

  /// A fresh fix. Checks access first (asks for permission when it can).
  ///
  /// Throws [LocationException] (service disabled, denied, timeout, …).
  Future<AppLocation> getCurrentLocation({
    LocationRequestConfig config = LocationRequestConfig.currentFix,
  });

  /// The last fix the device cached, instantly and without GPS. Can be old or
  /// `null`. Never asks for permission (returns `null` when not granted).
  Future<AppLocation?> getLastKnownLocation();

  /// The cached fix when it is newer than [maxAge] (and, when given, at
  /// least as accurate as [maxAccuracyMeters]); otherwise a fresh fix.
  /// Fast for screens that only need an approximate position.
  ///
  /// Throws like [getCurrentLocation].
  Future<AppLocation> getBestLocation({
    Duration maxAge = const Duration(minutes: 2),
    double? maxAccuracyMeters,
    LocationRequestConfig config = LocationRequestConfig.currentFix,
  });

  /// Live fixes. Access must be granted first ([ensureAccess]); errors arrive
  /// on the stream as [LocationException]. Cancel the subscription to stop
  /// (and to remove the Android background notification).
  Stream<AppLocation> watchLocation({
    LocationRequestConfig config = LocationRequestConfig.tracking,
  });

  // ---------------------------------------------------------------------------
  // GEOMETRY (pure, no permission needed)
  // ---------------------------------------------------------------------------

  /// Straight-line distance in meters.
  double distanceBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  );

  /// Initial bearing in degrees (-180…180) from start to end.
  double bearingBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  );
}
