import '/core/logger/app_logger.dart';
import '/shared/models/geo_point.model.dart';
import 'address_search.service.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/services/location/network_location.service.dart';

/// The device's current place (address + coordinates), e.g. to give a newly
/// registered bodyguard a default service area.
///
/// Uses the device position (asks for permission the first time) and falls
/// back to the approximate network (IP) position, then reverse-geocodes it.
/// Never throws: returns `null` when no position is available.
class CurrentPlaceService {
  CurrentPlaceService({
    required this._location,
    required this._network,
    required this._addresses,
  });

  final GeolocatorLocationService _location;
  final NetworkLocationService _network;
  final AddressSearchService _addresses;

  static const _tag = 'CurrentPlace';

  /// One fix within 10 s; ~100 m is plenty for a service area.
  static const _fixConfig = LocationRequestConfig(
    accuracy: LocationAccuracyLevel.medium,
    timeLimit: Duration(seconds: 10),
  );

  Future<GeoPlace?> resolve() async {
    final point = await _devicePoint() ?? await _networkPoint();
    if (point == null) return null;

    final place = await _addresses.reverseGeocode(
      point.latitude,
      point.longitude,
    );
    return GeoPlace(label: place?.description ?? '', point: point);
  }

  Future<GeoPoint?> _devicePoint() async {
    try {
      final access = await _location.ensureAccess();
      if (!access.isGranted) return null;
      final fix = await _location.getBestLocation(
        maxAge: const Duration(minutes: 10),
        config: _fixConfig,
      );
      return GeoPoint(fix.latitude, fix.longitude);
    } on Exception catch (e) {
      AppLogger.w('Device location failed: $e', tag: _tag);
      return null;
    }
  }

  Future<GeoPoint?> _networkPoint() async {
    try {
      final fix = await _network.locate();
      return fix == null ? null : GeoPoint(fix.latitude, fix.longitude);
    } on Exception catch (e) {
      AppLogger.w('Network location failed: $e', tag: _tag);
      return null;
    }
  }
}
