/// Postgres RPC names called with `client.rpc(...)`.
final class DatabaseFunctions {
  const DatabaseFunctions._();

  /// Deletes a user (pass [JsonKeys.pUserId]). Deleting a PENDING_APPROVAL
  /// user is how an application is rejected.
  /// See documentation/user_deletion.md.
  static const String deleteUser = 'delete_user';

  /// Creates or updates the caller's device row, keyed on the FCM token
  /// (pass [JsonKeys.pToken], [JsonKeys.pPlatform], [JsonKeys.pLanguageCode]).
  /// See documentation/notifications_and_user_lifecycle.md.
  static const String registerUserDevice = 'register_user_device';

  /// Changes the push language of one of the caller's devices
  /// (pass [JsonKeys.pToken], [JsonKeys.pLanguageCode]).
  static const String updateUserDeviceLanguage = 'update_user_device_language';

  /// Ask GuardUp's Gemini setup. See documentation/ask_guardup.md.
  static const String getAssistantConfig = 'get_assistant_config';

  /// Pass [JsonKeys.pApiKey] and [JsonKeys.pModel]; blank keeps the value.
  static const String saveAssistantConfig = 'save_assistant_config';
  static const String removeAssistantApiKey = 'remove_assistant_api_key';

  /// Public: state of a share-location link (pass [JsonKeys.pToken]).
  /// See documentation/bookings.md ("Share links for company guards").
  static const String locationShareInfo = 'location_share_info';

  /// Public: writes the position behind a share-location link (pass
  /// [JsonKeys.pToken], [JsonKeys.pLat], [JsonKeys.pLng], [JsonKeys.pAccuracy]).
  /// Returns how many shares are still active; 0 means stop.
  static const String pushLocationByToken = 'push_location_by_token';

  /// Admin: total platform earnings across completed commissions and fees.
  static const String getAdminTotalEarnings = 'get_admin_total_earnings';
}
