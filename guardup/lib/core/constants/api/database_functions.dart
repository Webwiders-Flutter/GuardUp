final class DatabaseFunctions {
  const DatabaseFunctions._();

  /// Creates and sends notifications in batch via database trigger and FCM.
  static const String createAndSendNotification =
      'create_and_send_notification';

  /// Verifies if a user exists with the given phone number.
  static const String checkUserExists = 'check_user_exists';

  /// Verifies if a user exists with the given email address.
  static const String checkEmailExists = 'check_email_exists';

  /// Checks if either phone or email exists in public.users.
  static const String checkUserPhoneOrEmailExists =
      'check_user_phone_or_email_exists';

  /// Checks if either phone or email conflicts with an existing registration.
  static const String checkRegistrationConflict = 'check_registration_conflict';

  /// Checks administrative role access.
  static const String isAdmin = 'is_admin';

  /// Creates or updates the caller's device row, keyed on the FCM token.
  static const String registerUserDevice = 'register_user_device';

  /// Changes the push language of one of the caller's devices.
  static const String updateUserDeviceLanguage = 'update_user_device_language';

  /// Replaces the services of a login account (guard / company) atomically.
  static const String setUserServices = 'set_user_services';

  /// Submits the caller's guard / company account for review when there is no
  /// registration fee to pay.
  static const String submitFreeRegistration = 'submit_free_registration';

  /// Soft-deletes the caller's own account (`p_user_id`).
  static const String deleteUser = 'delete_user';

  /// Replaces the services of a company-managed bodyguard atomically.
  static const String setBodyguardServices = 'set_bodyguard_services';

  /// Returns up to `p_limit` running promotions in random order.
  static const String getRandomLivePromotions = 'get_random_live_promotions';

  // Computed relationships embedded in `select` (not called with rpc).
  // See supabase/migrations/20261126000002_listing_computed_fields.sql.
  // The `companies` computed field is JsonKeys.accountStatus.

  /// `bodyguards` -> `user_services`, for managed and self-registered guards.
  static const String listingServices = 'listing_services';

  /// CONFIRMED booking_slots of bodyguards that overlap a period.
  static const String getBusyPeriods = 'get_busy_periods';

  /// Returns PENDING bookings sharing a guard and overlapping slot with `p_booking_id`.
  static const String getConflictingPendingBookings =
      'get_conflicting_pending_bookings';

  /// The accounts the caller has blocked, with name and photo.
  static const String getMyBlockedUsers = 'get_my_blocked_users';

  /// PENDING bookings that blocking a user would reject.
  static const String getPendingBookingsWith = 'get_pending_bookings_with';

  /// Bodyguards who can work every day of a booking.
  static const String bodyguardsAvailableForSlots =
      'bodyguards_available_for_slots';

  /// Computed field on `bookings` returning customer display info.
  static const String customerInfo = 'customer_info';

  /// `bodyguards` -> `user_availabilities`, for managed and self-registered guards.
  static const String listingAvailabilities = 'listing_availabilities';

  /// `companies` -> `user_documents`, for company account documents.
  static const String listingDocuments = 'listing_documents';

  /// Clears the caller's unread count of `p_conversation_id`.
  static const String markConversationRead = 'mark_conversation_read';

  /// Ids of the guard's confirmed, uncompleted bookings with approved sharing.
  static const String mySharingBookingIds = 'my_sharing_booking_ids';

  /// What upgrading to each higher plan would cost the signed-in customer.
  static const String getMembershipUpgradeQuotes =
      'get_membership_upgrade_quotes';

  /// Pauses the guard's approved location sharing on every booking.
  static const String stopMyLocationSharing = 'stop_my_location_sharing';

  /// Company: a share-location link for one of its guards on a booking
  /// (pass [JsonKeys.pBookingId], [JsonKeys.pBodyguardId]). Returns the token.
  static const String createLocationShareLink = 'create_location_share_link';

  /// Customer: the link family can watch the booking's live location with
  /// (pass [JsonKeys.pBookingId]). Returns its token, the same one until
  /// [stopLocationViewLink].
  static const String createLocationViewLink = 'create_location_view_link';

  /// Customer: the family link stops working (pass [JsonKeys.pBookingId]).
  static const String stopLocationViewLink = 'stop_location_view_link';

  /// Customer asks to track a booking's guards (rows become `pending`).
  static const String requestLocationShare = 'request_location_share';

  /// Provider approves, rejects or pauses a booking's location shares.
  static const String respondLocationShare = 'respond_location_share';

  /// Signed-in guard writes their position to every approved, unexpired share.
  static const String pushMyLocation = 'push_my_location';

  /// Guard / company asks to withdraw the whole wallet balance
  /// (pass [JsonKeys.pBankAccountId]). Returns the new request id.
  static const String requestWithdrawal = 'request_withdrawal';

  /// The caller's wallet balance: booking credits and debits, minus the
  /// withdrawals that are pending or paid.
  static const String getMyWalletBalance = 'get_my_wallet_balance';
}
