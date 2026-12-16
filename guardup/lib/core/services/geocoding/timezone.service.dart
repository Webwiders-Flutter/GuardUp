import '/core/logger/app_logger.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/services/location/network_location.service.dart';
import '/core/utils/timezone_lookup.dart';

/// The IANA time zone of a place, for data that is local to it (e.g. a
/// company's advertisement dates).
///
/// Order: the coordinates the caller has, then the device position (asks for
/// permission the first time), then the approximate network (IP) position.
/// Never throws: `null` when nothing gives a zone.
class TimezoneService {
  TimezoneService({required this._location, required this._network});

  final GeolocatorLocationService _location;
  final NetworkLocationService _network;

  static const _tag = 'Timezone';

  /// One fix within 10 s; a time zone needs no precision.
  static const _fixConfig = LocationRequestConfig(
    accuracy: LocationAccuracyLevel.low,
    timeLimit: Duration(seconds: 10),
  );

  Future<String?> resolve({double? latitude, double? longitude}) async {
    final stored = timezoneAt(latitude, longitude);
    if (stored != null) return stored;
    return await _deviceZone() ?? await _networkZone();
  }

  Future<String?> _deviceZone() async {
    try {
      final access = await _location.ensureAccess();
      if (!access.isGranted) return null;
      final fix = await _location.getBestLocation(
        maxAge: const Duration(hours: 1),
        config: _fixConfig,
      );
      return timezoneAt(fix.latitude, fix.longitude);
    } on Exception catch (e) {
      AppLogger.w('Device location failed: $e', tag: _tag);
      return null;
    }
  }

  Future<String?> _networkZone() async {
    try {
      final fix = await _network.locate();
      return fix == null ? null : timezoneAt(fix.latitude, fix.longitude);
    } on Exception catch (e) {
      AppLogger.w('Network location failed: $e', tag: _tag);
      return null;
    }
  }
}
