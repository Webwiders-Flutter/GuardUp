import '/core/extensions/number.extension.dart';
import '/core/extensions/string.extension.dart';
import '/features/company/data/models/company.model.dart';

/// Display helpers for [CompanyModel] (kept off the model, per the
/// no-model-getters rule).
extension CompanyModelX on CompanyModel {
  String get displayName => companyName?.trim().isNotEmpty == true
      ? companyName!
      : 'Security Company';

  String get experienceYearsFormatted =>
      (experienceYears != null && experienceYears! > 0)
      ? '$experienceYears+ Yrs Exp'
      : '0 Yrs Exp';

  /// Confirmed bookings, bucketed (`0`-`9`, `10+`, … `1k+`).
  String get bookingsCount => '${confirmedBookings.toCountBucketText} Bookings';

  String? get initials => companyName?.getInitials() ?? ''.getInitials();

  DateTime? get joinedAt => createdAt;

  // ---------------------------------------------------------------------------
  // Phantom values: no database column exists yet. Cards still show them, so
  // they keep today's values until the data exists.
  // ---------------------------------------------------------------------------

  String? get logoUrl => user?.profileImageUrl;

  // TODO(migration): no reviews table.
  int get reviewCount => 0;

  // TODO(migration): no presence data.
  bool get isOnline => true;
}
