final class JsonKeys {
  JsonKeys._();

  // General & Standard Entity Keys
  static const String id = 'id';
  static const String name = 'name';
  static const String nameHi = 'name_hi';
  static const String description = 'description';
  static const String descriptionHi = 'description_hi';
  static const String sortOrder = 'sort_order';
  static const String displayOrder = 'display_order';
  static const String isPopular = 'is_popular';

  // Membership plans
  static const String pricePerMonth = 'price_per_month';
  static const String pricePerYear = 'price_per_year';
  static const String discount = 'discount';
  static const String discountType = 'discount_type';
  static const String discountUpto = 'discount_upto';
  static const String isActive = 'is_active';
  static const String isFeatured = 'is_featured';
  static const String isPrimary = 'is_primary';
  static const String bankAccounts = 'bank_accounts';
  static const String status = 'status';
  static const String isRequired = 'is_required';

  // Contact Us (`contact_us` uses full_name, unlike users.name)
  static const String contactFullName = 'full_name';
  static const String contactSubject = 'subject';
  static const String createdAt = 'created_at';
  static const String updatedAt = 'updated_at';
  static const String dealTypePreference = 'deal_type_preference';

  // Media & Assets
  static const String imageUrl = 'image_url';
  static const String iconName = 'icon_name';
  static const String iconUrl = 'icon_url';
  static const String profileImageUrl = 'profile_image_url';

  // Legal & Help Support Keys
  static const String question = 'question';
  static const String questionHi = 'question_hi';
  static const String answer = 'answer';
  static const String answerHi = 'answer_hi';
  static const String contentType = 'content_type';
  static const String contentHtml = 'content_html';
  static const String language = 'language';
  static const String lastPublishedAt = 'last_published_at';
  static const String message = 'message';

  // User & Account Keys
  static const String role = 'role';
  static const String targetRole = 'target_role';
  static const String fullName = 'name';
  static const String email = 'email';
  static const String mobileNumber = 'phone_number';
  static const String phoneCode = 'phone_code';
  static const String companyPhoneCode = 'company_phone_code';
  static const String companyPhoneNumber = 'company_phone_number';
  static const String registrationStatus = 'status';
  static const String userId = 'user_id';
  static const String emailSent = 'email_sent';
  static const String bodyguardId = 'bodyguard_id';

  // Notification `data` payload keys (also sent with the push)
  static const String event = 'event';
  static const String route = 'route';
  static const String notificationId = 'notification_id';

  /// delete_user RPC parameter.
  static const String pUserId = 'p_user_id';

  static const String rejectionReason = 'rejection_reason';
  static const String appliesTo = 'applies_to';
  static const String businessName = 'company_name';
  static const String companyName = 'company_name';
  static const String businessEmail = 'business_email';
  static const String companyType = 'company_type';
  static const String hourlyRate = 'hourly_rate';
  static const String bio = 'bio';
  static const String services = 'services';
  static const String rating = 'rating';
  static const String experienceYears = 'experience_years';
  static const String languages = 'languages';
  static const String certifications = 'certifications';
  static const String qualifications = 'qualifications';

  /// Embedded role profiles in the user details query (see UsersRepository).
  static const String company = 'company';
  static const String companyId = 'company_id';

  /// `account_status(public.companies)` computed field: `users.status`.
  static const String accountStatus = 'account_status';
  static const String bodyguard = 'bodyguard';
  static const String capacityTons = 'capacity_tons';
  static const String address = "address";
  static const String latitude = "latitude";
  static const String longitude = "longitude";
  static const String addressLine1 = "address_line_1";
  static const String addressLine2 = "address_line_2";
  static const String verificationStatus = 'verification_status';
  static const String ownerId = 'owner_id';

  // Admin Settings Keys
  static const String latestIosVersion = 'latest_ios_version';
  static const String latestAndroidVersion = 'latest_android_version';
  static const String minimumIosVersion = 'minimum_ios_version';
  static const String minimumAndroidVersion = 'minimum_android_version';
  static const String updateMessageIos = 'update_message_ios';
  static const String updateMessageAndroid = 'update_message_android';
  static const String iosAppUrl = 'ios_app_url';
  static const String androidAppUrl = 'android_app_url';
  static const String deeplinkBaseUrl = 'deeplink_base_url';
  static const String supportEmail = 'support_email';
  static const String supportCallPhoneNumber = 'support_call_phone_number';
  static const String supportWhatsappPhoneNumber =
      'support_whatsapp_phone_number';
  static const String supportHours = 'support_hours';
  static const String isUnderMaintenance = 'is_under_maintenance';
  static const String maintenanceTitle = 'maintenance_title';
  static const String maintenanceMessage = 'maintenance_message';
  static const String bodyguardFee = 'bodyguard_fee';
  static const String companyFee = 'company_fee';
  static const String adminCommissionPercentage = 'admin_commission_percentage';
  static const String taxPercentage = 'tax_percentage';
  static const String minimumHourlyRate = 'minimum_hourly_rate';
  static const String maximumHourlyRate = 'maximum_hourly_rate';
  static const String adFee = 'ad_fee';
  static const String adDurationDays = 'ad_duration_days';
  static const String showCompanyAd = 'show_company_ad';
  static const String minimumBookingHours = 'minimum_booking_hours';
  static const String maxBookingDays = 'max_booking_days';
  static const String minWithdrawAmount = 'min_withdraw_amount';
  static const String maxWithdrawAmount = 'max_withdraw_amount';
  static const String maxPendingWithdrawRequests =
      'max_pending_withdraw_requests';
  static const String defaultStartHour = 'default_start_hour';
  static const String defaultEndHour = 'default_end_hour';
  static const String remindExpiryBefore = 'remind_expiry_before';
  static const String extendedBufferDays = 'extended_buffer_days';
  static const String bookingExpiryReminderHours =
      'booking_expiry_reminder_hours';
  static const String singletonGuard = 'singleton_guard';

  // Bookings & Slots Keys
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
  static const String cancelledAt = 'cancelled_at';
  static const String bookingId = 'booking_id';
  static const String startDate = 'start_date';
  static const String endDate = 'end_date';
  static const String planId = 'plan_id';
  static const String planSnapshot = 'plan_snapshot';
  static const String startTime = 'start_time';
  static const String endTime = 'end_time';
  static const String hours = 'hours';
  static const String bookingSlots = 'booking_slots';

  /// `is_completed(public.bookings)` computed field: select it by name.
  static const String isCompleted = 'is_completed';

  // Reviews
  static const String customerName = 'customer_name';
  static const String customerImageUrl = 'customer_image_url';
  static const String reviewText = 'review_text';

  // Orders & Logistics Keys
  static const String orderNumber = 'order_number';
  static const String supplyType = 'supply_type';
  static const String partyId = 'party_id';
  static const String partyName = 'party_name';
  static const String materialTypeId = 'material_type_id';
  static const String materialName = 'material_name';
  static const String totalQuantity = 'total_quantity';
  static const String dispatchedQuantity = 'dispatched_quantity';
  static const String deliveredQuantity = 'delivered_quantity';
  static const String unit = 'unit';
  static const String unitId = 'unit_id';
  static const String origin = 'origin';
  static const String destination = 'destination';
  static const String sourceLat = 'source_lat';
  static const String sourceLng = 'source_lng';
  static const String destLat = 'dest_lat';
  static const String destLng = 'dest_lng';
  static const String notes = 'notes';
  static const String orderDate = 'order_date';
  static const String expectedCompletionDate = 'expected_completion_date';

  // Order & Trip Documents Keys
  static const String orderId = 'order_id';
  static const String documentType = 'document_type';
  static const String documentName = 'document_name';
  static const String documentNumber = 'document_number';
  static const String fileUrl = 'file_url';
  static const String fileSize = 'file_size';
  static const String fileType = 'file_type';
  static const String requiredBeforeTripStatus = 'required_before_trip_status';

  // Party Keys
  static const String gst = 'gst';
  static const String type = 'type';
  static const String pincode = 'pincode';
  static const String state = 'state';
  static const String city = 'city';

  // Trips & Consignment Keys
  static const String tripNumber = 'trip_number';
  static const String tripId = 'trip_id'; // legacy reference
  static const String whoPaysFreight = 'who_pays_freight';
  static const String vehicleNumber = 'vehicle_number';
  static const String truckType = 'truck_type';
  static const String transporterId = 'transporter_id';
  static const String transporterName = 'transporter_name';
  static const String transporterContact = 'transporter_contact';
  static const String driverId = 'driver_id';
  static const String driverName = 'driver_name';
  static const String driverContact = 'driver_contact';
  static const String expectedQuantity = 'expected_quantity';
  static const String loadedQuantity = 'loaded_quantity';
  static const String quantityUnit = 'quantity_unit';
  static const String loadingDate = 'loading_date';
  static const String loadingTime = 'loading_time';
  static const String freightAmount = 'freight_amount';
  static const String agreedFreightRate = 'agreed_freight_rate';
  static const String estimatedFreight = 'estimated_freight';
  static const String advancePaid = 'advance_paid';
  static const String balanceFreight = 'balance_freight';
  static const String originCity = 'origin_city';
  static const String originState = 'origin_state';
  static const String originPincode = 'origin_pincode';
  static const String destCity = 'dest_city';
  static const String destState = 'dest_state';
  static const String destPincode = 'dest_pincode';
  static const String distanceKm = 'distance_km';
  static const String truckId = 'truck_id';
  static const String bodyType = 'body_type';
  static const String tripType = 'trip_type';
  static const String podDocumentUrl = 'pod_document_url';
  static const String podUploadedAt = 'pod_uploaded_at';
  static const String actualDepartureAt = 'actual_departure_at';
  static const String actualArrivalAt = 'actual_arrival_at';

  // Trip Timeline Milestone Keys
  static const String arrivedAt = 'arrived_at';
  static const String estimatedDeliveryAt = 'estimated_delivery_at';
  static const String actualLoadQuantity = 'actual_load_quantity';
  static const String loadedNote = 'loaded_note';
  static const String dispatchedAt = 'dispatched_at';
  static const String gatePassNumber = 'gate_pass_number';
  static const String dispatchedLocation = 'dispatched_location';
  static const String dispatchedNote = 'dispatched_note';
  static const String lastLocationLat = 'last_location_lat';
  static const String lastLocationLng = 'last_location_lng';
  static const String transitedAt = 'transited_at';
  static const String transitedLocation = 'transited_location';
  static const String transitedNote = 'transited_note';
  static const String deliveredAt = 'delivered_at';
  static const String deliveredNote = 'delivered_note';
  static const String completedAt = 'completed_at';
  static const String completedNote = 'completed_note';

  // Orders Location Keys
  static const String originZip = 'origin_zip';
  static const String destZip = 'dest_zip';
  static const String originCountry = 'origin_country';
  static const String destCountry = 'dest_country';

  // Device & Push Notification Keys
  static const String token = 'token';
  static const String platform = 'platform';
  static const String languageCode = 'language_code';
  static const String lastActiveAt = 'last_active_at';

  /// register_user_device / update_user_device_language RPC parameters.
  static const String pToken = 'p_token';
  static const String pLat = 'p_lat';
  static const String pLng = 'p_lng';
  static const String pAccuracy = 'p_accuracy';
  static const String pPlatform = 'p_platform';
  static const String pLanguageCode = 'p_language_code';

  static const String title = 'title';
  static const String titleHi = 'title_hi';
  static const String body = 'body';
  static const String bodyHi = 'body_hi';
  static const String data = 'data';
  static const String isRead = 'is_read';
  static const String readAt = 'read_at';

  // Payments Keys
  static const String paymentNumber = 'payment_number';
  static const String recordedBy = 'recorded_by';
  static const String transactionCategory = 'transaction_category';
  static const String transactionType = 'transaction_type';
  static const String amount = 'amount';
  static const String currency = 'currency';
  static const String paymentMethod = 'payment_method';
  static const String paymentStatus = 'payment_status';
  static const String referenceType = 'reference_type';
  static const String referenceId = 'reference_id';
  static const String recipientId = 'recipient_id';
  static const String recipientLabel = 'recipient_label';
  static const String referenceNo = 'reference_no';
  static const String remark = 'remark';
  static const String proofMediaUrl = 'proof_media_url';
  static const String razorpayOrderId = 'razorpay_order_id';
  static const String razorpayPaymentId = 'razorpay_payment_id';
  static const String razorpaySignature = 'razorpay_signature';
  static const String razorpayPayload = 'razorpay_payload';
  static const String razorpayStatus = 'razorpay_status';
  static const String paymentDate = 'payment_date';
  static const String payments = 'payments';
  static const String hasResubmittedDocuments = 'has_resubmitted_documents';

  // public.promotions
  static const String bannerUrl = 'banner_url';
  static const String promotionId = 'promotion_id';
  static const String suspensionReason = 'suspension_reason';

  // Ask GuardUp
  static const String refine = 'refine';
  static const String history = 'history';
  static const String today = 'today';
  static const String text = 'text';
  static const String pApiKey = 'p_api_key';
  static const String pModel = 'p_model';

  // User reports
  static const String conversationId = 'conversation_id';
  static const String reportId = 'report_id';
  static const String reporterId = 'reporter_id';
  static const String reportedUserId = 'reported_user_id';
  static const String reason = 'reason';
  static const String adminNote = 'admin_note';
  static const String reportSearchText = 'report_search_text';
  static const String sentAt = 'sent_at';

  // Transactions
  static const String gateway = 'gateway';
  static const String gatewayId = 'gateway_id';

  // Admin roles and permissions
  static const String adminRoleId = 'admin_role_id';
  static const String adminRole = 'admin_role';
  static const String adminRoles = 'admin_roles';
  static const String resource = 'resource';
  static const String action = 'action';
  static const String permissions = 'permissions';
  static const String isSuperAdmin = 'is_super_admin';
  static const String password = 'password';
  static const String phone = 'phone';
  static const String pRoleId = 'p_role_id';
  static const String pName = 'p_name';
  static const String pDescription = 'p_description';
  static const String pPermissions = 'p_permissions';
  static const String pSearch = 'p_search';
  static const String pStatus = 'p_status';
  static const String pLimit = 'p_limit';
  static const String pOffset = 'p_offset';
  static const String pRequestId = 'p_request_id';
  static const String pApprove = 'p_approve';
  static const String pReason = 'p_reason';
}
