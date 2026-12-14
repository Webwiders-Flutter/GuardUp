import 'package:equatable/equatable.dart';

import '/features/auth/data/enums/user_status.enum.dart';
import '/features/body_guard/data/enums/bodyguard_sort.enum.dart';
import '/shared/models/geo_point.model.dart';

const _sentinel = Object();

/// Filters for company listings (`CompanyRepository.getPaginated`).
class CompanyFilters extends Equatable {
  const CompanyFilters({
    this.statuses,
    this.excludeExpiredDocuments = false,
    this.excludeBlocked = false,
    this.origin,
    this.sort = BodyguardSort.newest,
  });

  /// Customers only see companies whose account is ACTIVE and whose documents
  /// are not expired, sorted by featured → rating → completed bookings → distance.
  static const customerDefault = CompanyFilters(
    statuses: [UserStatus.active],
    excludeExpiredDocuments: true,
    excludeBlocked: true,
    sort: BodyguardSort.recommended,
  );

  /// Only companies whose account (`users.status`) has one of these statuses.
  /// Applied through the `account_status` computed field, because customers
  /// cannot read `users` directly.
  final List<UserStatus>? statuses;

  /// Excludes companies with any already-expired document (`has_expired_documents = false`).
  final bool excludeExpiredDocuments;

  /// Excludes companies the signed-in user has blocked or been blocked by
  /// (`is_blocked_for_me = false`).
  final bool excludeBlocked;

  /// Where distances (`distance_km`) are measured from.
  final GeoPoint? origin;

  /// Order applied by `CompanyRepository.getPaginated`.
  final BodyguardSort sort;

  bool get hasActiveFilters =>
      (statuses?.isNotEmpty ?? false) ||
      excludeExpiredDocuments ||
      excludeBlocked;

  CompanyFilters copyWith({
    Object? statuses = _sentinel,
    bool? excludeExpiredDocuments,
    bool? excludeBlocked,
    Object? origin = _sentinel,
    BodyguardSort? sort,
  }) {
    return CompanyFilters(
      statuses: identical(statuses, _sentinel)
          ? this.statuses
          : statuses as List<UserStatus>?,
      excludeExpiredDocuments:
          excludeExpiredDocuments ?? this.excludeExpiredDocuments,
      excludeBlocked: excludeBlocked ?? this.excludeBlocked,
      origin: identical(origin, _sentinel) ? this.origin : origin as GeoPoint?,
      sort: sort ?? this.sort,
    );
  }

  @override
  List<Object?> get props => [
    statuses,
    excludeExpiredDocuments,
    excludeBlocked,
    origin,
    sort,
  ];
}
