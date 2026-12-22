import 'package:flutter/foundation.dart';

final class AppConstants {
  AppConstants._();
  static const String appVersion = '2.4.0';

  static const int paginationLimit = 10;
  static const Duration apiTimeout = Duration(seconds: 30);
  static const int maxRetries = 3;
  static const int sortOrderGap = 1000;
  static const int indiaCountryId = 101;
  static const String globalDistanceUnit = 'km';
  static const String currencySymbol = '\$';

  static const int resendSeconds = 60;

  /// Ask GuardUp is not released yet. Set to false to release it.
  static const bool isPrereleased = true;

  /// Whether to show Ask GuardUp: always in debug builds, so it can be tested.
  static const bool showAskGuardUp = kDebugMode || !isPrereleased;

  /// Whether to show "Max Open Requests" in the withdrawal settings. Hidden:
  /// the withdrawal flow allows exactly one pending request per user (the
  /// database enforces it), so the setting has no effect. The column stays.
  static const bool showMaxPendingWithdrawRequests = false;
}
