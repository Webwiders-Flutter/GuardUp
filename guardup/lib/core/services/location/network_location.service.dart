import 'package:dio/dio.dart';

import 'models/app_location.model.dart';
import 'models/location_types.dart';

/// Approximate position from the network (the device's IP address), for when
/// GPS / permission is not available. City-level accuracy (often km).
///
/// Uses the Google Geolocation API with the [apiKey] it is given; the
/// "Geolocation API" must be enabled on that key. No permission or dialog is
/// involved. Imports nothing from the host app.
class NetworkLocationService {
  NetworkLocationService({
    required this.apiKey,
    Dio? dio,
    this.endpoint = defaultEndpoint,
    this.log,
  }) : _dio = dio ?? Dio();

  static const defaultEndpoint =
      'https://www.googleapis.com/geolocation/v1/geolocate';

  final String apiKey;
  final String endpoint;
  final LocationLog? log;
  final Dio _dio;

  /// The network-based position, or `null` when it cannot be resolved (no
  /// key, API disabled, offline). Never throws.
  Future<AppLocation?> locate() async {
    final key = apiKey;
    if (key.isEmpty) {
      log?.call('No Google API key: network location skipped');
      return null;
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoint,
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
      log?.call(
        'Network location failed: ${e.response?.statusCode} ${e.message}',
        error: e,
      );
      return null;
    }
  }
}
