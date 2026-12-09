import 'package:geolocator/geolocator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// One position fix from the device.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracy,
  });

  final double latitude;
  final double longitude;
  final double? accuracy;
}

/// Whether the browser lets the page read the location.
enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

/// The device location as the browser exposes it (`navigator.geolocation`),
/// plus keeping the screen on. Plugin types stay inside this file.
class BrowserLocationService {
  const BrowserLocationService();

  /// Asks for permission when it can still be asked. Call it from a tap: the
  /// browser only shows the prompt after a user gesture.
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.always ||
      LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  /// Live fixes while the tab is open.
  Stream<LocationFix> watch() =>
      Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).map(
        (p) => LocationFix(
          latitude: p.latitude,
          longitude: p.longitude,
          accuracy: p.accuracy,
        ),
      );

  /// Keeps the screen awake so the browser keeps reporting. Best effort.
  Future<void> keepScreenOn(bool on) async {
    try {
      await (on ? WakelockPlus.enable() : WakelockPlus.disable());
    } on Object {
      // Unsupported browser: sharing still works while the screen is on.
    }
  }
}
