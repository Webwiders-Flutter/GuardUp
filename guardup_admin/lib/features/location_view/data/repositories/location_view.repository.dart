import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/json_keys.dart';
import '../models/location_view_info.model.dart';

/// Reads a family tracking link. The signed-out browser calls it with the
/// `anon` key; the token is the only credential.
class LocationViewRepository {
  const LocationViewRepository(this._client);

  final SupabaseClient _client;

  Future<LocationViewInfo> getInfo(String token) async {
    final json = await _client.rpc(
      DatabaseFunctions.locationViewInfo,
      params: {JsonKeys.pToken: token},
    );
    return LocationViewInfo.fromJson(Map<String, dynamic>.from(json as Map));
  }
}
