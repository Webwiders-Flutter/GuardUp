import 'package:flutter/foundation.dart';

import '../enums/promotion_status.enum.dart';

/// Scopes the ads listing to one company. Passed as the route `extra` of
/// [PromotionsManagementScreen] from a company's details.
@immutable
class PromotionCompanyFilter {
  const PromotionCompanyFilter({required this.id, required this.name});

  /// `companies.id`.
  final String id;

  /// Shown on the active-filter chip.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is PromotionCompanyFilter && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Key of one ads listing: a status (null = any) or the expired ads, optionally
/// for one company.
typedef PromotionListKey = ({
  PromotionStatus? status,
  bool expired,
  PromotionCompanyFilter? company,
});

/// Everything [PromotionRepository.getPaginated] filters on.
@immutable
class PromotionFilters {
  const PromotionFilters({
    this.status,
    this.expired = false,
    this.company,
    this.search,
  });

  /// For [PromotionStatus.active] and [PromotionStatus.deactive], only ads not
  /// past their end date.
  final PromotionStatus? status;

  /// Only ads past their end date that are not suspended.
  final bool expired;

  final PromotionCompanyFilter? company;

  /// Matched against the title, the description and the company name.
  final String? search;
}
