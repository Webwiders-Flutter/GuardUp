final class AppConstants {
  AppConstants._();
  static const String appName = 'GuardUp';

  static const int paginationLimit = 10;
  static const int chatPageSize = 30;

  /// Chat photos are resized and compressed before upload.
  static const double chatImageMaxWidth = 1600;
  static const int chatImageQuality = 80;
  static const Duration chatImageLinkLifetime = Duration(days: 1);

  /// Matches the `messages.message` check in the database.
  static const int chatMessageMaxLength = 4000;
  static const int homePreviewLimit = 5;
  static const int featuredPromotionsLimit = 5;
  static const Duration apiTimeout = Duration(seconds: 30);
  static const int maxRetries = 3;
  static const int sortOrderGap = 1000;
  static const int indiaCountryId = 101;

  static const int resendSeconds = 60;
}
