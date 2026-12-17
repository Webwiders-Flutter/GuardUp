import 'package:flutter/foundation.dart';

/// Key of a paginated reviews list scoped to one user (company, bodyguard, or customer).
typedef UserReviewsKey = ({
  String? bodyguardId,
  String? companyId,
  String? customerId,
});

/// Filters for [ReviewRepository.getPaginated].
@immutable
class ReviewFilters {
  const ReviewFilters({
    this.bodyguardId,
    this.companyId,
    this.customerId,
    this.search,
  });

  final String? bodyguardId;
  final String? companyId;
  final String? customerId;
  final String? search;
}
