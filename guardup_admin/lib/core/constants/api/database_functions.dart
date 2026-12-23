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

  /// Public: what a family tracking link shows (pass [JsonKeys.pToken]).
  /// See documentation/bookings.md ("Family tracking link").
  static const String locationViewInfo = 'location_view_info';

  /// Admin: total platform earnings across completed commissions and fees.
  static const String getAdminTotalEarnings = 'get_admin_total_earnings';

  /// Admin panel sign-in: the caller's admin role and permissions in one call.
  /// Fails for accounts that are not an active admin or sub-admin.
  /// See documentation/admin_roles_and_permissions.md.
  static const String getMyAdminSession = 'get_my_admin_session';

  /// Super admin: creates or updates an admin role and replaces its
  /// permissions (pass [JsonKeys.pRoleId], [JsonKeys.pName],
  /// [JsonKeys.pDescription], [JsonKeys.pPermissions]).
  static const String saveAdminRole = 'save_admin_role';

  /// Super admin: deletes a role nobody uses (pass [JsonKeys.pRoleId]).
  static const String deleteAdminRole = 'delete_admin_role';

  /// Staff with WITHDRAWALS/READ: withdrawal requests with the user's details,
  /// filtered and paginated (pass [JsonKeys.pSearch], [JsonKeys.pStatus],
  /// [JsonKeys.pLimit], [JsonKeys.pOffset]).
  /// Returns `{ total, items }`.
  static const String listWithdrawalRequests = 'list_withdrawal_requests';

  /// Staff with WITHDRAWALS/UPDATE: accepts or rejects a pending request
  /// (pass [JsonKeys.pRequestId], [JsonKeys.pApprove], [JsonKeys.pReason]).
  static const String processWithdrawal = 'process_withdrawal';
}
