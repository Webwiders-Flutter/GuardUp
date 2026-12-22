import 'api_headers.dart';

final class JsonKeys {
  JsonKeys._();

  // General & Standard Entity Keys
  static const String id = 'id';
  static const String name = 'name';
  static const String nameHi = 'name_hi';
  static const String description = 'description';
  static const String descriptionHi = 'description_hi';
  static const String sortOrder = 'display_order';
  static const String displayOrder = 'display_order';
  static const String userId = 'user_id';
  static const String createdAt = 'created_at';
  static const String updatedAt = 'updated_at';
  static const String isActive = 'is_active';

  // Account (users) Keys
  static const String role = 'role';
  static const String status = 'status';
  static const String email = 'email';
  static const String rejectionReason = 'rejection_reason';
  static const String profileImageUrl = 'profile_image_url';
  static const String gender = 'gender';
  static const String phoneCode = 'phone_code';
  static const String phoneNumber = 'phone_number';
  static const String isPushNotificationEnabled =
      'is_push_notification_enabled';
  static const String metadata = 'metadata';
  static const String address = 'address';
  static const String latitude = 'latitude';
  static const String longitude = 'longitude';

  // Company profile (companies) Keys
  static const String companyId = 'company_id';
  static const String companyName = 'company_name';
  static const String businessEmail = 'business_email';
  static const String companyType = 'company_type';
  static const String companyPhoneCode = 'company_phone_code';
  static const String companyPhoneNumber = 'company_phone_number';

  /// Computed field `account_status(companies)`: `users.status` of the
  /// company account (migration 20261126000002_listing_computed_fields.sql).
  static const String accountStatus = 'account_status';

  /// Computed field `active_guards(companies)`: count of ACTIVE guards
  /// belonging to this company (migration 20261126000006_company_active_guards_count.sql).
  static const String activeGuards = 'active_guards';

  /// Computed field `confirmed_bookings(companies)`: count of CONFIRMED + COMPLETED
  /// bookings of this company (migration 20261204000001_company_confirmed_bookings_count.sql).
  static const String confirmedBookings = 'confirmed_bookings';

  // Bodyguard profile (bodyguards) Keys
  static const String bodyguardId = 'bodyguard_id';
  static const String hourlyRate = 'hourly_rate';
  static const String rating = 'rating';

  // Reviews (reviews) Keys
  static const String reviewText = 'review_text';
  static const String customerName = 'customer_name';
  static const String customerImageUrl = 'customer_image_url';
  static const String experienceYears = 'experience_years';
  static const String bio = 'bio';
  static const String languages = 'languages';
  static const String certifications = 'certifications';
  static const String qualifications = 'qualifications';

  /// Computed field `is_available_now(bodyguards)`: whether the bodyguard is
  /// currently in an active availability window.
  static const String isAvailableNow = 'is_available_now';

  // Availability Keys
  static const String dayOfWeek = 'day_of_week';
  static const String isAvailable = 'is_available';
  static const String fromTime = 'from_time';
  static const String toTime = 'to_time';

  // Bank Account Keys
  static const String accountNumber = 'account_number';
  static const String accountHolder = 'account_holder';
  static const String bankName = 'bank_name';
  static const String branch = 'branch';
  static const String ifscCode = 'ifsc_code';
  static const String branchAddress = 'branch_address';
  static const String isPrimary = 'is_primary';

  // Membership plans
  static const String pricePerMonth = 'price_per_month';
  static const String pricePerYear = 'price_per_year';
  static const String discount = 'discount';
  static const String discountType = 'discount_type';
  static const String discountUpto = 'discount_upto';
  static const String isPopular = 'is_popular';

  // User memberships
  static const String planId = 'plan_id';
  static const String planSnapshot = 'plan_snapshot';
  static const String paymentIntentId = 'payment_intent_id';
  static const String currentMembership = 'current_membership';

  // Contact Us Keys
  static const String fullName = 'full_name';
  static const String message = 'message';
  static const String subject = 'subject';

  // Legal & Content Keys
  static const String contentType = 'content_type';
  static const String language = 'language';
  static const String lastPublishedAt = 'last_published_at';
  static const String contentHtml = 'content_html';

  // Documents
  static const String targetRole = 'target_role';
  static const String isRequired = 'is_required';
  static const String validTill = 'valid_till';
  static const String isLifetime = 'is_lifetime';
  static const String uploadedAt = 'uploaded_at';

  // Profile child tables
  static const String serviceId = 'service_id';
  static const String documentTypeId = 'document_type_id';

  /// Alias of the embedded `document_types` row on a `user_documents` select.
  static const String documentType = 'document_type';
  static const String fileUrl = 'file_url';
  static const String fileName = 'file_name';

  // RPC parameters for set_user_services / set_bodyguard_services / check_conflict
  static const String pUserId = 'p_user_id';
  static const String pBodyguardId = 'p_bodyguard_id';
  static const String pServiceIds = 'p_service_ids';
  static const String pEmail = 'p_email';
  static const String pPhoneNumber = 'p_phone_number';
  static const String pPhoneCode = 'p_phone_code';

  // Device & Push Notification Keys
  static const String token = 'token';
  static const String platform = 'platform';
  static const String languageCode = 'language_code';
  static const String lastActiveAt = 'last_active_at';

  // RPC parameters for register_user_device / update_user_device_language
  static const String pToken = 'p_token';
  static const String pPlatform = 'p_platform';
  static const String pLanguageCode = 'p_language_code';

  // Notification Keys
  static const String event = 'event';
  static const String route = 'route';
  static const String notificationId = 'notification_id';
  static const String type = 'type';
  static const String title = 'title';
  static const String titleHi = 'title_hi';
  static const String body = 'body';
  static const String bodyHi = 'body_hi';
  static const String data = 'data';
  static const String imageUrl = 'image_url';
  static const String isRead = 'is_read';
  static const String readAt = 'read_at';

  /// Raw payload of a local notification that could not be decoded as JSON.
  static const String payload = 'payload';

  // Booking & Booking Slots Keys
  static const String bookingNumber = 'booking_number';
  static const String customerId = 'customer_id';
  static const String bodyguardIds = 'bodyguard_ids';
  static const String appliedOfferId = 'applied_offer_id';
  static const String calculatedDuration = 'calculated_duration';
  static const String hourlyRates = 'hourly_rates';
  static const String subtotalAmount = 'subtotal_amount';
  static const String discountAmount = 'discount_amount';
  static const String taxPercent = 'tax_percent';
  static const String taxAmount = 'tax_amount';
  static const String platformCommission = 'platform_commission';
  static const String platformCommissionAmount = 'platform_commission_amount';
  static const String totalAmount = 'total_amount';
  static const String specialInstructions = 'special_instructions';
  static const String cancellationReason = 'cancellation_reason';
  static const String cancelledBy = 'cancelled_by';
  static const String locationShares = 'location_shares';
  static const String pStatus = 'p_status';
  static const String pReason = 'p_reason';
  static const String pLat = 'p_lat';
  static const String pLng = 'p_lng';
  static const String pAccuracy = 'p_accuracy';
  static const String cancelledAt = 'cancelled_at';
  static const String bookingId = 'booking_id';
  static const String pBookingId = 'p_booking_id';
  static const String pBankAccountId = 'p_bank_account_id';
  static const String requestNumber = 'request_number';
  static const String startDate = 'start_date';
  static const String endDate = 'end_date';
  static const String startTime = 'start_time';
  static const String endTime = 'end_time';
  static const String hours = 'hours';
  static const String billingWindows = 'billing_windows';
  static const String isCompleted = 'is_completed';
  static const String startsAt = 'starts_at';
  static const String timezone = 'timezone';
  static const String pBodyguardIds = 'p_bodyguard_ids';
  static const String pExcludeExpiredDocuments = 'p_exclude_expired_documents';
  static const String date = 'date';
  static const String hasExpiredDocuments = 'has_expired_documents';

  // public.saved
  static const String referenceId = 'reference_id';
  static const String gateway = 'gateway';
  static const String gatewayId = 'gateway_id';
  static const String referenceType = 'reference_type';

  /// Computed field `is_saved(public.bodyguards)`.
  static const String isSaved = 'is_saved';
  static const String isBlockedForMe = 'is_blocked_for_me';

  static const String isFeatured = 'is_featured';

  /// Computed field `distance_km(public.bodyguards)`; needs
  /// [ApiHeaders.searchOrigin].
  static const String distanceKm = 'distance_km';

  // public.promotions
  static const String bannerUrl = 'banner_url';
  static const String pLimit = 'p_limit';
  static const String promotionId = 'promotion_id';
  static const String suspensionReason = 'suspension_reason';

  // Chat (`conversations`, `messages`)
  static const String conversationId = 'conversation_id';
  static const String providerId = 'provider_id';
  static const String lastMessage = 'last_message';
  static const String lastMessageType = 'last_message_type';
  static const String lastMessageSenderId = 'last_message_sender_id';
  static const String lastMessageAt = 'last_message_at';
  static const String customerUnreadCount = 'customer_unread_count';
  static const String providerUnreadCount = 'provider_unread_count';
  static const String customerLastReadAt = 'customer_last_read_at';
  static const String providerLastReadAt = 'provider_last_read_at';
  static const String messageType = 'message_type';
  static const String attachmentUrl = 'attachment_url';
  static const String attachmentName = 'attachment_name';
  static const String senderId = 'sender_id';
  static const String booking = 'booking';
  static const String peerName = 'peer_name';
  static const String peerImageUrl = 'peer_image_url';
  static const String isReadOnly = 'is_read_only';

  // User reports
  static const String reporterId = 'reporter_id';
  static const String reportedUserId = 'reported_user_id';
  static const String reason = 'reason';

  // User blocks
  static const String blockerId = 'blocker_id';
  static const String blockedId = 'blocked_id';

  // Transactions
  static const String amount = 'amount';

  // Booking periods
  static const String pSlots = 'p_slots';
  static const String pStart = 'p_start';
  static const String pEnd = 'p_end';
  static const String availabilities = 'availabilities';
}
