import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/json_keys.dart';
import '../models/location_share_info.model.dart';

/// The two public functions behind a share-location link. The signed-out
/// browser calls them with the `anon` key; the token is the only credential.
class LocationShareRepository {
  const LocationShareRepository(this._client);

  final SupabaseClient _client;

  Future<LocationShareInfo> getInfo(String token) async {
    final json = await _client.rpc(
      DatabaseFunctions.locationShareInfo,
      params: {JsonKeys.pToken: token},
    );
    return LocationShareInfo.fromJson(Map<String, dynamic>.from(json as Map));
  }

  /// Writes the position. Returns how many shares are still active; 0 means
  /// the link no longer shares anything and the page must stop.
  Future<int> pushLocation({
    required String token,
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    final active = await _client.rpc(
      DatabaseFunctions.pushLocationByToken,
      params: {
        JsonKeys.pToken: token,
        JsonKeys.pLat: latitude,
        JsonKeys.pLng: longitude,
        JsonKeys.pAccuracy: accuracy,
      },
    );
    return (active as num?)?.toInt() ?? 0;
  }
}
