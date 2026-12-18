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

  /// Ask GuardUp, withdrawals and access control (sub-admins and roles) are
  /// not released yet. Set to false to release
  /// them.
  static const bool isPrereleased = true;

  /// Whether to show Ask GuardUp: always in debug builds, so it can be tested.
  static const bool showAskGuardUp = kDebugMode || !isPrereleased;

  /// Whether to show Admin Roles and Sub Admins: always in debug builds. While
  /// hidden, their pages cannot be opened either.
  static const bool showAccessControl = kDebugMode || !isPrereleased;

  /// Whether to show the withdrawal settings: always in debug builds.
  static const bool showWithdrawal = kDebugMode || !isPrereleased;
}
