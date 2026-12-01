import 'package:equatable/equatable.dart';

import '/features/auth/data/enums/user_status.enum.dart';

const _sentinel = Object();

/// Filters for company listings (`CompanyRepository.getPaginated`).
class CompanyFilters extends Equatable {
  const CompanyFilters({this.statuses, this.excludeExpiredDocuments = false});

  /// Customers only see companies whose account is ACTIVE and whose documents
  /// are not expired.
  static const customerDefault = CompanyFilters(
    statuses: [UserStatus.active],
    excludeExpiredDocuments: true,
  );

  /// Only companies whose account (`users.status`) has one of these statuses.
  /// Applied through the `account_status` computed field, because customers
  /// cannot read `users` directly.
  final List<UserStatus>? statuses;

  /// Excludes companies with any already-expired document (`has_expired_documents = false`).
  final bool excludeExpiredDocuments;

  bool get hasActiveFilters =>
      (statuses?.isNotEmpty ?? false) || excludeExpiredDocuments;

  CompanyFilters copyWith({
    Object? statuses = _sentinel,
    bool? excludeExpiredDocuments,
  }) {
    return CompanyFilters(
      statuses: identical(statuses, _sentinel)
          ? this.statuses
          : statuses as List<UserStatus>?,
      excludeExpiredDocuments:
          excludeExpiredDocuments ?? this.excludeExpiredDocuments,
    );
  }

  @override
  List<Object?> get props => [statuses, excludeExpiredDocuments];
}
