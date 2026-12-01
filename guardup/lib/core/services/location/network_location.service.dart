import 'package:dio/dio.dart';

import '/core/config/config.dart';
import '/core/constants/api/api_endpoints.dart';
import '/core/logger/app_logger.dart';
import 'models/app_location.model.dart';

/// Approximate position from the network (the device's IP address), for when
/// GPS / permission is not available. City-level accuracy (often km).
///
/// Uses the Google Geolocation API with the app's Google key
/// (`GOOGLE_PLACES_API_KEY`); the "Geolocation API" must be enabled on that
/// key. No permission or dialog is involved.
class NetworkLocationService {
  NetworkLocationService({Dio? dio, this._apiKey}) : _dio = dio ?? Dio();

  final Dio _dio;
  final String? _apiKey;

  static const _tag = 'NetworkLocation';

  String get _key => _apiKey ?? AppEnvironment.config.googlePlacesApiKey;

  /// The network-based position, or `null` when it cannot be resolved (no
  /// key, API disabled, offline). Never throws.
  Future<AppLocation?> locate() async {
    final key = _key;
    if (key.isEmpty) {
      AppLogger.w('No Google API key: network location skipped', tag: _tag);
      return null;
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        ApiEndpoints.googleGeolocate,
        queryParameters: {'key': key},
        data: const {'considerIp': true},
      );
      final location = response.data?['location'] as Map<String, dynamic>?;
      final lat = (location?['lat'] as num?)?.toDouble();
      final lng = (location?['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;

      return AppLocation(
        latitude: lat,
        longitude: lng,
        timestamp: DateTime.now(),
        accuracy: (response.data?['accuracy'] as num?)?.toDouble(),
      );
    } on DioException catch (e) {
      // Optional fallback: the caller continues without a location.
      AppLogger.w(
        'Network location failed: ${e.response?.statusCode} ${e.message}',
        tag: _tag,
      );
      return null;
    }
  }
}
