import 'package:equatable/equatable.dart';

import '../enums/promotion_tab.enum.dart';

/// Filters for a paginated promotion list.
class PromotionFilters extends Equatable {
  const PromotionFilters({this.companyId, this.tab});

  /// Only this company's ads (`companies.id`).
  final String? companyId;

  /// `null` lists every ad.
  final PromotionTab? tab;

  PromotionFilters copyWith({PromotionTab? tab}) =>
      PromotionFilters(companyId: companyId, tab: tab ?? this.tab);

  @override
  List<Object?> get props => [companyId, tab];
}
