final class DatabaseTables {
  const DatabaseTables._();
  static const String users = "users";

  /// Role profiles split out of [users] (see documentation/user_profiles.md).
  static const String companies = "companies";
  static const String bodyguards = "bodyguards";

  static const String services = "services";
  static const String userServices = "user_services";
  static const String documentTypes = "document_types";
  static const String userDocuments = "user_documents";
  static const String userAvailabilities = "user_availabilities";
  static const String userBankAccounts = "user_bank_accounts";
  static const String faqs = "faqs";
  static const String legalContent = "legal_content";
  static const String contactUs = "contact_us";
  static const String adminSettings = "admin_settings";
  static const String membershipPlans = "membership_plans";
  static const String userMemberships = "user_memberships";
  static const String notifications = "notifications";
  static const String userDevices = "user_devices";
  static const String bookings = "bookings";
  static const String bookingSlots = "booking_slots";
  static const String bookingLocationShares = "booking_location_shares";
  static const String reviews = "reviews";

  /// Chat (see documentation/chat.md).
  static const String conversations = "conversations";
  static const String messages = "messages";

  /// Reports against a booking party (see documentation/user_reports.md).
  static const String userReports = "user_reports";

  /// Who blocked whom (see documentation/user_blocks.md).
  static const String userBlocks = "user_blocks";

  /// Customer saved bodyguards / companies ("My Guards").
  static const String saved = "saved";

  /// Company ads (see documentation/promotions.md).
  static const String promotions = "promotions";

  /// Wallet / payment ledger entries.
  static const String transactions = "transactions";

  /// Withdrawal requests of guards and companies (see documentation/withdrawals.md).
  static const String withdrawalRequests = "withdrawal_requests";
}
